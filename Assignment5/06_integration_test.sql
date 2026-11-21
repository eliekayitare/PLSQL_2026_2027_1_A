-- Phase5: Integration Test and Package Management 
--  06_integration_test.sql
-- Purpose: Test registrar and report package
--author:Gashemeza James | 20252SEN062
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

UPDATE courses
SET max_students = 3
WHERE course_id = 115;

--P1
DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1010,
        p_course_id  => 103,
        p_message    => v_message
    );
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

--P2
DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1001,
        p_course_code => 'CS101',
        p_message     => v_message
    );
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

--package3
DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1016,
        p_course_code => 'CS501',
        p_message     => v_message
    );
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
--===package4-==

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1049,
        p_course_id  => 104,
        p_message    => v_message
    );
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

---==P5--===

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1020,
        p_course_code => 'ENG101',
        p_message     => v_message
    );
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

---P 6----

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1030,
        p_course_code => 'XX999',
        p_message     => v_message
    );
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

--P_7--
SELECT
reg_util_pkg.seats_left(103) AS seats_by_id,
reg_util_pkg.seats_left('CS202') AS seats_by_code
FROM dual;

--P__8
DECLARE
    v_enrollment_id NUMBER;
    v_message VARCHAR2(300);
BEGIN
    SELECT enrollment_id
    INTO v_enrollment_id
    FROM enrollments
    WHERE student_id = 1010
      AND course_id = 103;
    registrar_pkg.record_score(
        p_enrollment_id => v_enrollment_id,
        p_score         => 87.3,
        p_message       => v_message
    );
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

--package-9---

DECLARE
    v_message VARCHAR2(300);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 5,
        p_score         => 105,
        p_message       => v_message
    );
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

--PACKAGE--10

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        p_student_id => 1010,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/

--p11-
SELECT
student_id,
reg_util_pkg.format_rwf(
report_pkg.tuition_for_student(student_id) ) AS tuition
FROM students
WHERE student_id IN (1001, 1010)
ORDER BY student_id;

--P12--

BEGIN
    registrar_pkg.print_session_summary;
END;
/

---P13--
BEGIN
 registrar_pkg.reset_session;
registrar_pkg.print_session_summary;
END;
/

--P14--
SET SERVEROUTPUT ON;

DECLARE
    v_result VARCHAR2(100);
BEGIN
    v_result := registrar_pkg.can_enroll(1010, 103);
    DBMS_OUTPUT.PUT_LINE(v_result);
END;
/

---P15--
rollback;

select count(*) from enrollments;


SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT COUNT(*) AS test_log_rows
FROM registrar_log
WHERE details LIKE '%1010%'
   OR details LIKE '%CS202%';
   
   SELECT log_id, action, student_id, course_id, details
FROM registrar_log
ORDER BY log_id;
