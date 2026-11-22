<?php
session_start();

require_once __DIR__ . '/../config/database.php';

// Analyst authentication.
if (
    !isset($_SESSION['user_id']) ||
    ($_SESSION['role'] ?? '') !== 'Analyst'
) {
    header("Location: ../login.php");
    exit;
}

// Escape output.
function e($value)
{
    return htmlspecialchars((string)($value ?? ''), ENT_QUOTES, 'UTF-8');
}

// Date filters.
$startDate = trim($_GET['start_date'] ?? '');
$endDate = trim($_GET['end_date'] ?? '');

// Validate dates strictly.
$validStart = $startDate === ''
    ? true
    : DateTime::createFromFormat('!Y-m-d', $startDate);

$validEnd = $endDate === ''
    ? true
    : DateTime::createFromFormat('!Y-m-d', $endDate);

if (
    ($startDate !== '' && (
        !$validStart ||
        $validStart->format('Y-m-d') !== $startDate
    )) ||
    ($endDate !== '' && (
        !$validEnd ||
        $validEnd->format('Y-m-d') !== $endDate
    )) ||
    ($startDate !== '' && $endDate !== '' && $startDate > $endDate)
) {
    die("Invalid report date range.");
}

// Prepare date conditions.
$dateConditions = [];
$params = [];

if ($startDate !== '') {
    $dateConditions[] = "v.arrival_time >= :start_date";
    $params['start_date'] = $startDate . ' 00:00:00';
}

if ($endDate !== '') {
    $dateConditions[] = "v.arrival_time < :end_date";
    $params['end_date'] = date(
        'Y-m-d',
        strtotime($endDate . ' +1 day')
    ) . ' 00:00:00';
}

$dateWhere = !empty($dateConditions)
    ? ' AND ' . implode(' AND ', $dateConditions)
    : '';

/*
|--------------------------------------------------------------------------
| Overall Waiting Time Report
|--------------------------------------------------------------------------
*/

$sql = "
    SELECT
        COUNT(v.visit_id) AS total_visits,

        SUM(
            CASE
                WHEN v.visit_status = 'Completed'
                THEN 1 ELSE 0
            END
        ) AS completed,

        SUM(
            CASE
                WHEN v.visit_status = 'Waiting'
                THEN 1 ELSE 0
            END
        ) AS waiting,

        SUM(
            CASE
                WHEN v.visit_status = 'In Progress'
                THEN 1 ELSE 0
            END
        ) AS in_progress,

        SUM(
            CASE
                WHEN v.visit_status = 'Cancelled'
                THEN 1 ELSE 0
            END
        ) AS cancelled,

        SUM(
            CASE
                WHEN w.delay_status = 'Delayed'
                THEN 1 ELSE 0
            END
        ) AS delayed_count,

        SUM(
            CASE
                WHEN w.delay_status = 'On Time'
                THEN 1 ELSE 0
            END
        ) AS on_time,

        AVG(w.waiting_minutes) AS average_waiting,
        MIN(w.waiting_minutes) AS shortest_waiting,
        MAX(w.waiting_minutes) AS longest_waiting

    FROM visits v

    LEFT JOIN waiting_time_records w
        ON v.visit_id = w.visit_id

    WHERE 1=1
    $dateWhere
";

$stmt = $conn->prepare($sql);
$stmt->execute($params);

$report = $stmt->fetch(PDO::FETCH_ASSOC) ?: [];

$summaryTotal = (int)($report['total_visits'] ?? 0);

$delayed = (int)($report['delayed_count'] ?? 0);
$onTime = (int)($report['on_time'] ?? 0);

$classified = $delayed + $onTime;

$delayRate = $classified > 0
    ? round(($delayed / $classified) * 100, 2)
    : 0;

$onTimeRate = $classified > 0
    ? round(($onTime / $classified) * 100, 2)
    : 0;

/*
|--------------------------------------------------------------------------
| Department Performance Report
|--------------------------------------------------------------------------
*/

$departmentSql = "
    SELECT
        d.department_name,

        COUNT(v.visit_id) AS total_visits,

        SUM(
            CASE
                WHEN w.delay_status = 'Delayed'
                THEN 1 ELSE 0
            END
        ) AS delayed_visits,

        AVG(w.waiting_minutes) AS average_waiting

    FROM departments d

    LEFT JOIN visits v
        ON d.department_id = v.department_id
        $dateWhere

    LEFT JOIN waiting_time_records w
        ON v.visit_id = w.visit_id

    GROUP BY
        d.department_id,
        d.department_name

    ORDER BY total_visits DESC
";

$departmentParams = [];

if ($startDate !== '') {
    $departmentParams['start_date'] = $startDate . ' 00:00:00';
}

if ($endDate !== '') {
    $departmentParams['end_date'] = date(
        'Y-m-d',
        strtotime($endDate . ' +1 day')
    ) . ' 00:00:00';
}

$departmentStmt = $conn->prepare($departmentSql);
$departmentStmt->execute($departmentParams);

$departments = $departmentStmt->fetchAll(PDO::FETCH_ASSOC);

/*
|--------------------------------------------------------------------------
| Daily Waiting Time Report
|--------------------------------------------------------------------------
*/

$dailySql = "
    SELECT
        DATE(v.arrival_time) AS report_date,

        COUNT(v.visit_id) AS total_visits,

        SUM(
            CASE
                WHEN w.delay_status = 'Delayed'
                THEN 1 ELSE 0
            END
        ) AS delayed_visits,

        AVG(w.waiting_minutes) AS average_waiting

    FROM visits v

    LEFT JOIN waiting_time_records w
        ON v.visit_id = w.visit_id

    WHERE 1=1
    $dateWhere

    GROUP BY DATE(v.arrival_time)

    ORDER BY report_date DESC
";

$dailyStmt = $conn->prepare($dailySql);
$dailyStmt->execute($params);

$dailyRecords = $dailyStmt->fetchAll(PDO::FETCH_ASSOC);

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta
        name="viewport"
        content="width=device-width, initial-scale=1.0"
    >

    <title>Waiting Time Reports | RMRTH</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link
        rel="stylesheet"
        href="../assets/css/style.css"
    >

    <style>

        @media print {

            .sidebar,
            .no-print {
                display: none !important;
            }

            .main-content {
                margin-left: 0 !important;
                padding: 0 !important;
                width: 100% !important;
            }

            body {
                background: white !important;
            }

            .card {
                box-shadow: none !important;
                break-inside: avoid;
            }

        }

    </style>

</head>

<body>

<!-- Analyst Sidebar -->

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
            <a href="reports.php" class="active">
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

<!-- Main Content -->

<div class="main-content">

    <div class="container-fluid">

        <!-- Page Header -->

        <div class="d-flex justify-content-between align-items-center flex-wrap mb-3">

            <div>

                <h2>Waiting Time Reports</h2>

                <p class="text-muted">
                    Analyze emergency department waiting-time performance.
                </p>

            </div>

            <button
                onclick="window.print()"
                class="btn btn-success no-print"
            >
                Print Report
            </button>

        </div>

        <!-- Date Filter -->

        <div class="card shadow-sm p-3 mb-4 no-print">

            <form method="GET" class="row g-3">

                <div class="col-md-4">

                    <label class="form-label">
                        Start Date
                    </label>

                    <input
                        type="date"
                        name="start_date"
                        class="form-control"
                        value="<?= e($startDate) ?>"
                    >

                </div>

                <div class="col-md-4">

                    <label class="form-label">
                        End Date
                    </label>

                    <input
                        type="date"
                        name="end_date"
                        class="form-control"
                        value="<?= e($endDate) ?>"
                    >

                </div>

                <div class="col-md-4 d-flex align-items-end gap-2">

                    <button
                        type="submit"
                        class="btn btn-primary"
                    >
                        Generate Report
                    </button>

                    <a
                        href="reports.php"
                        class="btn btn-secondary"
                    >
                        Reset
                    </a>

                </div>

            </form>

        </div>

        <!-- Report Period -->

        <div class="mb-3">

            <h5>Report Period</h5>

            <p>
                <?= $startDate !== '' ? e($startDate) : 'All dates' ?>
                to
                <?= $endDate !== '' ? e($endDate) : 'Present' ?>
            </p>

            <p class="text-muted">
                Generated: <?= date('d M Y, H:i') ?>
            </p>

        </div>

        <!-- Summary Cards -->

        <div class="row g-3 mb-4">

            <div class="col-md-4">

                <div class="card shadow-sm p-3">

                    <h6>Total Visits</h6>

                    <h2>
                        <?= $summaryTotal ?>
                    </h2>

                </div>

            </div>

            <div class="col-md-4">

                <div class="card shadow-sm p-3">

                    <h6>Average Waiting Time</h6>

                    <h2>

                        <?= $report['average_waiting'] !== null
                            ? number_format(
                                (float)$report['average_waiting'],
                                2
                            ) . ' min'
                            : 'N/A' ?>

                    </h2>

                </div>

            </div>

            <div class="col-md-4">

                <div class="card shadow-sm p-3">

                    <h6>Delayed Visits</h6>

                    <h2 class="text-danger">
                        <?= $delayed ?>
                    </h2>

                </div>

            </div>

            <div class="col-md-3">

                <div class="card shadow-sm p-3">

                    <h6>Completed</h6>

                    <h3>
                        <?= (int)($report['completed'] ?? 0) ?>
                    </h3>

                </div>

            </div>

            <div class="col-md-3">

                <div class="card shadow-sm p-3">

                    <h6>Waiting</h6>

                    <h3>
                        <?= (int)($report['waiting'] ?? 0) ?>
                    </h3>

                </div>

            </div>

            <div class="col-md-3">

                <div class="card shadow-sm p-3">

                    <h6>In Progress</h6>

                    <h3>
                        <?= (int)($report['in_progress'] ?? 0) ?>
                    </h3>

                </div>

            </div>

            <div class="col-md-3">

                <div class="card shadow-sm p-3">

                    <h6>Cancelled</h6>

                    <h3>
                        <?= (int)($report['cancelled'] ?? 0) ?>
                    </h3>

                </div>

            </div>

        </div>

        <!-- Waiting Time Performance -->

        <div class="card shadow-sm p-4 mb-4">

            <h5>Waiting Time Performance</h5>

            <p class="mt-3">

                <strong>On-Time Rate:</strong>
                <?= number_format($onTimeRate, 2) ?>%

            </p>

            <div
                class="progress mb-3"
                style="height: 20px;"
            >

                <div
                    class="progress-bar bg-success"
                    style="width: <?= $onTimeRate ?>%;"
                >
                    <?= number_format($onTimeRate, 2) ?>%
                </div>

            </div>

            <p>

                <strong>Delay Rate:</strong>
                <?= number_format($delayRate, 2) ?>%

            </p>

            <div
                class="progress"
                style="height: 20px;"
            >

                <div
                    class="progress-bar bg-danger"
                    style="width: <?= $delayRate ?>%;"
                >
                    <?= number_format($delayRate, 2) ?>%
                </div>

            </div>

            <hr>

            <p>

                <strong>Shortest Recorded Waiting Time:</strong>

                <?= $report['shortest_waiting'] !== null
                    ? number_format(
                        (float)$report['shortest_waiting'],
                        2
                    ) . ' minutes'
                    : 'N/A' ?>

            </p>

            <p>

                <strong>Longest Recorded Waiting Time:</strong>

                <?= $report['longest_waiting'] !== null
                    ? number_format(
                        (float)$report['longest_waiting'],
                        2
                    ) . ' minutes'
                    : 'N/A' ?>

            </p>

        </div>

        <!-- Department Performance Report -->

        <div class="card shadow-sm p-3 mb-4">

            <h5 class="mb-3">
                Department Performance Report
            </h5>

            <div class="table-responsive">

                <table class="table table-bordered table-hover">

                    <thead class="table-dark">

                        <tr>
                            <th>Department</th>
                            <th>Total Visits</th>
                            <th>Delayed Visits</th>
                            <th>Average Waiting Time</th>
                        </tr>

                    </thead>

                    <tbody>

                        <?php if (empty($departments)): ?>

                            <tr>
                                <td colspan="4" class="text-center">
                                    No department records found.
                                </td>
                            </tr>

                        <?php else: ?>

                            <?php foreach ($departments as $department): ?>

                                <tr>

                                    <td>
                                        <?= e($department['department_name']) ?>
                                    </td>

                                    <td>
                                        <?= (int)$department['total_visits'] ?>
                                    </td>

                                    <td>
                                        <?= (int)$department['delayed_visits'] ?>
                                    </td>

                                    <td>

                                        <?= $department['average_waiting'] !== null
                                            ? number_format(
                                                (float)$department['average_waiting'],
                                                2
                                            ) . ' min'
                                            : 'N/A' ?>

                                    </td>

                                </tr>

                            <?php endforeach; ?>

                        <?php endif; ?>

                    </tbody>

                </table>

            </div>

        </div>

        <!-- Daily Waiting Time Report -->

        <div class="card shadow-sm p-3 mb-4">

            <h5 class="mb-3">
                Daily Waiting Time Report
            </h5>

            <div class="table-responsive">

                <table class="table table-bordered table-hover">

                    <thead class="table-dark">

                        <tr>
                            <th>Date</th>
                            <th>Total Visits</th>
                            <th>Delayed Visits</th>
                            <th>Average Waiting Time</th>
                        </tr>

                    </thead>

                    <tbody>

                        <?php if (empty($dailyRecords)): ?>

                            <tr>
                                <td colspan="4" class="text-center">
                                    No records found for this period.
                                </td>
                            </tr>

                        <?php else: ?>

                            <?php foreach ($dailyRecords as $daily): ?>

                                <tr>

                                    <td>
                                        <?= e($daily['report_date']) ?>
                                    </td>

                                    <td>
                                        <?= (int)$daily['total_visits'] ?>
                                    </td>

                                    <td>
                                        <?= (int)$daily['delayed_visits'] ?>
                                    </td>

                                    <td>

                                        <?= $daily['average_waiting'] !== null
                                            ? number_format(
                                                (float)$daily['average_waiting'],
                                                2
                                            ) . ' min'
                                            : 'N/A' ?>

                                    </td>

                                </tr>

                            <?php endforeach; ?>

                        <?php endif; ?>

                    </tbody>

                </table>

            </div>

        </div>

        <!-- Report Notice -->

        <div class="alert alert-warning">

            <strong>Important:</strong>

            Reports reflect the records available in this project database.
            Demonstration records and illustrative waiting-time targets are
            not verified RMRTH hospital performance or approved clinical standards.

        </div>

    </div>

</div>

</body>
</html>
