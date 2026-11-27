AUCA Registrar Management System
About the Project
The AUCA Registrar Management System is a database project developed using Oracle PL/SQL. It brings together important academic activities such as student enrollment, course information, grades, GPA calculation, tuition fees, and academic reports.

The aim is to make these activities easier to manage while keeping the database organized. The project was completed in different phases, with each phase focusing on one part of the system.
Project Phases
Phase 0: Setup and Baseline
File: 01_setup_and_baseline.sql

This phase checks whether the registrar log table and its sequence already exist. If they are already in the database, the script keeps and reuses them. It also provides starting information about student enrollments, credits, tuition fees, grade distribution, and existing database objects. These results are used later to check the reports.
Phase 1: Constants Package
File: 02_reg_constants_pkg.sql

This package stores the common values used throughout the system. These include grade boundaries, the pass mark, score limits, GPA rules, tuition fees, student and enrollment statuses, and log action names. Keeping these values in one place helps the other packages follow the same rules.
Phase 2: Utility Package
File: 03_reg_util_pkg.sql

This package contains reusable functions for common tasks. These include calculating letter grades, rounding scores to the nearest 0.5, finding and formatting student names, checking available course seats, and displaying amounts in Rwandan Francs. The functions can also be used in SQL queries because they do not change database records.
Phase 3: Registrar Package
File: 04_registrar_pkg.sql

This package handles the main registrar activities. It checks whether students meet the enrollment requirements, processes enrollment requests, records scores, and recalculates GPAs. It also records actions in the log table and keeps counters for successful and rejected operations during a session.
Phase 4: Reporting Package
File: 05_report_pkg.sql

This package prepares information about students and courses. It calculates tuition fees, displays student transcripts, and produces course reports. The reports include details such as grades, ungraded enrollments, available seats, credits, GPA, and tuition.
Phase 5.1: Integration Testing
File: 06_integration_test.sql

This phase checks how the different parts of the system work together. It runs several test cases, including successful enrollment, rejected enrollment, score recording, invalid scores, and GPA updates. It also checks whether the actions are saved in the log table.

After the tests, the script uses ROLLBACK to restore the database records and checks that the original data has been returned. The results showed 70 enrollments after rollback, no test log rows, student 1049 back to Active, and course 115 back to its original capacity of 35. The session counters remained unchanged after rollback and were cleared separately using reset_session.

The tests also showed that the private can_enroll procedure cannot be called from outside the package because it is not part of the public package specification.
Phase 5.2: Package Management
File: 07_package_management.sql

This phase checks the status of the packages, their source code line counts, and their dependencies. It also recompiles the body of registrar_pkg and confirms that it remains VALID.

The script checks whether the old Assignment 4 functions and procedures are still being used before attempting to remove them. In this run, no old objects were found to drop, and the final list showed the four new packages along with other lab and Oracle objects.
Main Features
- Checks student and course details before enrollment.
- Prevents enrollment when a student does not meet the required conditions.
- Tracks course capacity and available seats.
- Records scores and calculates letter grades.
- Recalculates student GPAs when graded results are available.
- Calculates tuition based on active enrolled credits.
- Produces student transcripts and course reports.
- Keeps a record of registrar activities.
- Tests the packages and checks their dependencies.
Technologies Used
- Oracle Database
- SQL and PL/SQL
- Oracle SQL Developer
Conclusion
This project brings different database concepts together to support common registrar tasks. It uses packages, functions, procedures, cursors, and SQL queries to keep the work organized and reusable. The testing and package management phases also help check that the system works as expected and that the database objects are properly managed.