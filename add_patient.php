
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

$error = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $firstName = trim($_POST['first_name'] ?? '');
    $lastName = trim($_POST['last_name'] ?? '');
    $gender = $_POST['gender'] ?? '';
    $dob = $_POST['date_of_birth'] ?? '';
    $phone = trim($_POST['phone_number'] ?? '');

    if ($firstName === '' || $lastName === '') {
        $error = 'First name and last name are required.';
    } elseif (!in_array($gender, ['Male', 'Female', 'Other'], true)) {
        $error = 'Please select a valid gender.';
    } else {

        $patientNumber = 'RMRTH-' . date('Y') . '-' .
                         strtoupper(bin2hex(random_bytes(4)));

        $sql = "INSERT INTO patients
                (patient_number, first_name, last_name,
                 gender, date_of_birth, phone_number)
                VALUES
                (:patient_number, :first_name, :last_name,
                 :gender, :date_of_birth, :phone_number)";

        $stmt = $conn->prepare($sql);

        try {

            $stmt->execute([
                ':patient_number' => $patientNumber,
                ':first_name' => $firstName,
                ':last_name' => $lastName,
                ':gender' => $gender,
                ':date_of_birth' => $dob !== '' ? $dob : null,
                ':phone_number' => $phone !== '' ? $phone : null
            ]);

            header("Location: patients.php?added=1");
            exit;

        } catch (PDOException $e) {
            $error = 'Unable to register patient. Please try again.';
        }
    }
}

?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">

    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Add Patient | RMRTH</title>

    <link
        href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css"
        rel="stylesheet">

    <link rel="stylesheet" href="assets/css/style.css">

</head>

<body>

<?php include 'includes/admin_sidebar.php'; ?>

<div class="main-content">

    <div class="page-header">

        <div>
            <h2>Register New Patient</h2>
            <p class="text-muted mb-0">
                Enter patient information below
            </p>
        </div>

        <a href="patients.php" class="btn btn-secondary">
            Back to Patients
        </a>

    </div>

    <div class="table-container">

        <?php if ($error !== ''): ?>

            <div class="alert alert-danger">
                <?= htmlspecialchars($error) ?>
            </div>

        <?php endif; ?>

        <form method="POST">

            <div class="row">

                <div class="col-md-6 mb-3">

                    <label class="form-label">First Name</label>

                    <input
                        type="text"
                        name="first_name"
                        class="form-control"
                        maxlength="100"
                        required>

                </div>

                <div class="col-md-6 mb-3">

                    <label class="form-label">Last Name</label>

                    <input
                        type="text"
                        name="last_name"
                        class="form-control"
                        maxlength="100"
                        required>

                </div>

                <div class="col-md-6 mb-3">

                    <label class="form-label">Gender</label>

                    <select name="gender" class="form-select" required>

                        <option value="">Select Gender</option>
                        <option value="Male">Male</option>
                        <option value="Female">Female</option>
                        <option value="Other">Other</option>

                    </select>

                </div>

                <div class="col-md-6 mb-3">

                    <label class="form-label">Date of Birth</label>

                    <input
                        type="date"
                        name="date_of_birth"
                        class="form-control"
                        max="<?= date('Y-m-d') ?>">

                </div>

                <div class="col-md-6 mb-3">

                    <label class="form-label">Phone Number</label>

                    <input
                        type="tel"
                        name="phone_number"
                        class="form-control"
                        maxlength="20">

                </div>

            </div>

            <hr>

            <button type="submit" class="btn btn-primary">
                Register Patient
            </button>

            <a href="patients.php" class="btn btn-light">
                Cancel
            </a>

        </form>

    </div>

</div>

</body>
</html>
