<?php
session_start();

require_once __DIR__ . '/../config/database.php';

/*
|--------------------------------------------------------------------------
| Analyst Authentication
|--------------------------------------------------------------------------
*/

if (
    !isset($_SESSION['user_id']) ||
    ($_SESSION['role'] ?? '') !== 'Analyst'
) {
    header("Location: ../login.php");
    exit;
}

/*
|--------------------------------------------------------------------------
| Helper Functions
|--------------------------------------------------------------------------
*/

function e($value): string
{
    return htmlspecialchars(
        (string)($value ?? ''),
        ENT_QUOTES,
        'UTF-8'
    );
}

function displayMinutes($value): string
{
    if ($value === null || $value === '') {
        return 'N/A';
    }

    return number_format((float)$value, 2) . ' min';
}

function percentage($value, $total): float
{
    if ((float)$total <= 0) {
        return 0;
    }

    return round(((float)$value / (float)$total) * 100, 2);
}

function bindDateFilters(PDOStatement $stmt, ?string $startDate, ?string $endExclusive): void
{
    if ($startDate !== null) {
        $stmt->bindValue(':start_date', $startDate);
    }

    if ($endExclusive !== null) {
        $stmt->bindValue(':end_date_exclusive', $endExclusive);
    }
}

/*
|--------------------------------------------------------------------------
| Date Filters
|--------------------------------------------------------------------------
*/

$startDate = trim($_GET['start_date'] ?? '');
$endDate = trim($_GET['end_date'] ?? '');

$startFilter = null;
$endExclusive = null;

$error = '';

function validDate(string $date): bool
{
    $parsed = DateTime::createFromFormat('!Y-m-d', $date);

    return $parsed !== false &&
        $parsed->format('Y-m-d') === $date;
}

if ($startDate !== '' && !validDate($startDate)) {
    $error = 'Please enter a valid start date.';
}

if ($endDate !== '' && !validDate($endDate)) {
    $error = 'Please enter a valid end date.';
}

if (
    $error === '' &&
    $startDate !== '' &&
    $endDate !== '' &&
    $startDate > $endDate
) {
    $error = 'The start date cannot be later than the end date.';
}

if ($error === '') {

    if ($startDate !== '') {
        $startFilter = $startDate . ' 00:00:00';
    }

    if ($endDate !== '') {
        $endExclusive = date(
            'Y-m-d',
            strtotime($endDate . ' +1 day')
        ) . ' 00:00:00';
    }
}

/*
|--------------------------------------------------------------------------
| Build Date Conditions
|--------------------------------------------------------------------------
*/

$dateCondition = '';

if ($startFilter !== null) {
    $dateCondition .= ' AND v.arrival_time >= :start_date';
}

if ($endExclusive !== null) {
    $dateCondition .= ' AND v.arrival_time < :end_date_exclusive';
}

/*
|--------------------------------------------------------------------------
| Default Statistics
|--------------------------------------------------------------------------
*/

$summary = [
    'total_visits' => 0,
    'waiting_records' => 0,
    'average_waiting' => null,
    'shortest_waiting' => null,
    'longest_waiting' => null,
    'delayed_records' => 0,
    'on_time_records' => 0
];

$dailyTrends = [];
$hourlyArrivals = [];
$waitingDistribution = [];

$totalClassifiedRecords = 0;
$delayRate = 0;
$onTimeRate = 0;

$totalDays = 0;
$error = $error;

/*
|--------------------------------------------------------------------------
| Retrieve Data Analysis Information
|--------------------------------------------------------------------------
*/

if ($error === '') {

    try {

        /*
        |--------------------------------------------------------------------------
        | 1. Overall Statistical Summary
        |--------------------------------------------------------------------------
        */

        $summarySql = "
            SELECT
                COUNT(DISTINCT v.visit_id) AS total_visits,

                COUNT(w.visit_id) AS waiting_records,

                ROUND(AVG(w.waiting_minutes), 2) AS average_waiting,

                MIN(w.waiting_minutes) AS shortest_waiting,

                MAX(w.waiting_minutes) AS longest_waiting,

                SUM(
                    CASE
                        WHEN w.delay_status = 'Delayed' THEN 1
                        ELSE 0
                    END
                ) AS delayed_records,

                SUM(
                    CASE
                        WHEN w.delay_status = 'On Time' THEN 1
                        ELSE 0
                    END
                ) AS on_time_records

            FROM visits v

            LEFT JOIN waiting_time_records w
                ON v.visit_id = w.visit_id

            WHERE 1 = 1
            $dateCondition
        ";

        $summaryStmt = $conn->prepare($summarySql);

        bindDateFilters(
            $summaryStmt,
            $startFilter,
            $endExclusive
        );

        $summaryStmt->execute();

        $summaryResult = $summaryStmt->fetch(PDO::FETCH_ASSOC);

        if ($summaryResult) {
            foreach ($summary as $key => $value) {
                $summary[$key] = $summaryResult[$key] ?? $value;
            }
        }

        $totalClassifiedRecords =
            (int)$summary['delayed_records'] +
            (int)$summary['on_time_records'];

        $delayRate = percentage(
            $summary['delayed_records'],
            $totalClassifiedRecords
        );

        $onTimeRate = percentage(
            $summary['on_time_records'],
            $totalClassifiedRecords
        );

        /*
        |--------------------------------------------------------------------------
        | 2. Daily Waiting-Time Trends
        |--------------------------------------------------------------------------
        */

        $dailySql = "
            SELECT
                DATE(v.arrival_time) AS report_date,

                COUNT(DISTINCT v.visit_id) AS total_visits,

                ROUND(AVG(w.waiting_minutes), 2) AS average_waiting,

                COUNT(DISTINCT CASE
                    WHEN w.delay_status = 'Delayed'
                    THEN v.visit_id
                END) AS delayed_visits,

                COUNT(DISTINCT CASE
                    WHEN w.delay_status = 'On Time'
                    THEN v.visit_id
                END) AS on_time_visits

            FROM visits v

            LEFT JOIN waiting_time_records w
                ON v.visit_id = w.visit_id

            WHERE 1 = 1
            $dateCondition

            GROUP BY DATE(v.arrival_time)

            ORDER BY report_date ASC
        ";

        $dailyStmt = $conn->prepare($dailySql);

        bindDateFilters(
            $dailyStmt,
            $startFilter,
            $endExclusive
        );

        $dailyStmt->execute();

        $dailyTrends = $dailyStmt->fetchAll(PDO::FETCH_ASSOC);

        $totalDays = count($dailyTrends);

        /*
        |--------------------------------------------------------------------------
        | 3. Patient Arrival Patterns by Hour
        |--------------------------------------------------------------------------
        */

        $hourlySql = "
            SELECT
                HOUR(v.arrival_time) AS arrival_hour,

                COUNT(DISTINCT v.visit_id) AS total_visits

            FROM visits v

            WHERE 1 = 1
            $dateCondition

            GROUP BY HOUR(v.arrival_time)

            ORDER BY arrival_hour ASC
        ";

        $hourlyStmt = $conn->prepare($hourlySql);

        bindDateFilters(
            $hourlyStmt,
            $startFilter,
            $endExclusive
        );

        $hourlyStmt->execute();

        $hourlyResults = $hourlyStmt->fetchAll(PDO::FETCH_ASSOC);

        /*
         * Create all 24 hours so the chart remains consistent.
         */

        for ($hour = 0; $hour < 24; $hour++) {

            $hourlyArrivals[$hour] = [
                'hour' => sprintf('%02d:00', $hour),
                'total_visits' => 0
            ];
        }

        foreach ($hourlyResults as $row) {

            $hour = (int)$row['arrival_hour'];

            $hourlyArrivals[$hour]['total_visits'] =
                (int)$row['total_visits'];
        }

        $hourlyArrivals = array_values($hourlyArrivals);

        /*
        |--------------------------------------------------------------------------
        | 4. Waiting-Time Distribution
        |--------------------------------------------------------------------------
        */

        $distributionSql = "
            SELECT
                CASE
                    WHEN w.waiting_minutes <= 15
                        THEN '0-15 minutes'

                    WHEN w.waiting_minutes <= 30
                        THEN '16-30 minutes'

                    WHEN w.waiting_minutes <= 60
                        THEN '31-60 minutes'

                    ELSE 'Above 60 minutes'
                END AS waiting_range,

                CASE
                    WHEN w.waiting_minutes <= 15 THEN 1
                    WHEN w.waiting_minutes <= 30 THEN 2
                    WHEN w.waiting_minutes <= 60 THEN 3
                    ELSE 4
                END AS range_order,

                COUNT(*) AS total_records

            FROM waiting_time_records w

            INNER JOIN visits v
                ON w.visit_id = v.visit_id

            WHERE w.waiting_minutes IS NOT NULL
            $dateCondition

            GROUP BY waiting_range, range_order

            ORDER BY range_order ASC
        ";

        $distributionStmt = $conn->prepare($distributionSql);

        bindDateFilters(
            $distributionStmt,
            $startFilter,
            $endExclusive
        );

        $distributionStmt->execute();

        $distributionResults =
            $distributionStmt->fetchAll(PDO::FETCH_ASSOC);

        $distributionMap = [
            '0-15 minutes' => 0,
            '16-30 minutes' => 0,
            '31-60 minutes' => 0,
            'Above 60 minutes' => 0
        ];

        foreach ($distributionResults as $row) {

            $distributionMap[$row['waiting_range']] =
                (int)$row['total_records'];
        }

        foreach ($distributionMap as $range => $count) {

            $waitingDistribution[] = [
                'waiting_range' => $range,
                'total_records' => $count
            ];
        }

    } catch (PDOException $exception) {

        error_log(
            'Data Analysis Error: ' . $exception->getMessage()
        );

        $error = 'Unable to load data analysis. Please check the database and try again.';
    }
}

/*
|--------------------------------------------------------------------------
| Chart Data
|--------------------------------------------------------------------------
*/

$dailyLabels = [];
$dailyVisits = [];
$dailyAverage = [];
$dailyDelayed = [];

foreach ($dailyTrends as $day) {

    $dailyLabels[] = date(
        'd M Y',
        strtotime($day['report_date'])
    );

    $dailyVisits[] = (int)$day['total_visits'];

    $dailyAverage[] = $day['average_waiting'] !== null
        ? (float)$day['average_waiting']
        : null;

    $dailyDelayed[] = (int)$day['delayed_visits'];
}

$hourLabels = array_column($hourlyArrivals, 'hour');

$hourValues = array_map(
    'intval',
    array_column($hourlyArrivals, 'total_visits')
);

$distributionLabels = array_column(
    $waitingDistribution,
    'waiting_range'
);

$distributionValues = array_map(
    'intval',
    array_column($waitingDistribution, 'total_records')
);

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Data Analysis | RMRTH Waiting Time System</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link
        rel="stylesheet"
        href="../assets/css/style.css"
    >

    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>

    <style>

        .analysis-card {
            border: none;
            border-radius: 12px;
            box-shadow: 0 3px 12px rgba(0,0,0,0.07);
            transition: transform 0.2s ease;
        }

        .analysis-card:hover {
            transform: translateY(-3px);
        }

        .analysis-card h6 {
            color: #6c757d;
            font-weight: 600;
        }

        .analysis-card h2 {
            font-weight: 700;
        }

        .section-card {
            border: none;
            border-radius: 12px;
            box-shadow: 0 3px 12px rgba(0,0,0,0.06);
        }

        .chart-container {
            position: relative;
            height: 320px;
            width: 100%;
        }

        .table td,
        .table th {
            vertical-align: middle;
            white-space: nowrap;
        }

        .main-content {
            min-height: 100vh;
        }

        @media (max-width: 768px) {

            .main-content {
                margin-left: 0 !important;
                width: 100% !important;
                padding: 15px !important;
            }

            .chart-container {
                height: 260px;
            }
        }

        @media print {

            .sidebar,
            .no-print,
            .btn {
                display: none !important;
            }

            .main-content {
                margin-left: 0 !important;
                width: 100% !important;
                padding: 0 !important;
            }

            .analysis-card,
            .section-card {
                box-shadow: none;
                border: 1px solid #ddd;
                break-inside: avoid;
            }

            body {
                background: #fff !important;
            }

            .chart-container {
                height: 250px;
            }

            @page {
                size: landscape;
                margin: 12mm;
            }
        }

    </style>

</head>

<body>

<!-- Analyst Sidebar: kept directly inside this page -->

<div class="sidebar">

    <div class="sidebar-brand">
        <h4>RMRTH</h4>
        <small>ANALYST PORTAL</small>
    </div>

    <ul class="sidebar-menu">

        <li>
            <a href="dashboard.php">
                <span>▦</span>
                Dashboard
            </a>
        </li>

        <li>
            <a href="reports.php">
                <span>▤</span>
                Waiting Time Reports
            </a>
        </li>

        <li>
            <a href="department_analysis.php">
                <span>▥</span>
                Department Analysis
            </a>
        </li>

        <li>
            <a href="triage_analysis.php">
                <span>◈</span>
                Triage Analysis
            </a>
        </li>

        <li>
            <a href="data_analysis.php" class="active">
                <span>▧</span>
                Data Analysis
            </a>
        </li>

        <li>
            <a href="my_profile.php">
                <span>♙</span>
                My Profile
            </a>
        </li>

        <li>
            <a href="../logout.php">
                <span>⇥</span>
                Logout
            </a>
        </li>

    </ul>

</div>

<!-- Main Content -->

<div class="main-content">

    <div class="container-fluid py-4">

        <!-- Header -->

        <div class="d-flex justify-content-between align-items-center flex-wrap gap-3 mb-4">

            <div>
                <h2 class="fw-bold mb-1">Data Analysis</h2>

                <p class="text-muted mb-0">
                    Examine patient arrival patterns, waiting-time distribution,
                    and trends in emergency department activity.
                </p>
            </div>

            <div class="no-print">
                <button
                    type="button"
                    onclick="window.print()"
                    class="btn btn-primary"
                >
                    Print Analysis
                </button>
            </div>

        </div>

        <!-- Date Filter -->

        <div class="card section-card mb-4 no-print">

            <div class="card-body">

                <form method="GET" action="data_analysis.php">

                    <div class="row g-3 align-items-end">

                        <div class="col-md-4">

                            <label for="start_date" class="form-label fw-semibold">
                                Start Date
                            </label>

                            <input
                                type="date"
                                name="start_date"
                                id="start_date"
                                class="form-control"
                                value="<?= e($startDate) ?>"
                            >

                        </div>

                        <div class="col-md-4">

                            <label for="end_date" class="form-label fw-semibold">
                                End Date
                            </label>

                            <input
                                type="date"
                                name="end_date"
                                id="end_date"
                                class="form-control"
                                value="<?= e($endDate) ?>"
                            >

                        </div>

                        <div class="col-md-4 d-flex gap-2">

                            <button type="submit" class="btn btn-primary">
                                Apply Filter
                            </button>

                            <a
                                href="data_analysis.php"
                                class="btn btn-outline-secondary"
                            >
                                Reset
                            </a>

                        </div>

                    </div>

                </form>

                <small class="text-muted d-block mt-3">
                    The selected dates are based on patient arrival dates.
                    Leave both dates empty to analyze all available records.
                </small>

            </div>

        </div>

        <!-- Error Message -->

        <?php if ($error !== ''): ?>

            <div class="alert alert-danger">
                <?= e($error) ?>
            </div>

        <?php else: ?>

            <!-- Summary Cards -->

            <div class="row g-4 mb-4">

                <div class="col-md-6 col-xl-3">

                    <div class="card analysis-card h-100">
                        <div class="card-body">

                            <h6>Total Emergency Visits</h6>

                            <h2 class="text-primary">
                                <?= number_format((int)$summary['total_visits']) ?>
                            </h2>

                            <small class="text-muted">
                                Unique recorded visits
                            </small>

                        </div>
                    </div>

                </div>

                <div class="col-md-6 col-xl-3">

                    <div class="card analysis-card h-100">
                        <div class="card-body">

                            <h6>Average Waiting Time</h6>

                            <h2 class="text-info">
                                <?= displayMinutes($summary['average_waiting']) ?>
                            </h2>

                            <small class="text-muted">
                                Average of recorded waiting times
                            </small>

                        </div>
                    </div>

                </div>

                <div class="col-md-6 col-xl-3">

                    <div class="card analysis-card h-100">
                        <div class="card-body">

                            <h6>Delayed Records</h6>

                            <h2 class="text-danger">
                                <?= number_format((int)$summary['delayed_records']) ?>
                            </h2>

                            <small class="text-muted">
                                <?= number_format($delayRate, 2) ?>% of classified records
                            </small>

                        </div>
                    </div>

                </div>

                <div class="col-md-6 col-xl-3">

                    <div class="card analysis-card h-100">
                        <div class="card-body">

                            <h6>On-Time Records</h6>

                            <h2 class="text-success">
                                <?= number_format((int)$summary['on_time_records']) ?>
                            </h2>

                            <small class="text-muted">
                                <?= number_format($onTimeRate, 2) ?>% of classified records
                            </small>

                        </div>
                    </div>

                </div>

            </div>

            <!-- Additional Statistics -->

            <div class="row g-4 mb-4">

                <div class="col-md-4">

                    <div class="card analysis-card h-100">
                        <div class="card-body">

                            <h6>Shortest Waiting Time</h6>

                            <h3 class="text-success fw-bold">
                                <?= displayMinutes($summary['shortest_waiting']) ?>
                            </h3>

                        </div>
                    </div>

                </div>

                <div class="col-md-4">

                    <div class="card analysis-card h-100">
                        <div class="card-body">

                            <h6>Longest Waiting Time</h6>

                            <h3 class="text-danger fw-bold">
                                <?= displayMinutes($summary['longest_waiting']) ?>
                            </h3>

                        </div>
                    </div>

                </div>

                <div class="col-md-4">

                    <div class="card analysis-card h-100">
                        <div class="card-body">

                            <h6>Days with Recorded Activity</h6>

                            <h3 class="text-primary fw-bold">
                                <?= number_format($totalDays) ?>
                            </h3>

                        </div>
                    </div>

                </div>

            </div>

            <!-- Daily Trends Chart -->

            <div class="card section-card mb-4">

                <div class="card-header bg-white py-3">

                    <h5 class="fw-bold mb-0">
                        Daily Patient Visit Trends
                    </h5>

                </div>

                <div class="card-body">

                    <?php if (empty($dailyTrends)): ?>

                        <p class="text-muted text-center py-4 mb-0">
                            No daily trend data is available for the selected period.
                        </p>

                    <?php else: ?>

                        <div class="chart-container">
                            <canvas id="dailyTrendChart"></canvas>
                        </div>

                    <?php endif; ?>

                </div>

            </div>

            <!-- Hourly Arrivals and Waiting Distribution -->

            <div class="row g-4 mb-4">

                <div class="col-lg-7">

                    <div class="card section-card h-100">

                        <div class="card-header bg-white py-3">

                            <h5 class="fw-bold mb-0">
                                Patient Arrival Patterns by Hour
                            </h5>

                        </div>

                        <div class="card-body">

                            <div class="chart-container">
                                <canvas id="hourlyArrivalChart"></canvas>
                            </div>

                        </div>

                    </div>

                </div>

                <div class="col-lg-5">

                    <div class="card section-card h-100">

                        <div class="card-header bg-white py-3">

                            <h5 class="fw-bold mb-0">
                                Waiting-Time Distribution
                            </h5>

                        </div>

                        <div class="card-body">

                            <div class="chart-container">
                                <canvas id="waitingDistributionChart"></canvas>
                            </div>

                        </div>

                    </div>

                </div>

            </div>

            <!-- Daily Trend Table -->

            <div class="card section-card mb-4">

                <div class="card-header bg-white py-3">

                    <h5 class="fw-bold mb-0">
                        Daily Statistical Summary
                    </h5>

                </div>

                <div class="card-body">

                    <div class="table-responsive">

                        <table class="table table-bordered table-hover">

                            <thead class="table-dark">

                                <tr>
                                    <th>#</th>
                                    <th>Date</th>
                                    <th>Total Visits</th>
                                    <th>Average Waiting</th>
                                    <th>Delayed Visits</th>
                                    <th>On-Time Visits</th>
                                </tr>

                            </thead>

                            <tbody>

                                <?php if (empty($dailyTrends)): ?>

                                    <tr>
                                        <td colspan="6" class="text-center text-muted py-4">
                                            No daily records found.
                                        </td>
                                    </tr>

                                <?php else: ?>

                                    <?php $counter = 1; ?>

                                    <?php foreach ($dailyTrends as $day): ?>

                                        <tr>

                                            <td><?= $counter++ ?></td>

                                            <td>
                                                <?= e(date(
                                                    'd M Y',
                                                    strtotime($day['report_date'])
                                                )) ?>
                                            </td>

                                            <td>
                                                <?= number_format((int)$day['total_visits']) ?>
                                            </td>

                                            <td>
                                                <?= displayMinutes($day['average_waiting']) ?>
                                            </td>

                                            <td>
                                                <span class="badge bg-danger">
                                                    <?= number_format((int)$day['delayed_visits']) ?>
                                                </span>
                                            </td>

                                            <td>
                                                <span class="badge bg-success">
                                                    <?= number_format((int)$day['on_time_visits']) ?>
                                                </span>
                                            </td>

                                        </tr>

                                    <?php endforeach; ?>

                                <?php endif; ?>

                            </tbody>

                        </table>

                    </div>

                </div>

            </div>

            <!-- Interpretation -->

            <div class="card section-card mb-4">

                <div class="card-header bg-white py-3">

                    <h5 class="fw-bold mb-0">
                        Data Analysis Interpretation
                    </h5>

                </div>

                <div class="card-body">

                    <ul class="mb-0">

                        <li class="mb-2">
                            <strong>Daily patient visit trends:</strong>
                            Shows how emergency visit volume changes from one day to another.
                        </li>

                        <li class="mb-2">
                            <strong>Arrival patterns by hour:</strong>
                            Identifies hours with higher patient arrival volumes.
                        </li>

                        <li class="mb-2">
                            <strong>Waiting-time distribution:</strong>
                            Groups recorded waiting times into four duration ranges.
                        </li>

                        <li class="mb-2">
                            <strong>Delayed and on-time records:</strong>
                            Compares waiting-time records classified as delayed or on time.
                        </li>

                        <li>
                            <strong>Daily statistical summary:</strong>
                            Provides daily visit totals and waiting-time measurements for further review.
                        </li>

                    </ul>

                </div>

            </div>

            <!-- Data Notice -->

            <div class="alert alert-warning">

                <strong>Data Notice:</strong>

                This page analyzes records currently stored in the project database.
                Waiting-time distribution and delay percentages are based on waiting-time
                records, while visit totals count unique emergency visits. If a visit has
                multiple waiting-time records, it can contribute more than once to
                waiting-time statistics.

            </div>

        <?php endif; ?>

        <!-- Footer -->

        <div class="text-center text-muted small mt-4">

            RMRTH Emergency Department Patient Waiting Time
            Monitoring and Analysis System

        </div>

    </div>

</div>

<?php if ($error === ''): ?>

<script>

const dailyLabels = <?= json_encode(
    $dailyLabels,
    JSON_HEX_TAG | JSON_HEX_APOS | JSON_HEX_AMP | JSON_HEX_QUOT
) ?>;

const dailyVisits = <?= json_encode($dailyVisits) ?>;

const dailyAverage = <?= json_encode($dailyAverage) ?>;

const dailyDelayed = <?= json_encode($dailyDelayed) ?>;

const hourLabels = <?= json_encode($hourLabels) ?>;

const hourValues = <?= json_encode($hourValues) ?>;

const distributionLabels = <?= json_encode(
    $distributionLabels,
    JSON_HEX_TAG | JSON_HEX_APOS | JSON_HEX_AMP | JSON_HEX_QUOT
) ?>;

const distributionValues = <?= json_encode($distributionValues) ?>;

/*
|--------------------------------------------------------------------------
| Daily Trends Chart
|--------------------------------------------------------------------------
*/

const dailyCanvas = document.getElementById('dailyTrendChart');

if (dailyCanvas) {

    new Chart(dailyCanvas, {

        type: 'bar',

        data: {

            labels: dailyLabels,

            datasets: [

                {
                    label: 'Total Visits',
                    data: dailyVisits,
                    yAxisID: 'y',
                    backgroundColor: 'rgba(13, 110, 253, 0.65)',
                    borderColor: 'rgb(13, 110, 253)',
                    borderWidth: 1
                },

                {
                    label: 'Average Waiting Time (minutes)',
                    data: dailyAverage,
                    type: 'line',
                    yAxisID: 'y1',
                    borderColor: 'rgb(220, 53, 69)',
                    backgroundColor: 'rgba(220, 53, 69, 0.12)',
                    tension: 0.3,
                    spanGaps: true
                },

                {
                    label: 'Delayed Visits',
                    data: dailyDelayed,
                    type: 'line',
                    yAxisID: 'y',
                    borderColor: 'rgb(255, 159, 64)',
                    backgroundColor: 'rgba(255, 159, 64, 0.15)',
                    tension: 0.3
                }

            ]

        },

        options: {

            responsive: true,
            maintainAspectRatio: false,

            interaction: {
                mode: 'index',
                intersect: false
            },

            scales: {

                y: {
                    beginAtZero: true,
                    title: {
                        display: true,
                        text: 'Number of Visits'
                    }
                },

                y1: {
                    beginAtZero: true,
                    position: 'right',
                    grid: {
                        drawOnChartArea: false
                    },
                    title: {
                        display: true,
                        text: 'Waiting Time (minutes)'
                    }
                }

            }

        }

    });

}

/*
|--------------------------------------------------------------------------
| Hourly Arrival Chart
|--------------------------------------------------------------------------
*/

const hourlyCanvas = document.getElementById('hourlyArrivalChart');

if (hourlyCanvas) {

    new Chart(hourlyCanvas, {

        type: 'bar',

        data: {

            labels: hourLabels,

            datasets: [{

                label: 'Patient Arrivals',

                data: hourValues,

                backgroundColor: 'rgba(13, 110, 253, 0.7)',

                borderColor: 'rgb(13, 110, 253)',

                borderWidth: 1

            }]

        },

        options: {

            responsive: true,
            maintainAspectRatio: false,

            scales: {

                y: {
                    beginAtZero: true,
                    ticks: {
                        precision: 0
                    },
                    title: {
                        display: true,
                        text: 'Number of Visits'
                    }
                },

                x: {
                    title: {
                        display: true,
                        text: 'Arrival Hour'
                    }
                }

            }

        }

    });

}

/*
|--------------------------------------------------------------------------
| Waiting-Time Distribution Chart
|--------------------------------------------------------------------------
*/

const distributionCanvas =
    document.getElementById('waitingDistributionChart');

if (distributionCanvas) {

    new Chart(distributionCanvas, {

        type: 'doughnut',

        data: {

            labels: distributionLabels,

            datasets: [{

                label: 'Waiting-Time Records',

                data: distributionValues,

                backgroundColor: [
                    '#198754',
                    '#0d6efd',
                    '#ffc107',
                    '#dc3545'
                ],

                borderWidth: 1

            }]

        },

        options: {

            responsive: true,
            maintainAspectRatio: false,

            plugins: {

                legend: {
                    position: 'bottom'
                }

            }

        }

    });

}

</script>

<?php endif; ?>

</body>
</html>
