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
| Helper Function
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

/*
|--------------------------------------------------------------------------
| CSRF Protection
|--------------------------------------------------------------------------
*/

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$csrfToken = $_SESSION['csrf_token'];

/*
|--------------------------------------------------------------------------
| Default Values
|--------------------------------------------------------------------------
*/

$error = '';
$success = '';

$profile = null;

/*
|--------------------------------------------------------------------------
| Load Analyst Profile
|--------------------------------------------------------------------------
*/

try {

    $stmt = $conn->prepare("
        SELECT
            u.user_id,
            u.staff_id,
            u.username,
            u.role,
            u.account_status,
            u.created_at,

            s.staff_number,
            s.first_name,
            s.last_name,
            s.job_title,
            s.employment_status

        FROM users u

        LEFT JOIN staff s
            ON u.staff_id = s.staff_id

        WHERE u.user_id = :user_id
          AND u.role = 'Analyst'

        LIMIT 1
    ");

    $stmt->execute([
        ':user_id' => $_SESSION['user_id']
    ]);

    $profile = $stmt->fetch(PDO::FETCH_ASSOC);

    if (!$profile) {
        session_destroy();
        header("Location: ../login.php");
        exit;
    }

} catch (PDOException $exception) {

    error_log(
        'Analyst Profile Loading Error: ' .
        $exception->getMessage()
    );

    $error = 'Unable to load your profile information.';
}

/*
|--------------------------------------------------------------------------
| Change Password
|--------------------------------------------------------------------------
*/

if ($_SERVER['REQUEST_METHOD'] === 'POST' && $profile) {

    $submittedToken = $_POST['csrf_token'] ?? '';

    if (
        !is_string($submittedToken) ||
        !hash_equals($csrfToken, $submittedToken)
    ) {

        $error = 'Invalid form submission. Please refresh the page and try again.';

    } else {

        $currentPassword = $_POST['current_password'] ?? '';
        $newPassword = $_POST['new_password'] ?? '';
        $confirmPassword = $_POST['confirm_password'] ?? '';

        if (
            !is_string($currentPassword) ||
            !is_string($newPassword) ||
            !is_string($confirmPassword)
        ) {

            $error = 'Invalid password information submitted.';

        } elseif (
            $currentPassword === '' ||
            $newPassword === '' ||
            $confirmPassword === ''
        ) {

            $error = 'Please complete all password fields.';

        } elseif (strlen($newPassword) < 8) {

            $error = 'Your new password must contain at least 8 characters.';

        } elseif ($newPassword !== $confirmPassword) {

            $error = 'The new password and confirmation password do not match.';

        } elseif ($currentPassword === $newPassword) {

            $error = 'Your new password must be different from your current password.';

        } else {

            try {

                // Retrieve the current password hash.

                $passwordStmt = $conn->prepare("
                    SELECT password_hash
                    FROM users
                    WHERE user_id = :user_id
                      AND role = 'Analyst'
                    LIMIT 1
                ");

                $passwordStmt->execute([
                    ':user_id' => $_SESSION['user_id']
                ]);

                $user = $passwordStmt->fetch(PDO::FETCH_ASSOC);

                if (!$user) {

                    $error = 'Your account could not be verified.';

                } elseif (
                    !password_verify(
                        $currentPassword,
                        $user['password_hash']
                    )
                ) {

                    $error = 'Your current password is incorrect.';

                } else {

                    // Securely hash the new password.

                    $newPasswordHash = password_hash(
                        $newPassword,
                        PASSWORD_DEFAULT
                    );

                    $updateStmt = $conn->prepare("
                        UPDATE users
                        SET password_hash = :password_hash
                        WHERE user_id = :user_id
                          AND role = 'Analyst'
                    ");

                    $updateStmt->execute([
                        ':password_hash' => $newPasswordHash,
                        ':user_id' => $_SESSION['user_id']
                    ]);

                    $success = 'Your password has been changed successfully.';

                    // Clear password fields after successful update.
                    $_POST = [];

                }

            } catch (PDOException $exception) {

                error_log(
                    'Analyst Password Update Error: ' .
                    $exception->getMessage()
                );

                $error = 'Unable to change your password. Please try again.';
            }
        }
    }
}

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>My Profile | RMRTH Waiting Time System</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link
        rel="stylesheet"
        href="../assets/css/style.css"
    >

    <style>

        .profile-card {
            border: none;
            border-radius: 12px;
            box-shadow: 0 3px 12px rgba(0, 0, 0, 0.07);
        }

        .profile-header {
            background: #0d6efd;
            color: #fff;
            padding: 30px;
            border-radius: 12px 12px 0 0;
        }

        .profile-avatar {
            width: 85px;
            height: 85px;
            border-radius: 50%;
            background: rgba(255,255,255,0.2);
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 35px;
            font-weight: 700;
            border: 3px solid rgba(255,255,255,0.6);
        }

        .profile-detail {
            padding: 14px 0;
            border-bottom: 1px solid #eee;
        }

        .profile-detail:last-child {
            border-bottom: none;
        }

        .profile-label {
            color: #6c757d;
            font-size: 13px;
            margin-bottom: 5px;
        }

        .profile-value {
            font-weight: 600;
            color: #343a40;
        }

        .section-card {
            border: none;
            border-radius: 12px;
            box-shadow: 0 3px 12px rgba(0,0,0,0.06);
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
            form {
                display: none !important;
            }

            .main-content {
                margin-left: 0 !important;
                width: 100% !important;
            }

            .profile-card,
            .section-card {
                box-shadow: none;
                border: 1px solid #ddd;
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
            <a href="my_profile.php" class="active">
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
                    My Profile
                </h2>

                <p class="text-muted mb-0">
                    View your account information and manage your password.
                </p>

            </div>

            <div class="no-print">

                <button
                    type="button"
                    onclick="window.print()"
                    class="btn btn-primary"
                >
                    Print Profile
                </button>

            </div>

        </div>

        <!-- Error Message -->

        <?php if ($error !== ''): ?>

            <div class="alert alert-danger alert-dismissible fade show">

                <?= e($error) ?>

                <button
                    type="button"
                    class="btn-close"
                    data-bs-dismiss="alert"
                ></button>

            </div>

        <?php endif; ?>

        <!-- Success Message -->

        <?php if ($success !== ''): ?>

            <div class="alert alert-success alert-dismissible fade show">

                <?= e($success) ?>

                <button
                    type="button"
                    class="btn-close"
                    data-bs-dismiss="alert"
                ></button>

            </div>

        <?php endif; ?>

        <?php if ($profile): ?>

            <div class="row g-4">

                <!-- Profile Information -->

                <div class="col-lg-7">

                    <div class="card profile-card">

                        <div class="profile-header">

                            <div class="d-flex align-items-center gap-3 flex-wrap">

                                <div class="profile-avatar">

                                    <?php

                                    $firstInitial = strtoupper(
                                        substr(
                                            $profile['first_name'] ?? 'A',
                                            0,
                                            1
                                        )
                                    );

                                    ?>

                                    <?= e($firstInitial) ?>

                                </div>

                                <div>

                                    <h4 class="fw-bold mb-1">

                                        <?= e(
                                            trim(
                                                ($profile['first_name'] ?? '') .
                                                ' ' .
                                                ($profile['last_name'] ?? '')
                                            ) ?: $profile['username']
                                        ) ?>

                                    </h4>

                                    <div>
                                        Analyst Account
                                    </div>

                                </div>

                            </div>

                        </div>

                        <div class="card-body p-4">

                            <h5 class="fw-bold mb-3">
                                Personal and Staff Information
                            </h5>

                            <div class="profile-detail">

                                <div class="profile-label">
                                    First Name
                                </div>

                                <div class="profile-value">
                                    <?= e($profile['first_name'] ?? 'Not available') ?>
                                </div>

                            </div>

                            <div class="profile-detail">

                                <div class="profile-label">
                                    Last Name
                                </div>

                                <div class="profile-value">
                                    <?= e($profile['last_name'] ?? 'Not available') ?>
                                </div>

                            </div>

                            <div class="profile-detail">

                                <div class="profile-label">
                                    Staff Number
                                </div>

                                <div class="profile-value">
                                    <?= e($profile['staff_number'] ?? 'Not available') ?>
                                </div>

                            </div>

                            <div class="profile-detail">

                                <div class="profile-label">
                                    Job Title
                                </div>

                                <div class="profile-value">
                                    <?= e($profile['job_title'] ?? 'Not available') ?>
                                </div>

                            </div>

                            <div class="profile-detail">

                                <div class="profile-label">
                                    Employment Status
                                </div>

                                <div class="profile-value">

                                    <?php if (($profile['employment_status'] ?? '') !== ''): ?>

                                        <?= e($profile['employment_status']) ?>

                                    <?php else: ?>

                                        Not available

                                    <?php endif; ?>

                                </div>

                            </div>

                        </div>

                    </div>

                </div>

                <!-- Account Information -->

                <div class="col-lg-5">

                    <div class="card section-card mb-4">

                        <div class="card-header bg-white py-3">

                            <h5 class="fw-bold mb-0">
                                Account Information
                            </h5>

                        </div>

                        <div class="card-body p-4">

                            <div class="profile-detail">

                                <div class="profile-label">
                                    User ID
                                </div>

                                <div class="profile-value">
                                    <?= e($profile['user_id']) ?>
                                </div>

                            </div>

                            <div class="profile-detail">

                                <div class="profile-label">
                                    Username
                                </div>

                                <div class="profile-value">
                                    <?= e($profile['username']) ?>
                                </div>

                            </div>

                            <div class="profile-detail">

                                <div class="profile-label">
                                    System Role
                                </div>

                                <div class="profile-value">
                                    <span class="badge bg-primary">
                                        <?= e($profile['role']) ?>
                                    </span>
                                </div>

                            </div>

                            <div class="profile-detail">

                                <div class="profile-label">
                                    Account Status
                                </div>

                                <div class="profile-value">

                                    <?php if (strtolower($profile['account_status'] ?? '') === 'active'): ?>

                                        <span class="badge bg-success">
                                            Active
                                        </span>

                                    <?php else: ?>

                                        <span class="badge bg-secondary">
                                            <?= e($profile['account_status'] ?? 'Unknown') ?>
                                        </span>

                                    <?php endif; ?>

                                </div>

                            </div>

                            <div class="profile-detail">

                                <div class="profile-label">
                                    Account Created
                                </div>

                                <div class="profile-value">

                                    <?php

                                    echo !empty($profile['created_at'])
                                        ? e(date(
                                            'd M Y, h:i A',
                                            strtotime($profile['created_at'])
                                        ))
                                        : 'Not available';

                                    ?>

                                </div>

                            </div>

                        </div>

                    </div>

                </div>

            </div>

            <!-- Change Password -->

            <div class="card section-card mt-4 mb-4">

                <div class="card-header bg-white py-3">

                    <h5 class="fw-bold mb-0">
                        Change Password
                    </h5>

                </div>

                <div class="card-body p-4">

                    <p class="text-muted">
                        Enter your current password before creating a new password.
                    </p>

                    <form method="POST" action="my_profile.php">

                        <input
                            type="hidden"
                            name="csrf_token"
                            value="<?= e($csrfToken) ?>"
                        >

                        <div class="row g-3">

                            <div class="col-md-4">

                                <label class="form-label fw-semibold">
                                    Current Password
                                </label>

                                <input
                                    type="password"
                                    name="current_password"
                                    class="form-control"
                                    placeholder="Enter current password"
                                    autocomplete="current-password"
                                    required
                                >

                            </div>

                            <div class="col-md-4">

                                <label class="form-label fw-semibold">
                                    New Password
                                </label>

                                <input
                                    type="password"
                                    name="new_password"
                                    class="form-control"
                                    placeholder="Minimum 8 characters"
                                    minlength="8"
                                    autocomplete="new-password"
                                    required
                                >

                            </div>

                            <div class="col-md-4">

                                <label class="form-label fw-semibold">
                                    Confirm New Password
                                </label>

                                <input
                                    type="password"
                                    name="confirm_password"
                                    class="form-control"
                                    placeholder="Confirm new password"
                                    minlength="8"
                                    autocomplete="new-password"
                                    required
                                >

                            </div>

                        </div>

                        <div class="mt-4">

                            <button
                                type="submit"
                                class="btn btn-primary"
                            >
                                Change Password
                            </button>

                        </div>

                    </form>

                </div>

            </div>

        <?php endif; ?>

        <!-- Footer -->

        <div class="text-center text-muted small mt-4">

            RMRTH Emergency Department Patient Waiting Time
            Monitoring and Analysis System

        </div>

    </div>

</div>

<script
    src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"
></script>

</body>
</html>
