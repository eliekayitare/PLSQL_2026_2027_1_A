<?php
session_start();

require_once __DIR__ . '/../config/database.php';

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Clinician') {
    header("Location: ../login.php");
    exit;
}

$userId = (int) $_SESSION['user_id'];

// Find the clinician's staff ID.
$stmt = $conn->prepare("
    SELECT staff_id
    FROM users
    WHERE user_id = :user_id
    LIMIT 1
");
$stmt->execute(['user_id' => $userId]);
$staffId = (int) ($stmt->fetchColumn() ?: 0);

$search = trim($_GET['search'] ?? '');
$patients = [];

$totalPatients = 0;

if ($staffId > 0) {

    // Count unique patients assigned to this clinician.
    $countStmt = $conn->prepare("
        SELECT COUNT(DISTINCT patient_id)
        FROM visits
        WHERE assigned_staff_id = :staff_id
    ");
    $countStmt->execute(['staff_id' => $staffId]);
    $totalPatients = (int) $countStmt->fetchColumn();

    // Retrieve the clinician's assigned patients.
    $sql = "
        SELECT
            p.patient_id,
            p.patient_number,
            p.first_name,
            p.last_name,
            p.gender,
            p.date_of_birth,
            p.phone_number,
            COUNT(v.visit_id) AS total_visits,
            MAX(v.arrival_time) AS last_visit
        FROM patients p
        INNER JOIN visits v
            ON p.patient_id = v.patient_id
        WHERE v.assigned_staff_id = :staff_id
    ";

    $params = ['staff_id' => $staffId];

    if ($search !== '') {
        $sql .= "
            AND (
                p.patient_number LIKE :number_search
                OR p.first_name LIKE :first_search
                OR p.last_name LIKE :last_search
            )
        ";

        $searchValue = "%{$search}%";

        $params['number_search'] = $searchValue;
        $params['first_search'] = $searchValue;
        $params['last_search'] = $searchValue;
    }

    $sql .= "
        GROUP BY
            p.patient_id,
            p.patient_number,
            p.first_name,
            p.last_name,
            p.gender,
            p.date_of_birth,
            p.phone_number
        ORDER BY last_visit DESC
    ";

    $patientStmt = $conn->prepare($sql);
    $patientStmt->execute($params);
    $patients = $patientStmt->fetchAll(PDO::FETCH_ASSOC);
}
?>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>My Patients | RMRTH</title>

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
            <a href="my_visits.php" >
                <span>▤</span>
                My Emergency Visits
            </a>
        </li>

        <li>
            <a href="my_patients.php" class="active">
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

        <h2 class="mb-2">My Patients</h2>

        <p class="text-muted">
            View patients associated with your assigned emergency visits.
        </p>

        <div class="row mb-4">

            <div class="col-md-4">

                <div class="card shadow-sm p-3">

                    <h6 class="text-muted">Total Assigned Patients</h6>

                    <h2 class="text-primary">
                        <?= $totalPatients ?>
                    </h2>

                </div>

            </div>

        </div>

        <div class="card shadow-sm p-3 mb-4">

            <form method="GET" class="row g-3">

                <div class="col-md-9">

                    <label class="form-label">Search Patients</label>

                    <input
                        type="text"
                        name="search"
                        class="form-control"
                        placeholder="Patient number or patient name"
                        value="<?= htmlspecialchars($search) ?>"
                    >

                </div>

                <div class="col-md-3 d-flex align-items-end">

                    <button type="submit" class="btn btn-primary w-100">
                        Search
                    </button>

                </div>

            </form>

        </div>

        <div class="card shadow-sm p-3">

            <h5 class="mb-3">Assigned Patient Directory</h5>

            <?php if ($staffId <= 0): ?>

                <div class="alert alert-warning">
                    Your clinician account is not linked to a staff record.
                    Please contact the system administrator.
                </div>

            <?php elseif (empty($patients)): ?>

                <div class="alert alert-info">
                    No assigned patients were found.
                </div>

            <?php else: ?>

                <div class="table-responsive">

                    <table class="table table-bordered table-hover align-middle">

                        <thead class="table-dark">

                            <tr>
                                <th>Patient Number</th>
                                <th>Patient Name</th>
                                <th>Gender</th>
                                <th>Date of Birth</th>
                                <th>Phone Number</th>
                                <th>Total Visits</th>
                                <th>Last Visit</th>
                            </tr>

                        </thead>

                        <tbody>

                            <?php foreach ($patients as $patient): ?>

                                <tr>

                                    <td>
                                        <?= htmlspecialchars($patient['patient_number']) ?>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars(
                                            $patient['first_name'] . ' ' . $patient['last_name']
                                        ) ?>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars($patient['gender'] ?? 'N/A') ?>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars($patient['date_of_birth'] ?? 'N/A') ?>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars($patient['phone_number'] ?? 'N/A') ?>
                                    </td>

                                    <td>
                                        <span class="badge bg-primary">
                                            <?= (int) $patient['total_visits'] ?>
                                        </span>
                                    </td>

                                    <td>
                                        <?= htmlspecialchars($patient['last_visit']) ?>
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
