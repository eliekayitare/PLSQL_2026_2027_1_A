<?php
session_start();

require_once __DIR__ . '/../config/database.php';

/*
|--------------------------------------------------------------------------
| Clinician Authentication
|--------------------------------------------------------------------------
*/

if (
    !isset($_SESSION['user_id']) ||
    ($_SESSION['role'] ?? '') !== 'Clinician'
) {
    header("Location: ../login.php");
    exit;
}

$userId = (int) $_SESSION['user_id'];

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

/*
|--------------------------------------------------------------------------
| CSRF Protection
|--------------------------------------------------------------------------
*/

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$csrfToken = $_SESSION['csrf_token'];

$error = '';
$success = '';
$profile = null;

/*
|--------------------------------------------------------------------------
| Load Clinician Profile
|--------------------------------------------------------------------------
*/

$profileSql = "
    SELECT
        u.user_id,
        u.username,
        u.role,
        u.account_status,
        u.created_at,
        u.staff_id,

        s.staff_number,
        s.first_name,
        s.last_name,
        s.job_title,
        s.phone_number,
        s.email,
        s.employment_status

    FROM users u

    LEFT JOIN staff s
        ON u.staff_id = s.staff_id

    WHERE u.user_id = :user_id
      AND u.role = 'Clinician'

    LIMIT 1
";

try {

    $profileStmt = $conn->prepare($profileSql);

    $profileStmt->execute([
        ':user_id' => $userId
    ]);

    $profile = $profileStmt->fetch(PDO::FETCH_ASSOC);

    if (!$profile) {
        session_destroy();
        header("Location: ../login.php");
        exit;
    }

} catch (PDOException $exception) {

    error_log(
        'Clinician Profile Loading Error: ' .
        $exception->getMessage()
    );

    $error = 'Unable to load your profile information.';
}

/*
|--------------------------------------------------------------------------
| Process Profile Updates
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

        $action = $_POST['action'] ?? '';

        /*
        |--------------------------------------------------------------------------
        | Update Contact Information
        |--------------------------------------------------------------------------
        */

        if ($action === 'update_profile') {

            $phone = trim($_POST['phone_number'] ?? '');
            $email = trim($_POST['email'] ?? '');

            if ($profile['staff_id'] === null) {

                $error = 'Your account is not linked to a staff record. Contact the administrator.';

            } elseif (strlen($phone) > 20) {

                $error = 'Phone number cannot exceed 20 characters.';

            } elseif (strlen($email) > 255) {

                $error = 'Email address cannot exceed 255 characters.';

            } elseif (
                $email !== '' &&
                !filter_var($email, FILTER_VALIDATE_EMAIL)
            ) {

                $error = 'Please enter a valid email address.';

            } else {

                try {

                    $updateStmt = $conn->prepare("
                        UPDATE staff
                        SET
                            phone_number = :phone,
                            email = :email
                        WHERE staff_id = :staff_id
                    ");

                    $updateStmt->execute([
                        ':phone' => $phone !== '' ? $phone : null,
                        ':email' => $email !== '' ? $email : null,
                        ':staff_id' => $profile['staff_id']
                    ]);

                    $success = 'Your contact information has been updated successfully.';

                } catch (PDOException $exception) {

                    error_log(
                        'Clinician Profile Update Error: ' .
                        $exception->getMessage()
                    );

                    if ($exception->getCode() === '23000') {

                        $error = 'This email address is already being used by another staff member.';

                    } else {

                        $error = 'Unable to update your contact information. Please try again.';

                    }
                }
            }

        }

        /*
        |--------------------------------------------------------------------------
        | Change Password
        |--------------------------------------------------------------------------
        */

        elseif ($action === 'change_password') {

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

                    $passwordStmt = $conn->prepare("
                        SELECT password_hash
                        FROM users
                        WHERE user_id = :user_id
                          AND role = 'Clinician'
                        LIMIT 1
                    ");

                    $passwordStmt->execute([
                        ':user_id' => $userId
                    ]);

                    $user = $passwordStmt->fetch(PDO::FETCH_ASSOC);

                    if (
                        !$user ||
                        !password_verify(
                            $currentPassword,
                            $user['password_hash']
                        )
                    ) {

                        $error = 'Your current password is incorrect.';

                    } else {

                        $newPasswordHash = password_hash(
                            $newPassword,
                            PASSWORD_DEFAULT
                        );

                        $updatePassword = $conn->prepare("
                            UPDATE users
                            SET password_hash = :password_hash
                            WHERE user_id = :user_id
                              AND role = 'Clinician'
                        ");

                        $updatePassword->execute([
                            ':password_hash' => $newPasswordHash,
                            ':user_id' => $userId
                        ]);

                        $success = 'Your password has been changed successfully.';

                    }

                } catch (PDOException $exception) {

                    error_log(
                        'Clinician Password Update Error: ' .
                        $exception->getMessage()
                    );

                    $error = 'Unable to change your password. Please try again.';
                }
            }

        } else {

            $error = 'Invalid request. Please try again.';

        }
    }
}

/*
|--------------------------------------------------------------------------
| Refresh Profile Information
|--------------------------------------------------------------------------
*/

if ($profile) {

    try {

        $profileStmt = $conn->prepare($profileSql);

        $profileStmt->execute([
            ':user_id' => $userId
        ]);

        $profile = $profileStmt->fetch(PDO::FETCH_ASSOC);

    } catch (PDOException $exception) {

        error_log(
            'Clinician Profile Refresh Error: ' .
            $exception->getMessage()
        );

        $error = 'Your profile could not be refreshed. Please reload the page.';
    }
}

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>My Profile | RMRTH Clinician Portal</title>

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
            box-shadow: 0 3px 12px rgba(0,0,0,0.07);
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
                padding: 0 !important;
            }

            .profile-card,
            .section-card {
                box-shadow: none;
                border: 1px solid #ddd;
            }

            body {
                background: #fff !important;
            }

        }

    </style>

</head>

<body>

<!--
|--------------------------------------------------------------------------
| Clinician Sidebar
|--------------------------------------------------------------------------
-->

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
            <a href="waiting_times.php">
                <span>◷</span>
                Patient Waiting Times
            </a>
        </li>

        <li>
            <a href="my_profile.php" class="active">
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
                    View your clinician account and manage your professional contact information.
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

                <!-- Personal and Professional Information -->

                <div class="col-lg-7">

                    <div class="card profile-card">

                        <div class="profile-header">

                            <div class="d-flex align-items-center gap-3 flex-wrap">

                                <div class="profile-avatar">

                                    <?php

                                    $firstInitial = strtoupper(
                                        substr(
                                            $profile['first_name'] ?? 'C',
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
                                        Clinician Account
                                    </div>

                                </div>

                            </div>

                        </div>

                        <div class="card-body p-4">

                            <h5 class="fw-bold mb-3">
                                Personal and Professional Information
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
                                    <?= e($profile['staff_number'] ?? 'Not linked') ?>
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
                                    <?= e($profile['employment_status'] ?? 'Not available') ?>
                                </div>

                            </div>

                        </div>

                    </div>

                </div>

                <!-- Account Information -->

                <div class="col-lg-5">

                    <div class="card section-card">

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

                                    <?= !empty($profile['created_at'])
                                        ? e(date(
                                            'd M Y, h:i A',
                                            strtotime($profile['created_at'])
                                        ))
                                        : 'Not available'
                                    ?>

                                </div>

                            </div>

                        </div>

                    </div>

                </div>

            </div>

            <!-- Contact Information -->

            <div class="card section-card mt-4">

                <div class="card-header bg-white py-3">

                    <h5 class="fw-bold mb-0">
                        Update Contact Information
                    </h5>

                </div>

                <div class="card-body p-4">

                    <?php if ($profile['staff_id'] === null): ?>

                        <div class="alert alert-warning mb-0">

                            Your account is not linked to a staff record.
                            Please contact the administrator to correct this.

                        </div>

                    <?php else: ?>

                        <form method="POST" action="my_profile.php">

                            <input
                                type="hidden"
                                name="csrf_token"
                                value="<?= e($csrfToken) ?>"
                            >

                            <input
                                type="hidden"
                                name="action"
                                value="update_profile"
                            >

                            <div class="row g-3">

                                <div class="col-md-6">

                                    <label class="form-label fw-semibold">
                                        Phone Number
                                    </label>

                                    <input
                                        type="text"
                                        name="phone_number"
                                        class="form-control"
                                        value="<?= e($profile['phone_number']) ?>"
                                        maxlength="20"
                                        placeholder="Enter phone number"
                                    >

                                </div>

                                <div class="col-md-6">

                                    <label class="form-label fw-semibold">
                                        Email Address
                                    </label>

                                    <input
                                        type="email"
                                        name="email"
                                        class="form-control"
                                        value="<?= e($profile['email']) ?>"
                                        maxlength="255"
                                        placeholder="Enter email address"
                                    >

                                </div>

                            </div>

                            <div class="mt-4">

                                <button
                                    type="submit"
                                    class="btn btn-primary"
                                >
                                    Update Contact Information
                                </button>

                            </div>

                        </form>

                    <?php endif; ?>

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

                        <input
                            type="hidden"
                            name="action"
                            value="change_password"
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
