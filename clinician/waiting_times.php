<?php
session_start();

require_once __DIR__ . '/../config/database.php';

// Allow only authenticated Clinicians.
if (
    !isset($_SESSION['user_id']) ||
    ($_SESSION['role'] ?? '') !== 'Clinician'
) {
    header("Location: ../login.php");
    exit;
}

// Escape output safely.
function e($value)
{
    return htmlspecialchars((string) ($value ?? ''), ENT_QUOTES, 'UTF-8');
}

$userId = (int) $_SESSION['user_id'];

// Get the clinician's staff ID.
$stmt = $conn->prepare("
    SELECT staff_id
    FROM users
    WHERE user_id = :user_id
    LIMIT 1
");

$stmt->execute(['user_id' => $userId]);

$staffId = (int) ($stmt->fetchColumn() ?: 0);

// Search and filter values.
$search = trim($_GET['search'] ?? '');
$delayStatus = trim($_GET['delay_status'] ?? '');

$records = [];

$summary = [
    'total' => 0,
    'pending' => 0,
    'on_time' => 0,
    'delayed_count' => 0
];

// Load records only when the clinician has a linked staff account.
if ($staffId > 0) {

    $sql = "
        SELECT
            v.visit_id,
            p.patient_number,
            p.first_name,
            p.last_name,
            t.level_name,
            v.arrival_time,
            v.first_provider_time,
            v.visit_status,
            w.waiting_minutes,
            w.delay_status

        FROM visits v

        INNER JOIN patients p
            ON v.patient_id = p.patient_id

        LEFT JOIN triage_levels t
            ON v.triage_level_id = t.triage_level_id

        LEFT JOIN waiting_time_records w
            ON v.visit_id = w.visit_id

        WHERE v.assigned_staff_id = :staff_id
    ";

    $params = [
        'staff_id' => $staffId
    ];

    // Patient search.
    if ($search !== '') {

        $sql .= "
            AND (
                p.patient_number LIKE :number_search
                OR p.first_name LIKE :first_search
                OR p.last_name LIKE :last_search
            )
        ";

        $searchValue = "%{$search}%";

        $params['number_search'] = $searchValue;
        $params['first_search'] = $searchValue;
        $params['last_search'] = $searchValue;
    }

    // Filter by waiting-time delay status.
    if (in_array($delayStatus, ['Pending', 'On Time', 'Delayed'], true)) {

        $sql .= "
            AND COALESCE(w.delay_status, 'Pending') = :delay_status
        ";

        $params['delay_status'] = $delayStatus;
    }

    $sql .= " ORDER BY v.arrival_time DESC";

    $recordStmt = $conn->prepare($sql);
    $recordStmt->execute($params);

    $records = $recordStmt->fetchAll(PDO::FETCH_ASSOC);

    // Calculate summary for all visits assigned to this clinician.
    // Use delayed_count instead of delayed to avoid SQL keyword conflicts.
    $summaryStmt = $conn->prepare("
        SELECT
            COUNT(*) AS total,

            SUM(
                CASE
                    WHEN w.record_id IS NULL
                         OR w.delay_status = 'Pending'
                    THEN 1
                    ELSE 0
                END
            ) AS pending,

            SUM(
                CASE
                    WHEN w.delay_status = 'On Time'
                    THEN 1
                    ELSE 0
                END
            ) AS on_time,

            SUM(
                CASE
                    WHEN w.delay_status = 'Delayed'
                    THEN 1
                    ELSE 0
                END
            ) AS delayed_count

        FROM visits v

        LEFT JOIN waiting_time_records w
            ON v.visit_id = w.visit_id

        WHERE v.assigned_staff_id = :staff_id
    ");

    $summaryStmt->execute([
        'staff_id' => $staffId
    ]);

    $summaryResult = $summaryStmt->fetch(PDO::FETCH_ASSOC);

    if ($summaryResult) {
        $summary = [
            'total' => (int) ($summaryResult['total'] ?? 0),
            'pending' => (int) ($summaryResult['pending'] ?? 0),
            'on_time' => (int) ($summaryResult['on_time'] ?? 0),
            'delayed_count' => (int) ($summaryResult['delayed_count'] ?? 0)
        ];
    }
}
?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>My Waiting Times | RMRTH</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link rel="stylesheet" href="../assets/css/style.css">

</head>

<body>

<div class="sidebar">

    <div class="sidebar-brand">
        <h4>RMRTH</h4>
        <small>CLINICIAN PORTAL</small>
    </div>

    <ul class="sidebar-menu">

        <li>
            <a href="dashboard.php">
                <span>▦</span>
                Dashboard
            </a>
        </li>

        <li>
            <a href="my_visits.php">
                <span>▤</span>
                My Emergency Visits
            </a>
        </li>

        <li>
            <a href="my_patients.php">
                <span>♙</span>
                My Patients
            </a>
        </li>

        <li>
            <a href="waiting_times.php" class="active">
                <span>◷</span>
                Patient Waiting Times
            </a>
        </li>

        <li>
            <a href="my_profile.php">
                <span>♧</span>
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

        <h2 class="mb-2">My Patients' Waiting Times</h2>

        <p class="text-muted">
            Monitor waiting times for emergency visits assigned to you.
        </p>

        <?php if ($staffId <= 0): ?>

            <div class="alert alert-warning">
                Your clinician account is not linked to a staff record.
                Please contact the system administrator.
            </div>

        <?php else: ?>

            <!-- Waiting Time Summary -->
            <div class="row g-3 mb-4">

                <div class="col-md-3">
                    <div class="card shadow-sm p-3">
                        <h6 class="text-muted">Total Visits</h6>
                        <h2><?= $summary['total'] ?></h2>
                    </div>
                </div>

                <div class="col-md-3">
                    <div class="card shadow-sm p-3">
                        <h6 class="text-muted">Pending</h6>
                        <h2 class="text-secondary">
                            <?= $summary['pending'] ?>
                        </h2>
                    </div>
                </div>

                <div class="col-md-3">
                    <div class="card shadow-sm p-3">
                        <h6 class="text-muted">On Time</h6>
                        <h2 class="text-success">
                            <?= $summary['on_time'] ?>
                        </h2>
                    </div>
                </div>

                <div class="col-md-3">
                    <div class="card shadow-sm p-3">
                        <h6 class="text-muted">Delayed</h6>
                        <h2 class="text-danger">
                            <?= $summary['delayed_count'] ?>
                        </h2>
                    </div>
                </div>

            </div>

            <!-- Search and Filter -->
            <div class="card shadow-sm p-3 mb-4">

                <form method="GET" class="row g-3">

                    <div class="col-md-6">

                        <label class="form-label">
                            Search Patient
                        </label>

                        <input
                            type="text"
                            name="search"
                            class="form-control"
                            placeholder="Patient number or name"
                            value="<?= e($search) ?>"
                        >

                    </div>

                    <div class="col-md-4">

                        <label class="form-label">
                            Delay Status
                        </label>

                        <select name="delay_status" class="form-select">

                            <option value="">All Statuses</option>

                            <?php foreach (['Pending', 'On Time', 'Delayed'] as $item): ?>

                                <option
                                    value="<?= e($item) ?>"
                                    <?= $delayStatus === $item ? 'selected' : '' ?>
                                >
                                    <?= e($item) ?>
                                </option>

                            <?php endforeach; ?>

                        </select>

                    </div>

                    <div class="col-md-2 d-flex align-items-end">

                        <button
                            type="submit"
                            class="btn btn-primary w-100"
                        >
                            Search
                        </button>

                    </div>

                </form>

            </div>

            <!-- Waiting Time Records -->
            <div class="card shadow-sm p-3">

                <h5 class="mb-3">Waiting Time Records</h5>

                <?php if (empty($records)): ?>

                    <div class="alert alert-info">
                        No waiting time records were found for your assigned visits.
                    </div>

                <?php else: ?>

                    <div class="table-responsive">

                        <table class="table table-bordered table-hover align-middle">

                            <thead class="table-dark">

                                <tr>
                                    <th>Visit ID</th>
                                    <th>Patient Number</th>
                                    <th>Patient Name</th>
                                    <th>Triage Level</th>
                                    <th>Arrival Time</th>
                                    <th>First Provider Time</th>
                                    <th>Waiting Minutes</th>
                                    <th>Delay Status</th>
                                    <th>Visit Status</th>
                                </tr>

                            </thead>

                            <tbody>

                                <?php foreach ($records as $record): ?>

                                    <tr>

                                        <td>
                                            <?= (int) $record['visit_id'] ?>
                                        </td>

                                        <td>
                                            <?= e($record['patient_number']) ?>
                                        </td>

                                        <td>
                                            <?= e(
                                                $record['first_name'] . ' ' .
                                                $record['last_name']
                                            ) ?>
                                        </td>

                                        <td>
                                            <?= e($record['level_name'] ?? 'N/A') ?>
                                        </td>

                                        <td>
                                            <?= e($record['arrival_time']) ?>
                                        </td>

                                        <td>
                                            <?= e(
                                                $record['first_provider_time']
                                                ?? 'Not recorded'
                                            ) ?>
                                        </td>

                                        <td>
                                            <?php if ($record['waiting_minutes'] !== null): ?>

                                                <?= e($record['waiting_minutes']) ?> minutes

                                            <?php else: ?>

                                                Pending

                                            <?php endif; ?>
                                        </td>

                                        <td>

                                            <?php if ($record['delay_status'] === 'Delayed'): ?>

                                                <span class="badge bg-danger">
                                                    Delayed
                                                </span>

                                            <?php elseif ($record['delay_status'] === 'On Time'): ?>

                                                <span class="badge bg-success">
                                                    On Time
                                                </span>

                                            <?php else: ?>

                                                <span class="badge bg-secondary">
                                                    Pending
                                                </span>

                                            <?php endif; ?>

                                        </td>

                                        <td>
                                            <?= e($record['visit_status']) ?>
                                        </td>

                                    </tr>

                                <?php endforeach; ?>

                            </tbody>

                        </table>

                    </div>

                <?php endif; ?>

            </div>

        <?php endif; ?>

    </div>

</div>

</body>
</html>
