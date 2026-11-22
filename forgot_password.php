<?php
session_start();

require_once __DIR__ . '/config/database.php';

$error = '';
$success = '';
$username = '';

if (empty($_SESSION['csrf_token'])) {
    $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $username = trim($_POST['username'] ?? '');
    $newPassword = $_POST['new_password'] ?? '';
    $confirmPassword = $_POST['confirm_password'] ?? '';
    $csrfToken = $_POST['csrf_token'] ?? '';

    if (!hash_equals($_SESSION['csrf_token'], $csrfToken)) {

        $error = "Invalid request. Please refresh the page and try again.";

    } elseif ($username === '' || $newPassword === '' || $confirmPassword === '') {

        $error = "Please complete all fields.";

    } elseif ($newPassword !== $confirmPassword) {

        $error = "The passwords do not match.";

    } elseif (strlen($newPassword) < 8) {

        $error = "Password must contain at least 8 characters.";

    } else {

        try {

            // Check whether the username exists and the account is active.
            $stmt = $conn->prepare("
                SELECT user_id
                FROM users
                WHERE username = :username
                  AND account_status = 'Active'
                LIMIT 1
            ");

            $stmt->execute([
                ':username' => $username
            ]);

            $user = $stmt->fetch(PDO::FETCH_ASSOC);

            if (!$user) {

                $error = "Username not found or account is inactive.";

            } else {

                // Securely hash the new password.
                $passwordHash = password_hash(
                    $newPassword,
                    PASSWORD_DEFAULT
                );

                // Update the user's password.
                $update = $conn->prepare("
                    UPDATE users
                    SET password_hash = :password_hash
                    WHERE user_id = :user_id
                ");

                $update->execute([
                    ':password_hash' => $passwordHash,
                    ':user_id' => $user['user_id']
                ]);

                $success = "Your password has been reset successfully. You can now log in.";

                $username = '';

                // Generate a new CSRF token.
                $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
            }

        } catch (PDOException $e) {

            error_log("Password reset error: " . $e->getMessage());

            $error = "Something went wrong. Please try again.";
        }
    }
}
?>

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Forgot Password | RMRTH</title>

    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
          rel="stylesheet">

    <style>
        body {
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            background: #f3f6fa;
            font-family: Arial, sans-serif;
        }

        .reset-card {
            width: 100%;
            max-width: 430px;
            background: #fff;
            padding: 35px;
            border-radius: 12px;
            box-shadow: 0 5px 25px rgba(0, 0, 0, .08);
        }

        .reset-card h3 {
            color: #123b63;
            font-weight: 700;
        }

        .form-control {
            padding: 12px;
        }

        .btn-reset {
            background: #123b63;
            color: #fff;
            padding: 12px;
            font-weight: 600;
        }

        .btn-reset:hover {
            background: #0b2947;
            color: #fff;
        }
    </style>
</head>

<body>

<div class="reset-card">

    <h3 class="text-center mb-2">Reset Password</h3>

    <p class="text-center text-muted mb-4">
        Enter your username and choose a new password.
    </p>

    <?php if ($error): ?>
        <div class="alert alert-danger">
            <?= htmlspecialchars($error) ?>
        </div>
    <?php endif; ?>

    <?php if ($success): ?>
        <div class="alert alert-success">
            <?= htmlspecialchars($success) ?>
        </div>
    <?php endif; ?>

    <form method="POST" action="forgot_password.php">

        <input type="hidden"
               name="csrf_token"
               value="<?= htmlspecialchars($_SESSION['csrf_token']) ?>">

        <div class="mb-3">

            <label class="form-label">Username</label>

            <input type="text"
                   name="username"
                   class="form-control"
                   placeholder="Enter your username"
                   value="<?= htmlspecialchars($username) ?>"
                   required>

        </div>

        <div class="mb-3">

            <label class="form-label">New Password</label>

            <input type="password"
                   name="new_password"
                   class="form-control"
                   placeholder="Enter new password"
                   minlength="8"
                   required>

        </div>

        <div class="mb-4">

            <label class="form-label">Confirm New Password</label>

            <input type="password"
                   name="confirm_password"
                   class="form-control"
                   placeholder="Confirm new password"
                   minlength="8"
                   required>

        </div>

        <button type="submit" class="btn btn-reset w-100">
            Save New Password
        </button>

        <div class="text-center mt-3">

            <a href="login.php" class="text-decoration-none">
                Back to Login
            </a>

        </div>

    </form>

</div>

</body>
</html>
