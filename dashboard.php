<?php
session_start();

require_once 'config/database.php';

// Admin authentication.
if (
    !isset($_SESSION['user_id']) ||
    ($_SESSION['role'] ?? '') !== 'Admin'
) {
    header("Location: login.php");
    exit;
}

// Safe output helper.
function e($value)
{
    return htmlspecialchars((string) $value, ENT_QUOTES, 'UTF-8');
}

// Default system branding.
$hospitalName = 'Rwanda Military Referral and Teaching Hospital';
$systemName = 'Emergency Department Patient Waiting Time Monitoring and Analysis System';

// Load saved system settings.
try {
    $settingsStmt = $conn->query("
        SELECT setting_key, setting_value
        FROM system_settings
        WHERE setting_key IN ('hospital_name', 'system_name')
    ");

    while ($setting = $settingsStmt->fetch(PDO::FETCH_ASSOC)) {
        if (
            $setting['setting_key'] === 'hospital_name' &&
            !empty($setting['setting_value'])
        ) {
            $hospitalName = $setting['setting_value'];
        }

        if (
            $setting['setting_key'] === 'system_name' &&
            !empty($setting['setting_value'])
        ) {
            $systemName = $setting['setting_value'];
        }
    }
} catch (PDOException $e) {
    // Use default branding if settings cannot be loaded.
}

// Dashboard statistics.
$totalPatients = (int) $conn->query("
    SELECT COUNT(*) FROM patients
")->fetchColumn();

$totalVisits = (int) $conn->query("
    SELECT COUNT(*) FROM visits
")->fetchColumn();

$waitingPatients = (int) $conn->query("
    SELECT COUNT(*)
    FROM visits
    WHERE visit_status = 'Waiting'
")->fetchColumn();

$delayedPatients = (int) $conn->query("
    SELECT COUNT(*)
    FROM waiting_time_records
    WHERE delay_status = 'Delayed'
")->fetchColumn();

$averageWaiting = (float) $conn->query("
    SELECT COALESCE(ROUND(AVG(waiting_minutes), 1), 0)
    FROM waiting_time_records
    WHERE waiting_minutes IS NOT NULL
")->fetchColumn();

$completedVisits = (int) $conn->query("
    SELECT COUNT(*)
    FROM visits
    WHERE visit_status = 'Completed'
")->fetchColumn();

// Logged-in administrator.
$username = e($_SESSION['username'] ?? 'Administrator');

// Current date.
$today = date('l, d F Y');
?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Admin Dashboard | <?= e($hospitalName) ?></title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet">

    <link
        rel="stylesheet"
        href="assets/css/style.css">

</head>

<body>

<?php include 'includes/admin_sidebar.php'; ?>

<div class="main-content">

    <!-- DASHBOARD HEADER -->

    <div class="page-header">

        <div>

            <h2>Admin Dashboard</h2>

            <p class="text-muted mb-1">
                <?= e($hospitalName) ?>
            </p>

            <small class="text-muted">
                <?= e($systemName) ?>
            </small>

        </div>

        <div class="text-end">

            <strong>Welcome, <?= $username ?></strong>

            <br>

            <small class="text-muted">
                <?= e($today) ?>
            </small>

        </div>

    </div>


    <!-- DASHBOARD STATISTICS -->

    <div class="row g-3">

        <div class="col-md-4 col-lg-2">

            <div class="dashboard-card">

                <h6>Total Patients</h6>

                <h3><?= number_format($totalPatients) ?></h3>

            </div>

        </div>


        <div class="col-md-4 col-lg-2">

            <div class="dashboard-card">

                <h6>Total Visits</h6>

                <h3><?= number_format($totalVisits) ?></h3>

            </div>

        </div>


        <div class="col-md-4 col-lg-2">

            <div class="dashboard-card">

                <h6>Currently Waiting</h6>

                <h3><?= number_format($waitingPatients) ?></h3>

            </div>

        </div>


        <div class="col-md-4 col-lg-2">

            <div class="dashboard-card">

                <h6>Delayed Patients</h6>

                <h3><?= number_format($delayedPatients) ?></h3>

            </div>

        </div>


        <div class="col-md-4 col-lg-2">

            <div class="dashboard-card">

                <h6>Average Wait</h6>

                <h3><?= number_format($averageWaiting, 1) ?> min</h3>

            </div>

        </div>


        <div class="col-md-4 col-lg-2">

            <div class="dashboard-card">

                <h6>Completed Visits</h6>

                <h3><?= number_format($completedVisits) ?></h3>

            </div>

        </div>

    </div>


    <!-- EMERGENCY DEPARTMENT OVERVIEW -->

    <div class="row g-3 mt-2">

        <div class="col-lg-8">

            <div class="dashboard-card">

                <h5 class="mb-3">
                    Emergency Department Overview
                </h5>

                <p class="text-muted">

                    Welcome to the Emergency Department Patient
                    Waiting Time Monitoring and Analysis System.

                    This dashboard provides administrators with
                    an overview of patient registrations, emergency
                    visits, waiting patients, delays, and completed
                    visits.

                </p>

                <div class="alert alert-info mb-0">

                    <strong>System Information:</strong>

                    Waiting-time statistics become more meaningful
                    as patient and emergency visit records are
                    entered into the system.

                </div>

            </div>

        </div>


        <!-- QUICK ACTIONS -->

        <div class="col-lg-4">

            <div class="dashboard-card">

                <h5 class="mb-3">
                    Quick Actions
                </h5>

                <a href="patients.php"
                   class="btn btn-primary w-100 mb-2">

                    Manage Patients

                </a>

                <a href="visits.php"
                   class="btn btn-secondary w-100 mb-2">

                    Emergency Visits

                </a>

                <a href="waiting_times.php"
                   class="btn btn-success w-100">

                    View Waiting Times

                </a>

            </div>

        </div>

    </div>

</div>

</body>

</html>
