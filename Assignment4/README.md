The AUCA Registrar Module: Summary of Work

Phase 0: Setup and SQL Baseline. created the REGISTRAR_LOG table with a CHECK constraint on allowed actions, plus a sequence for log IDs. then wrote three baseline queries: a capacity overview using a LEFT JOIN so empty courses appear, a GPA check comparing stored values to the R7 calculation, and a “waiting for grades” list using EXISTS. These snapshots give the Registrar data to compare against the module’s later results.

Phase 1: Helper Functions. built five read-only functions: fn_letter_grade, fn_student_name, fn_seats_left, fn_student_average, and fn_can_enroll. The last one checks rules R1 to R4 in the required order and returns VARCHAR2 rather than BOOLEAN, because the reason text is useful and a BOOLEAN function cannot be called from a SQL SELECT.

Phase 2: Core Procedures. created pr_log_action, pr_round_score, pr_enroll_student, pr_record_score, and pr_recalculate_gpa, which enforce the business rules and write every change to the log (R8) Details such as copying the IN parameter to a local variable and reading SQL%ROWCOUNT right after the UPDATE keep them correct.

Phase 3: Batch Processing and Reports. pr_recalculate_all_gpas uses a cursor FOR loop to recalculate GPAs for Active students, counting how many changed and how many stayed the same. pr_course_report uses an outer explicit cursor and a parameterized inner cursor to print per-course statistics and a department total.

Phase 4: Registration Day Test. The integration script sets up test conditions, runs seven enrollment requests through a cursor loop, records scores, recalculates GPAs, and prints a report.The 15-row test table is filled in from its output and added to the PDF report.