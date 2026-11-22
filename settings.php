<?php
session_start();

// =====================================
// 1. ADMIN AUTHENTICATION
// =====================================

if (!isset($_SESSION['user_id']) || ($_SESSION['role'] ?? '') !== 'Admin') {
    header("Location: login.php");
    exit;
}

require_once 'config/database.php';

// =====================================
// 2. INITIAL VARIABLES
// =====================================

$success = $_SESSION['settings_success'] ?? '';
unset($_SESSION['settings_success']);

$error = '';
$settings = [];

$defaults = [
    'hospital_name' => 'Rwanda Military Referral and Teaching Hospital',
    'system_name' => 'Emergency Department Patient Waiting Time Monitoring and Analysis System',
    'hospital_location' => 'Rwanda',
    'system_description' => 'A demonstration system for monitoring and analyzing emergency department patient waiting times.'
];

// =====================================
// 3. CSRF SECURITY TOKEN
// =====================================

if (empty($_SESSION['settings_csrf_token'])) {
    $_SESSION['settings_csrf_token'] = bin2hex(random_bytes(32));
}

// =====================================
// 4. HELPER FUNCTION
// =====================================

function e($value) {
    return htmlspecialchars((string)($value ?? ''), ENT_QUOTES, 'UTF-8');
}

// =====================================
// 5. DATABASE AND SETTINGS TABLE
// =====================================

try {

    $conn->exec("
        CREATE TABLE IF NOT EXISTS system_settings (
            setting_id INT AUTO_INCREMENT PRIMARY KEY,
            setting_key VARCHAR(100) NOT NULL UNIQUE,
            setting_value TEXT NULL,
            updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                ON UPDATE CURRENT_TIMESTAMP
        ) ENGINE=InnoDB
    ");

    // Insert default settings if they do not exist.
    $defaultStmt = $conn->prepare("
        INSERT IGNORE INTO system_settings
            (setting_key, setting_value)
        VALUES
            (:setting_key, :setting_value)
    ");

    foreach ($defaults as $key => $value) {

        $defaultStmt->execute([
            ':setting_key' => $key,
            ':setting_value' => $value
        ]);
    }

    // =====================================
    // 6. PROCESS SETTINGS FORM
    // =====================================

    if ($_SERVER['REQUEST_METHOD'] === 'POST') {

        $postedToken = $_POST['csrf_token'] ?? '';

        if (!hash_equals($_SESSION['settings_csrf_token'], $postedToken)) {

            $error = "Invalid security token. Please refresh the page and try again.";

        } else {

            $hospitalName = trim($_POST['hospital_name'] ?? '');
            $systemName = trim($_POST['system_name'] ?? '');
            $hospitalLocation = trim($_POST['hospital_location'] ?? '');
            $systemDescription = trim($_POST['system_description'] ?? '');

            // Keep submitted values available if validation fails.
            $settings = [
                'hospital_name' => $hospitalName,
                'system_name' => $systemName,
                'hospital_location' => $hospitalLocation,
                'system_description' => $systemDescription
            ];

            if (
                $hospitalName === '' ||
                $systemName === '' ||
                $hospitalLocation === ''
            ) {

                $error = "Please complete all required settings fields.";

            } elseif (
                mb_strlen($hospitalName) > 255 ||
                mb_strlen($systemName) > 255 ||
                mb_strlen($hospitalLocation) > 255
            ) {

                $error = "Hospital name, system name and location must not exceed 255 characters.";

            } else {

                try {

                    $conn->beginTransaction();

                    $update = $conn->prepare("
                        INSERT INTO system_settings
                            (setting_key, setting_value)
                        VALUES
                            (:setting_key, :setting_value)
                        ON DUPLICATE KEY UPDATE
                            setting_value = VALUES(setting_value)
                    ");

                    foreach ($settings as $key => $value) {

                        $update->execute([
                            ':setting_key' => $key,
                            ':setting_value' => $value
                        ]);
                    }

                    $conn->commit();

                    $_SESSION['settings_success'] =
                        "System settings saved successfully.";

                    // Redirect to prevent duplicate form submission.
                    header("Location: settings.php");
                    exit;

                } catch (PDOException $e) {

                    if ($conn->inTransaction()) {
                        $conn->rollBack();
                    }

                    error_log("RMRTH Settings Save Error: " . $e->getMessage());

                    $error = "Unable to save settings. Please check your database and try again.";
                }
            }
        }
    }

    // =====================================
    // 7. LOAD CURRENT SETTINGS
    // =====================================

    $settingsStmt = $conn->query("
        SELECT setting_key, setting_value
        FROM system_settings
    ");

    $savedSettings = $settingsStmt->fetchAll(PDO::FETCH_ASSOC);

    foreach ($savedSettings as $row) {
        $settings[$row['setting_key']] = $row['setting_value'];
    }

    // Submitted values should remain visible if validation fails.
    if ($_SERVER['REQUEST_METHOD'] === 'POST' && $error !== '') {

        $settings['hospital_name'] = $_POST['hospital_name'] ?? '';
        $settings['system_name'] = $_POST['system_name'] ?? '';
        $settings['hospital_location'] = $_POST['hospital_location'] ?? '';
        $settings['system_description'] = $_POST['system_description'] ?? '';
    }

} catch (PDOException $e) {

    error_log("RMRTH Settings Database Error: " . $e->getMessage());

    $error = "Unable to load system settings. Please check your database.";
}

// =====================================
// 8. SERVER INFORMATION
// =====================================

$serverDate = date('d F Y');
$serverTime = date('H:i:s');

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>System Settings | RMRTH Waiting Time System</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link rel="stylesheet" href="assets/css/style.css">

    <style>

        .settings-card {
            border: none;
            border-radius: 12px;
        }

        .settings-icon {
            font-size: 24px;
        }

        .information-card {
            border-left: 5px solid #0d6efd;
        }

        .required-label::after {
            content: " *";
            color: red;
        }

    </style>

</head>

<body>

<?php include 'includes/admin_sidebar.php'; ?>

<div class="main-content">

    <!-- PAGE HEADER -->

    <div class="mb-4">

        <h2 class="fw-bold">
            System Settings
        </h2>

        <p class="text-muted">
            Configure hospital information and general system details.
        </p>

    </div>

    <!-- SUCCESS MESSAGE -->

    <?php if ($success !== ''): ?>

        <div class="alert alert-success alert-dismissible fade show">

            <strong>Success!</strong>
            <?= e($success) ?>

            <button
                type="button"
                class="btn-close"
                data-bs-dismiss="alert"
            ></button>

        </div>

    <?php endif; ?>

    <!-- ERROR MESSAGE -->

    <?php if ($error !== ''): ?>

        <div class="alert alert-danger alert-dismissible fade show">

            <strong>Error!</strong>
            <?= e($error) ?>

            <button
                type="button"
                class="btn-close"
                data-bs-dismiss="alert"
            ></button>

        </div>

    <?php endif; ?>

    <!-- GENERAL CONFIGURATION -->

    <div class="card shadow-sm settings-card mb-4">

        <div class="card-header bg-white py-3">

            <h5 class="fw-bold mb-0">
                <span class="settings-icon">⚙️</span>
                General Configuration
            </h5>

        </div>

        <div class="card-body p-4">

            <form method="POST" action="settings.php">

                <!-- CSRF TOKEN -->

                <input
                    type="hidden"
                    name="csrf_token"
                    value="<?= e($_SESSION['settings_csrf_token']) ?>"
                >

                <!-- HOSPITAL NAME -->

                <div class="mb-3">

                    <label class="form-label fw-semibold required-label">
                        Hospital Name
                    </label>

                    <input
                        type="text"
                        name="hospital_name"
                        class="form-control"
                        maxlength="255"
                        required
                        value="<?= e($settings['hospital_name'] ?? $defaults['hospital_name']) ?>"
                        placeholder="Enter hospital name"
                    >

                </div>

                <!-- SYSTEM NAME -->

                <div class="mb-3">

                    <label class="form-label fw-semibold required-label">
                        System Name
                    </label>

                    <input
                        type="text"
                        name="system_name"
                        class="form-control"
                        maxlength="255"
                        required
                        value="<?= e($settings['system_name'] ?? $defaults['system_name']) ?>"
                        placeholder="Enter system name"
                    >

                </div>

                <!-- HOSPITAL LOCATION -->

                <div class="mb-3">

                    <label class="form-label fw-semibold required-label">
                        Hospital Location
                    </label>

                    <input
                        type="text"
                        name="hospital_location"
                        class="form-control"
                        maxlength="255"
                        required
                        value="<?= e($settings['hospital_location'] ?? $defaults['hospital_location']) ?>"
                        placeholder="Enter hospital location"
                    >

                </div>

                <!-- SYSTEM DESCRIPTION -->

                <div class="mb-4">

                    <label class="form-label fw-semibold">
                        System Description
                    </label>

                    <textarea
                        name="system_description"
                        class="form-control"
                        rows="4"
                        placeholder="Describe the purpose of this system..."
                    ><?= e($settings['system_description'] ?? $defaults['system_description']) ?></textarea>

                </div>

                <!-- ACTION BUTTONS -->

                <button type="submit" class="btn btn-primary">

                    Save Settings

                </button>

                <a href="dashboard.php" class="btn btn-secondary">

                    Cancel

                </a>

            </form>

        </div>

    </div>

    <!-- SYSTEM INFORMATION PREVIEW -->

    <div class="card shadow-sm settings-card mb-4">

        <div class="card-header bg-white py-3">

            <h5 class="fw-bold mb-0">
                System Information Preview
            </h5>

        </div>

        <div class="card-body p-4">

            <div class="mb-3">

                <small class="text-muted">
                    Hospital Name
                </small>

                <h6 class="fw-bold">
                    <?= e($settings['hospital_name'] ?? $defaults['hospital_name']) ?>
                </h6>

            </div>

            <div class="mb-3">

                <small class="text-muted">
                    System Name
                </small>

                <h6 class="fw-bold">
                    <?= e($settings['system_name'] ?? $defaults['system_name']) ?>
                </h6>

            </div>

            <div class="mb-3">

                <small class="text-muted">
                    Hospital Location
                </small>

                <h6 class="fw-bold">
                    <?= e($settings['hospital_location'] ?? $defaults['hospital_location']) ?>
                </h6>

            </div>

            <div>

                <small class="text-muted">
                    System Description
                </small>

                <p class="mb-0">
                    <?= e($settings['system_description'] ?? $defaults['system_description']) ?>
                </p>

            </div>

        </div>

    </div>

    <!-- SERVER INFORMATION -->

    <div class="card shadow-sm settings-card information-card mb-4">

        <div class="card-body p-4">

            <h5 class="fw-bold mb-3">
                Server Information
            </h5>

            <p class="mb-2">

                <strong>Server Date:</strong>

                <?= e($serverDate) ?>

            </p>

            <p class="mb-2">

                <strong>Server Time:</strong>

                <?= e($serverTime) ?>

            </p>

            <p class="mb-0">

                <strong>System Status:</strong>

                <span class="badge bg-success">
                    Operational
                </span>

            </p>

        </div>

    </div>

    <!-- ADMINISTRATOR INFORMATION -->

    <div class="alert alert-info">

        <strong>Administrator Information:</strong>

        Only authorized administrators can access and update these
        system configuration settings.

    </div>

</div>

<script
    src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"
></script>

</body>
</html>
