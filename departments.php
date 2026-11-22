<?php
session_start();

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Admin') {
    header("Location: login.php");
    exit;
}

require_once 'config/database.php';

$search = trim($_GET['search'] ?? '');

$sql = "
    SELECT 
        department_id,
        department_name,
        description,
        created_at
    FROM departments
";

$params = [];

if ($search !== '') {
    $sql .= " WHERE department_name LIKE :search
              OR description LIKE :search";
    $params[':search'] = "%$search%";
}

$sql .= " ORDER BY department_name ASC";

$stmt = $conn->prepare($sql);
$stmt->execute($params);
$departments = $stmt->fetchAll(PDO::FETCH_ASSOC);
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Departments | RMRTH Waiting Time System</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link rel="stylesheet" href="assets/css/style.css">
</head>

<body>

<?php include 'includes/admin_sidebar.php'; ?>

<div class="main-content">

    <div class="d-flex justify-content-between align-items-center mb-4">
        <div>
            <h2 class="fw-bold mb-1">Departments Management</h2>
            <p class="text-muted mb-0">
                Manage hospital departments used in patient visits.
            </p>
        </div>

        <a href="add_department.php" class="btn btn-primary">
            + Add Department
        </a>
    </div>

    <?php if (isset($_GET['added'])): ?>
        <div class="alert alert-success">
            Department added successfully.
        </div>
    <?php endif; ?>

    <?php if (isset($_GET['deleted'])): ?>
        <div class="alert alert-success">
            Department deleted successfully.
        </div>
    <?php endif; ?>

    <!-- Search -->
    <div class="card shadow-sm mb-4">
        <div class="card-body">

            <form method="GET" class="row g-2">

                <div class="col-md-10">
                    <input
                        type="text"
                        name="search"
                        class="form-control"
                        placeholder="Search by department name or description..."
                        value="<?= htmlspecialchars($search) ?>"
                    >
                </div>

                <div class="col-md-2 d-grid">
                    <button type="submit" class="btn btn-dark">
                        Search
                    </button>
                </div>

            </form>

        </div>
    </div>

    <!-- Departments Table -->
    <div class="card shadow-sm">

        <div class="card-header bg-white">
            <strong>Department List</strong>
        </div>

        <div class="card-body p-0">

            <div class="table-responsive">

                <table class="table table-hover align-middle mb-0">

                    <thead class="table-light">
                        <tr>
                            <th>#</th>
                            <th>Department Name</th>
                            <th>Description</th>
                            <th>Created</th>
                        </tr>
                    </thead>

                    <tbody>

                    <?php if (count($departments) > 0): ?>

                        <?php foreach ($departments as $department): ?>

                            <tr>

                                <td>
                                    <?= (int)$department['department_id'] ?>
                                </td>

                                <td>
                                    <strong>
                                        <?= htmlspecialchars($department['department_name']) ?>
                                    </strong>
                                </td>

                                <td>
                                    <?= htmlspecialchars(
                                        $department['description'] ?: 'No description'
                                    ) ?>
                                </td>

                                <td>
                                    <?= htmlspecialchars($department['created_at']) ?>
                                </td>

                            </tr>

                        <?php endforeach; ?>

                    <?php else: ?>

                        <tr>
                            <td colspan="4" class="text-center py-4 text-muted">
                                No departments found.
                            </td>
                        </tr>

                    <?php endif; ?>

                    </tbody>

                </table>

            </div>

        </div>

    </div>

</div>

</body>
</html>