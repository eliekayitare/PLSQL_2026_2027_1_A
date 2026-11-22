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

$visitId = filter_input(INPUT_GET, 'id', FILTER_VALIDATE_INT);

if (!$visitId || $visitId < 1) {
    header("Location: visits.php?error=1");
    exit;
}

$sql = "
    SELECT
        v.*,
        p.patient_number,
        p.first_name AS patient_first_name,
        p.last_name AS patient_last_name,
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
    WHERE v.visit_id = :visit_id
    LIMIT 1
";

$stmt = $conn->prepare($sql);
$stmt->execute(['visit_id' => $visitId]);

$visit = $stmt->fetch(PDO::FETCH_ASSOC);

if (!$visit) {
    header("Location: visits.php?error=1");
    exit;
}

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

<!DOCTYPE html>
<html lang="en">

<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>View Emergency Visit | RMRTH</title>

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

        <div class="d-flex justify-content-between align-items-center flex-wrap gap-3 mb-4">

            <div>
                <h2>Emergency Visit Details</h2>
                <p class="text-muted">
                    View complete information about this emergency visit.
                </p>
            </div>

            <div class="d-flex gap-2">

                <a
                    href="edit_visit.php?id=<?= (int)$visit['visit_id'] ?>"
                    class="btn btn-warning"
                >
                    Edit Visit
                </a>

                <a href="visits.php" class="btn btn-secondary">
                    Back to Visits
                </a>

            </div>

        </div>

        <div class="card shadow-sm mb-4">

            <div class="card-header bg-primary text-white">
                <h5 class="mb-0">Visit Information</h5>
            </div>

            <div class="card-body">

                <div class="row g-4">

                    <div class="col-md-6">
                        <strong>Visit ID</strong>
                        <p><?= (int)$visit['visit_id'] ?></p>
                    </div>

                    <div class="col-md-6">
                        <strong>Patient Number</strong>
                        <p><?= e($visit['patient_number']) ?></p>
                    </div>

                    <div class="col-md-6">
                        <strong>Patient Name</strong>
                        <p>
                            <?= e(
                                $visit['patient_first_name'] . ' ' .
                                $visit['patient_last_name']
                            ) ?>
                        </p>
                    </div>

                    <div class="col-md-6">
                        <strong>Department</strong>
                        <p><?= e($visit['department_name']) ?></p>
                    </div>

                    <div class="col-md-6">
                        <strong>Triage Level</strong>
                        <p><?= e($visit['level_name']) ?></p>
                    </div>

                    <div class="col-md-6">
                        <strong>Priority Number</strong>
                        <p><?= e($visit['priority_number']) ?></p>
                    </div>

                    <div class="col-md-6">
                        <strong>Arrival Time</strong>
                        <p><?= e($visit['arrival_time']) ?></p>
                    </div>

                    <div class="col-md-6">
                        <strong>Assigned Staff</strong>
                        <p>
                            <?php if ($visit['staff_first_name']): ?>
                                <?= e(
                                    $visit['staff_first_name'] . ' ' .
                                    $visit['staff_last_name']
                                ) ?>
                            <?php else: ?>
                                Not assigned
                            <?php endif; ?>
                        </p>
                    </div>

                    <div class="col-md-6">
                        <strong>Visit Status</strong>
                        <p>
                            <span class="badge bg-<?= e($statusClass) ?>">
                                <?= e($visit['visit_status']) ?>
                            </span>
                        </p>
                    </div>

                    <div class="col-12">
                        <strong>Chief Complaint</strong>
                        <div class="border rounded p-3 bg-light">
                            <?= nl2br(e($visit['chief_complaint'])) ?>
                        </div>
                    </div>

                </div>

            </div>

        </div>

        <div class="alert alert-info">
            This page displays the emergency visit information recorded in the system.
        </div>

    </div>

</div>

</body>
</html>
