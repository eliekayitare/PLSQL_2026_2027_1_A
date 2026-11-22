
<?php
$currentPage = basename($_SERVER['PHP_SELF']);
?>

<div class="sidebar">

    <div class="sidebar-brand">
        <h4>RMRTH</h4>
        <small>WAITING TIME SYSTEM</small>
    </div>

    <ul class="sidebar-menu">

        <li>
            <a href="dashboard.php"
               class="<?= $currentPage === 'dashboard.php' ? 'active' : '' ?>">
                <span>▦</span>
                Dashboard
            </a>
        </li>

        <li>
            <a href="patients.php"
               class="<?= in_array($currentPage, ['patients.php', 'add_patient.php']) ? 'active' : '' ?>">
                <span>♙</span>
                Patients
            </a>
        </li>

        <li>
            <a href="visits.php"
               class="<?= in_array($currentPage, ['visits.php', 'add_visit.php']) ? 'active' : '' ?>">
                <span>▤</span>
                Emergency Visits
            </a>
        </li>

        <li>
            <a href="staff.php"
               class="<?= in_array($currentPage, ['staff.php', 'add_staff.php']) ? 'active' : '' ?>">
                <span>♧</span>
                Staff
            </a>
        </li>

        <li>
            <a href="departments.php"
               class="<?= in_array($currentPage, ['departments.php', 'add_department.php']) ? 'active' : '' ?>">
                <span>⌂</span>
                Departments
            </a>
        </li>

        <li>
            <a href="triage.php"
               class="<?= $currentPage === 'triage.php' ? 'active' : '' ?>">
                <span>✚</span>
                Triage Levels
            </a>
        </li>

        <li>
            <a href="waiting_times.php"
               class="<?= in_array($currentPage, ['waiting_times.php', 'record_provider_time.php']) ? 'active' : '' ?>">
                <span>◷</span>
                Waiting Times
            </a>
        </li>

        <li>
            <a href="reports.php"
               class="<?= $currentPage === 'reports.php' ? 'active' : '' ?>">
                <span>▥</span>
                Reports & Analytics
            </a>
        </li>

        <li>
            <a href="users.php"
               class="<?= $currentPage === 'users.php' ? 'active' : '' ?>">
                <span>♙</span>
                User Management
            </a>
        </li>

        <li>
            <a href="add_user.php"
               class="<?= $currentPage === 'add_user.php' ? 'active' : '' ?>">
                <span>＋</span>
                Create User Account
            </a>
        </li>

        <li>
            <a href="settings.php"
               class="<?= $currentPage === 'settings.php' ? 'active' : '' ?>">
                <span>⚙</span>
                System Settings
            </a>
        </li>

        <li>
            <a href="logout.php">
                <span>⇥</span>
                Logout
            </a>
        </li>

    </ul>

</div>
