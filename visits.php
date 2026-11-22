<?php
session_start();

require_once __DIR__ . '/config/database.php';

if (
    !isset($_SESSION['user_id']) ||
    ($_SESSION['role'] ?? '') !== 'Admin'
) {
    header("Location: login.php");
    exit;
}

function e($value)
{
    return htmlspecialchars((string)($value ?? ''), ENT_QUOTES, 'UTF-8');
}

$search = trim($_GET['search'] ?? '');

$sql = "
    SELECT
        v.visit_id,
        v.arrival_time,
        v.visit_status,
        v.chief_complaint,
        p.patient_number,
        p.first_name,
        p.last_name,
        d.department_name,
        t.level_name,
        t.priority_number,
        s.first_name AS staff_first_name,
        s.last_name AS staff_last_name
    FROM visits v
    INNER JOIN patients p ON v.patient_id = p.patient_id
    INNER JOIN departments d ON v.department_id = d.department_id
    INNER JOIN triage_levels t ON v.triage_level_id = t.triage_level_id
    LEFT JOIN staff s ON v.assigned_staff_id = s.staff_id
";

$params = [];

if ($search !== '') {
    $sql .= "
        WHERE (
            p.patient_number LIKE :patient_number
            OR p.first_name LIKE :first_name
            OR p.last_name LIKE :last_name
            OR d.department_name LIKE :department_name
            OR v.visit_status LIKE :visit_status
        )
    ";

    $searchValue = "%{$search}%";

    $params = [
        'patient_number' => $searchValue,
        'first_name' => $searchValue,
        'last_name' => $searchValue,
        'department_name' => $searchValue,
        'visit_status' => $searchValue
    ];
}

$sql .= " ORDER BY v.arrival_time DESC";

$stmt = $conn->prepare($sql);
$stmt->execute($params);
$visits = $stmt->fetchAll(PDO::FETCH_ASSOC);
?>

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Emergency Visits | RMRTH</title>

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

        <div class="d-flex justify-content-between align-items-center mb-4 flex-wrap gap-3">

            <div>
                <h2>Emergency Department Visits</h2>
                <p class="text-muted">
                    Monitor and manage registered emergency visits.
                </p>
            </div>

            <a href="add_visit.php" class="btn btn-primary">
                + Register New Visit
            </a>

        </div>

        <?php if (isset($_GET['added'])): ?>
            <div class="alert alert-success">
                Emergency visit registered successfully.
            </div>
        <?php endif; ?>

        <?php if (isset($_GET['updated'])): ?>
            <div class="alert alert-success">
                Emergency visit updated successfully.
            </div>
        <?php endif; ?>

        <?php if (isset($_GET['deleted'])): ?>
            <div class="alert alert-success">
                Emergency visit deleted successfully.
            </div>
        <?php endif; ?>

        <?php if (isset($_GET['error'])): ?>
            <div class="alert alert-danger">
                The requested action could not be completed.
            </div>
        <?php endif; ?>

        <div class="card shadow-sm">

            <div class="card-body">

                <form method="GET" class="row g-2 mb-4">

                    <div class="col-md-9">
                        <input
                            type="text"
                            name="search"
                            class="form-control"
                            placeholder="Search patient, department or status..."
                            value="<?= e($search) ?>"
                        >
                    </div>

                    <div class="col-md-3">
                        <button type="submit" class="btn btn-primary w-100">
                            Search Visits
                        </button>
                    </div>

                </form>

                <div class="table-responsive">

                    <table class="table table-bordered table-hover align-middle">

                        <thead class="table-dark">

                            <tr>
                                <th>Visit ID</th>
                                <th>Patient</th>
                                <th>Department</th>
                                <th>Triage Level</th>
                                <th>Arrival Time</th>
                                <th>Assigned Staff</th>
                                <th>Status</th>
                                <th style="min-width: 210px;">Actions</th>
                            </tr>

                        </thead>

                        <tbody>

                            <?php if (count($visits) > 0): ?>

                                <?php foreach ($visits as $visit): ?>

                                    <tr>

                                        <td><?= (int)$visit['visit_id'] ?></td>

                                        <td>
                                            <strong><?= e($visit['patient_number']) ?></strong>
                                            <br>
                                            <?= e($visit['first_name'] . ' ' . $visit['last_name']) ?>
                                        </td>

                                        <td><?= e($visit['department_name']) ?></td>

                                        <td>
                                            <?= e($visit['level_name']) ?>
                                            <br>
                                            <small class="text-muted">
                                                Priority <?= e($visit['priority_number']) ?>
                                            </small>
                                        </td>

                                        <td>
                                            <?php
                                            $timestamp = strtotime($visit['arrival_time']);
                                            echo $timestamp
                                                ? e(date('d M Y, h:i A', $timestamp))
                                                : e($visit['arrival_time']);
                                            ?>
                                        </td>

                                        <td>
                                            <?php if ($visit['staff_first_name']): ?>
                                                <?= e(
                                                    $visit['staff_first_name'] . ' ' .
                                                    $visit['staff_last_name']
                                                ) ?>
                                            <?php else: ?>
                                                <span class="text-muted">Not assigned</span>
                                            <?php endif; ?>
                                        </td>

                                        <td>
                                            <?php
                                            $statusClass = 'secondary';

                                            if ($visit['visit_status'] === 'Waiting') {
                                                $statusClass = 'warning';
                                            } elseif ($visit['visit_status'] === 'In Progress') {
                                                $statusClass = 'primary';
                                            } elseif ($visit['visit_status'] === 'Completed') {
                                                $statusClass = 'success';
                                            } elseif ($visit['visit_status'] === 'Cancelled') {
                                                $statusClass = 'danger';
                                            }
                                            ?>

                                            <span class="badge bg-<?= e($statusClass) ?>">
                                                <?= e($visit['visit_status']) ?>
                                            </span>
                                        </td>

                                        <td>
                                            <div class="d-flex gap-1 flex-wrap">

                                                <a
                                                    href="view_visit.php?id=<?= (int)$visit['visit_id'] ?>"
                                                    class="btn btn-sm btn-info text-white"
                                                >
                                                    View
                                                </a>

                                                <a
                                                    href="edit_visit.php?id=<?= (int)$visit['visit_id'] ?>"
                                                    class="btn btn-sm btn-warning"
                                                >
                                                    Edit
                                                </a>

                                                <a
                                                    href="delete_visit.php?id=<?= (int)$visit['visit_id'] ?>"
                                                    class="btn btn-sm btn-danger"
                                                    onclick="return confirm('Are you sure you want to delete this emergency visit? This action may affect related waiting-time records.');"
                                                >
                                                    Delete
                                                </a>

                                            </div>
                                        </td>

                                    </tr>

                                <?php endforeach; ?>

                            <?php else: ?>

                                <tr>
                                    <td colspan="8" class="text-center text-muted">
                                        No emergency visits found.
                                    </td>
                                </tr>

                            <?php endif; ?>

                        </tbody>

                    </table>

                </div>

                <p class="text-muted mb-0">
                    Total visits displayed: <?= count($visits) ?>
                </p>

            </div>

        </div>

    </div>

</div>

</body>
</html>
