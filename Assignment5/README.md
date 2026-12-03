Phase 0, Setup and baseline: This phase makes sure the REGISTRAR_LOG table and its sequence exist, and creates them only if they are missing. It also runs three plain SQL queries (tuition, grade distribution, current standalone objects) so you can compare their output with what your packages produce later.

Phase 1, reg_constants_pkg: This is a specification-only package that holds every fixed value of the module (grade boundaries, score range, GPA numbers, tuition rate, statuses, log action names) as constants. Keeping them in one place means a rule change is made once instead of being searched for in every package.

Phase 2, reg_util_pkg: This package holds the shared read-only functions (letter grade, rounding, student name, seats left, RWF formatting), so they can be used inside a SELECT. The two versions of student_name and seats_left are overloaded, so the same name works with different parameters, and the code-based seats_left reuses the id-based one.

Phase 3, registrar_pkg: This package contains the enrollment, score and GPA logic, and only the interface is public, while can_enroll and log_action stay private. It also keeps session counters in package variables, and an initialization section runs once per session to record the start time and the current semester.

Phase 4, report_pkg: This package calculates tuition from credits using the constant rate, and tuition_for_student reuses tuition_for_credits. It also prints a student transcript with a cursor FOR loop and a course report with an explicit outer cursor and a parameterised inner cursor.

Phase 5, Integration test and package management: The integration test runs P1–P15 in one transaction through the packages, then rolls back and proves the data is back to 75 enrollments and an empty log. The management script lists the packages with their status and dependencies, recompiles the body, and drops the old standalone objects only when nothing depends on them.