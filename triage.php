
<?php
session_start();

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Admin') {
    header("Location: login.php");
    exit;
}

require_once 'config/database.php';

$sql = "
    SELECT
        t.triage_level_id,
        t.level_name,
        t.priority_number,
        t.description,
        w.target_minutes,
        w.effective_from,
        w.effective_to
    FROM triage_levels t
    LEFT JOIN waiting_time_targets w
        ON t.triage_level_id = w.triage_level_id
        AND w.effective_from <= CURDATE()
        AND (w.effective_to IS NULL OR w.effective_to >= CURDATE())
    ORDER BY t.priority_number ASC
";

$stmt = $conn->prepare($sql);
$stmt->execute();
$triageLevels = $stmt->fetchAll(PDO::FETCH_ASSOC);
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Triage Management | RMRTH Waiting Time System</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet"
    >

    <link rel="stylesheet" href="assets/css/style.css">
</head>

<body>

<?php include 'includes/admin_sidebar.php'; ?>

<div class="main-content">

    <div class="mb-4">
        <h2 class="fw-bold">Triage Management</h2>
        <p class="text-muted">
            View emergency department triage categories and their waiting-time targets.
        </p>
    </div>

    <div class="alert alert-warning">
        <strong>Important:</strong> The waiting-time targets shown here are
        illustrative project values, not clinically approved RMRTH or
        Rwanda Ministry of Health standards. Actual resuscitation cases
        require immediate attention.
    </div>

    <div class="card shadow-sm">

        <div class="card-header bg-white">
            <strong>Triage Levels and Waiting-Time Targets</strong>
        </div>

        <div class="card-body p-0">

            <div class="table-responsive">

                <table class="table table-hover align-middle mb-0">

                    <thead class="table-light">
                        <tr>
                            <th>ID</th>
                            <th>Priority</th>
                            <th>Triage Level</th>
                            <th>Description</th>
                            <th>Target Waiting Time</th>
                            <th>Effective From</th>
                        </tr>
                    </thead>

                    <tbody>

                    <?php if (count($triageLevels) > 0): ?>

                        <?php foreach ($triageLevels as $level): ?>

                            <tr>

                                <td>
                                    <?= (int)$level['triage_level_id'] ?>
                                </td>

                                <td>
                                    <?= (int)$level['priority_number'] ?>
                                </td>

                                <td>
                                    <strong>
                                        <?= htmlspecialchars($level['level_name']) ?>
                                    </strong>
                                </td>

                                <td>
                                    <?= htmlspecialchars(
                                        $level['description'] ?: 'No description'
                                    ) ?>
                                </td>

                                <td>
                                    <?php if ($level['target_minutes'] !== null): ?>
                                        <?= (int)$level['target_minutes'] ?> minutes
                                    <?php else: ?>
                                        <span class="text-muted">
                                            No active target
                                        </span>
                                    <?php endif; ?>
                                </td>

                                <td>
                                    <?= htmlspecialchars(
                                        $level['effective_from'] ?? 'N/A'
                                    ) ?>
                                </td>

                            </tr>

                        <?php endforeach; ?>

                    <?php else: ?>

                        <tr>
                            <td colspan="6" class="text-center py-4 text-muted">
                                No triage levels found.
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
