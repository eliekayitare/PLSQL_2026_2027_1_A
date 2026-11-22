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

$error = '';
$success = '';

/*
|--------------------------------------------------------------------------
| Load Departments
|--------------------------------------------------------------------------
*/
$departmentStmt = $conn->query("
    SELECT
        department_id,
        department_name
    FROM departments
    ORDER BY department_name ASC
");

$departments = $departmentStmt->fetchAll(PDO::FETCH_ASSOC);

/*
|--------------------------------------------------------------------------
| Load Triage Levels
|--------------------------------------------------------------------------
*/
$triageStmt = $conn->query("
    SELECT
        triage_level_id,
        level_name,
        priority_number
    FROM triage_levels
    ORDER BY priority_number ASC
");

$triageLevels = $triageStmt->fetchAll(PDO::FETCH_ASSOC);

/*
|--------------------------------------------------------------------------
| Load Staff
|--------------------------------------------------------------------------
*/
$staffStmt = $conn->query("
    SELECT
        staff_id,
        staff_number,
        first_name,
        last_name
    FROM staff
    WHERE employment_status = 'Active'
    ORDER BY first_name ASC, last_name ASC
");

$staffMembers = $staffStmt->fetchAll(PDO::FETCH_ASSOC);

/*
|--------------------------------------------------------------------------
| Load Existing Visit
|--------------------------------------------------------------------------
*/
$visitStmt = $conn->prepare("
    SELECT
        v.*
    FROM visits v
    WHERE v.visit_id = :visit_id
    LIMIT 1
");

$visitStmt->execute([
    'visit_id' => $visitId
]);

$visit = $visitStmt->fetch(PDO::FETCH_ASSOC);

if (!$visit) {
    header("Location: visits.php?error=1");
    exit;
}

/*
|--------------------------------------------------------------------------
| Process Update
|--------------------------------------------------------------------------
*/
if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $departmentId = filter_input(
        INPUT_POST,
        'department_id',
        FILTER_VALIDATE_INT
    );

    $triageLevelId = filter_input(
        INPUT_POST,
        'triage_level_id',
        FILTER_VALIDATE_INT
    );

    $assignedStaffId = filter_input(
        INPUT_POST,
        'assigned_staff_id',
        FILTER_VALIDATE_INT
    );

    $visitStatus = trim($_POST['visit_status'] ?? '');
    $arrivalTime = trim($_POST['arrival_time'] ?? '');
    $chiefComplaint = trim($_POST['chief_complaint'] ?? '');

    /*
    |--------------------------------------------------------------------------
    | Validation
    |--------------------------------------------------------------------------
    */

    if (!$departmentId) {
        $error = 'Please select a department.';
    } elseif (!$triageLevelId) {
        $error = 'Please select a triage level.';
    } elseif ($visitStatus === '') {
        $error = 'Please select a visit status.';
    } elseif ($arrivalTime === '') {
        $error = 'Please enter the arrival time.';
    } elseif ($chiefComplaint === '') {
        $error = 'Please enter the chief complaint.';
    }

    /*
    |--------------------------------------------------------------------------
    | Validate Status
    |--------------------------------------------------------------------------
    */

    $allowedStatuses = [
        'Waiting',
        'In Progress',
        'Completed',
        'Cancelled'
    ];

    if (
        $error === '' &&
        !in_array($visitStatus, $allowedStatuses, true)
    ) {
        $error = 'Invalid visit status selected.';
    }

    /*
    |--------------------------------------------------------------------------
    | Validate Department
    |--------------------------------------------------------------------------
    */

    if ($error === '') {

        $checkDepartment = $conn->prepare("
            SELECT COUNT(*)
            FROM departments
            WHERE department_id = :department_id
        ");

        $checkDepartment->execute([
            'department_id' => $departmentId
        ]);

        if ((int)$checkDepartment->fetchColumn() === 0) {
            $error = 'Selected department does not exist.';
        }
    }

    /*
    |--------------------------------------------------------------------------
    | Validate Triage Level
    |--------------------------------------------------------------------------
    */

    if ($error === '') {

        $checkTriage = $conn->prepare("
            SELECT COUNT(*)
            FROM triage_levels
            WHERE triage_level_id = :triage_level_id
        ");

        $checkTriage->execute([
            'triage_level_id' => $triageLevelId
        ]);

        if ((int)$checkTriage->fetchColumn() === 0) {
            $error = 'Selected triage level does not exist.';
        }
    }

    /*
    |--------------------------------------------------------------------------
    | Validate Assigned Staff
    |--------------------------------------------------------------------------
    */

    if ($error === '' && $assignedStaffId) {

        $checkStaff = $conn->prepare("
            SELECT COUNT(*)
            FROM staff
            WHERE staff_id = :staff_id
              AND employment_status = 'Active'
        ");

        $checkStaff->execute([
            'staff_id' => $assignedStaffId
        ]);

        if ((int)$checkStaff->fetchColumn() === 0) {
            $error = 'Selected staff member is not available.';
        }
    }

    /*
    |--------------------------------------------------------------------------
    | Update Visit
    |--------------------------------------------------------------------------
    */

    if ($error === '') {

        try {

            $updateStmt = $conn->prepare("
                UPDATE visits
                SET
                    department_id = :department_id,
                    triage_level_id = :triage_level_id,
                    assigned_staff_id = :assigned_staff_id,
                    arrival_time = :arrival_time,
                    visit_status = :visit_status,
                    chief_complaint = :chief_complaint
                WHERE visit_id = :visit_id
            ");

            $updateStmt->bindValue(
                ':department_id',
                $departmentId,
                PDO::PARAM_INT
            );

            $updateStmt->bindValue(
                ':triage_level_id',
                $triageLevelId,
                PDO::PARAM_INT
            );

            if ($assignedStaffId) {
                $updateStmt->bindValue(
                    ':assigned_staff_id',
                    $assignedStaffId,
                    PDO::PARAM_INT
                );
            } else {
                $updateStmt->bindValue(
                    ':assigned_staff_id',
                    null,
                    PDO::PARAM_NULL
                );
            }

            $updateStmt->bindValue(
                ':arrival_time',
                $arrivalTime,
                PDO::PARAM_STR
            );

            $updateStmt->bindValue(
                ':visit_status',
                $visitStatus,
                PDO::PARAM_STR
            );

            $updateStmt->bindValue(
                ':chief_complaint',
                $chiefComplaint,
                PDO::PARAM_STR
            );

            $updateStmt->bindValue(
                ':visit_id',
                $visitId,
                PDO::PARAM_INT
            );

            $updateStmt->execute();

            header("Location: visits.php?updated=1");
            exit;

        } catch (PDOException $e) {

            $error = 'Unable to update the emergency visit. Please try again.';
        }
    }

    /*
    |--------------------------------------------------------------------------
    | Preserve Submitted Values After Validation Error
    |--------------------------------------------------------------------------
    */

    $visit['department_id'] = $departmentId;
    $visit['triage_level_id'] = $triageLevelId;
    $visit['assigned_staff_id'] = $assignedStaffId;
    $visit['arrival_time'] = $arrivalTime;
    $visit['visit_status'] = $visitStatus;
    $visit['chief_complaint'] = $chiefComplaint;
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

    <title>Edit Emergency Visit | RMRTH</title>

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

        <div class="d-flex justify-content-between align-items-center flex-wrap gap-3 mb-4">

            <div>

                <h2>Edit Emergency Visit</h2>

                <p class="text-muted mb-0">
                    Update the information recorded for this emergency visit.
                </p>

            </div>

            <a
                href="visits.php"
                class="btn btn-secondary"
            >
                Back to Visits
            </a>

        </div>

        <?php if ($error !== ''): ?>

            <div class="alert alert-danger">
                <?= e($error) ?>
            </div>

        <?php endif; ?>

        <div class="card shadow-sm">

            <div class="card-header bg-primary text-white">

                <h5 class="mb-0">
                    Visit #<?= (int)$visit['visit_id'] ?>
                </h5>

            </div>

            <div class="card-body">

                <!-- Patient Information -->

                <div class="alert alert-light border mb-4">

                    <strong>Patient:</strong>

                    <?= e($visit['patient_id']) ?>

                    <span class="text-muted ms-2">
                        Visit ID: <?= (int)$visit['visit_id'] ?>
                    </span>

                </div>

                <form method="POST">

                    <div class="row g-3">

                        <!-- Department -->

                        <div class="col-md-6">

                            <label class="form-label">
                                Department
                                <span class="text-danger">*</span>
                            </label>

                            <select
                                name="department_id"
                                class="form-select"
                                required
                            >

                                <option value="">
                                    Select Department
                                </option>

                                <?php foreach ($departments as $department): ?>

                                    <option
                                        value="<?= (int)$department['department_id'] ?>"
                                        <?= (int)$visit['department_id'] ===
                                            (int)$department['department_id']
                                            ? 'selected'
                                            : '' ?>
                                    >

                                        <?= e($department['department_name']) ?>

                                    </option>

                                <?php endforeach; ?>

                            </select>

                        </div>

                        <!-- Triage Level -->

                        <div class="col-md-6">

                            <label class="form-label">
                                Triage Level
                                <span class="text-danger">*</span>
                            </label>

                            <select
                                name="triage_level_id"
                                class="form-select"
                                required
                            >

                                <option value="">
                                    Select Triage Level
                                </option>

                                <?php foreach ($triageLevels as $triage): ?>

                                    <option
                                        value="<?= (int)$triage['triage_level_id'] ?>"
                                        <?= (int)$visit['triage_level_id'] ===
                                            (int)$triage['triage_level_id']
                                            ? 'selected'
                                            : '' ?>
                                    >

                                        <?= e($triage['level_name']) ?>
                                        -
                                        Priority <?= e($triage['priority_number']) ?>

                                    </option>

                                <?php endforeach; ?>

                            </select>

                        </div>

                        <!-- Assigned Staff -->

                        <div class="col-md-6">

                            <label class="form-label">
                                Assigned Staff
                            </label>

                            <select
                                name="assigned_staff_id"
                                class="form-select"
                            >

                                <option value="">
                                    Not Assigned
                                </option>

                                <?php foreach ($staffMembers as $staff): ?>

                                    <option
                                        value="<?= (int)$staff['staff_id'] ?>"
                                        <?= (int)$visit['assigned_staff_id'] ===
                                            (int)$staff['staff_id']
                                            ? 'selected'
                                            : '' ?>
                                    >

                                        <?= e(
                                            $staff['first_name'] . ' ' .
                                            $staff['last_name']
                                        ) ?>

                                        -
                                        <?= e($staff['staff_number']) ?>

                                    </option>

                                <?php endforeach; ?>

                            </select>

                        </div>

                        <!-- Visit Status -->

                        <div class="col-md-6">

                            <label class="form-label">
                                Visit Status
                                <span class="text-danger">*</span>
                            </label>

                            <select
                                name="visit_status"
                                class="form-select"
                                required
                            >

                                <?php
                                $statuses = [
                                    'Waiting',
                                    'In Progress',
                                    'Completed',
                                    'Cancelled'
                                ];
                                ?>

                                <?php foreach ($statuses as $status): ?>

                                    <option
                                        value="<?= e($status) ?>"
                                        <?= $visit['visit_status'] === $status
                                            ? 'selected'
                                            : '' ?>
                                    >

                                        <?= e($status) ?>

                                    </option>

                                <?php endforeach; ?>

                            </select>

                        </div>

                        <!-- Arrival Time -->

                        <div class="col-md-6">

                            <label class="form-label">
                                Arrival Time
                                <span class="text-danger">*</span>
                            </label>

                            <input
                                type="datetime-local"
                                name="arrival_time"
                                class="form-control"
                                value="<?= e(
                                    date(
                                        'Y-m-d\TH:i',
                                        strtotime($visit['arrival_time'])
                                    )
                                ) ?>"
                                required
                            >

                        </div>

                        <!-- Chief Complaint -->

                        <div class="col-12">

                            <label class="form-label">
                                Chief Complaint
                                <span class="text-danger">*</span>
                            </label>

                            <textarea
                                name="chief_complaint"
                                class="form-control"
                                rows="5"
                                required
                            ><?= e($visit['chief_complaint']) ?></textarea>

                        </div>

                    </div>

                    <hr class="my-4">

                    <div class="d-flex justify-content-end gap-2">

                        <a
                            href="view_visit.php?id=<?= (int)$visit['visit_id'] ?>"
                            class="btn btn-info text-white"
                        >
                            View
                        </a>

                        <a
                            href="visits.php"
                            class="btn btn-secondary"
                        >
                            Cancel
                        </a>

                        <button
                            type="submit"
                            class="btn btn-primary"
                        >
                            Save Changes
                        </button>

                    </div>

                </form>

            </div>

        </div>

    </div>

</div>

</body>
</html>