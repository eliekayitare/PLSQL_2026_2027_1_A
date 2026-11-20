SET SERVEROUTPUT ON;

-- Check the required student IDs
SELECT student_id, first_name, last_name, gpa, status
FROM students
WHERE student_id IN (1010, 1001, 1016, 1049, 1020, 1030, 1021, 1026)
ORDER BY student_id;

-- Check the required courses
SELECT course_id, course_code, course_name,
       max_students, department
FROM courses
WHERE course_code IN ('CS101', 'CS202', 'CS501', 'ENG101')
   OR course_id = 115
ORDER BY course_id;

-- Check the current database totals
SELECT COUNT(*) AS total_students FROM students;

SELECT COUNT(*) AS total_courses FROM courses;

SELECT COUNT(*) AS total_enrollments FROM enrollments;

SELECT COUNT(*) AS total_log_records FROM registrar_log;
SET SERVEROUTPUT ON;

-- PHASE 5: INTEGRATION TESTING

-- Start one transaction for all integration tests.
SAVEPOINT phase5_start;

-- Prepare a suspended student.
UPDATE students
SET status = 'Suspended'
WHERE student_id = 1049;

-- Prepare a full course.
UPDATE courses
SET max_students = 3
WHERE course_id = 115;

COMMIT;
--P1 succefull enrollments
DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1022,
        p_course_id  => 101,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P1 RESULT: ' || v_message);
END;
/
--P2 duplicate enrollments rejection
DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1022,
        p_course_id  => 101,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P2 RESULT: ' || v_message);
END;
/
-- gpa too low
--P4 — Suspended student rejection
DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1049,
        p_course_id  => 101,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P4 RESULT: ' || v_message);
END;
/
-- P5 course rejection
DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(1023, 115, v_message);

    DBMS_OUTPUT.PUT_LINE('P5 RESULT: ' || v_message);
END;
/
-- P6 — Invalid course rejection
DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1030,
        p_course_code => 'XX999',
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P6 RESULT: ' || v_message);
END;
/
-- p7 test overload
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Seats by ID (103): ' ||
        reg_util_pkg.seats_left(103)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Seats by code (CS202): ' ||
        reg_util_pkg.seats_left('CS202')
    );
END;
/
--p8 record a score for a student
DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 122,
        p_score => 87.3,
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P8 RESULT: ' || v_message);
END;
/
--P9 — Reject an invalid score
DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 31,
        p_score => 105,
        p_message => v_message
    );

    DBMS_OUTPUT.PUT_LINE('P9 RESULT: ' || v_message);
END;
/
--P10 — Recalculate a student’s GPA
SELECT s.student_id,
       s.first_name,
       s.last_name,
       s.gpa AS current_gpa,
       ROUND(AVG(e.score) / 25, 2) AS calculated_gpa,
       COUNT(e.score) AS graded_courses
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.status = 'Active'
  AND e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING COUNT(e.score) > 0
ORDER BY s.student_id;

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        p_student_id => 1022,
        p_old_gpa => v_old_gpa,
        p_new_gpa => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('P10 Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('P10 New GPA: ' || v_new_gpa);
END;
/
