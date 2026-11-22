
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
// 2. SECURITY AND INITIAL VARIABLES
// =====================================

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

$errorMessage = '';
$successMessage = $_SESSION['user_management_message'] ?? '';
unset($_SESSION['user_management_message']);

$generatedCredentials = $_SESSION['generated_credentials'] ?? null;
unset($_SESSION['generated_credentials']);

$allowedRoles = ['Admin', 'Clinician', 'Analyst'];

function e($value) {
    return htmlspecialchars((string)($value ?? ''), ENT_QUOTES, 'UTF-8');
}

// =====================================
// 3. PROCESS USER MANAGEMENT ACTIONS
// =====================================

if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $postedToken = $_POST['csrf_token'] ?? '';

    if (!hash_equals($_SESSION['csrf_token'], $postedToken)) {

        $errorMessage = "Invalid security token. Please refresh the page and try again.";

    } else {

        $action = $_POST['action'] ?? '';
        $targetUserId = filter_input(INPUT_POST, 'user_id', FILTER_VALIDATE_INT);

        if (!$targetUserId || $targetUserId <= 0) {

            $errorMessage = "Invalid user account selected.";

        } elseif ((string)$targetUserId === (string)$_SESSION['user_id']) {

            $errorMessage = "You cannot modify your own administrator account here.";

        } else {

            try {

                // Confirm that the target account exists.
                $check = $conn->prepare("
                    SELECT user_id, username, account_status
                    FROM users
                    WHERE user_id = :user_id
                    LIMIT 1
                ");

                $check->execute([
                    ':user_id' => $targetUserId
                ]);

                $targetUser = $check->fetch(PDO::FETCH_ASSOC);

                if (!$targetUser) {

                    $errorMessage = "The selected user account does not exist.";

                } else {

                    // ---------------------------------
                    // CHANGE USER ROLE
                    // ---------------------------------

                    if ($action === 'change_role') {

                        $newRole = trim($_POST['role'] ?? '');

                        if (!in_array($newRole, $allowedRoles, true)) {

                            $errorMessage = "Please select a valid system role.";

                        } else {

                            $update = $conn->prepare("
                                UPDATE users
                                SET role = :role
                                WHERE user_id = :user_id
                            ");

                            $update->execute([
                                ':role' => $newRole,
                                ':user_id' => $targetUserId
                            ]);

                            $_SESSION['user_management_message'] =
                                "User role updated successfully.";
                        }

                    // ---------------------------------
                    // ACTIVATE ACCOUNT
                    // ---------------------------------

                    } elseif ($action === 'activate') {

                        $update = $conn->prepare("
                            UPDATE users
                            SET account_status = 'Active'
                            WHERE user_id = :user_id
                        ");

                        $update->execute([
                            ':user_id' => $targetUserId
                        ]);

                        $_SESSION['user_management_message'] =
                            "User account activated successfully.";

                    // ---------------------------------
                    // DEACTIVATE ACCOUNT
                    // ---------------------------------

                    } elseif ($action === 'deactivate') {

                        $update = $conn->prepare("
                            UPDATE users
                            SET account_status = 'Inactive'
                            WHERE user_id = :user_id
                        ");

                        $update->execute([
                            ':user_id' => $targetUserId
                        ]);

                        $_SESSION['user_management_message'] =
                            "User account deactivated successfully.";

                    // ---------------------------------
                    // RESET USER PASSWORD
                    // ---------------------------------

                    } elseif ($action === 'reset_password') {

                        $temporaryPassword = bin2hex(random_bytes(6));

                        $passwordHash = password_hash(
                            $temporaryPassword,
                            PASSWORD_DEFAULT
                        );

                        $update = $conn->prepare("
                            UPDATE users
                            SET password_hash = :password_hash
                            WHERE user_id = :user_id
                        ");

                        $update->execute([
                            ':password_hash' => $passwordHash,
                            ':user_id' => $targetUserId
                        ]);

                        // Display the temporary password only once.
                        $_SESSION['generated_credentials'] = [
                            'username' => $targetUser['username'],
                            'password' => $temporaryPassword
                        ];

                        $_SESSION['user_management_message'] =
                            "Password reset successfully. Save the temporary credentials below.";

                    } else {

                        $errorMessage = "Invalid user management action.";
                    }

                    // Redirect after a successful action.
                    if ($errorMessage === '') {

                        header("Location: users.php" . (
                            !empty($_GET['search'])
                                ? '?search=' . urlencode($_GET['search'])
                                : ''
                        ));

                        exit;
                    }
                }

            } catch (PDOException $e) {

                error_log("RMRTH User Management Action Error: " . $e->getMessage());

                $errorMessage = "Unable to complete the requested action. Please check your database.";
            }
        }
    }
}

// =====================================
// 4. SEARCH FUNCTIONALITY
// =====================================

$search = trim($_GET['search'] ?? '');

$users = [];
$totalUsers = 0;

try {

    // =====================================
    // 5. FETCH REGISTERED USERS
    // =====================================

    $sql = "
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
            s.job_title

        FROM users u

        LEFT JOIN staff s
            ON u.staff_id = s.staff_id
    ";

    $params = [];

    if ($search !== '') {

        $sql .= "
            WHERE
                u.username LIKE :username_search
                OR u.role LIKE :role_search
                OR s.staff_number LIKE :staff_search
                OR s.first_name LIKE :first_name_search
                OR s.last_name LIKE :last_name_search
        ";

        $searchTerm = '%' . $search . '%';

        $params = [
            ':username_search' => $searchTerm,
            ':role_search' => $searchTerm,
            ':staff_search' => $searchTerm,
            ':first_name_search' => $searchTerm,
            ':last_name_search' => $searchTerm
        ];
    }

    $sql .= " ORDER BY u.user_id DESC";

    $stmt = $conn->prepare($sql);
    $stmt->execute($params);

    $users = $stmt->fetchAll(PDO::FETCH_ASSOC);

    $totalUsers = count($users);

} catch (PDOException $e) {

    error_log("RMRTH User Management Error: " . $e->getMessage());

    $errorMessage = "Unable to load system users. Please check your database.";
}

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>User Management | RMRTH Waiting Time System</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link rel="stylesheet" href="assets/css/style.css">

    <style>
        .credentials-box {
            border-left: 5px solid #198754;
            border-radius: 8px;
        }

        .credential-value {
            background: #f1f3f5;
            padding: 10px;
            border-radius: 6px;
            font-weight: 600;
            word-break: break-word;
        }

        .action-form {
            min-width: 130px;
        }

        .table td {
            vertical-align: middle;
        }
    </style>

</head>

<body>

<?php include 'includes/admin_sidebar.php'; ?>

<div class="main-content">

    <!-- PAGE HEADER -->

    <div class="d-flex justify-content-between align-items-center flex-wrap mb-4">

        <div>

            <h2 class="fw-bold">User Management</h2>

            <p class="text-muted">
                Manage registered system accounts and staff access.
            </p>

        </div>

        <a href="add_user.php" class="btn btn-primary">
            + Create User Account
        </a>

    </div>

    <!-- SUCCESS MESSAGE -->

    <?php if ($successMessage !== ''): ?>

        <div class="alert alert-success">
            <?= e($successMessage) ?>
        </div>

    <?php endif; ?>

    <!-- ERROR MESSAGE -->

    <?php if ($errorMessage !== ''): ?>

        <div class="alert alert-danger">
            <?= e($errorMessage) ?>
        </div>

    <?php endif; ?>

    <!-- RESET PASSWORD CREDENTIALS -->

    <?php if ($generatedCredentials): ?>

        <div class="card shadow-sm credentials-box mb-4">

            <div class="card-body p-4">

                <h5 class="text-success fw-bold">
                    Temporary Password Generated
                </h5>

                <p>
                    Save these credentials and provide them securely
                    to the staff member.
                </p>

                <div class="mb-3">

                    <label class="form-label fw-bold">
                        Username
                    </label>

                    <div class="credential-value">
                        <?= e($generatedCredentials['username']) ?>
                    </div>

                </div>

                <div class="mb-3">

                    <label class="form-label fw-bold">
                        Temporary Password
                    </label>

                    <div class="credential-value">
                        <?= e($generatedCredentials['password']) ?>
                    </div>

                </div>

                <div class="alert alert-warning">
                    Keep these credentials confidential. The temporary
                    password should be changed by the user after receiving it.
                </div>

                <button
                    type="button"
                    class="btn btn-success"
                    onclick="window.print()"
                >
                    Print Credentials
                </button>

            </div>

        </div>

    <?php endif; ?>

    <!-- USER STATISTICS -->

    <div class="row g-3 mb-4">

        <div class="col-md-4">

            <div class="card shadow-sm h-100">

                <div class="card-body">

                    <p class="text-muted mb-1">
                        <?= $search !== '' ? 'Users Found' : 'Total Registered Users' ?>
                    </p>

                    <h3 class="fw-bold">
                        <?= $totalUsers ?>
                    </h3>

                    <small class="text-muted">
                        System accounts
                    </small>

                </div>

            </div>

        </div>

    </div>

    <!-- SEARCH USERS -->

    <div class="card shadow-sm mb-4">

        <div class="card-body">

            <form method="GET" action="users.php" class="row g-2">

                <div class="col-md-10">

                    <input
                        type="text"
                        name="search"
                        class="form-control"
                        placeholder="Search username, role, staff number or name..."
                        value="<?= e($search) ?>"
                    >

                </div>

                <div class="col-md-2 d-grid">

                    <button type="submit" class="btn btn-dark">
                        Search
                    </button>

                </div>

            </form>

            <?php if ($search !== ''): ?>

                <div class="mt-3">

                    <a href="users.php" class="text-decoration-none">
                        Clear Search
                    </a>

                </div>

            <?php endif; ?>

        </div>

    </div>

    <!-- REGISTERED USERS TABLE -->

    <div class="card shadow-sm mb-4">

        <div class="card-header bg-white py-3">

            <strong>Registered System Users</strong>

        </div>

        <div class="card-body p-0">

            <div class="table-responsive">

                <table class="table table-hover align-middle mb-0">

                    <thead class="table-light">

                        <tr>

                            <th>User ID</th>
                            <th>Username</th>
                            <th>Staff Member</th>
                            <th>Role</th>
                            <th>Account Status</th>
                            <th>Date Created</th>
                            <th>Management Actions</th>

                        </tr>

                    </thead>

                    <tbody>

                    <?php if (!empty($users)): ?>

                        <?php foreach ($users as $user): ?>

                            <?php
                                $status = strtolower(
                                    trim($user['account_status'] ?? '')
                                );

                                $statusClass = $status === 'active'
                                    ? 'success'
                                    : ($status === 'inactive'
                                        ? 'secondary'
                                        : 'warning');

                                $isCurrentUser =
                                    (string)$user['user_id'] ===
                                    (string)$_SESSION['user_id'];
                            ?>

                            <tr>

                                <!-- USER ID -->

                                <td>
                                    <?= (int)$user['user_id'] ?>
                                </td>

                                <!-- USERNAME -->

                                <td>
                                    <strong>
                                        <?= e($user['username']) ?>
                                    </strong>
                                </td>

                                <!-- STAFF INFORMATION -->

                                <td>

                                    <?php if (!empty($user['staff_id'])): ?>

                                        <?= e(
                                            trim(
                                                ($user['first_name'] ?? '') . ' ' .
                                                ($user['last_name'] ?? '')
                                            )
                                        ) ?>

                                        <br>

                                        <small class="text-muted">
                                            <?= e($user['staff_number']) ?>
                                        </small>

                                        <?php if (!empty($user['job_title'])): ?>

                                            <br>

                                            <small class="text-muted">
                                                <?= e($user['job_title']) ?>
                                            </small>

                                        <?php endif; ?>

                                    <?php else: ?>

                                        <span class="text-muted">
                                            Not linked
                                        </span>

                                    <?php endif; ?>

                                </td>

                                <!-- USER ROLE -->

                                <td>

                                    <span class="badge bg-primary">
                                        <?= e($user['role']) ?>
                                    </span>

                                </td>

                                <!-- ACCOUNT STATUS -->

                                <td>

                                    <span class="badge bg-<?= e($statusClass) ?>">
                                        <?= e($user['account_status'] ?: 'Unknown') ?>
                                    </span>

                                </td>

                                <!-- DATE CREATED -->

                                <td>

                                    <?php if (!empty($user['created_at'])): ?>

                                        <?= e(
                                            date(
                                                'd M Y, H:i',
                                                strtotime($user['created_at'])
                                            )
                                        ) ?>

                                    <?php else: ?>

                                        <span class="text-muted">
                                            Not available
                                        </span>

                                    <?php endif; ?>

                                </td>

                                <!-- MANAGEMENT ACTIONS -->

                                <td>

                                    <?php if ($isCurrentUser): ?>

                                        <span class="badge bg-info text-dark">
                                            Current Account
                                        </span>

                                    <?php else: ?>

                                        <div class="d-flex flex-column gap-2">

                                            <!-- CHANGE ROLE -->

                                            <form
                                                method="POST"
                                                action="users.php<?= $search !== '' ? '?search=' . urlencode($search) : '' ?>"
                                                class="action-form"
                                            >

                                                <input
                                                    type="hidden"
                                                    name="csrf_token"
                                                    value="<?= e($_SESSION['csrf_token']) ?>"
                                                >

                                                <input
                                                    type="hidden"
                                                    name="user_id"
                                                    value="<?= (int)$user['user_id'] ?>"
                                                >

                                                <input
                                                    type="hidden"
                                                    name="action"
                                                    value="change_role"
                                                >

                                                <div class="input-group input-group-sm">

                                                    <select
                                                        name="role"
                                                        class="form-select"
                                                        required
                                                    >

                                                        <?php foreach ($allowedRoles as $role): ?>

                                                            <option
                                                                value="<?= e($role) ?>"
                                                                <?= $user['role'] === $role ? 'selected' : '' ?>
                                                            >
                                                                <?= e($role) ?>
                                                            </option>

                                                        <?php endforeach; ?>

                                                    </select>

                                                    <button
                                                        type="submit"
                                                        class="btn btn-outline-primary"
                                                    >
                                                        Save
                                                    </button>

                                                </div>

                                            </form>

                                            <!-- ACTIVATE / DEACTIVATE -->

                                            <?php if ($status === 'active'): ?>

                                                <form
                                                    method="POST"
                                                    action="users.php<?= $search !== '' ? '?search=' . urlencode($search) : '' ?>"
                                                    onsubmit="return confirm('Are you sure you want to deactivate this account?');"
                                                >

                                                    <input
                                                        type="hidden"
                                                        name="csrf_token"
                                                        value="<?= e($_SESSION['csrf_token']) ?>"
                                                    >

                                                    <input
                                                        type="hidden"
                                                        name="user_id"
                                                        value="<?= (int)$user['user_id'] ?>"
                                                    >

                                                    <input
                                                        type="hidden"
                                                        name="action"
                                                        value="deactivate"
                                                    >

                                                    <button
                                                        type="submit"
                                                        class="btn btn-sm btn-outline-danger w-100"
                                                    >
                                                        Deactivate Account
                                                    </button>

                                                </form>

                                            <?php else: ?>

                                                <form
                                                    method="POST"
                                                    action="users.php<?= $search !== '' ? '?search=' . urlencode($search) : '' ?>"
                                                    onsubmit="return confirm('Are you sure you want to activate this account?');"
                                                >

                                                    <input
                                                        type="hidden"
                                                        name="csrf_token"
                                                        value="<?= e($_SESSION['csrf_token']) ?>"
                                                    >

                                                    <input
                                                        type="hidden"
                                                        name="user_id"
                                                        value="<?= (int)$user['user_id'] ?>"
                                                    >

                                                    <input
                                                        type="hidden"
                                                        name="action"
                                                        value="activate"
                                                    >

                                                    <button
                                                        type="submit"
                                                        class="btn btn-sm btn-outline-success w-100"
                                                    >
                                                        Activate Account
                                                    </button>

                                                </form>

                                            <?php endif; ?>

                                            <!-- RESET PASSWORD -->

                                            <form
                                                method="POST"
                                                action="users.php<?= $search !== '' ? '?search=' . urlencode($search) : '' ?>"
                                                onsubmit="return confirm('Are you sure you want to reset this user password?');"
                                            >

                                                <input
                                                    type="hidden"
                                                    name="csrf_token"
                                                    value="<?= e($_SESSION['csrf_token']) ?>"
                                                >

                                                <input
                                                    type="hidden"
                                                    name="user_id"
                                                    value="<?= (int)$user['user_id'] ?>"
                                                >

                                                <input
                                                    type="hidden"
                                                    name="action"
                                                    value="reset_password"
                                                >

                                                <button
                                                    type="submit"
                                                    class="btn btn-sm btn-outline-warning w-100"
                                                >
                                                    Reset Password
                                                </button>

                                            </form>

                                        </div>

                                    <?php endif; ?>

                                </td>

                            </tr>

                        <?php endforeach; ?>

                    <?php else: ?>

                        <tr>

                            <td colspan="7" class="text-center py-5">

                                <h6 class="text-muted">
                                    No users found.
                                </h6>

                                <p class="text-muted mb-0">
                                    Try another search or create a new user account.
                                </p>

                            </td>

                        </tr>

                    <?php endif; ?>

                    </tbody>

                </table>

            </div>

        </div>

    </div>

    <!-- INFORMATION -->

    <div class="alert alert-info">

        <strong>Information:</strong>

        This page allows administrators to manage registered system
        accounts, update user roles, activate or deactivate accounts,
        and reset passwords.

        Administrators cannot modify their own account using these actions.

    </div>

</div>

</body>
</html>
