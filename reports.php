<?php
session_start();

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Admin') {
    header("Location: login.php");
    exit;
}

require_once 'config/database.php';

// Default report values
$summary = [
    'total_visits' => 0,
    'completed_visits' => 0,
    'waiting_visits' => 0,
    'in_progress_visits' => 0
];

$waiting = [
    'total_records' => 0,
    'on_time' => 0,
    'delayed_count' => 0,
    'average_wait' => null
];

$triageReports = [];

$errorMessage = '';

try {

    // =====================================
    // 1. OVERALL VISIT STATISTICS
    // =====================================

    $summarySql = "
        SELECT
            COUNT(*) AS total_visits,

            SUM(
                CASE
                    WHEN visit_status = 'Completed'
                    THEN 1 ELSE 0
                END
            ) AS completed_visits,

            SUM(
                CASE
                    WHEN visit_status = 'Waiting'
                    THEN 1 ELSE 0
                END
            ) AS waiting_visits,

            SUM(
                CASE
                    WHEN visit_status = 'In Progress'
                    THEN 1 ELSE 0
                END
            ) AS in_progress_visits

        FROM visits
    ";

    $summaryStmt = $conn->query($summarySql);

    $summary = $summaryStmt->fetch(PDO::FETCH_ASSOC);


    // =====================================
    // 2. WAITING-TIME PERFORMANCE
    // =====================================

    $waitingSql = "
        SELECT
            COUNT(*) AS total_records,

            SUM(
                CASE
                    WHEN delay_status = 'On Time'
                    THEN 1 ELSE 0
                END
            ) AS on_time,

            SUM(
                CASE
                    WHEN delay_status = 'Delayed'
                    THEN 1 ELSE 0
                END
            ) AS delayed_count,

            ROUND(
                AVG(waiting_minutes), 2
            ) AS average_wait

        FROM waiting_time_records
    ";

    $waitingStmt = $conn->query($waitingSql);

    $waiting = $waitingStmt->fetch(PDO::FETCH_ASSOC);


    // =====================================
    // 3. PERFORMANCE BY TRIAGE LEVEL
    // =====================================

    $triageSql = "
        SELECT
            t.level_name,

            COUNT(w.record_id) AS total_records,

            SUM(
                CASE
                    WHEN w.delay_status = 'On Time'
                    THEN 1 ELSE 0
                END
            ) AS on_time,

            SUM(
                CASE
                    WHEN w.delay_status = 'Delayed'
                    THEN 1 ELSE 0
                END
            ) AS delayed_count,

            ROUND(
                AVG(w.waiting_minutes), 2
            ) AS average_wait

        FROM triage_levels t

        LEFT JOIN visits v
            ON t.triage_level_id = v.triage_level_id

        LEFT JOIN waiting_time_records w
            ON v.visit_id = w.visit_id

        GROUP BY
            t.triage_level_id,
            t.level_name,
            t.priority_number

        ORDER BY
            t.priority_number ASC
    ";

    $triageStmt = $conn->query($triageSql);

    $triageReports = $triageStmt->fetchAll(PDO::FETCH_ASSOC);


} catch (PDOException $e) {

    error_log("RMRTH Reports Error: " . $e->getMessage());

    $errorMessage = "Unable to load reports. Please check the database tables and try again.";

}


// =====================================
// 4. PREPARE REPORT VALUES
// =====================================

$totalVisits = (int)($summary['total_visits'] ?? 0);

$completedVisits = (int)($summary['completed_visits'] ?? 0);

$waitingVisits = (int)($summary['waiting_visits'] ?? 0);

$inProgressVisits = (int)($summary['in_progress_visits'] ?? 0);


$totalRecords = (int)($waiting['total_records'] ?? 0);

$onTime = (int)($waiting['on_time'] ?? 0);

$delayed = (int)($waiting['delayed_count'] ?? 0);

$averageWait = $waiting['average_wait'] ?? null;


// Calculate percentages

$onTimePercentage = $totalRecords > 0
    ? round(($onTime / $totalRecords) * 100, 1)
    : 0;

$delayedPercentage = $totalRecords > 0
    ? round(($delayed / $totalRecords) * 100, 1)
    : 0;

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Reports and Analytics | RMRTH Waiting Time System</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link rel="stylesheet" href="assets/css/style.css">

</head>

<body>

<?php include 'includes/admin_sidebar.php'; ?>

<div class="main-content">

    <!-- PAGE HEADER -->

    <div class="d-flex justify-content-between align-items-center flex-wrap mb-4">

        <div>
            <h2 class="fw-bold">Reports and Analytics</h2>

            <p class="text-muted">
                Monitor emergency department patient waiting-time performance.
            </p>
        </div>

        <button
            onclick="window.print()"
            class="btn btn-primary"
        >
            Print Report
        </button>

    </div>


    <!-- ERROR MESSAGE -->

    <?php if ($errorMessage !== ''): ?>

        <div class="alert alert-danger">
            <?= htmlspecialchars($errorMessage) ?>
        </div>

    <?php endif; ?>


    <!-- VISIT STATISTICS -->

    <h5 class="fw-bold mb-3">Visit Statistics</h5>

    <div class="row g-3 mb-4">

        <div class="col-md-3">

            <div class="card shadow-sm h-100">
                <div class="card-body">

                    <p class="text-muted mb-1">Total Visits</p>

                    <h3 class="fw-bold">
                        <?= $totalVisits ?>
                    </h3>

                </div>
            </div>

        </div>


        <div class="col-md-3">

            <div class="card shadow-sm h-100">
                <div class="card-body">

                    <p class="text-muted mb-1">Completed Visits</p>

                    <h3 class="fw-bold text-success">
                        <?= $completedVisits ?>
                    </h3>

                </div>
            </div>

        </div>


        <div class="col-md-3">

            <div class="card shadow-sm h-100">
                <div class="card-body">

                    <p class="text-muted mb-1">Waiting Visits</p>

                    <h3 class="fw-bold text-warning">
                        <?= $waitingVisits ?>
                    </h3>

                </div>
            </div>

        </div>


        <div class="col-md-3">

            <div class="card shadow-sm h-100">
                <div class="card-body">

                    <p class="text-muted mb-1">In Progress</p>

                    <h3 class="fw-bold text-primary">
                        <?= $inProgressVisits ?>
                    </h3>

                </div>
            </div>

        </div>

    </div>


    <!-- WAITING-TIME PERFORMANCE -->

    <h5 class="fw-bold mb-3">Waiting-Time Performance</h5>

    <div class="row g-3 mb-4">


        <div class="col-md-3">

            <div class="card shadow-sm h-100">
                <div class="card-body">

                    <p class="text-muted mb-1">
                        Average Waiting Time
                    </p>

                    <h3 class="fw-bold">

                        <?= $averageWait !== null
                            ? number_format((float)$averageWait, 2) . ' min'
                            : 'N/A' ?>

                    </h3>

                </div>
            </div>

        </div>


        <div class="col-md-3">

            <div class="card shadow-sm h-100">
                <div class="card-body">

                    <p class="text-muted mb-1">
                        On-Time Visits
                    </p>

                    <h3 class="fw-bold text-success">
                        <?= $onTime ?>
                    </h3>

                    <small>
                        <?= $onTimePercentage ?>% of recorded visits
                    </small>

                </div>
            </div>

        </div>


        <div class="col-md-3">

            <div class="card shadow-sm h-100">
                <div class="card-body">

                    <p class="text-muted mb-1">
                        Delayed Visits
                    </p>

                    <h3 class="fw-bold text-danger">
                        <?= $delayed ?>
                    </h3>

                    <small>
                        <?= $delayedPercentage ?>% of recorded visits
                    </small>

                </div>
            </div>

        </div>


        <div class="col-md-3">

            <div class="card shadow-sm h-100">
                <div class="card-body">

                    <p class="text-muted mb-1">
                        Recorded Waiting Times
                    </p>

                    <h3 class="fw-bold">
                        <?= $totalRecords ?>
                    </h3>

                </div>
            </div>

        </div>

    </div>


    <!-- TRIAGE PERFORMANCE -->

    <div class="card shadow-sm mb-4">

        <div class="card-header bg-white py-3">

            <strong>
                Waiting-Time Performance by Triage Level
            </strong>

        </div>


        <div class="card-body p-0">

            <div class="table-responsive">

                <table class="table table-hover align-middle mb-0">

                    <thead class="table-light">

                        <tr>

                            <th>Triage Level</th>

                            <th>Recorded Visits</th>

                            <th>On Time</th>

                            <th>Delayed</th>

                            <th>Average Waiting Time</th>

                        </tr>

                    </thead>


                    <tbody>

                    <?php if (!empty($triageReports)): ?>

                        <?php foreach ($triageReports as $report): ?>

                            <tr>

                                <td>
                                    <strong>
                                        <?= htmlspecialchars($report['level_name'] ?? '') ?>
                                    </strong>
                                </td>


                                <td>
                                    <?= (int)$report['total_records'] ?>
                                </td>


                                <td class="text-success fw-semibold">
                                    <?= (int)$report['on_time'] ?>
                                </td>


                                <td class="text-danger fw-semibold">
                                    <?= (int)$report['delayed_count'] ?>
                                </td>


                                <td>

                                    <?= $report['average_wait'] !== null
                                        ? number_format((float)$report['average_wait'], 2) . ' min'
                                        : 'N/A' ?>

                                </td>

                            </tr>

                        <?php endforeach; ?>

                    <?php else: ?>

                        <tr>

                            <td colspan="5" class="text-center text-muted py-4">

                                No triage performance records available.

                            </td>

                        </tr>

                    <?php endif; ?>

                    </tbody>

                </table>

            </div>

        </div>

    </div>


    <!-- DATA NOTE -->

    <div class="alert alert-info">

        <strong>Data note:</strong>

        These reports summarize the records currently entered into
        this demonstration system. They should not be interpreted
        as actual RMRTH hospital performance statistics.

    </div>


</div>


<style>

@media print {

    .sidebar,
    button {
        display: none !important;
    }

    .main-content {
        margin-left: 0 !important;
        width: 100% !important;
    }

    body {
        background: white !important;
    }

    .card {
        box-shadow: none !important;
        border: 1px solid #ddd !important;
    }

}

</style>


</body>
</html>
