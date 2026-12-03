-- phase 5:Integration Test and Package Management
-- 5.1 integration_test
--Purpose: P1-P15 in ONE transaction, then ROLLBACK and proof
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
-- Markers taken before the test (used for the P15 proof)
VARIABLE v_log_before NUMBER
BEGIN
SELECT NVL(MAX(log_id), 0) INTO :v_log_before FROM registrar_log;
END;
/
SELECT COUNT(*) AS enrollments_before FROM enrollments; 
-- Test conditions (rolled back at the end)
UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
UPDATE courses  SET max_students = 3 WHERE course_id  = 115;
DECLARE
v_msg VARCHAR2(400);
v_enr NUMBER;
v_old NUMBER;
v_new NUMBER;
v_s1 NUMBER;
v_s2 NUMBER;
v_before NUMBER;
v_after NUMBER;
PROCEDURE show(p_id VARCHAR2, p_expected VARCHAR2, p_actual VARCHAR2) IS
BEGIN
DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 4) || '| expected: ' || RPAD(p_expected, 34) || '| actual: ' || p_actual || '  => '
|| CASE WHEN INSTR(p_actual, p_expected) > 0 THEN 'PASS' ELSE 'FAIL' END);
END;
BEGIN
-- P1 .. P6: enrollments
registrar_pkg.enroll_student(1010, 103, v_msg);
show('P1', 'Enrolled', v_msg);
SELECT enrollment_id INTO v_enr FROM enrollments WHERE student_id = 1010 AND course_id = 103;
registrar_pkg.enroll_student(1001, 'CS101', v_msg);
show('P2', 'Rejected: ALREADY ENROLLED', v_msg);
registrar_pkg.enroll_student(1016, 'CS501', v_msg);
show('P3', 'Rejected: GPA TOO LOW', v_msg);
registrar_pkg.enroll_student(1049, 104, v_msg);
show('P4', 'Rejected: STUDENT NOT ACTIVE', v_msg);
registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
show('P5', 'Rejected: COURSE FULL', v_msg);
registrar_pkg.enroll_student(1030, 'XX999', v_msg);
show('P6', 'Rejected: COURSE NOT FOUND', v_msg);
-- P7: both seats_left versions
v_s1 := reg_util_pkg.seats_left(103);
v_s2 := reg_util_pkg.seats_left('CS202');
show('P7', '14 / 14', v_s1 || ' / ' || v_s2);
-- P8: score rounding and grade
registrar_pkg.record_score(v_enr, 87.3, v_msg);
show('P8', 'Score saved: 87.5 (B)', v_msg);
-- P9: invalid score, stored score unchanged
SELECT score INTO v_before FROM enrollments WHERE enrollment_id = 5;
registrar_pkg.record_score(5, 105, v_msg);
SELECT score INTO v_after  FROM enrollments WHERE enrollment_id = 5;
show('P9', 'Rejected', v_msg || ' (score unchanged: '
|| CASE WHEN (v_before IS NULL AND v_after IS NULL) OR v_before = v_after THEN 'yes' ELSE 'NO' END || ')');
-- P10: GPA
registrar_pkg.recalculate_gpa(1010, v_old, v_new);
show('P10', '2.80 -> 3.05', TO_CHAR(v_old, 'FM0.00') || ' -> ' || TO_CHAR(v_new, 'FM0.00'));
-- P11: tuition
show('P11', 'RWF 2,100,000 / RWF 1,500,000', reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) || ' / ' ||
reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));
-- P12 summary
DBMS_OUTPUT.PUT_LINE('P12 summary:');
registrar_pkg.print_session_summary;
END;
/

ROLLBACK;
 
-- P15: proof
SELECT COUNT(*) AS enrollments_after FROM enrollments;
SELECT COUNT(*) AS test_log_rows FROM registrar_log WHERE log_id > :v_log_before;
SELECT student_id, status FROM students WHERE student_id = 1049;               
SELECT course_id, max_students FROM courses WHERE course_id = 115;             
--PROMPT Summary after ROLLBACK (before reset_session)
EXEC registrar_pkg.print_session_summary

-- P13: reset, then summary
--PROMPT P13: after reset_session
EXEC registrar_pkg.reset_session
EXEC registrar_pkg.print_session_summary


