<?php
session_start();

require_once __DIR__ . '/config/database.php';

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Admin') {
    header("Location: login.php");
    exit;
}

$error = "";


$stmt = $conn->query("
    SELECT
        v.visit_id,
        v.arrival_time,
        p.patient_number,
        p.first_name,
        p.last_name
    FROM visits v
    INNER JOIN patients p ON v.patient_id = p.patient_id
    WHERE v.first_provider_time IS NULL
      AND v.visit_status IN ('Waiting', 'In Progress')
    ORDER BY v.arrival_time ASC
");

$visits = $stmt->fetchAll(PDO::FETCH_ASSOC);

/*
|--------------------------------------------------------------------------
| Save First Provider Time
|--------------------------------------------------------------------------
*/
if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $visit_id = filter_input(INPUT_POST, 'visit_id', FILTER_VALIDATE_INT);
    $first_provider_time = trim($_POST['first_provider_time'] ?? '');

    if (!$visit_id || $first_provider_time === '') {

        $error = "Please select a patient visit and enter the provider time.";

    } else {

        $date = DateTime::createFromFormat('Y-m-d\TH:i', $first_provider_time);

        if (!$date || $date->format('Y-m-d\TH:i') !== $first_provider_time) {

            $error = "Please enter a valid provider date and time.";

        } else {

            $providerTime = $date->format('Y-m-d H:i:s');

            try {

                $conn->beginTransaction();

                /*
                |--------------------------------------------------------------------------
                | Retrieve and Lock Visit
                |--------------------------------------------------------------------------
                */
                $visitStmt = $conn->prepare("
                    SELECT
                        v.visit_id,
                        v.arrival_time,
                        v.triage_level_id,
                        v.first_provider_time
                    FROM visits v
                    WHERE v.visit_id = :visit_id
                    FOR UPDATE
                ");

                $visitStmt->execute([
                    ':visit_id' => $visit_id
                ]);

                $visit = $visitStmt->fetch(PDO::FETCH_ASSOC);

                if (!$visit) {

                    throw new Exception("The selected visit does not exist.");

                }

                if ($visit['first_provider_time'] !== null) {

                    throw new Exception("The first provider time has already been recorded.");

                }

                if (strtotime($providerTime) < strtotime($visit['arrival_time'])) {

                    throw new Exception("Provider time cannot be earlier than arrival time.");

                }

                if (strtotime($providerTime) > time()) {

                    throw new Exception("Provider time cannot be in the future.");

                }

                /*
                |--------------------------------------------------------------------------
                | Calculate Waiting Time
                |--------------------------------------------------------------------------
                */
                $waitingStmt = $conn->prepare("
                    SELECT target_minutes
                    FROM waiting_time_targets
                    WHERE triage_level_id = :triage_level_id
                      AND effective_from <= CURDATE()
                      AND (
                          effective_to IS NULL
                          OR effective_to >= CURDATE()
                      )
                    ORDER BY effective_from DESC, target_id DESC
                    LIMIT 1
                ");

                $waitingStmt->execute([
                    ':triage_level_id' => $visit['triage_level_id']
                ]);

                $target = $waitingStmt->fetch(PDO::FETCH_ASSOC);

                if (!$target) {

                    throw new Exception("No active waiting-time target exists for this triage level.");

                }

                $arrival = new DateTime($visit['arrival_time']);
                $provider = new DateTime($providerTime);

                $difference = $arrival->diff($provider);

                $waitingMinutes = round(
                    ($provider->getTimestamp() - $arrival->getTimestamp()) / 60,
                    2
                );

                $delayStatus = (
                    $waitingMinutes > (int)$target['target_minutes']
                ) ? 'Delayed' : 'On Time';

                /*
                |--------------------------------------------------------------------------
                | Update Visit
                |--------------------------------------------------------------------------
                */
                $updateVisit = $conn->prepare("
                    UPDATE visits
                    SET first_provider_time = :provider_time,
                        visit_status = 'In Progress'
                    WHERE visit_id = :visit_id
                ");

                $updateVisit->execute([
                    ':provider_time' => $providerTime,
                    ':visit_id' => $visit_id
                ]);

                /*
                |--------------------------------------------------------------------------
                | Save Waiting Time Record
                |--------------------------------------------------------------------------
                */
                $recordStmt = $conn->prepare("
                    INSERT INTO waiting_time_records (
                        visit_id,
                        arrival_time,
                        first_provider_time,
                        waiting_minutes,
                        delay_status,
                        calculated_at
                    )
                    VALUES (
                        :visit_id,
                        :arrival_time,
                        :provider_time,
                        :waiting_minutes,
                        :delay_status,
                        NOW()
                    )
                ");

                $recordStmt->execute([
                    ':visit_id' => $visit_id,
                    ':arrival_time' => $visit['arrival_time'],
                    ':provider_time' => $providerTime,
                    ':waiting_minutes' => $waitingMinutes,
                    ':delay_status' => $delayStatus
                ]);

                $conn->commit();

                header("Location: waiting_times.php?recorded=1");
                exit;

            } catch (Exception $e) {

                if ($conn->inTransaction()) {
                    $conn->rollBack();
                }

                $error = $e->getMessage();

            } catch (PDOException $e) {

                if ($conn->inTransaction()) {
                    $conn->rollBack();
                }

                $error = "Database error: " . $e->getMessage();

            }
        }
    }
}
?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Record Provider Time | RMRTH</title>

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

        <div class="mb-4">

            <h2>Record First Provider Time</h2>

            <p class="text-muted">
                Record when a patient first receives medical attention.
            </p>

        </div>

        <?php if ($error): ?>

            <div class="alert alert-danger">
                <?= htmlspecialchars($error) ?>
            </div>

        <?php endif; ?>

        <div class="card shadow-sm">

            <div class="card-body">

                <form method="POST">

                    <div class="mb-3">

                        <label class="form-label">
                            Select Patient Visit
                        </label>

                        <select
                            name="visit_id"
                            class="form-select"
                            required
                        >

                            <option value="">
                                -- Select Patient Visit --
                            </option>

                            <?php foreach ($visits as $visit): ?>

                                <option value="<?= $visit['visit_id'] ?>">

                                    <?= htmlspecialchars(
                                        $visit['patient_number'] .
                                        ' - ' .
                                        $visit['first_name'] .
                                        ' ' .
                                        $visit['last_name'] .
                                        ' | Arrived: ' .
                                        date('d M Y h:i A', strtotime($visit['arrival_time']))
                                    ) ?>

                                </option>

                            <?php endforeach; ?>

                        </select>

                    </div>

                    <div class="mb-3">

                        <label class="form-label">
                            First Provider Date and Time
                        </label>

                        <input
                            type="datetime-local"
                            name="first_provider_time"
                            class="form-control"
                            max="<?= date('Y-m-d\TH:i') ?>"
                            required
                        >

                    </div>

                    <button type="submit" class="btn btn-primary">
                        Save Provider Time
                    </button>

                    <a href="waiting_times.php" class="btn btn-secondary">
                        Back to Waiting Times
                    </a>

                </form>

            </div>

        </div>

    </div>

</div>

</body>

</html>