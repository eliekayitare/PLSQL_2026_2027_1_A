-- phase 4: report_pkg
-- package: report_pkg
-- Purpose: tuition (R10), student transcript and course report
-- Public: tuition_for_credits, tuition_for_student (student_transcript and course_report are added in 4.2 / 4.3)
-- 4.1 Tuition functions
CREATE OR REPLACE PACKAGE report_pkg AS
FUNCTION tuition_for_credits (p_credits NUMBER) RETURN NUMBER;
FUNCTION tuition_for_student (p_student_id NUMBER) RETURN NUMBER;
END;
/

SHOW ERRORS PACKAGE report_pkg

CREATE OR REPLACE PACKAGE BODY report_pkg AS
 -- tuition_for_credits
-- Purpose: credits multiplied by the tuition rate constant.
-- Parameters: p_credits (IN)
-- Rule: R10
FUNCTION tuition_for_credits (p_credits NUMBER) RETURN NUMBER IS
BEGIN
RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
END;
-- tuition_for_student
-- Purpose: tuition over the student's Active enrollments. It adds up the credits and calls tuition_for_credits.
-- Parameters: p_student_id (IN)
-- Rule: R10
FUNCTION tuition_for_student (p_student_id NUMBER) RETURN NUMBER IS
v_credits NUMBER;
BEGIN
SELECT NVL(SUM(c.credits), 0) INTO v_credits FROM enrollments e JOIN courses c ON c.course_id = e.course_id
WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active;
RETURN tuition_for_credits(v_credits);
END;
END;
/
SHOW ERRORS PACKAGE BODY report_pkg

-- 4.1 Compare with the Phase 0 tuition baseline
SELECT s.student_id, reg_util_pkg.student_name(s.student_id) AS full_name,
report_pkg.tuition_for_student(s.student_id) AS tuition_rwf FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010 ORDER BY s.student_id;

--4.2 student_transcript(p_student_id IN NUMBER).
--Purpose: tuition (R10), student transcript and course report
--Public: tuition_for_credits, tuition_for_student, student_transcript (course_report is added in 4.3)
CREATE OR REPLACE PACKAGE report_pkg AS FUNCTION tuition_for_credits (p_credits    NUMBER) RETURN NUMBER;
FUNCTION tuition_for_student (p_student_id NUMBER) RETURN NUMBER;
PROCEDURE student_transcript (p_student_id IN NUMBER);
END;
/
SHOW ERRORS PACKAGE report_pkg

CREATE OR REPLACE PACKAGE BODY report_pkg AS
-- tuition_for_credits
-- Purpose: credits multiplied by the tuition rate constant.
-- Parameters: p_credits (IN)
-- Rule: R10
FUNCTION tuition_for_credits (p_credits NUMBER) RETURN NUMBER IS
BEGIN
RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
END;
-- tuition_for_student
-- Purpose: tuition over the student's Active enrollments; 
-- tuition_for_credits.
-- Parameters: p_student_id (IN)
-- Rule: R10
FUNCTION tuition_for_student (p_student_id NUMBER) RETURN NUMBER IS
v_credits NUMBER;
BEGIN
SELECT NVL(SUM(c.credits), 0) INTO v_credits FROM enrollments e
JOIN courses c ON c.course_id = e.course_id WHERE e.student_id = p_student_id
AND e.status = reg_constants_pkg.c_status_active;
RETURN tuition_for_credits(v_credits);
END;
-- student_transcript
-- Purpose: print one line per course with a cursor FOR loop, then the GPA, the total credits and the tuition.
-- Parameters: p_student_id (IN)
-- Rules: R6 (letter grade), R7 (GPA shown), R10 (tuition)
PROCEDURE student_transcript (p_student_id IN NUMBER) IS
v_gpa students.gpa%TYPE;
v_credits NUMBER := 0;
BEGIN
BEGIN
SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
DBMS_OUTPUT.PUT_LINE('Unknown student: ' || p_student_id);
RETURN;
END;
DBMS_OUTPUT.PUT_LINE('TRANSCRIPT - ' || reg_util_pkg.student_name(p_student_id) || ' (ID ' || p_student_id || ')');
DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 34) || RPAD('Cr', 4) || RPAD('Score', 12) || 'Grade');
FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.status FROM enrollments e
JOIN courses c ON c.course_id = e.course_id WHERE e.student_id = p_student_id
ORDER BY c.course_code) LOOP
DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9) || RPAD(SUBSTR(r.course_name, 1, 32), 34) || RPAD(r.credits, 4)
|| RPAD(NVL(TO_CHAR(r.score, 'FM990.0'), 'Not graded'), 12) || NVL(reg_util_pkg.letter_grade(r.score), '-'));
IF r.status = reg_constants_pkg.c_status_active THEN
 v_credits := v_credits + r.credits;
END IF;
END LOOP;
DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
DBMS_OUTPUT.PUT_LINE('Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
END;
END;
/
SHOW ERRORS PACKAGE BODY report_pkg

-- 4.2 / 4.3 sample runs
SET SERVEROUTPUT ON SIZE UNLIMITED
EXEC report_pkg.student_transcript(1001)
EXEC report_pkg.course_report('Computer Science')


-- 4.3 course_report(p_department IN VARCHAR2 DEFAULT NULL)
-- Purpose: tuition (R10), student transcript and course report
-- PACKAGE : report_pkg
-- Purpose: tuition (R10), student transcript and course report
-- Public: tuition_for_credits, tuition_for_student, tudent_transcript, course_report
CREATE OR REPLACE PACKAGE report_pkg AS FUNCTION tuition_for_credits (p_credits NUMBER) RETURN NUMBER;
FUNCTION tuition_for_student (p_student_id NUMBER) RETURN NUMBER;
PROCEDURE student_transcript(p_student_id IN NUMBER);
PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END;
/
SHOW ERRORS PACKAGE report_pkg

CREATE OR REPLACE PACKAGE BODY report_pkg AS
-- tuition_for_credits 
-- Purpose : credits * tuition rate.
--Parameter: p_credits
-- Rule: R10.
FUNCTION tuition_for_credits (p_credits NUMBER) RETURN NUMBER IS
BEGIN
RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
END;
-- tuition_for_student 
-- Purpose: tuition over the student's Active enrollments. Calls tuition_for_credits
--Parameters: p_student_id
--Rule: R10.
FUNCTION tuition_for_student (p_student_id NUMBER) RETURN NUMBER IS
v_credits NUMBER;
BEGIN
SELECT NVL(SUM(c.credits), 0) INTO v_credits FROM enrollments e JOIN courses c ON c.course_id = e.course_id
WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active;
RETURN tuition_for_credits(v_credits);
END;

-- student_transcript
-- Purpose : one line per course (cursor FOR loop), then GPA, credits, tuition.
-- Parameter: p_student_id
-- Rules: R6 (grade), R7 (GPA shown), R10 (tuition)
PROCEDURE student_transcript(p_student_id IN NUMBER) IS
v_gpa students.gpa%TYPE;
v_credits NUMBER := 0;
BEGIN
BEGIN
SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
DBMS_OUTPUT.PUT_LINE('Unknown student: ' || p_student_id);
RETURN;
END;
DBMS_OUTPUT.PUT_LINE('TRANSCRIPT - ' || reg_util_pkg.student_name(p_student_id)
|| ' (ID ' || p_student_id || ')');
DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 34) || RPAD('Cr', 4)
|| RPAD('Score', 12) || 'Grade');
FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.status FROM enrollments e
JOIN courses c ON c.course_id = e.course_id WHERE e.student_id = p_student_id
ORDER BY c.course_code) LOOP
DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9) || RPAD(SUBSTR(r.course_name, 1, 32), 34) || RPAD(r.credits, 4)
|| RPAD(NVL(TO_CHAR(r.score, 'FM990.0'), 'Not graded'), 12) || NVL(reg_util_pkg.letter_grade(r.score), '-'));
IF r.status = reg_constants_pkg.c_status_active THEN
v_credits := v_credits + r.credits;      -- same basis as tuition (R10)
END IF;
END LOOP;
DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
DBMS_OUTPUT.PUT_LINE('Total credits :' || v_credits);
DBMS_OUTPUT.PUT_LINE('Tuition:' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
END;
-- course_report
-- Purpose: per course: seats left and grade distribution.
-- Parameter: p_department 
-- Uses: explicit outer cursor (OPEN/FETCH/CLOSE), inner cursor with parameter
PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
CURSOR c_courses IS
SELECT c.course_id, c.course_code, c.course_name FROM courses c WHERE p_department IS NULL
OR UPPER(c.department) = UPPER(TRIM(p_department))
ORDER BY c.course_code;
CURSOR c_enrollments (p_course_id NUMBER) IS
SELECT score FROM enrollments WHERE course_id = p_course_id;
v_course c_courses%ROWTYPE;
v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER; v_none NUMBER;
BEGIN
DBMS_OUTPUT.PUT_LINE('COURSE REPORT - '|| NVL(p_department, 'all departments'));
OPEN c_courses;
LOOP
FETCH c_courses INTO v_course;
EXIT WHEN c_courses%NOTFOUND;
v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_none := 0;
FOR e IN c_enrollments(v_course.course_id) LOOP
CASE reg_util_pkg.letter_grade(e.score)
WHEN 'A' THEN v_a := v_a + 1;
WHEN 'B' THEN v_b := v_b + 1;
WHEN 'C' THEN v_c := v_c + 1;
WHEN 'D' THEN v_d := v_d + 1;
WHEN 'F' THEN v_f := v_f + 1;
ELSE
v_none := v_none + 1;   -- NULL score = ungraded
END CASE;
END LOOP;
DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 9) || RPAD(SUBSTR(v_course.course_name, 1, 30), 32)
|| 'Seats left: ' || RPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), '-'), 4)
|| 'A:' || v_a || ' B:' || v_b || ' C:' || v_c || ' D:' || v_d || ' F:' || v_f || ' Ungraded:' || v_none);
END LOOP;
CLOSE c_courses;
END;
END;
/
SHOW ERRORS PACKAGE BODY report_pkg


