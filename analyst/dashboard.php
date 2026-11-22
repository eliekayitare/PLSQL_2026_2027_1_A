
<?php
session_start();

require_once __DIR__ . '/../config/database.php';

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Analyst') {
    header("Location: ../login.php");
    exit;
}

// Total emergency visits.
$totalStmt = $conn->query("
    SELECT COUNT(*) FROM visits
");
$totalVisits = (int) $totalStmt->fetchColumn();

// Completed visits.
$completedStmt = $conn->query("
    SELECT COUNT(*)
    FROM visits
    WHERE visit_status = 'Completed'
");
$completedVisits = (int) $completedStmt->fetchColumn();

// Waiting visits.
$waitingStmt = $conn->query("
    SELECT COUNT(*)
    FROM visits
    WHERE visit_status = 'Waiting'
");
$waitingVisits = (int) $waitingStmt->fetchColumn();

// In-progress visits.
$progressStmt = $conn->query("
    SELECT COUNT(*)
    FROM visits
    WHERE visit_status = 'In Progress'
");
$progressVisits = (int) $progressStmt->fetchColumn();

// Delayed visits.
$delayedStmt = $conn->query("
    SELECT COUNT(*)
    FROM waiting_time_records
    WHERE delay_status = 'Delayed'
");
$delayedVisits = (int) $delayedStmt->fetchColumn();

// On-time visits.
$onTimeStmt = $conn->query("
    SELECT COUNT(*)
    FROM waiting_time_records
    WHERE delay_status = 'On Time'
");
$onTimeVisits = (int) $onTimeStmt->fetchColumn();

// Average waiting time.
$averageStmt = $conn->query("
    SELECT AVG(waiting_minutes)
    FROM waiting_time_records
    WHERE waiting_minutes IS NOT NULL
");
$averageWaiting = $averageStmt->fetchColumn();

// Department performance.
$departmentStmt = $conn->query("
    SELECT
        d.department_name,
        COUNT(v.visit_id) AS total_visits,
        SUM(CASE
            WHEN w.delay_status = 'Delayed'
            THEN 1 ELSE 0
        END) AS delayed_visits,
        AVG(w.waiting_minutes) AS average_waiting
    FROM departments d
    LEFT JOIN visits v
        ON d.department_id = v.department_id
    LEFT JOIN waiting_time_records w
        ON v.visit_id = w.visit_id
    GROUP BY d.department_id, d.department_name
    ORDER BY total_visits DESC
");

$departments = $departmentStmt->fetchAll(PDO::FETCH_ASSOC);

// Triage performance.
$triageStmt = $conn->query("
    SELECT
        t.level_name,
        COUNT(v.visit_id) AS total_visits,
        SUM(CASE
            WHEN w.delay_status = 'Delayed'
            THEN 1 ELSE 0
        END) AS delayed_visits,
        AVG(w.waiting_minutes) AS average_waiting
    FROM triage_levels t
    LEFT JOIN visits v
        ON t.triage_level_id = v.triage_level_id
    LEFT JOIN waiting_time_records w
        ON v.visit_id = w.visit_id
    GROUP BY t.triage_level_id, t.level_name, t.priority_number
    ORDER BY t.priority_number ASC
");

$triageResults = $triageStmt->fetchAll(PDO::FETCH_ASSOC);

$delayRate = ($onTimeVisits + $delayedVisits) > 0
    ? round(($delayedVisits / ($onTimeVisits + $delayedVisits)) * 100, 2)
    : 0;

$onTimeRate = ($onTimeVisits + $delayedVisits) > 0
    ? round(($onTimeVisits / ($onTimeVisits + $delayedVisits)) * 100, 2)
    : 0;
?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Analyst Dashboard | RMRTH</title>

    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
    <link rel="stylesheet" href="../assets/css/style.css">

</head>

<body>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Document</title>
</head>
<body>
    
</body>

</html> 
sidebar

<div class="sidebar">

    <div class="sidebar-brand">
        <h4>RMRTH</h4>
        <small>ANALYST PORTAL</small>
    </div>

    <ul class="sidebar-menu">

        <li>
            <a href="dashboard.php" class="active">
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


<div class="main-content">

    <div class="container-fluid">

        <h2 class="mb-2">Analyst Dashboard</h2>

        <p class="text-muted">
            Emergency Department Patient Waiting Time Monitoring and Analysis System
        </p>

        <div class="alert alert-info">
            Welcome, <?= htmlspecialchars($_SESSION['username'] ?? 'Analyst') ?>.
            You are viewing system-wide analytical information.
        </div>

        <!-- Summary Cards -->

        <div class="row g-3 mb-4">

            <div class="col-md-4 col-lg-3">

                <div class="card shadow-sm p-3">
                    <h6 class="text-muted">Total Visits</h6>
                    <h2><?= $totalVisits ?></h2>
                </div>

            </div>

            <div class="col-md-4 col-lg-3">

                <div class="card shadow-sm p-3">
                    <h6 class="text-muted">Completed Visits</h6>
                    <h2 class="text-success"><?= $completedVisits ?></h2>
                </div>

            </div>

            <div class="col-md-4 col-lg-3">

                <div class="card shadow-sm p-3">
                    <h6 class="text-muted">Waiting Visits</h6>
                    <h2 class="text-warning"><?= $waitingVisits ?></h2>
                </div>

            </div>

            <div class="col-md-4 col-lg-3">

                <div class="card shadow-sm p-3">
                    <h6 class="text-muted">In Progress</h6>
                    <h2 class="text-primary"><?= $progressVisits ?></h2>
                </div>

            </div>

            <div class="col-md-4 col-lg-3">

                <div class="card shadow-sm p-3">
                    <h6 class="text-muted">Delayed Visits</h6>
                    <h2 class="text-danger"><?= $delayedVisits ?></h2>
                </div>

            </div>

            <div class="col-md-4 col-lg-3">

                <div class="card shadow-sm p-3">
                    <h6 class="text-muted">On-Time Visits</h6>
                    <h2 class="text-success"><?= $onTimeVisits ?></h2>
                </div>

            </div>

            <div class="col-md-4 col-lg-3">

                <div class="card shadow-sm p-3">
                    <h6 class="text-muted">Average Waiting Time</h6>
                    <h2>
                        <?= $averageWaiting !== false && $averageWaiting !== null
                            ? number_format((float) $averageWaiting, 2) . ' min'
                            : '0.00 min' ?>
                    </h2>
                </div>

            </div>

            <div class="col-md-4 col-lg-3">

                <div class="card shadow-sm p-3">
                    <h6 class="text-muted">Delay Rate</h6>
                    <h2 class="text-danger"><?= $delayRate ?>%</h2>
                </div>

            </div>

        </div>

        <!-- Performance Summary -->

        <div class="card shadow-sm p-4 mb-4">

            <h5 class="mb-3">Waiting Time Performance</h5>

            <p>
                <strong>On-Time Performance:</strong>
                <?= $onTimeRate ?>%
            </p>

            <div class="progress mb-3" style="height: 20px;">

                <div
                    class="progress-bar bg-success"
                    role="progressbar"
                    style="width: <?= $onTimeRate ?>%;"
                    aria-valuenow="<?= $onTimeRate ?>"
                    aria-valuemin="0"
                    aria-valuemax="100"
                >
                    <?= $onTimeRate ?>%
                </div>

            </div>

            <p>
                <strong>Delay Rate:</strong>
                <?= $delayRate ?>%
            </p>

            <div class="progress" style="height: 20px;">

                <div
                    class="progress-bar bg-danger"
                    role="progressbar"
                    style="width: <?= $delayRate ?>%;"
                    aria-valuenow="<?= $delayRate ?>"
                    aria-valuemin="0"
                    aria-valuemax="100"
                >
                    <?= $delayRate ?>%
                </div>

            </div>

        </div>

        <!-- Department Performance -->

        <div class="card shadow-sm p-3 mb-4">

            <h5 class="mb-3">Department Performance</h5>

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

                        <?php foreach ($departments as $department): ?>

                            <tr>

                                <td>
                                    <?= htmlspecialchars($department['department_name']) ?>
                                </td>

                                <td>
                                    <?= (int) $department['total_visits'] ?>
                                </td>

                                <td>
                                    <?= (int) $department['delayed_visits'] ?>
                                </td>

                                <td>
                                    <?= $department['average_waiting'] !== null
                                        ? number_format((float) $department['average_waiting'], 2) . ' minutes'
                                        : 'N/A' ?>
                                </td>

                            </tr>

                        <?php endforeach; ?>

                    </tbody>

                </table>

            </div>

        </div>

        <!-- Triage Performance -->

        <div class="card shadow-sm p-3 mb-4">

            <h5 class="mb-3">Triage-Level Performance</h5>

            <div class="table-responsive">

                <table class="table table-bordered table-hover">

                    <thead class="table-dark">

                        <tr>
                            <th>Triage Level</th>
                            <th>Total Visits</th>
                            <th>Delayed Visits</th>
                            <th>Average Waiting Time</th>
                        </tr>

                    </thead>

                    <tbody>

                        <?php foreach ($triageResults as $triage): ?>

                            <tr>

                                <td>
                                    <?= htmlspecialchars($triage['level_name']) ?>
                                </td>

                                <td>
                                    <?= (int) $triage['total_visits'] ?>
                                </td>

                                <td>
                                    <?= (int) $triage['delayed_visits'] ?>
                                </td>

                                <td>
                                    <?= $triage['average_waiting'] !== null
                                        ? number_format((float) $triage['average_waiting'], 2) . ' minutes'
                                        : 'N/A' ?>
                                </td>

                            </tr>

                        <?php endforeach; ?>

                    </tbody>

                </table>

            </div>

        </div>

        <div class="alert alert-warning">
            <strong>Data notice:</strong>
            These results depend on the records currently stored in the project database.
            Demonstration data and illustrative waiting-time targets must not be interpreted
            as verified RMRTH hospital performance or approved clinical standards.
        </div>

    </div>

</div>

</body>
</html>
