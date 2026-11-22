<?php
session_start();

require_once __DIR__ . '/config/database.php';

// Admin access only.
if (
    !isset($_SESSION['user_id']) ||
    ($_SESSION['role'] ?? '') !== 'Admin'
) {
    header("Location: login.php");
    exit;
}

$visitId = filter_input(INPUT_GET, 'id', FILTER_VALIDATE_INT);

if (!$visitId || $visitId < 1) {
    header("Location: visits.php?error=1");
    exit;
}

// Load visit information before deletion.
$stmt = $conn->prepare("
    SELECT
        v.visit_id,
        v.patient_id,
        v.visit_status,
        v.arrival_time,
        p.patient_number,
        p.first_name,
        p.last_name
    FROM visits v
    INNER JOIN patients p
        ON v.patient_id = p.patient_id
    WHERE v.visit_id = :visit_id
    LIMIT 1
");

$stmt->execute([
    'visit_id' => $visitId
]);

$visit = $stmt->fetch(PDO::FETCH_ASSOC);

if (!$visit) {
    header("Location: visits.php?error=1");
    exit;
}

$error = '';

// Delete only after the administrator confirms.
if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    if (
        !isset($_POST['confirm_delete']) ||
        $_POST['confirm_delete'] !== 'YES'
    ) {
        $error = 'Please confirm that you want to delete this visit.';
    } else {

        try {

            $conn->beginTransaction();

            // Remove related waiting-time records first.
            $waitingStmt = $conn->prepare("
                DELETE FROM waiting_time_records
                WHERE visit_id = :visit_id
            ");

            $waitingStmt->execute([
                'visit_id' => $visitId
            ]);

            // Delete the emergency visit.
            $deleteStmt = $conn->prepare("
                DELETE FROM visits
                WHERE visit_id = :visit_id
            ");

            $deleteStmt->execute([
                'visit_id' => $visitId
            ]);

            if ($deleteStmt->rowCount() !== 1) {
                throw new Exception('The visit could not be deleted.');
            }

            $conn->commit();

            header("Location: visits.php?deleted=1");
            exit;

        } catch (Throwable $e) {

            if ($conn->inTransaction()) {
                $conn->rollBack();
            }

            // Avoid exposing database details to the user.
            $error = 'Unable to delete this visit. It may be linked to other records. Please check its related records before trying again.';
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

    <title>Delete Emergency Visit | RMRTH</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link
        rel="stylesheet"
        href="assets/css/style.css"
    >

</head>

<body>

<?php include __DIR__ . '/includes/admin_sidebar.php'; ?>

<div class="main-content">

    <div class="container-fluid">

        <div class="mb-4">

            <h2>Delete Emergency Visit</h2>

            <p class="text-muted">
                Review the visit information before confirming deletion.
            </p>

        </div>

        <?php if ($error !== ''): ?>

            <div class="alert alert-danger">
                <?= htmlspecialchars($error, ENT_QUOTES, 'UTF-8') ?>
            </div>

        <?php endif; ?>

        <div class="card shadow-sm border-danger">

            <div class="card-header bg-danger text-white">

                <h5 class="mb-0">
                    Confirm Visit Deletion
                </h5>

            </div>

            <div class="card-body">

                <div class="alert alert-warning">

                    <strong>Warning!</strong>

                    You are about to permanently delete this emergency visit
                    and its related waiting-time records. This action cannot
                    be undone.

                </div>

                <div class="row g-3 mb-4">

                    <div class="col-md-6">

                        <strong>Visit ID</strong>

                        <p>
                            <?= (int)$visit['visit_id'] ?>
                        </p>

                    </div>

                    <div class="col-md-6">

                        <strong>Patient Number</strong>

                        <p>
                            <?= htmlspecialchars(
                                $visit['patient_number'],
                                ENT_QUOTES,
                                'UTF-8'
                            ) ?>
                        </p>

                    </div>

                    <div class="col-md-6">

                        <strong>Patient Name</strong>

                        <p>
                            <?= htmlspecialchars(
                                $visit['first_name'] . ' ' .
                                $visit['last_name'],
                                ENT_QUOTES,
                                'UTF-8'
                            ) ?>
                        </p>

                    </div>

                    <div class="col-md-6">

                        <strong>Visit Status</strong>

                        <p>
                            <?= htmlspecialchars(
                                $visit['visit_status'],
                                ENT_QUOTES,
                                'UTF-8'
                            ) ?>
                        </p>

                    </div>

                    <div class="col-md-6">

                        <strong>Arrival Time</strong>

                        <p>
                            <?= htmlspecialchars(
                                $visit['arrival_time'],
                                ENT_QUOTES,
                                'UTF-8'
                            ) ?>
                        </p>

                    </div>

                </div>

                <form method="POST">

                    <p class="fw-bold">
                        Are you sure you want to delete this emergency visit?
                    </p>

                    <div class="d-flex gap-2 flex-wrap">

                        <button
                            type="submit"
                            name="confirm_delete"
                            value="YES"
                            class="btn btn-danger"
                        >
                            Yes, Delete Visit
                        </button>

                        <a
                            href="visits.php"
                            class="btn btn-secondary"
                        >
                            Cancel
                        </a>

                    </div>

                </form>

            </div>

        </div>

    </div>

</div>

</body>
</html>
