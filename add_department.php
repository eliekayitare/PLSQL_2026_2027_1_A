
<?php
session_start();

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Admin') {
    header("Location: login.php");
    exit;
}

require_once 'config/database.php';

$error = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $department_name = trim($_POST['department_name'] ?? '');
    $description = trim($_POST['description'] ?? '');

    if ($department_name === '') {
        $error = "Department name is required.";
    } else {

        $check = $conn->prepare(
            "SELECT department_id FROM departments
             WHERE department_name = :name"
        );

        $check->execute([':name' => $department_name]);

        if ($check->fetch()) {
            $error = "This department already exists.";
        } else {

            $stmt = $conn->prepare(
                "INSERT INTO departments
                (department_name, description)
                VALUES (:name, :description)"
            );

            $stmt->execute([
                ':name' => $department_name,
                ':description' => $description !== '' ? $description : null
            ]);

            header("Location: departments.php?added=1");
            exit;
        }
    }
}
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Add Department | RMRTH Waiting Time System</title>

    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
          rel="stylesheet">
    <link rel="stylesheet" href="assets/css/style.css">
</head>

<body>

<?php include 'includes/admin_sidebar.php'; ?>

<div class="main-content">

    <div class="mb-4">
        <h2 class="fw-bold">Add New Department</h2>
        <p class="text-muted">Register a department in the system.</p>
    </div>

    <div class="card shadow-sm">
        <div class="card-body p-4">

            <?php if ($error !== ''): ?>
                <div class="alert alert-danger">
                    <?= htmlspecialchars($error) ?>
                </div>
            <?php endif; ?>

            <form method="POST">

                <div class="mb-3">
                    <label class="form-label">Department Name</label>
                    <input type="text"
                           name="department_name"
                           class="form-control"
                           maxlength="100"
                           required
                           value="<?= htmlspecialchars($_POST['department_name'] ?? '') ?>">
                </div>

                <div class="mb-3">
                    <label class="form-label">Description</label>
                    <textarea name="description"
                              class="form-control"
                              rows="4"><?= htmlspecialchars($_POST['description'] ?? '') ?></textarea>
                </div>

                <button type="submit" class="btn btn-primary">
                    Save Department
                </button>

                <a href="departments.php" class="btn btn-secondary">
                    Cancel
                </a>

            </form>

        </div>
    </div>

</div>

</body>
</html>
