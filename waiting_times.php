
<?php
session_start();

require_once __DIR__ . '/config/database.php';

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Admin') {
    header("Location: login.php");
    exit;
}

// Search
$search = trim($_GET['search'] ?? '');

// Retrieve patient waiting-time records
$sql = "
    SELECT
        v.visit_id,
        v.arrival_time,
        v.first_provider_time,
        v.visit_status,
        p.patient_number,
        p.first_name,
        p.last_name,
        t.level_name,
        t.priority_number,
        wr.waiting_minutes,
        wr.delay_status
    FROM visits v
    INNER JOIN patients p
        ON v.patient_id = p.patient_id
    INNER JOIN triage_levels t
        ON v.triage_level_id = t.triage_level_id
    LEFT JOIN waiting_time_records wr
        ON v.visit_id = wr.visit_id
";

$params = [];

if ($search !== '') {
    $sql .= "
        WHERE p.patient_number LIKE :search
        OR p.first_name LIKE :search
        OR p.last_name LIKE :search
        OR t.level_name LIKE :search
        OR v.visit_status LIKE :search
    ";

    $params[':search'] = "%$search%";
}

$sql .= " ORDER BY v.arrival_time DESC";

$stmt = $conn->prepare($sql);
$stmt->execute($params);

$visits = $stmt->fetchAll(PDO::FETCH_ASSOC);

// Dashboard statistics
$stats = $conn->query("
    SELECT
        COUNT(*) AS total_visits,
        SUM(CASE WHEN wr.delay_status = 'Pending'
            OR wr.record_id IS NULL THEN 1 ELSE 0 END) AS pending_visits,
        SUM(CASE WHEN wr.delay_status = 'On Time'
            THEN 1 ELSE 0 END) AS on_time_visits,
        SUM(CASE WHEN wr.delay_status = 'Delayed'
            THEN 1 ELSE 0 END) AS delayed_visits,
        AVG(wr.waiting_minutes) AS average_waiting_time
    FROM visits v
    LEFT JOIN waiting_time_records wr
        ON v.visit_id = wr.visit_id
")->fetch(PDO::FETCH_ASSOC);

$totalVisits = (int)($stats['total_visits'] ?? 0);
$pendingVisits = (int)($stats['pending_visits'] ?? 0);
$onTimeVisits = (int)($stats['on_time_visits'] ?? 0);
$delayedVisits = (int)($stats['delayed_visits'] ?? 0);
$averageWaitingTime = $stats['average_waiting_time'] !== null
    ? number_format((float)$stats['average_waiting_time'], 2)
    : '0.00';

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Waiting Time Monitoring | RMRTH</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link rel="stylesheet" href="assets/css/style.css">

</head>

<body>

<?php include __DIR__ . '/includes/admin_sidebar.php'; ?>

<div class="main-content">

    <div class="container-fluid">

        <!-- Page Header -->
        <div class="d-flex justify-content-between align-items-center mb-4 flex-wrap gap-3">

            <div>

                <h2>Patient Waiting Time Monitoring</h2>

                <p class="text-muted mb-0">
                    Monitor and analyze emergency department patient waiting times.
                </p>

            </div>

            <a href="record_provider_time.php" class="btn btn-primary">
                + Record Provider Time
            </a>

        </div>

        <!-- Success Message -->
        <?php if (isset($_GET['recorded'])): ?>

            <div class="alert alert-success alert-dismissible fade show">

                First provider time recorded and waiting time calculated successfully!

                <button type="button"
                    class="btn-close"
                    data-bs-dismiss="alert">
                </button>

            </div>

        <?php endif; ?>

        <!-- Summary Cards -->
        <div class="row g-3 mb-4">

            <div class="col-md-3">

                <div class="card shadow-sm border-0">

                    <div class="card-body">

                        <h6 class="text-muted">Total Visits</h6>

                        <h3><?= $totalVisits ?></h3>

                    </div>

                </div>

            </div>

            <div class="col-md-3">

                <div class="card shadow-sm border-0">

                    <div class="card-body">

                        <h6 class="text-muted">Pending Records</h6>

                        <h3 class="text-warning"><?= $pendingVisits ?></h3>

                    </div>

                </div>

            </div>

            <div class="col-md-3">

                <div class="card shadow-sm border-0">

                    <div class="card-body">

                        <h6 class="text-muted">On Time</h6>

                        <h3 class="text-success"><?= $onTimeVisits ?></h3>

                    </div>

                </div>

            </div>

            <div class="col-md-3">

                <div class="card shadow-sm border-0">

                    <div class="card-body">

                        <h6 class="text-muted">Delayed Visits</h6>

                        <h3 class="text-danger"><?= $delayedVisits ?></h3>

                    </div>

                </div>

            </div>

        </div>

        <!-- Average Waiting Time -->
        <div class="card shadow-sm border-0 mb-4">

            <div class="card-body">

                <h6 class="text-muted">Average Patient Waiting Time</h6>

                <h2><?= $averageWaitingTime ?> minutes</h2>

            </div>

        </div>

        <!-- Waiting Time Table -->
        <div class="card shadow-sm">

            <div class="card-body">

                <div class="d-flex justify-content-between align-items-center mb-3 flex-wrap gap-2">

                    <h5 class="mb-0">Patient Waiting Time Records</h5>

                </div>

                <!-- Search -->
                <form method="GET" class="row g-2 mb-4">

                    <div class="col-md-9">

                        <input
                            type="text"
                            name="search"
                            class="form-control"
                            placeholder="Search patient, triage level or status..."
                            value="<?= htmlspecialchars($search) ?>"
                        >

                    </div>

                    <div class="col-md-3">

                        <button type="submit" class="btn btn-primary w-100">
                            Search
                        </button>

                    </div>

                </form>

                <div class="table-responsive">

                    <table class="table table-bordered table-hover align-middle">

                        <thead class="table-dark">

                            <tr>

                                <th>Visit ID</th>
                                <th>Patient</th>
                                <th>Triage Level</th>
                                <th>Arrival Time</th>
                                <th>First Provider Time</th>
                                <th>Waiting Time</th>
                                <th>Delay Status</th>
                                <th>Visit Status</th>

                            </tr>

                        </thead>

                        <tbody>

                            <?php if (count($visits) > 0): ?>

                                <?php foreach ($visits as $visit): ?>

                                    <tr>

                                        <td>
                                            <?= htmlspecialchars($visit['visit_id']) ?>
                                        </td>

                                        <td>

                                            <strong>
                                                <?= htmlspecialchars($visit['patient_number']) ?>
                                            </strong>

                                            <br>

                                            <?= htmlspecialchars(
                                                $visit['first_name'] . ' ' .
                                                $visit['last_name']
                                            ) ?>

                                        </td>

                                        <td>

                                            <?= htmlspecialchars($visit['level_name']) ?>

                                            <br>

                                            <small class="text-muted">

                                                Priority
                                                <?= htmlspecialchars($visit['priority_number']) ?>

                                            </small>

                                        </td>

                                        <td>

                                            <?= htmlspecialchars(
                                                date(
                                                    'd M Y, h:i A',
                                                    strtotime($visit['arrival_time'])
                                                )
                                            ) ?>

                                        </td>

                                        <td>

                                            <?php if ($visit['first_provider_time']): ?>

                                                <?= htmlspecialchars(
                                                    date(
                                                        'd M Y, h:i A',
                                                        strtotime($visit['first_provider_time'])
                                                    )
                                                ) ?>

                                            <?php else: ?>

                                                <span class="text-muted">
                                                    Not yet recorded
                                                </span>

                                            <?php endif; ?>

                                        </td>

                                        <td>

                                            <?php if ($visit['waiting_minutes'] !== null): ?>

                                                <strong>
                                                    <?= htmlspecialchars(
                                                        $visit['waiting_minutes']
                                                    ) ?>
                                                    minutes
                                                </strong>

                                            <?php else: ?>

                                                <span class="text-muted">
                                                    Pending
                                                </span>

                                            <?php endif; ?>

                                        </td>

                                        <td>

                                            <?php

                                            $delay = $visit['delay_status'] ?? 'Pending';

                                            $badgeClass = 'secondary';

                                            if ($delay === 'On Time') {
                                                $badgeClass = 'success';
                                            } elseif ($delay === 'Delayed') {
                                                $badgeClass = 'danger';
                                            }

                                            ?>

                                            <span class="badge bg-<?= $badgeClass ?>">

                                                <?= htmlspecialchars($delay) ?>

                                            </span>

                                        </td>

                                        <td>

                                            <?= htmlspecialchars($visit['visit_status']) ?>

                                        </td>

                                    </tr>

                                <?php endforeach; ?>

                            <?php else: ?>

                                <tr>

                                    <td colspan="8" class="text-center text-muted py-4">

                                        No patient waiting-time records found.

                                    </td>

                                </tr>

                            <?php endif; ?>

                        </tbody>

                    </table>

                </div>

                <div class="d-flex justify-content-between align-items-center flex-wrap gap-2">

                    <p class="text-muted mb-0">

                        Total records displayed: <?= count($visits) ?>

                    </p>

                    <a href="waiting_times.php" class="btn btn-outline-secondary btn-sm">

                        Refresh Records

                    </a>

                </div>

            </div>

        </div>

    </div>

</div>

<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>

</body>

</html>
