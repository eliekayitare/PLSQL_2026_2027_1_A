How it’s organised. The scripts are layered, and each layer only uses the ones below it. Script 01 creates the log table and takes a snapshot of the data. Script 02 holds the small read-only functions. Script 03 holds the procedures that change data, and they’re built from those functions. pr_enroll_student asks fn_can_enroll, which asks fn_seats_left. pr_record_score uses pr_round_score and fn_letter_grade. Every procedure writes to the log through pr_log_action, so the insert into REGISTRAR_LOG exists in exactly one place. Script 04 builds batch work on top: pr_recalculate_all_gpas just calls pr_recalculate_gpa in a loop.

Why VARCHAR2 and not BOOLEAN. Oracle 21c SQL has no BOOLEAN type, only PL/SQL does. So SELECT fn_can_enroll(student_id, 110) FROM students only works if the function returns something SQL understands. If it returned BOOLEAN, that query would fail with an invalid datatype error. Also, TRUE/FALSE can only say “no”, while a string can say why: ‘COURSE FULL’, ‘GPA TOO LOW’. pr_enroll_student puts that reason straight into the message and the log.

Why there’s no COMMIT inside the procedures (R9). The caller decides when to save. The Registration Day script depends on this: it runs about fifteen operations and then undoes them all with one ROLLBACK. If any procedure committed on its own, that ROLLBACK couldn’t undo its work, and the test would give different results each time you ran it.

Why pr_record_score uses MAX() and then checks SQL%ROWCOUNT. I need the old score for the log message. A normal SELECT ... INTO raises NO_DATA_FOUND when the ID doesn’t exist. MAX() over zero rows quietly returns NULL instead. That lets the UPDATE run, and SQL%ROWCOUNT = 0 then detects the missing enrollment, which is the method the brief asks for.

Why the tests in 03 and 04 end with ROLLBACK. pr_recalculate_all_gpas really changes GPAs. If those changes stayed, student 1001’s GPA wouldn’t be 3.80 when Phase 4 starts, and T12 (3.80 → 3.57) would fail.

Why the report counts grades from the score. Some stored grades disagree with rule R6. Enrollment 2 has a score of 88 but is marked ‘A’. So the report works out each letter with fn_letter_grade(score), which follows the rule.
The assignment was smooth and sharpened me even further from what we had seen in the class. 
