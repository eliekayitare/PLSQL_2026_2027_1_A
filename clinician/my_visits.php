
<?php
session_start();

require_once __DIR__ . '/../config/database.php';

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Clinician') {
    header("Location: ../login.php");
    exit;
}

$userId = (int) $_SESSION['user_id'];

// Find the staff record linked to this clinician account.
$staffStmt = $conn->prepare("
    SELECT staff_id
    FROM staff
    WHERE staff_id = (
        SELECT staff_id
        FROM users
        WHERE user_id = :user_id
        LIMIT 1
    )
    LIMIT 1
");
$staffStmt->execute(['user_id' => $userId]);
$staff = $staffStmt->fetch(PDO::FETCH_ASSOC);

$staffId = $staff ? (int) $staff['staff_id'] : 0;

$search = trim($_GET['search'] ?? '');
$status = trim($_GET['status'] ?? '');

$visits = [];

if ($staffId > 0) {
    $sql = "
        SELECT
            v.visit_id,
            p.patient_number,
            p.first_name,
            p.last_name,
            d.department_name,
            t.level_name,
            t.priority_number,
            v.arrival_time,
            v.first_provider_time,
            v.visit_status,
            w.waiting_minutes,
            w.delay_status
        FROM visits v
        INNER JOIN patients p
            ON v.patient_id = p.patient_id
        LEFT JOIN departments d
            ON v.department_id = d.department_id
        LEFT JOIN triage_levels t
            ON v.triage_level_id = t.triage_level_id
        LEFT JOIN waiting_time_records w
            ON v.visit_id = w.visit_id
        WHERE v.assigned_staff_id = :staff_id
    ";

    $params = ['staff_id' => $staffId];

    if ($search !== '') {
        $sql .= "
            AND (
                p.patient_number LIKE :search_number
                OR p.first_name LIKE :search_first
                OR p.last_name LIKE :search_last
            )
        ";

        $searchValue = "%{$search}%";

        $params['search_number'] = $searchValue;
        $params['search_first'] = $searchValue;
        $params['search_last'] = $searchValue;
    }

    if (in_array($status, ['Waiting', 'In Progress', 'Completed', 'Cancelled'], true)) {
        $sql .= " AND v.visit_status = :visit_status";
        $params['visit_status'] = $status;
    }

    $sql .= " ORDER BY v.arrival_time DESC";

    $stmt = $conn->prepare($sql);
    $stmt->execute($params);
    $visits = $stmt->fetchAll(PDO::FETCH_ASSOC);
}
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>My Emergency Visits | RMRTH</title>

    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
    <link rel="stylesheet" href="../assets/css/style.css">
</head>

<body>

<div class="sidebar">

    <div class="sidebar-brand">
        <h4>RMRTH</h4>
        <small>CLINICIAN PORTAL</small>
    </div>

    <ul class="sidebar-menu">

        <li>
            <a href="dashboard.php" >
                <span>▦</span>
                Dashboard
            </a>
        </li>

        <li>
            <a href="my_visits.php" class="active">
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
            <a href="my_profile.php">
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

<div class="main-content">

    <div class="container-fluid">

        <h2 class="mb-2">My Emergency Visits</h2>

        <p class="text-muted">
            View emergency visits assigned to your clinician account.
        </p>

        <div class="card shadow-sm p-3 mb-4">

            <form method="GET" class="row g-3">

                <div class="col-md-6">
                    <label class="form-label">Search Patient</label>
                    <input
                        type="text"
                        name="search"
                        class="form-control"
                        placeholder="Patient number or patient name"
                        value="<?= htmlspecialchars($search) ?>"
                    >
                </div>

                <div class="col-md-4">
                    <label class="form-label">Visit Status</label>

                    <select name="status" class="form-select">
                        <option value="">All Statuses</option>

                        <?php
                        $statuses = ['Waiting', 'In Progress', 'Completed', 'Cancelled'];

                        foreach ($statuses as $item):
                        ?>
                            <option
                                value="<?= htmlspecialchars($item) ?>"
                                <?= $status === $item ? 'selected' : '' ?>
                            >
                                <?= htmlspecialchars($item) ?>
                            </option>
                        <?php endforeach; ?>

                    </select>
                </div>

                <div class="col-md-2 d-flex align-items-end">
                    <button type="submit" class="btn btn-primary w-100">
                        Search
                    </button>
                </div>

            </form>

        </div>

        <div class="card shadow-sm p-3">

            <div class="d-flex justify-content-between align-items-center mb-3">
                <h5 class="mb-0">Assigned Emergency Visits</h5>

                <span class="badge bg-primary">
                    <?= count($visits) ?> Visits
                </span>
            </div>

            <?php if ($staffId === 0): ?>

                <div class="alert alert-warning">
                    Your clinician account is not linked to a staff record.
                    Please contact the system administrator.
                </div>

            <?php elseif (empty($visits)): ?>

                <div class="alert alert-info">
                    No assigned emergency visits were found.
                </div>

            <?php else: ?>

                <div class="table-responsive">

                    <table class="table table-bordered table-hover align-middle">

                        <thead class="table-dark">
                            <tr>
                                <th>Visit ID</th>
                                <th>Patient Number</th>
                                <th>Patient Name</th>
                                <th>Department</th>
                                <th>Triage</th>
                                <th>Arrival Time</th>
                                <th>First Provider Time</th>
                                <th>Waiting Time</th>
                                <th>Delay Status</th>
                                <th>Visit Status</th>
                            </tr>
                        </thead>

                        <tbody>

                            <?php foreach ($visits as $visit): ?>

                                <tr>
                                    <td>
                                        <?= (int) $visit['visit_id'] ?>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars($visit['patient_number']) ?>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars(
                                            $visit['first_name'] . ' ' . $visit['last_name']
                                        ) ?>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars($visit['department_name'] ?? 'N/A') ?>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars($visit['level_name'] ?? 'N/A') ?>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars($visit['arrival_time']) ?>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars($visit['first_provider_time'] ?? 'Not recorded') ?>
                                    </td>

                                    <td>
                                        <?= $visit['waiting_minutes'] !== null
                                            ? htmlspecialchars($visit['waiting_minutes']) . ' minutes'
                                            : 'Pending' ?>
                                    </td>

                                    <td>
                                        <?php if ($visit['delay_status'] === 'Delayed'): ?>
                                            <span class="badge bg-danger">Delayed</span>
                                        <?php elseif ($visit['delay_status'] === 'On Time'): ?>
                                            <span class="badge bg-success">On Time</span>
                                        <?php else: ?>
                                            <span class="badge bg-secondary">Pending</span>
                                        <?php endif; ?>
                                    </td>

                                    <td>
                                        <span class="badge bg-info text-dark">
                                            <?= htmlspecialchars($visit['visit_status']) ?>
                                        </span>
                                    </td>
                                </tr>

                            <?php endforeach; ?>

                        </tbody>

                    </table>

                </div>

            <?php endif; ?>

        </div>

    </div>

</div>

</body>
</html>
