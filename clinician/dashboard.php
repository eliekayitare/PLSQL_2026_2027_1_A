<?php
session_start();

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Clinician') {
    header("Location: ../login.php");
    exit;
}

require_once __DIR__ . '/../config/database.php';

$userId = (int)$_SESSION['user_id'];

// Get the clinician's staff ID.
$staffStmt = $conn->prepare("
    SELECT staff_id
    FROM users
    WHERE user_id = :user_id
    LIMIT 1
");

$staffStmt->execute([':user_id' => $userId]);
$staffId = $staffStmt->fetchColumn();

// Get visit statistics for this clinician.
$stats = [
    'assigned_visits' => 0,
    'waiting_visits' => 0,
    'in_progress' => 0,
    'completed' => 0
];

if ($staffId) {
    $statsStmt = $conn->prepare("
        SELECT
            COUNT(*) AS assigned_visits,
            SUM(CASE WHEN visit_status = 'Waiting' THEN 1 ELSE 0 END) AS waiting_visits,
            SUM(CASE WHEN visit_status = 'In Progress' THEN 1 ELSE 0 END) AS in_progress,
            SUM(CASE WHEN visit_status = 'Completed' THEN 1 ELSE 0 END) AS completed
        FROM visits
        WHERE assigned_staff_id = :staff_id
    ");

    $statsStmt->execute([':staff_id' => $staffId]);
    $stats = $statsStmt->fetch(PDO::FETCH_ASSOC);
}

$stats = array_merge([
    'assigned_visits' => 0,
    'waiting_visits' => 0,
    'in_progress' => 0,
    'completed' => 0
], $stats ?: []);

$staffName = $_SESSION['username'] ?? 'Clinician';
?>

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Clinician Dashboard | RMRTH Waiting Time System</title>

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
            <a href="dashboard.php" class="active">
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
            <a href="waiting_times.php">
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

    <div class="d-flex justify-content-between align-items-center mb-4">

        <div>
            <h2 class="fw-bold">Clinician Dashboard</h2>

            <p class="text-muted mb-0">
                Welcome, <?= htmlspecialchars($staffName) ?>.
                Monitor your assigned emergency department visits.
            </p>
        </div>

        <span class="badge bg-primary p-2">
            Clinician Account
        </span>

    </div>

    <div class="row g-3 mb-4">

        <div class="col-md-3">
            <div class="card shadow-sm h-100">
                <div class="card-body">
                    <p class="text-muted mb-1">Assigned Visits</p>
                    <h3 class="fw-bold">
                        <?= (int)$stats['assigned_visits'] ?>
                    </h3>
                </div>
            </div>
        </div>

        <div class="col-md-3">
            <div class="card shadow-sm h-100">
                <div class="card-body">
                    <p class="text-muted mb-1">Waiting Visits</p>
                    <h3 class="fw-bold text-warning">
                        <?= (int)$stats['waiting_visits'] ?>
                    </h3>
                </div>
            </div>
        </div>

        <div class="col-md-3">
            <div class="card shadow-sm h-100">
                <div class="card-body">
                    <p class="text-muted mb-1">In Progress</p>
                    <h3 class="fw-bold text-primary">
                        <?= (int)$stats['in_progress'] ?>
                    </h3>
                </div>
            </div>
        </div>

        <div class="col-md-3">
            <div class="card shadow-sm h-100">
                <div class="card-body">
                    <p class="text-muted mb-1">Completed Visits</p>
                    <h3 class="fw-bold text-success">
                        <?= (int)$stats['completed'] ?>
                    </h3>
                </div>
            </div>
        </div>

    </div>

    <div class="card shadow-sm">

        <div class="card-header bg-white">
            <strong>Clinician Portal</strong>
        </div>

        <div class="card-body">

            <h5>Welcome to the Clinician Portal</h5>

            <p class="text-muted">
                This dashboard provides access to emergency visits assigned
                to your staff account. Patient information and waiting-time
                monitoring features will be available through the menu.
            </p>

            <a href="my_visits.php" class="btn btn-primary">
                View My Emergency Visits
            </a>

        </div>

    </div>

</div>

</body>
</html>
