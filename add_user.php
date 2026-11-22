<?php
session_start();

if (
    !isset($_SESSION['user_id']) ||
    ($_SESSION['role'] ?? '') !== 'Admin'
) {
    header("Location: login.php");
    exit;
}

require_once 'config/database.php';

// Safe output helper.
function e($value)
{
    return htmlspecialchars((string) $value, ENT_QUOTES, 'UTF-8');
}

$error = '';
$generatedCredentials = $_SESSION['generated_credentials'] ?? null;

unset($_SESSION['generated_credentials']);

// CSRF protection.
if (empty($_SESSION['add_user_csrf_token'])) {
    $_SESSION['add_user_csrf_token'] = bin2hex(random_bytes(32));
}

$csrfToken = $_SESSION['add_user_csrf_token'];

// Preserve submitted values if validation fails.
$selectedStaffId = '';
$selectedRole = '';

// Allowed system roles.
$allowedRoles = ['Admin', 'Clinician', 'Analyst'];

// Process account creation.
if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $selectedStaffId = $_POST['staff_id'] ?? '';
    $selectedRole = $_POST['role'] ?? '';

    $submittedToken = $_POST['csrf_token'] ?? '';

    if (
        !is_string($submittedToken) ||
        !hash_equals($_SESSION['add_user_csrf_token'], $submittedToken)
    ) {
        $error = 'Invalid form submission. Please refresh the page and try again.';

    } else {

        $staff_id = filter_var(
            $selectedStaffId,
            FILTER_VALIDATE_INT
        );

        if (
            !$staff_id ||
            !in_array($selectedRole, $allowedRoles, true)
        ) {
            $error = 'Please select a valid staff member and system role.';

        } else {

            try {

                $conn->beginTransaction();

                // Confirm that the staff member is active and
                // does not already have a user account.
                $check = $conn->prepare("
                    SELECT
                        s.staff_id,
                        s.staff_number,
                        s.first_name,
                        s.last_name,
                        s.job_title
                    FROM staff s
                    LEFT JOIN users u
                        ON s.staff_id = u.staff_id
                    WHERE s.staff_id = :staff_id
                      AND s.employment_status = 'Active'
                      AND u.user_id IS NULL
                    LIMIT 1
                    FOR UPDATE
                ");

                $check->execute([
                    ':staff_id' => $staff_id
                ]);

                $staff = $check->fetch(PDO::FETCH_ASSOC);

                if (!$staff) {

                    $conn->rollBack();

                    $error = 'The selected staff member is unavailable or already has an account.';

                } else {

                    // Generate login credentials.
                    $username = $staff['staff_number'];

                    $temporaryPassword = bin2hex(random_bytes(8));

                    $passwordHash = password_hash(
                        $temporaryPassword,
                        PASSWORD_DEFAULT
                    );

                    // Create the user account.
                    $insert = $conn->prepare("
                        INSERT INTO users
                            (
                                staff_id,
                                username,
                                password_hash,
                                role,
                                account_status
                            )
                        VALUES
                            (
                                :staff_id,
                                :username,
                                :password_hash,
                                :role,
                                'Active'
                            )
                    ");

                    $insert->execute([
                        ':staff_id' => $staff_id,
                        ':username' => $username,
                        ':password_hash' => $passwordHash,
                        ':role' => $selectedRole
                    ]);

                    $conn->commit();

                    // Store credentials temporarily for display.
                    $_SESSION['generated_credentials'] = [
                        'name' => $staff['first_name'] . ' ' . $staff['last_name'],
                        'staff_number' => $staff['staff_number'],
                        'username' => $username,
                        'password' => $temporaryPassword,
                        'role' => $selectedRole
                    ];

                    // Refresh CSRF token after successful creation.
                    $_SESSION['add_user_csrf_token'] = bin2hex(random_bytes(32));

                    header("Location: add_user.php?created=1");
                    exit;
                }

            } catch (PDOException $e) {

                if ($conn->inTransaction()) {
                    $conn->rollBack();
                }

                if ($e->getCode() === '23000') {
                    $error = 'This staff member or username already has an account.';
                } else {
                    $error = 'Unable to create the account. Please try again.';
                }
            }
        }
    }
}

// Load active staff members without existing accounts.
$availableStaff = [];

try {

    $staffStmt = $conn->query("
        SELECT
            s.staff_id,
            s.staff_number,
            s.first_name,
            s.last_name,
            s.job_title
        FROM staff s
        LEFT JOIN users u
            ON s.staff_id = u.staff_id
        WHERE s.employment_status = 'Active'
          AND u.user_id IS NULL
        ORDER BY s.first_name, s.last_name
    ");

    $availableStaff = $staffStmt->fetchAll(PDO::FETCH_ASSOC);

} catch (PDOException $e) {

    $error = 'Unable to load available staff members. Please check the database connection.';
}
?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Create User Account | RMRTH Waiting Time System</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet">

    <link
        rel="stylesheet"
        href="assets/css/style.css">

    <style>
        .credentials-box {
            border: 1px dashed #198754;
            border-radius: 8px;
            padding: 20px;
            background: #f1fff5;
        }

        .credential-value {
            font-weight: 600;
            color: #198754;
        }

        @media print {
            body * {
                visibility: hidden;
            }

            .credentials-box,
            .credentials-box * {
                visibility: visible;
            }

            .credentials-box {
                position: absolute;
                left: 0;
                top: 0;
                width: 100%;
                border: 1px solid #000;
                background: white;
            }

            .no-print {
                display: none !important;
            }
        }
    </style>

</head>

<body>

<?php include 'includes/admin_sidebar.php'; ?>

<div class="main-content">

    <!-- PAGE HEADER -->

    <div class="mb-4">

        <h2 class="fw-bold">Create User Account</h2>

        <p class="text-muted">
            Register a system account for an existing hospital staff member.
        </p>

    </div>


    <!-- ERROR MESSAGE -->

    <?php if ($error !== ''): ?>

        <div class="alert alert-danger">
            <?= e($error) ?>
        </div>

    <?php endif; ?>


    <!-- GENERATED LOGIN CREDENTIALS -->

    <?php if ($generatedCredentials): ?>

        <div class="card shadow-sm border-success mb-4">

            <div class="card-body p-4">

                <div class="alert alert-success">

                    <h5 class="alert-heading">
                        Account Created Successfully!
                    </h5>

                    <p class="mb-0">
                        The user account has been created and activated.
                    </p>

                </div>

                <div class="credentials-box">

                    <h5 class="mb-3">
                        Temporary Login Credentials
                    </h5>

                    <p>
                        <strong>Staff Name:</strong>
                        <?= e($generatedCredentials['name']) ?>
                    </p>

                    <p>
                        <strong>Staff Number:</strong>
                        <?= e($generatedCredentials['staff_number']) ?>
                    </p>

                    <p>
                        <strong>Username:</strong>
                        <span class="credential-value">
                            <?= e($generatedCredentials['username']) ?>
                        </span>
                    </p>

                    <p>
                        <strong>Temporary Password:</strong>
                        <span class="credential-value">
                            <?= e($generatedCredentials['password']) ?>
                        </span>
                    </p>

                    <p class="mb-0">
                        <strong>Assigned Role:</strong>
                        <?= e($generatedCredentials['role']) ?>
                    </p>

                    <hr>

                    <small>
                        Keep these credentials secure. The password is
                        displayed only once on this confirmation page.
                    </small>

                </div>

                <div class="mt-3 no-print">

                    <button
                        type="button"
                        class="btn btn-success"
                        onclick="window.print()">

                        Print Credentials

                    </button>

                    <a href="users.php" class="btn btn-secondary">
                        View User Accounts
                    </a>

                    <a href="add_user.php" class="btn btn-primary">
                        Create Another Account
                    </a>

                </div>

            </div>

        </div>

    <?php endif; ?>


    <!-- CREATE ACCOUNT FORM -->

    <div class="card shadow-sm">

        <div class="card-header bg-white py-3">

            <h5 class="mb-0">
                New User Registration
            </h5>

        </div>

        <div class="card-body p-4">

            <?php if (count($availableStaff) > 0): ?>

                <form method="POST" action="add_user.php">

                    <input
                        type="hidden"
                        name="csrf_token"
                        value="<?= e($csrfToken) ?>">

                    <!-- STAFF SELECTION -->

                    <div class="mb-4">

                        <label class="form-label fw-semibold">
                            Select Staff Member
                        </label>

                        <select
                            name="staff_id"
                            class="form-select"
                            required>

                            <option value="">
                                Choose staff member
                            </option>

                            <?php foreach ($availableStaff as $member): ?>

                                <option
                                    value="<?= (int) $member['staff_id'] ?>"
                                    <?= (string) $selectedStaffId === (string) $member['staff_id'] ? 'selected' : '' ?>>

                                    <?= e(
                                        $member['first_name'] . ' ' .
                                        $member['last_name'] . ' - ' .
                                        $member['staff_number'] . ' (' .
                                        $member['job_title'] . ')'
                                    ) ?>

                                </option>

                            <?php endforeach; ?>

                        </select>

                        <small class="text-muted">
                            Only active staff members without existing
                            user accounts are displayed.
                        </small>

                    </div>


                    <!-- ROLE SELECTION -->

                    <div class="mb-4">

                        <label class="form-label fw-semibold">
                            Assign System Role
                        </label>

                        <select
                            name="role"
                            class="form-select"
                            required>

                            <option value="">
                                Choose system role
                            </option>

                            <option
                                value="Admin"
                                <?= $selectedRole === 'Admin' ? 'selected' : '' ?>>

                                Administrator

                            </option>

                            <option
                                value="Clinician"
                                <?= $selectedRole === 'Clinician' ? 'selected' : '' ?>>

                                Clinician

                            </option>

                            <option
                                value="Analyst"
                                <?= $selectedRole === 'Analyst' ? 'selected' : '' ?>>

                                Analyst

                            </option>

                        </select>

                    </div>


                    <!-- ACCOUNT INFORMATION -->

                    <div class="alert alert-info">

                        <strong>Automatic Account Generation</strong>

                        <ul class="mb-0 mt-2">

                            <li>
                                Username will be generated from the staff number.
                            </li>

                            <li>
                                A temporary password will be generated automatically.
                            </li>

                            <li>
                                The password will be securely hashed before storage.
                            </li>

                            <li>
                                The new account will be activated automatically.
                            </li>

                        </ul>

                    </div>


                    <!-- FORM BUTTONS -->

                    <button
                        type="submit"
                        class="btn btn-primary">

                        Create User Account

                    </button>

                    <a
                        href="users.php"
                        class="btn btn-secondary">

                        Cancel

                    </a>

                </form>

            <?php else: ?>

                <div class="alert alert-info mb-0">

                    <h5>No Available Staff Members</h5>

                    There are currently no active staff members without
                    user accounts.

                    <p class="mt-2 mb-0">
                        Please register another staff member first.
                    </p>

                </div>

            <?php endif; ?>

        </div>

    </div>

</div>

</body>
</html>
