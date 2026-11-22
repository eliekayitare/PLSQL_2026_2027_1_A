
<?php
session_start();

require_once __DIR__ . '/config/database.php';

if (!isset($_SESSION['user_id']) || $_SESSION['role'] !== 'Admin') {
    header("Location: login.php");
    exit;
}

$error = "";

if ($_SERVER['REQUEST_METHOD'] === 'POST') {

    $first_name = trim($_POST['first_name'] ?? '');
    $last_name = trim($_POST['last_name'] ?? '');
    $job_title = trim($_POST['job_title'] ?? '');
    $phone_number = trim($_POST['phone_number'] ?? '');
    $email = trim($_POST['email'] ?? '');
    $employment_status = $_POST['employment_status'] ?? 'Active';

    if (
        $first_name === '' ||
        $last_name === '' ||
        $job_title === ''
    ) {
        $error = "Please complete all required fields.";

    } elseif (!in_array($employment_status, ['Active', 'Inactive'], true)) {
        $error = "Invalid employment status.";

    } elseif ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) {
        $error = "Please enter a valid email address.";

    } else {

        try {

            // Generate staff number
            $staff_number = 'RMRTH-TCH-' . date('Y') . '-' .
                strtoupper(bin2hex(random_bytes(4)));

            // Check duplicate email when supplied
            if ($email !== '') {

                $checkEmail = $conn->prepare("
                    SELECT staff_id
                    FROM staff
                    WHERE email = :email
                ");

                $checkEmail->execute([
                    ':email' => $email
                ]);

                if ($checkEmail->fetch()) {
                    throw new Exception("This email address is already registered.");
                }
            }

            // Insert staff member
            $stmt = $conn->prepare("
                INSERT INTO staff (
                    staff_number,
                    first_name,
                    last_name,
                    job_title,
                    phone_number,
                    email,
                    employment_status
                )
                VALUES (
                    :staff_number,
                    :first_name,
                    :last_name,
                    :job_title,
                    :phone_number,
                    :email,
                    :employment_status
                )
            ");

            $stmt->execute([
                ':staff_number' => $staff_number,
                ':first_name' => $first_name,
                ':last_name' => $last_name,
                ':job_title' => $job_title,
                ':phone_number' => $phone_number !== '' ? $phone_number : null,
                ':email' => $email !== '' ? $email : null,
                ':employment_status' => $employment_status
            ]);

            header("Location: staff.php?added=1");
            exit;

        } catch (Exception $e) {
            $error = $e->getMessage();

        } catch (PDOException $e) {
            $error = "Database error: " . $e->getMessage();
        }
    }
}
?>

<!DOCTYPE html>
<html lang="en">

<head>

    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Register Staff | RMRTH</title>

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

                <h2>Register New Staff</h2>

                <p class="text-muted">
                    Add a healthcare or administrative staff member.
                </p>

            </div>

            <a href="staff.php" class="btn btn-secondary">
                Back to Staff
            </a>

        </div>

        <?php if ($error !== ''): ?>

            <div class="alert alert-danger">
                <?= htmlspecialchars($error) ?>
            </div>

        <?php endif; ?>

        <div class="card shadow-sm">

            <div class="card-body">

                <form method="POST">

                    <div class="row">

                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                First Name *
                            </label>

                            <input
                                type="text"
                                name="first_name"
                                class="form-control"
                                value="<?= htmlspecialchars($_POST['first_name'] ?? '') ?>"
                                required
                            >

                        </div>

                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Last Name *
                            </label>

                            <input
                                type="text"
                                name="last_name"
                                class="form-control"
                                value="<?= htmlspecialchars($_POST['last_name'] ?? '') ?>"
                                required
                            >

                        </div>

                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Job Title *
                            </label>

                            <select
                                name="job_title"
                                class="form-select"
                                required
                            >

                                <option value="">
                                    -- Select Job Title --
                                </option>

                                <?php
                                $jobTitles = [
                                    'Doctor',
                                    'Emergency Physician',
                                    'Nurse',
                                    'Triage Nurse',
                                    'Clinical Officer',
                                    'Laboratory Technician',
                                    'Radiology Technician',
                                    'Pharmacist',
                                    'Administrator',
                                    'Other'
                                ];
                                ?>

                                <?php foreach ($jobTitles as $title): ?>

                                    <option
                                        value="<?= htmlspecialchars($title) ?>"
                                        <?= (($_POST['job_title'] ?? '') === $title) ? 'selected' : '' ?>
                                    >
                                        <?= htmlspecialchars($title) ?>
                                    </option>

                                <?php endforeach; ?>

                            </select>

                        </div>

                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Phone Number
                            </label>

                            <input
                                type="text"
                                name="phone_number"
                                class="form-control"
                                value="<?= htmlspecialchars($_POST['phone_number'] ?? '') ?>"
                                placeholder="Enter phone number"
                            >

                        </div>

                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Email Address
                            </label>

                            <input
                                type="email"
                                name="email"
                                class="form-control"
                                value="<?= htmlspecialchars($_POST['email'] ?? '') ?>"
                                placeholder="Enter email address"
                            >

                        </div>

                        <div class="col-md-6 mb-3">

                            <label class="form-label">
                                Employment Status
                            </label>

                            <select
                                name="employment_status"
                                class="form-select"
                            >

                                <option value="Active">Active</option>

                                <option value="Inactive">Inactive</option>

                            </select>

                        </div>

                    </div>

                    <div class="mt-3">

                        <button type="submit" class="btn btn-primary">
                            Register Staff
                        </button>

                        <a href="staff.php" class="btn btn-outline-secondary">
                            Cancel
                        </a>

                    </div>

                    <p class="text-muted mt-3 mb-0">
                        * Required fields.
                    </p>

                </form>

            </div>

        </div>

    </div>

</div>

</body>
</html>
