<?php

session_start();

require_once __DIR__ . '/config/database.php';

$error = '';



if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $username = trim($_POST['username'] ?? '');
    $password = $_POST['password'] ?? '';

    if ($username === '' || $password === '') {

        $error = "Please enter your username and password.";

    } else {

        try {

            $sql = "
                SELECT
                    user_id,
                    staff_id,
                    username,
                    password_hash,
                    role,
                    account_status
                FROM users
                WHERE username = :username
                LIMIT 1
            ";

            $stmt = $conn->prepare($sql);

            $stmt->execute([
                ':username' => $username
            ]);

            $user = $stmt->fetch(PDO::FETCH_ASSOC);

            if (
                $user &&
                $user['account_status'] === 'Active' &&
                password_verify($password, $user['password_hash'])
            ) {

                // Prevent session fixation.
                session_regenerate_id(true);

                // Store authenticated user information.
                $_SESSION['user_id'] = $user['user_id'];
                $_SESSION['staff_id'] = $user['staff_id'];
                $_SESSION['username'] = $user['username'];
                $_SESSION['role'] = $user['role'];

                // Redirect users according to their roles.
                switch ($user['role']) {

                    case 'Admin':

                        header("Location: dashboard.php");
                        exit;

                    case 'Clinician':

                        header("Location: clinician/dashboard.php");
                        exit;

                    case 'Analyst':

                        header("Location: analyst/dashboard.php");
                        exit;

                    default:

                        session_unset();
                        session_destroy();

                        $error = "Your account has an invalid system role.";
                        break;
                }

            } else {

                $error = "Invalid username or password.";
            }

        } catch (PDOException $e) {

            error_log("Login error: " . $e->getMessage());

            $error = "Unable to process your login. Please try again.";
        }
    }
}

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta
        name="viewport"
        content="width=device-width, initial-scale=1.0"
    >

    <title>Login | RMRTH Waiting Time System</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <style>

        body {
            background: #eef2f7;
            font-family: Arial, sans-serif;
        }

        .login-container {
            max-width: 420px;
            margin: 100px auto;
            background: white;
            padding: 35px;
            border-radius: 12px;
            box-shadow: 0 5px 20px rgba(0,0,0,0.08);
        }

        .login-title {
            color: #12345a;
            font-weight: bold;
        }

        .btn-login {
            background: #12345a;
            color: white;
            border: none;
        }

        .btn-login:hover {
            background: #0b243f;
            color: white;
        }

        .forgot-password {
            display: block;
            text-align: right;
            margin-top: -5px;
            margin-bottom: 20px;
            color: #12345a;
            text-decoration: none;
            font-size: 14px;
        }

        .forgot-password:hover {
            text-decoration: underline;
            color: #0b243f;
        }

    </style>

</head>

<body>

<div class="login-container">

    <h3 class="text-center login-title">
        RMRTH
    </h3>

    <p class="text-center text-muted">
        Emergency Department Waiting Time System
    </p>

    <hr>

    <?php if ($error !== ''): ?>

        <div class="alert alert-danger">
            <?= htmlspecialchars(
                $error,
                ENT_QUOTES,
                'UTF-8'
            ) ?>
        </div>

    <?php endif; ?>

    <form method="POST" action="login.php">

        <div class="mb-3">

            <label class="form-label">
                Username
            </label>

            <input
                type="text"
                name="username"
                class="form-control"
                placeholder="Enter your username"
                autocomplete="username"
                required
            >

        </div>

        <div class="mb-3">

            <label class="form-label">
                Password
            </label>

            <input
                type="password"
                name="password"
                class="form-control"
                placeholder="Enter your password"
                autocomplete="current-password"
                required
            >

        </div>

        <!-- Forgot Password Link -->

        <a
            href="./forgot_password.php"
            class="forgot-password"
        >
            Forgot Password?
        </a>

        <button
            type="submit"
            class="btn btn-login w-100"
        >
            Login
        </button>

    </form>

    <p class="text-center text-muted mt-4 mb-0">
        RMRTH Waiting Time Monitoring System
    </p>

</div>

</body>

</html>
