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

$departments = [];

$totalDepartments = 0;
$totalVisits = 0;
$totalCompleted = 0;
$totalWaiting = 0;
$totalDelayed = 0;
$totalOnTime = 0;

$classifiedVisits = 0;

$overallDelayRate = 0;
$overallOnTimeRate = 0;

$overallAverageWaiting = null;
$overallLongestWaiting = null;
$overallShortestWaiting = null;

$error = '';

/*
|--------------------------------------------------------------------------
| Retrieve Department Performance
|--------------------------------------------------------------------------
*/

try {

    $sql = "
        SELECT
            d.department_id,
            d.department_name,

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
                WHEN w.delay_status = 'Delayed'
                THEN v.visit_id
            END) AS delayed_visits,

            COUNT(DISTINCT CASE
                WHEN w.delay_status = 'On Time'
                THEN v.visit_id
            END) AS on_time_visits,

            ROUND(AVG(w.waiting_minutes), 2) AS average_waiting,

            MAX(w.waiting_minutes) AS longest_waiting,

            MIN(w.waiting_minutes) AS shortest_waiting

        FROM departments d

        LEFT JOIN visits v
            ON d.department_id = v.department_id

        LEFT JOIN waiting_time_records w
            ON v.visit_id = w.visit_id

        GROUP BY
            d.department_id,
            d.department_name

        ORDER BY
            total_visits DESC,
            d.department_name ASC
    ";

    $stmt = $conn->query($sql);

    $departments = $stmt->fetchAll(PDO::FETCH_ASSOC);

    /*
    |--------------------------------------------------------------------------
    | Calculate Summary Statistics
    |--------------------------------------------------------------------------
    */

    $totalDepartments = count($departments);

    foreach ($departments as $department) {

        $totalVisits += (int)$department['total_visits'];

        $totalCompleted += (int)$department['completed_visits'];

        $totalWaiting += (int)$department['waiting_visits'];

        $totalDelayed += (int)$department['delayed_visits'];

        $totalOnTime += (int)$department['on_time_visits'];
    }

    $classifiedVisits = $totalDelayed + $totalOnTime;

    $overallDelayRate = percentage(
        $totalDelayed,
        $classifiedVisits
    );

    $overallOnTimeRate = percentage(
        $totalOnTime,
        $classifiedVisits
    );

    /*
    |--------------------------------------------------------------------------
    | Overall Waiting-Time Statistics
    |--------------------------------------------------------------------------
    */

    $overallStmt = $conn->query("
        SELECT
            ROUND(AVG(w.waiting_minutes), 2) AS average_waiting,
            MAX(w.waiting_minutes) AS longest_waiting,
            MIN(w.waiting_minutes) AS shortest_waiting
        FROM waiting_time_records w
        INNER JOIN visits v
            ON w.visit_id = v.visit_id
    ");

    $overall = $overallStmt->fetch(PDO::FETCH_ASSOC);

    if ($overall) {
        $overallAverageWaiting = $overall['average_waiting'];
        $overallLongestWaiting = $overall['longest_waiting'];
        $overallShortestWaiting = $overall['shortest_waiting'];
    }

} catch (PDOException $exception) {

    error_log(
        'Department Analysis Error: ' . $exception->getMessage()
    );

    $error = 'Unable to load department analysis. Please check the database and try again.';
}

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Department Analysis | RMRTH Waiting Time System</title>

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
            box-shadow: 0 3px 12px rgba(0,0,0,0.08);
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

        .table th {
            white-space: nowrap;
        }

        .table td {
            vertical-align: middle;
        }

        .progress {
            border-radius: 20px;
            background-color: #e9ecef;
        }

        .progress-bar {
            border-radius: 20px;
            font-size: 12px;
            font-weight: 600;
        }

        .stat-label {
            font-size: 13px;
            color: #6c757d;
            font-weight: 600;
        }

        .report-subtitle {
            color: #6c757d;
        }

        .main-content {
            min-height: 100vh;
        }

        @media print {

            .sidebar,
            .btn,
            .no-print {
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
            }

            body {
                background: #fff !important;
            }

            .card {
                break-inside: avoid;
            }

            table {
                font-size: 10px;
            }

            .progress {
                border: 1px solid #ccc;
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
            <a href="department_analysis.php" class="active">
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

                <h2 class="fw-bold mb-1">
                    Department Analysis
                </h2>

                <p class="report-subtitle mb-0">
                    Analyze emergency visit volume and waiting-time
                    performance across hospital departments.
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

        <!-- Summary Cards -->

        <div class="row g-4 mb-4">

            <div class="col-md-6 col-xl-3">

                <div class="card analysis-card h-100">

                    <div class="card-body">

                        <h6>Total Departments</h6>

                        <h2>
                            <?= number_format($totalDepartments) ?>
                        </h2>

                        <small class="text-muted">
                            Registered departments
                        </small>

                    </div>

                </div>

            </div>

            <div class="col-md-6 col-xl-3">

                <div class="card analysis-card h-100">

                    <div class="card-body">

                        <h6>Total Department Visits</h6>

                        <h2 class="text-primary">
                            <?= number_format($totalVisits) ?>
                        </h2>

                        <small class="text-muted">
                            Recorded emergency visits
                        </small>

                    </div>

                </div>

            </div>

            <div class="col-md-6 col-xl-3">

                <div class="card analysis-card h-100">

                    <div class="card-body">

                        <h6>Overall Delay Rate</h6>

                        <h2 class="text-danger">
                            <?= number_format($overallDelayRate, 2) ?>%
                        </h2>

                        <small class="text-muted">
                            <?= number_format($totalDelayed) ?>
                            delayed visits
                        </small>

                    </div>

                </div>

            </div>

            <div class="col-md-6 col-xl-3">

                <div class="card analysis-card h-100">

                    <div class="card-body">

                        <h6>Overall On-Time Rate</h6>

                        <h2 class="text-success">
                            <?= number_format($overallOnTimeRate, 2) ?>%
                        </h2>

                        <small class="text-muted">
                            <?= number_format($totalOnTime) ?>
                            on-time visits
                        </small>

                    </div>

                </div>

            </div>

        </div>

        <!-- Visit Status Summary -->

        <div class="row g-4 mb-4">

            <div class="col-md-6">

                <div class="card analysis-card h-100">

                    <div class="card-body">

                        <h6>Completed Visits</h6>

                        <h2 class="text-success">
                            <?= number_format($totalCompleted) ?>
                        </h2>

                        <small class="text-muted">
                            Visits marked as completed
                        </small>

                    </div>

                </div>

            </div>

            <div class="col-md-6">

                <div class="card analysis-card h-100">

                    <div class="card-body">

                        <h6>Currently Waiting Visits</h6>

                        <h2 class="text-warning">
                            <?= number_format($totalWaiting) ?>
                        </h2>

                        <small class="text-muted">
                            Visits still waiting
                        </small>

                    </div>

                </div>

            </div>

        </div>

        <!-- Overall Waiting Time -->

        <div class="card section-card mb-4">

            <div class="card-header bg-white py-3">

                <h5 class="mb-0 fw-bold">
                    Overall Waiting-Time Statistics
                </h5>

            </div>

            <div class="card-body">

                <div class="row g-4">

                    <div class="col-md-4">

                        <div class="stat-label">
                            Average Waiting Time
                        </div>

                        <h4 class="fw-bold text-primary mt-2">
                            <?= displayMinutes($overallAverageWaiting) ?>
                        </h4>

                    </div>

                    <div class="col-md-4">

                        <div class="stat-label">
                            Shortest Waiting Time
                        </div>

                        <h4 class="fw-bold text-success mt-2">
                            <?= displayMinutes($overallShortestWaiting) ?>
                        </h4>

                    </div>

                    <div class="col-md-4">

                        <div class="stat-label">
                            Longest Waiting Time
                        </div>

                        <h4 class="fw-bold text-danger mt-2">
                            <?= displayMinutes($overallLongestWaiting) ?>
                        </h4>

                    </div>

                </div>

            </div>

        </div>

        <!-- Department Performance Table -->

        <div class="card section-card mb-4">

            <div class="card-header bg-white py-3">

                <h5 class="mb-0 fw-bold">
                    Department Performance Comparison
                </h5>

            </div>

            <div class="card-body">

                <div class="table-responsive">

                    <table class="table table-bordered table-hover align-middle">

                        <thead class="table-dark">

                            <tr>
                                <th>#</th>
                                <th>Department</th>
                                <th>Total Visits</th>
                                <th>Completed</th>
                                <th>Waiting</th>
                                <th>On Time</th>
                                <th>Delayed</th>
                                <th>Delay Rate</th>
                                <th>Average Waiting</th>
                                <th>Shortest Waiting</th>
                                <th>Longest Waiting</th>
                            </tr>

                        </thead>

                        <tbody>

                        <?php if (empty($departments)): ?>

                            <tr>

                                <td colspan="11"
                                    class="text-center text-muted py-4">

                                    No department records found.

                                </td>

                            </tr>

                        <?php else: ?>

                            <?php $counter = 1; ?>

                            <?php foreach ($departments as $department): ?>

                                <?php

                                $departmentTotal =
                                    (int)$department['total_visits'];

                                $departmentDelayed =
                                    (int)$department['delayed_visits'];

                                $departmentOnTime =
                                    (int)$department['on_time_visits'];

                                $departmentClassified =
                                    $departmentDelayed + $departmentOnTime;

                                $departmentDelayRate = percentage(
                                    $departmentDelayed,
                                    $departmentClassified
                                );

                                ?>

                                <tr>

                                    <td>
                                        <?= $counter++ ?>
                                    </td>

                                    <td>
                                        <strong>
                                            <?= e($department['department_name']) ?>
                                        </strong>
                                    </td>

                                    <td>
                                        <?= number_format($departmentTotal) ?>
                                    </td>

                                    <td>
                                        <?= number_format(
                                            (int)$department['completed_visits']
                                        ) ?>
                                    </td>

                                    <td>
                                        <?= number_format(
                                            (int)$department['waiting_visits']
                                        ) ?>
                                    </td>

                                    <td>
                                        <span class="badge bg-success">
                                            <?= number_format($departmentOnTime) ?>
                                        </span>
                                    </td>

                                    <td>
                                        <span class="badge bg-danger">
                                            <?= number_format($departmentDelayed) ?>
                                        </span>
                                    </td>

                                    <td>
                                        <strong class="text-danger">
                                            <?= number_format(
                                                $departmentDelayRate,
                                                2
                                            ) ?>%
                                        </strong>
                                    </td>

                                    <td>
                                        <?= displayMinutes(
                                            $department['average_waiting']
                                        ) ?>
                                    </td>

                                    <td>
                                        <?= displayMinutes(
                                            $department['shortest_waiting']
                                        ) ?>
                                    </td>

                                    <td>
                                        <?= displayMinutes(
                                            $department['longest_waiting']
                                        ) ?>
                                    </td>

                                </tr>

                            <?php endforeach; ?>

                        <?php endif; ?>

                        </tbody>

                    </table>

                </div>

                <small class="text-muted">
                    Delay rate is calculated using visits classified
                    as either Delayed or On Time.
                </small>

            </div>

        </div>

        <!-- Visit Volume by Department -->

        <div class="card section-card mb-4">

            <div class="card-header bg-white py-3">

                <h5 class="mb-0 fw-bold">
                    Visit Volume by Department
                </h5>

            </div>

            <div class="card-body">

                <?php if (empty($departments)): ?>

                    <p class="text-muted text-center py-3 mb-0">
                        No department visit data available.
                    </p>

                <?php else: ?>

                    <?php foreach ($departments as $department): ?>

                        <?php

                        $departmentVisits =
                            (int)$department['total_visits'];

                        $volumePercentage = percentage(
                            $departmentVisits,
                            $totalVisits
                        );

                        ?>

                        <div class="mb-4">

                            <div class="d-flex justify-content-between align-items-center mb-2 flex-wrap gap-2">

                                <strong>
                                    <?= e($department['department_name']) ?>
                                </strong>

                                <span class="text-muted">

                                    <?= number_format($departmentVisits) ?>
                                    visits
                                    (<?= number_format(
                                        $volumePercentage,
                                        2
                                    ) ?>%)

                                </span>

                            </div>

                            <div
                                class="progress"
                                style="height: 22px;"
                            >

                                <div
                                    class="progress-bar bg-primary"
                                    role="progressbar"
                                    style="width: <?= $volumePercentage ?>%;"
                                    aria-valuenow="<?= $volumePercentage ?>"
                                    aria-valuemin="0"
                                    aria-valuemax="100"
                                >
                                    <?= number_format(
                                        $volumePercentage,
                                        1
                                    ) ?>%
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
                    Department analysis provides an overview of
                    emergency department activity and waiting-time
                    performance. It helps analysts compare workloads
                    and identify departments that may require
                    operational attention.
                </p>

                <ul class="mb-0">

                    <li class="mb-2">
                        <strong>Total visits:</strong>
                        Shows the number of emergency visits recorded
                        in each department.
                    </li>

                    <li class="mb-2">
                        <strong>Completed and waiting visits:</strong>
                        Shows the distribution of visit statuses
                        across departments.
                    </li>

                    <li class="mb-2">
                        <strong>Delay rate:</strong>
                        Shows the percentage of classified visits
                        that are delayed.
                    </li>

                    <li class="mb-2">
                        <strong>Average waiting time:</strong>
                        Shows the average recorded waiting time
                        for each department.
                    </li>

                    <li>
                        <strong>Visit volume:</strong>
                        The progress bars compare each department's
                        share of total recorded visits.
                    </li>

                </ul>

            </div>

        </div>

        <!-- Data Notice -->

        <div class="alert alert-warning">

            <strong>Data Notice:</strong>

            This analysis uses records currently stored in the
            project database. Demonstration data must not be
            interpreted as verified RMRTH hospital statistics.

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
