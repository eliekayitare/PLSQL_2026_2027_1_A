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

function percentage($value, $total): float
{
    if ((float)$total <= 0) {
        return 0;
    }

    return round(
        ((float)$value / (float)$total) * 100,
        2
    );
}

function displayMinutes($value): string
{
    if ($value === null || $value === '') {
        return 'N/A';
    }

    return number_format((float)$value, 2) . ' min';
}

/*
|--------------------------------------------------------------------------
| Default Values
|--------------------------------------------------------------------------
*/

$triageResults = [];

$totalVisits = 0;
$totalCompleted = 0;
$totalWaiting = 0;
$totalDelayed = 0;
$totalOnTime = 0;

$classifiedVisits = 0;

$delayRate = 0;
$onTimeRate = 0;

$overallAverage = null;
$shortestWaiting = null;
$longestWaiting = null;

$error = '';

/*
|--------------------------------------------------------------------------
| Retrieve Triage Analysis
|--------------------------------------------------------------------------
*/

try {

    /*
    |--------------------------------------------------------------------------
    | Triage Performance Query
    |--------------------------------------------------------------------------
    */

    $sql = "
        SELECT
            tl.triage_level_id,
            tl.level_name,
            tl.priority_number,

            COUNT(DISTINCT v.visit_id) AS total_visits,

            COUNT(DISTINCT CASE
                WHEN v.visit_status = 'Completed'
                THEN v.visit_id
            END) AS completed_visits,

            COUNT(DISTINCT CASE
                WHEN v.visit_status = 'Waiting'
                THEN v.visit_id
            END) AS waiting_visits,

            COUNT(DISTINCT CASE
                WHEN wtr.delay_status = 'Delayed'
                THEN v.visit_id
            END) AS delayed_visits,

            COUNT(DISTINCT CASE
                WHEN wtr.delay_status = 'On Time'
                THEN v.visit_id
            END) AS on_time_visits,

            ROUND(
                AVG(wtr.waiting_minutes),
                2
            ) AS average_waiting_time,

            MIN(wtr.waiting_minutes) AS shortest_waiting_time,

            MAX(wtr.waiting_minutes) AS longest_waiting_time

        FROM triage_levels tl

        LEFT JOIN visits v
            ON tl.triage_level_id = v.triage_level_id

        LEFT JOIN waiting_time_records wtr
            ON v.visit_id = wtr.visit_id

        GROUP BY
            tl.triage_level_id,
            tl.level_name,
            tl.priority_number

        ORDER BY
            tl.priority_number ASC
    ";

    $stmt = $conn->prepare($sql);
    $stmt->execute();

    $triageResults = $stmt->fetchAll(PDO::FETCH_ASSOC);

    /*
    |--------------------------------------------------------------------------
    | Calculate Overall Visit Statistics
    |--------------------------------------------------------------------------
    */

    foreach ($triageResults as $row) {

        $totalVisits += (int)$row['total_visits'];

        $totalCompleted += (int)$row['completed_visits'];

        $totalWaiting += (int)$row['waiting_visits'];

        $totalDelayed += (int)$row['delayed_visits'];

        $totalOnTime += (int)$row['on_time_visits'];
    }

    $classifiedVisits = $totalDelayed + $totalOnTime;

    $delayRate = percentage(
        $totalDelayed,
        $classifiedVisits
    );

    $onTimeRate = percentage(
        $totalOnTime,
        $classifiedVisits
    );

    /*
    |--------------------------------------------------------------------------
    | Overall Waiting-Time Statistics
    |--------------------------------------------------------------------------
    |
    | This query calculates the overall average, shortest, and
    | longest waiting times directly from waiting-time records.
    |
    */

    $overallStmt = $conn->query("
        SELECT
            ROUND(AVG(wtr.waiting_minutes), 2) AS average_waiting,
            MIN(wtr.waiting_minutes) AS shortest_waiting,
            MAX(wtr.waiting_minutes) AS longest_waiting

        FROM waiting_time_records wtr

        INNER JOIN visits v
            ON wtr.visit_id = v.visit_id
    ");

    $overall = $overallStmt->fetch(PDO::FETCH_ASSOC);

    if ($overall) {

        $overallAverage = $overall['average_waiting'];

        $shortestWaiting = $overall['shortest_waiting'];

        $longestWaiting = $overall['longest_waiting'];
    }

} catch (PDOException $exception) {

    error_log(
        'Triage Analysis Error: ' . $exception->getMessage()
    );

    $error = 'Unable to load triage analysis. Please check the database and try again.';
}

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport"
          content="width=device-width, initial-scale=1.0">

    <title>Triage Analysis | RMRTH Waiting Time System</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link
        rel="stylesheet"
        href="../assets/css/style.css"
    >

    <style>

        .analysis-card {
            border: none;
            border-radius: 12px;
            padding: 22px;
            background: #fff;
            box-shadow: 0 3px 12px rgba(0,0,0,0.07);
            height: 100%;
            transition: transform 0.2s ease;
        }

        .analysis-card:hover {
            transform: translateY(-3px);
        }

        .analysis-card h6 {
            color: #6c757d;
            font-size: 14px;
            font-weight: 600;
        }

        .analysis-card h3 {
            font-weight: 700;
            margin-top: 10px;
        }

        .section-card {
            background: #fff;
            border: none;
            border-radius: 12px;
            box-shadow: 0 3px 12px rgba(0,0,0,0.06);
        }

        .table th {
            white-space: nowrap;
        }

        .table td {
            vertical-align: middle;
        }

        .page-title {
            color: #12345a;
            font-weight: 700;
        }

        .priority-badge {
            min-width: 38px;
            font-size: 13px;
        }

        .progress {
            height: 20px;
            border-radius: 20px;
            background: #e9ecef;
        }

        .progress-bar {
            border-radius: 20px;
            font-weight: 600;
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

        }

        @media print {

            .sidebar,
            .no-print,
            button {
                display: none !important;
            }

            .main-content {
                margin-left: 0 !important;
                width: 100% !important;
                padding: 0 !important;
            }

            body {
                background: #fff !important;
            }

            .analysis-card,
            .section-card {
                box-shadow: none;
                border: 1px solid #ddd;
            }

            .card {
                break-inside: avoid;
            }

            table {
                font-size: 10px;
            }

            .progress-bar {
                print-color-adjust: exact;
                -webkit-print-color-adjust: exact;
            }

            @page {
                size: landscape;
                margin: 12mm;
            }

        }

    </style>

</head>

<body>

<!--
|--------------------------------------------------------------------------
| Analyst Sidebar
|--------------------------------------------------------------------------
-->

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
            <a href="triage_analysis.php" class="active">
                <span>◈</span>
                Triage Analysis
            </a>
        </li>

        <li>
            <a href="data_analysis.php">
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

<!--
|--------------------------------------------------------------------------
| Main Content
|--------------------------------------------------------------------------
-->

<div class="main-content">

    <div class="container-fluid py-4">

        <!-- Page Header -->

        <div class="d-flex justify-content-between align-items-center flex-wrap gap-3 mb-4">

            <div>

                <h2 class="page-title mb-1">
                    Triage Analysis
                </h2>

                <p class="text-muted mb-0">
                    Analyze emergency department waiting times by triage priority.
                </p>

            </div>

            <div class="no-print">

                <button
                    type="button"
                    onclick="window.print()"
                    class="btn btn-primary"
                >
                    Print Report
                </button>

            </div>

        </div>

        <!-- Error Message -->

        <?php if ($error !== ''): ?>

            <div class="alert alert-danger">
                <?= e($error) ?>
            </div>

        <?php endif; ?>

        <!-- Important Notice -->

        <div class="alert alert-warning">

            <strong>Important:</strong>

            This analysis uses demonstration records currently stored
            in the project database. Waiting-time targets and classifications
            must not be treated as approved clinical standards for RMRTH.

        </div>

        <!-- Summary Cards -->

        <div class="row g-4 mb-4">

            <div class="col-md-6 col-xl-3">

                <div class="analysis-card">

                    <h6>Total Visits</h6>

                    <h3>
                        <?= number_format($totalVisits) ?>
                    </h3>

                    <small class="text-muted">
                        Across all triage levels
                    </small>

                </div>

            </div>

            <div class="col-md-6 col-xl-3">

                <div class="analysis-card">

                    <h6>Delayed Visits</h6>

                    <h3 class="text-danger">
                        <?= number_format($totalDelayed) ?>
                    </h3>

                    <small class="text-muted">
                        <?= number_format($delayRate, 2) ?>%
                        of classified visits
                    </small>

                </div>

            </div>

            <div class="col-md-6 col-xl-3">

                <div class="analysis-card">

                    <h6>On-Time Visits</h6>

                    <h3 class="text-success">
                        <?= number_format($totalOnTime) ?>
                    </h3>

                    <small class="text-muted">
                        <?= number_format($onTimeRate, 2) ?>%
                        of classified visits
                    </small>

                </div>

            </div>

            <div class="col-md-6 col-xl-3">

                <div class="analysis-card">

                    <h6>Average Waiting Time</h6>

                    <h3 class="text-primary">

                        <?= $overallAverage !== null
                            ? number_format((float)$overallAverage, 2)
                            : 'N/A'
                        ?>

                        <small class="fs-6">min</small>

                    </h3>

                </div>

            </div>

        </div>

        <!-- Visit Status Cards -->

        <div class="row g-4 mb-4">

            <div class="col-md-6">

                <div class="analysis-card">

                    <h6>Completed Visits</h6>

                    <h3 class="text-success">
                        <?= number_format($totalCompleted) ?>
                    </h3>

                    <small class="text-muted">
                        Visits marked as completed
                    </small>

                </div>

            </div>

            <div class="col-md-6">

                <div class="analysis-card">

                    <h6>Currently Waiting Visits</h6>

                    <h3 class="text-warning">
                        <?= number_format($totalWaiting) ?>
                    </h3>

                    <small class="text-muted">
                        Visits still waiting
                    </small>

                </div>

            </div>

        </div>

        <!-- Waiting Time Statistics -->

        <div class="row g-4 mb-4">

            <div class="col-md-6">

                <div class="analysis-card">

                    <h6>Shortest Recorded Waiting Time</h6>

                    <h3 class="text-success">

                        <?= $shortestWaiting !== null
                            ? number_format((float)$shortestWaiting, 2)
                            : 'N/A'
                        ?>

                        <small class="fs-6">min</small>

                    </h3>

                </div>

            </div>

            <div class="col-md-6">

                <div class="analysis-card">

                    <h6>Longest Recorded Waiting Time</h6>

                    <h3 class="text-danger">

                        <?= $longestWaiting !== null
                            ? number_format((float)$longestWaiting, 2)
                            : 'N/A'
                        ?>

                        <small class="fs-6">min</small>

                    </h3>

                </div>

            </div>

        </div>

        <!-- Triage Analysis Table -->

        <div class="card section-card mb-4">

            <div class="card-header bg-white py-3">

                <div class="d-flex justify-content-between align-items-center flex-wrap gap-2">

                    <h5 class="mb-0 fw-bold">
                        Performance by Triage Level
                    </h5>

                    <span class="text-muted small">
                        Priority 1 is the highest priority
                    </span>

                </div>

            </div>

            <div class="card-body">

                <div class="table-responsive">

                    <table class="table table-bordered table-hover align-middle">

                        <thead class="table-dark">

                            <tr>

                                <th>Priority</th>
                                <th>Triage Level</th>
                                <th>Total Visits</th>
                                <th>Completed</th>
                                <th>Waiting</th>
                                <th>Delayed</th>
                                <th>On Time</th>
                                <th>Delay Rate</th>
                                <th>On-Time Rate</th>
                                <th>Average Waiting</th>
                                <th>Shortest Waiting</th>
                                <th>Longest Waiting</th>

                            </tr>

                        </thead>

                        <tbody>

                        <?php if (empty($triageResults)): ?>

                            <tr>

                                <td colspan="12"
                                    class="text-center text-muted py-4">

                                    No triage data available.

                                </td>

                            </tr>

                        <?php else: ?>

                            <?php foreach ($triageResults as $row): ?>

                                <?php

                                $rowTotal = (int)$row['total_visits'];

                                $rowDelayed = (int)$row['delayed_visits'];

                                $rowOnTime = (int)$row['on_time_visits'];

                                $rowClassified = $rowDelayed + $rowOnTime;

                                $rowDelayRate = percentage(
                                    $rowDelayed,
                                    $rowClassified
                                );

                                $rowOnTimeRate = percentage(
                                    $rowOnTime,
                                    $rowClassified
                                );

                                ?>

                                <tr>

                                    <td>
                                        <span class="badge bg-dark priority-badge">
                                            <?= e($row['priority_number']) ?>
                                        </span>
                                    </td>

                                    <td>
                                        <strong>
                                            <?= e($row['level_name']) ?>
                                        </strong>
                                    </td>

                                    <td>
                                        <?= number_format($rowTotal) ?>
                                    </td>

                                    <td>
                                        <?= number_format(
                                            (int)$row['completed_visits']
                                        ) ?>
                                    </td>

                                    <td>
                                        <?= number_format(
                                            (int)$row['waiting_visits']
                                        ) ?>
                                    </td>

                                    <td>
                                        <span class="badge bg-danger">
                                            <?= number_format($rowDelayed) ?>
                                        </span>
                                    </td>

                                    <td>
                                        <span class="badge bg-success">
                                            <?= number_format($rowOnTime) ?>
                                        </span>
                                    </td>

                                    <td>
                                        <strong class="text-danger">
                                            <?= number_format($rowDelayRate, 2) ?>%
                                        </strong>
                                    </td>

                                    <td>
                                        <strong class="text-success">
                                            <?= number_format($rowOnTimeRate, 2) ?>%
                                        </strong>
                                    </td>

                                    <td>
                                        <?= displayMinutes(
                                            $row['average_waiting_time']
                                        ) ?>
                                    </td>

                                    <td>
                                        <?= displayMinutes(
                                            $row['shortest_waiting_time']
                                        ) ?>
                                    </td>

                                    <td>
                                        <?= displayMinutes(
                                            $row['longest_waiting_time']
                                        ) ?>
                                    </td>

                                </tr>

                            <?php endforeach; ?>

                        <?php endif; ?>

                        </tbody>

                    </table>

                </div>

                <small class="text-muted">
                    Delay and on-time rates are calculated using visits
                    classified as either Delayed or On Time.
                </small>

            </div>

        </div>

        <!-- Visit Distribution by Triage -->

        <div class="card section-card mb-4">

            <div class="card-header bg-white py-3">

                <h5 class="mb-0 fw-bold">
                    Visit Distribution by Triage Level
                </h5>

            </div>

            <div class="card-body">

                <?php if (empty($triageResults)): ?>

                    <p class="text-muted text-center mb-0">
                        No triage visit distribution data available.
                    </p>

                <?php else: ?>

                    <?php foreach ($triageResults as $row): ?>

                        <?php

                        $rowTotal = (int)$row['total_visits'];

                        $volumePercentage = percentage(
                            $rowTotal,
                            $totalVisits
                        );

                        ?>

                        <div class="mb-4">

                            <div class="d-flex justify-content-between align-items-center mb-2 flex-wrap gap-2">

                                <strong>
                                    Priority <?= e($row['priority_number']) ?> -
                                    <?= e($row['level_name']) ?>
                                </strong>

                                <span class="text-muted">
                                    <?= number_format($rowTotal) ?>
                                    visits
                                    (<?= number_format($volumePercentage, 2) ?>%)
                                </span>

                            </div>

                            <div class="progress">

                                <div
                                    class="progress-bar bg-primary"
                                    role="progressbar"
                                    style="width: <?= $volumePercentage ?>%;"
                                    aria-valuenow="<?= $volumePercentage ?>"
                                    aria-valuemin="0"
                                    aria-valuemax="100"
                                >
                                    <?= number_format($volumePercentage, 1) ?>%
                                </div>

                            </div>

                        </div>

                    <?php endforeach; ?>

                <?php endif; ?>

            </div>

        </div>

        <!-- Analysis Interpretation -->

        <div class="card section-card mb-4">

            <div class="card-header bg-white py-3">

                <h5 class="mb-0 fw-bold">
                    Analysis Interpretation
                </h5>

            </div>

            <div class="card-body">

                <p>
                    Triage analysis helps assess how emergency department
                    waiting times differ according to patient priority
                    levels. It provides information that can support
                    operational monitoring and performance evaluation.
                </p>

                <ul class="mb-0">

                    <li class="mb-2">
                        <strong>Total visits:</strong>
                        Shows the number of visits registered under
                        each triage level.
                    </li>

                    <li class="mb-2">
                        <strong>Completed visits:</strong>
                        Shows the number of visits marked as completed.
                    </li>

                    <li class="mb-2">
                        <strong>Waiting visits:</strong>
                        Shows the number of visits currently marked
                        as waiting.
                    </li>

                    <li class="mb-2">
                        <strong>Delay rate:</strong>
                        Shows delayed visits as a percentage of visits
                        classified as either delayed or on time.
                    </li>

                    <li class="mb-2">
                        <strong>Average waiting time:</strong>
                        Shows the average recorded waiting time
                        associated with each triage level.
                    </li>

                    <li>
                        <strong>Visit distribution:</strong>
                        Compares the volume of emergency visits
                        across triage priority levels.
                    </li>

                </ul>

            </div>

        </div>

        <!-- Data Notice -->

        <div class="alert alert-warning">

            <strong>Important:</strong>

            This analysis uses demonstration records currently stored
            in the database. Waiting-time targets and classifications
            must not be treated as approved clinical standards for RMRTH.

        </div>

        <!-- Footer -->

        <div class="text-center text-muted small mt-4">

            RMRTH Emergency Department Patient Waiting Time
            Monitoring and Analysis System

        </div>

    </div>

</div>

</body>
</html>