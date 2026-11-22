<?php
session_start();

require_once __DIR__ . '/config/database.php';

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Admin') {
    header("Location: login.php");
    exit;
}

$search = trim($_GET['search'] ?? '');

$sql = "
    SELECT
        staff_id,
        staff_number,
        first_name,
        last_name,
        job_title,
        phone_number,
        email,
        employment_status,
        created_at
    FROM staff
";

$params = [];

if ($search !== '') {

    $sql .= "
        WHERE staff_number LIKE :search
        OR first_name LIKE :search
        OR last_name LIKE :search
        OR job_title LIKE :search
        OR email LIKE :search
    ";

    $params[':search'] = "%$search%";
}

$sql .= " ORDER BY first_name ASC, last_name ASC";

$stmt = $conn->prepare($sql);
$stmt->execute($params);

$staffMembers = $stmt->fetchAll(PDO::FETCH_ASSOC);

// Staff statistics
$totalStaff = (int)$conn->query("
    SELECT COUNT(*) FROM staff
")->fetchColumn();

$activeStaff = (int)$conn->query("
    SELECT COUNT(*)
    FROM staff
    WHERE employment_status = 'Active'
")->fetchColumn();

$inactiveStaff = (int)$conn->query("
    SELECT COUNT(*)
    FROM staff
    WHERE employment_status = 'Inactive'
")->fetchColumn();

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Staff Management | RMRTH</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link rel="stylesheet" href="assets/css/style.css">

</head>

<body>

<?php include __DIR__ . '/includes/admin_sidebar.php'; ?>

<div class="main-content">

    <div class="container-fluid">

        <!-- Page Header -->
        <div class="d-flex justify-content-between align-items-center mb-4 flex-wrap gap-3">

            <div>

                <h2>Staff Management</h2>

                <p class="text-muted mb-0">
                    Manage healthcare and administrative staff members.
                </p>

            </div>

            <a href="add_staff.php" class="btn btn-primary">
                + Register Staff
            </a>

        </div>

        <!-- Statistics -->
        <div class="row g-3 mb-4">

            <div class="col-md-4">

                <div class="card shadow-sm border-0">

                    <div class="card-body">

                        <h6 class="text-muted">
                            Total Staff
                        </h6>

                        <h3>
                            <?= $totalStaff ?>
                        </h3>

                    </div>

                </div>

            </div>

            <div class="col-md-4">

                <div class="card shadow-sm border-0">

                    <div class="card-body">

                        <h6 class="text-muted">
                            Active Staff
                        </h6>

                        <h3 class="text-success">
                            <?= $activeStaff ?>
                        </h3>

                    </div>

                </div>

            </div>

            <div class="col-md-4">

                <div class="card shadow-sm border-0">

                    <div class="card-body">

                        <h6 class="text-muted">
                            Inactive Staff
                        </h6>

                        <h3 class="text-danger">
                            <?= $inactiveStaff ?>
                        </h3>

                    </div>

                </div>

            </div>

        </div>

        <!-- Success Message -->
        <?php if (isset($_GET['added'])): ?>

            <div class="alert alert-success alert-dismissible fade show">

                Staff member registered successfully.

                <button
                    type="button"
                    class="btn-close"
                    data-bs-dismiss="alert">
                </button>

            </div>

        <?php endif; ?>

        <!-- Staff Table -->
        <div class="card shadow-sm">

            <div class="card-body">

                <h5 class="mb-3">
                    Staff Directory
                </h5>

                <!-- Search -->
                <form method="GET" class="row g-2 mb-4">

                    <div class="col-md-9">

                        <input
                            type="text"
                            name="search"
                            class="form-control"
                            placeholder="Search staff number, name, job title or email..."
                            value="<?= htmlspecialchars($search) ?>"
                        >

                    </div>

                    <div class="col-md-3">

                        <button
                            type="submit"
                            class="btn btn-primary w-100">
                            Search
                        </button>

                    </div>

                </form>

                <!-- Table -->
                <div class="table-responsive">

                    <table class="table table-bordered table-hover align-middle">

                        <thead class="table-dark">

                            <tr>

                                <th>Staff Number</th>

                                <th>Name</th>

                                <th>Job Title</th>

                                <th>Phone</th>

                                <th>Email</th>

                                <th>Status</th>

                                <th>Registered</th>

                            </tr>

                        </thead>

                        <tbody>

                            <?php if (count($staffMembers) > 0): ?>

                                <?php foreach ($staffMembers as $member): ?>

                                    <tr>

                                        <td>

                                            <strong>
                                                <?= htmlspecialchars(
                                                    $member['staff_number']
                                                ) ?>
                                            </strong>

                                        </td>

                                        <td>

                                            <?= htmlspecialchars(
                                                $member['first_name'] . ' ' .
                                                $member['last_name']
                                            ) ?>

                                        </td>

                                        <td>

                                            <?= htmlspecialchars(
                                                $member['job_title']
                                            ) ?>

                                        </td>

                                        <td>

                                            <?= htmlspecialchars(
                                                $member['phone_number'] ?? ''
                                            ) ?>

                                        </td>

                                        <td>

                                            <?= htmlspecialchars(
                                                $member['email'] ?? ''
                                            ) ?>

                                        </td>

                                        <td>

                                            <?php

                                            $status = $member['employment_status'];

                                            $badgeClass =
                                                ($status === 'Active')
                                                ? 'success'
                                                : 'danger';

                                            ?>

                                            <span class="badge bg-<?= $badgeClass ?>">

                                                <?= htmlspecialchars($status) ?>

                                            </span>

                                        </td>

                                        <td>

                                            <?= htmlspecialchars(
                                                date(
                                                    'd M Y',
                                                    strtotime($member['created_at'])
                                                )
                                            ) ?>

                                        </td>

                                    </tr>

                                <?php endforeach; ?>

                            <?php else: ?>

                                <tr>

                                    <td
                                        colspan="7"
                                        class="text-center text-muted py-4">

                                        No staff members found.

                                    </td>

                                </tr>

                            <?php endif; ?>

                        </tbody>

                    </table>

                </div>

                <div class="d-flex justify-content-between align-items-center">

                    <p class="text-muted mb-0">

                        Staff displayed:
                        <?= count($staffMembers) ?>

                    </p>

                    <?php if ($search !== ''): ?>

                        <a
                            href="staff.php"
                            class="btn btn-outline-secondary btn-sm">

                            Clear Search

                        </a>

                    <?php endif; ?>

                </div>

            </div>

        </div>

    </div>

</div>

<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>

</body>

</html>