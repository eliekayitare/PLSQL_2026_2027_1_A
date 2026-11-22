<?php

session_start();

require_once 'config/database.php';

if (!isset($_SESSION['user_id'])) {
    header("Location: login.php");
    exit;
}

if ($_SESSION['role'] !== 'Admin') {
    header("Location: login.php");
    exit;
}

$search = trim($_GET['search'] ?? '');

if ($search !== '') {

    $sql = "SELECT *
            FROM patients
            WHERE patient_number LIKE :search
               OR first_name LIKE :search
               OR last_name LIKE :search
            ORDER BY patient_id DESC";

    $stmt = $conn->prepare($sql);

    $stmt->execute([
        ':search' => "%$search%"
    ]);

} else {

    $stmt = $conn->query(
        "SELECT *
         FROM patients
         ORDER BY patient_id DESC"
    );
}

$patients = $stmt->fetchAll(PDO::FETCH_ASSOC);

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport"
          content="width=device-width, initial-scale=1.0">

    <title>Patients | RMRTH</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet">

    <link
        rel="stylesheet"
        href="assets/css/style.css">

</head>

<body>

<?php include 'includes/admin_sidebar.php'; ?>

<div class="main-content">

    <div class="page-header">

        <div>

            <h2>Patients</h2>

            <p class="text-muted mb-0">
                Manage Emergency Department patients
            </p>

        </div>

        <a href="add_patient.php"
           class="btn btn-primary">

            + Add Patient

        </a>

    </div>


    <!-- SEARCH -->

    <div class="table-container mb-4">

        <form method="GET">

            <div class="row">

                <div class="col-md-10">

                    <input
                        type="text"
                        name="search"
                        class="form-control"
                        placeholder="Search by patient number or name..."
                        value="<?= htmlspecialchars($search) ?>"
                    >

                </div>

                <div class="col-md-2">

                    <button
                        type="submit"
                        class="btn btn-primary w-100">

                        Search

                    </button>

                </div>

            </div>

        </form>

    </div>


    <!-- PATIENT TABLE -->

    <div class="table-container">

        <div class="table-responsive">

            <table class="table table-hover align-middle">

                <thead>

                    <tr>

                        <th>#</th>
                        <th>Patient Number</th>
                        <th>Name</th>
                        <th>Gender</th>
                        <th>Date of Birth</th>
                        <th>Phone</th>

                    </tr>

                </thead>

                <tbody>

                <?php if (count($patients) > 0): ?>

                    <?php foreach ($patients as $patient): ?>

                        <tr>

                            <td>
                                <?= htmlspecialchars($patient['patient_id']) ?>
                            </td>

                            <td>
                                <?= htmlspecialchars($patient['patient_number']) ?>
                            </td>

                            <td>
                                <?= htmlspecialchars(
                                    $patient['first_name'] . ' ' .
                                    $patient['last_name']
                                ) ?>
                            </td>

                            <td>
                                <?= htmlspecialchars(
                                    $patient['gender'] ?? '-'
                                ) ?>
                            </td>

                            <td>
                                <?= htmlspecialchars(
                                    $patient['date_of_birth'] ?? '-'
                                ) ?>
                            </td>

                            <td>
                                <?= htmlspecialchars(
                                    $patient['phone_number'] ?? '-'
                                ) ?>
                            </td>

                        </tr>

                    <?php endforeach; ?>

                <?php else: ?>

                    <tr>

                        <td colspan="6"
                            class="text-center text-muted py-4">

                            No patients found.

                        </td>

                    </tr>

                <?php endif; ?>

                </tbody>

            </table>

        </div>

    </div>

</div>

</body>

</html>