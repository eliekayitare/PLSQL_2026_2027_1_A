<?php
session_start();

require_once __DIR__ . '/config/database.php';

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Admin') {
    header("Location: login.php");
    exit;
}

/*
|--------------------------------------------------------------------------
| Load Patients
|--------------------------------------------------------------------------
*/
$patientsStmt = $conn->query("
    SELECT patient_id, patient_number, first_name, last_name
    FROM patients
    ORDER BY first_name, last_name
");
$patients = $patientsStmt->fetchAll(PDO::FETCH_ASSOC);

/*
|--------------------------------------------------------------------------
| Load Departments
|--------------------------------------------------------------------------
*/
$departmentsStmt = $conn->query("
    SELECT department_id, department_name
    FROM departments
    ORDER BY department_name
");
$departments = $departmentsStmt->fetchAll(PDO::FETCH_ASSOC);

/*
|--------------------------------------------------------------------------
| Load Triage Levels
|--------------------------------------------------------------------------
*/
$triageStmt = $conn->query("
    SELECT triage_level_id, level_name, priority_number
    FROM triage_levels
    ORDER BY priority_number
");
$triageLevels = $triageStmt->fetchAll(PDO::FETCH_ASSOC);

/*
|--------------------------------------------------------------------------
| Load Staff
|--------------------------------------------------------------------------
*/
$staffStmt = $conn->query("
    SELECT staff_id, staff_number, first_name, last_name, job_title
    FROM staff
    WHERE employment_status = 'Active'
    ORDER BY first_name, last_name
");
$staff = $staffStmt->fetchAll(PDO::FETCH_ASSOC);

$error = "";

/*
|--------------------------------------------------------------------------
| Save Visit
|--------------------------------------------------------------------------
*/
if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $patient_id = $_POST['patient_id'] ?? '';
    $department_id = $_POST['department_id'] ?? '';
    $triage_level_id = $_POST['triage_level_id'] ?? '';
    $assigned_staff_id = $_POST['assigned_staff_id'] ?? '';
    $arrival_time = $_POST['arrival_time'] ?? '';
    $chief_complaint = trim($_POST['chief_complaint'] ?? '');

    if (
        empty($patient_id) ||
        empty($department_id) ||
        empty($triage_level_id) ||
        empty($arrival_time)
    ) {
        $error = "Please complete all required fields.";
    } else {

        try {

            /*
            |--------------------------------------------------------------------------
            | Convert empty staff selection to NULL
            |--------------------------------------------------------------------------
            */
            if ($assigned_staff_id === '') {
                $assigned_staff_id = null;
            }

            /*
            |--------------------------------------------------------------------------
            | Insert Visit
            |--------------------------------------------------------------------------
            */
            $stmt = $conn->prepare("
                INSERT INTO visits (
                    patient_id,
                    department_id,
                    triage_level_id,
                    assigned_staff_id,
                    arrival_time,
                    chief_complaint,
                    visit_status
                )
                VALUES (
                    :patient_id,
                    :department_id,
                    :triage_level_id,
                    :assigned_staff_id,
                    :arrival_time,
                    :chief_complaint,
                    'Waiting'
                )
            ");

            $stmt->execute([
                ':patient_id' => $patient_id,
                ':department_id' => $department_id,
                ':triage_level_id' => $triage_level_id,
                ':assigned_staff_id' => $assigned_staff_id,
                ':arrival_time' => $arrival_time,
                ':chief_complaint' => $chief_complaint
            ]);

            header("Location: visits.php?added=1");
            exit;

        } catch (PDOException $e) {
            $error = "Unable to register visit: " . $e->getMessage();
        }
    }
}
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Register Emergency Visit | RMRTH</title>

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

        <div class="d-flex justify-content-between align-items-center mb-4">

            <div>
                <h2>Register Emergency Visit</h2>
                <p class="text-muted">
                    Record a new emergency department patient visit.
                </p>
            </div>

            <a href="visits.php" class="btn btn-secondary">
                Back to Visits
            </a>

        </div>

        <?php if ($error): ?>

            <div class="alert alert-danger">
                <?= htmlspecialchars($error) ?>
            </div>

        <?php endif; ?>

        <div class="card shadow-sm">

            <div class="card-body">

                <form method="POST">

                    <div class="row">

                        <!-- Patient -->
                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Patient <span class="text-danger">*</span>
                            </label>

                            <select
                                name="patient_id"
                                class="form-select"
                                required
                            >

                                <option value="">
                                    -- Select Patient --
                                </option>

                                <?php foreach ($patients as $patient): ?>

                                    <option
                                        value="<?= $patient['patient_id'] ?>"
                                        <?= (isset($_POST['patient_id']) && $_POST['patient_id'] == $patient['patient_id']) ? 'selected' : '' ?>
                                    >

                                        <?= htmlspecialchars(
                                            $patient['patient_number'] .
                                            ' - ' .
                                            $patient['first_name'] .
                                            ' ' .
                                            $patient['last_name']
                                        ) ?>

                                    </option>

                                <?php endforeach; ?>

                            </select>

                        </div>

                        <!-- Department -->
                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Department <span class="text-danger">*</span>
                            </label>

                            <select
                                name="department_id"
                                class="form-select"
                                required
                            >

                                <option value="">
                                    -- Select Department --
                                </option>

                                <?php foreach ($departments as $department): ?>

                                    <option
                                        value="<?= $department['department_id'] ?>"
                                    >

                                        <?= htmlspecialchars($department['department_name']) ?>

                                    </option>

                                <?php endforeach; ?>

                            </select>

                        </div>

                        <!-- Triage -->
                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Triage Level <span class="text-danger">*</span>
                            </label>

                            <select
                                name="triage_level_id"
                                class="form-select"
                                required
                            >

                                <option value="">
                                    -- Select Triage Level --
                                </option>

                                <?php foreach ($triageLevels as $triage): ?>

                                    <option
                                        value="<?= $triage['triage_level_id'] ?>"
                                    >

                                        <?= htmlspecialchars(
                                            $triage['level_name'] .
                                            ' (Priority ' .
                                            $triage['priority_number'] .
                                            ')'
                                        ) ?>

                                    </option>

                                <?php endforeach; ?>

                            </select>

                        </div>

                        <!-- Staff -->
                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Assigned Staff
                            </label>

                            <select
                                name="assigned_staff_id"
                                class="form-select"
                            >

                                <option value="">
                                    -- Not Assigned Yet --
                                </option>

                                <?php foreach ($staff as $member): ?>

                                    <option
                                        value="<?= $member['staff_id'] ?>"
                                    >

                                        <?= htmlspecialchars(
                                            $member['staff_number'] .
                                            ' - ' .
                                            $member['first_name'] .
                                            ' ' .
                                            $member['last_name'] .
                                            ' (' .
                                            $member['job_title'] .
                                            ')'
                                        ) ?>

                                    </option>

                                <?php endforeach; ?>

                            </select>

                            <small class="text-muted">
                                Staff assignment is optional at registration.
                            </small>

                        </div>

                        <!-- Arrival Time -->
                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Arrival Time <span class="text-danger">*</span>
                            </label>

                            <input
                                type="datetime-local"
                                name="arrival_time"
                                class="form-control"
                                value="<?= htmlspecialchars($_POST['arrival_time'] ?? date('Y-m-d\TH:i')) ?>"
                                required
                            >

                        </div>

                        <!-- Status -->
                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Initial Visit Status
                            </label>

                            <input
                                type="text"
                                class="form-control"
                                value="Waiting"
                                readonly
                            >

                        </div>

                        <!-- Chief Complaint -->
                        <div class="col-12 mb-3">

                            <label class="form-label">
                                Chief Complaint
                            </label>

                            <textarea
                                name="chief_complaint"
                                class="form-control"
                                rows="4"
                                placeholder="Describe the patient's main complaint..."
                            ><?= htmlspecialchars($_POST['chief_complaint'] ?? '') ?></textarea>

                        </div>

                    </div>

                    <div class="d-flex gap-2">

                        <button
                            type="submit"
                            class="btn btn-primary"
                        >
                            Register Emergency Visit
                        </button>

                        <a
                            href="visits.php"
                            class="btn btn-outline-secondary"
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