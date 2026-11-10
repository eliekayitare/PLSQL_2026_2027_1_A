-- SCRIPT  : 04_batch_and_reports.sql   (Phase 3 - Cursors)
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Project : Assignment 4 - The AUCA Registrar Module
-- Run as  : LECTURER on XEPDB1 (after 01, 02 and 03)
-- Note    : R9 - the procedures never COMMIT. The test blocks below
--           ROLLBACK so the data stays as Phase 4 expects it.

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has at least
--           p_min_graded graded courses, and counts the results
-- Params : p_min_graded IN  NUMBER DEFAULT 1   minimum number of graded courses
--          p_changed    OUT NUMBER             GPAs that changed
--          p_unchanged  OUT NUMBER             GPAs that stayed the same
--          (students below the minimum are skipped and counted in neither)
-- Rules : R7 (through pr_recalculate_gpa), R8 (through pr_recalculate_gpa), R9
-- Author : MUTAMU KEZA Belinda | ID: 28774

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
)
IS
  c_active CONSTANT students.status%TYPE := 'Active';

  CURSOR c_students IS
    SELECT s.student_id,
           (SELECT COUNT(e.score)
            FROM   enrollments e
            WHERE  e.student_id = s.student_id) AS graded_courses
    FROM   students s
    WHERE  s.status = c_active
    ORDER  BY s.student_id;

  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  p_changed   := 0;
  p_unchanged := 0;

  FOR r IN c_students LOOP
    IF r.graded_courses >= p_min_graded THEN
      pr_recalculate_gpa(r.student_id, v_old, v_new);

      IF NVL(v_old, -1) <> NVL(v_new, -1) THEN
        p_changed   := p_changed + 1;
      ELSE
        p_unchanged := p_unchanged + 1;
      END IF;
    END IF;
  END LOOP;
END pr_recalculate_all_gpas;
/

-- PROCEDURE: pr_course_report
-- Purpose : prints, per course, instructor, seats left, number graded,
--           average score and grade distribution, then a department total

CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN courses.department%TYPE DEFAULT NULL
)
IS
  -- outer cursor: the courses of the department (all of them when NULL)
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor
    FROM   courses
    WHERE  p_department IS NULL OR department = p_department
    ORDER  BY course_code;

  -- inner cursor with a parameter: the enrollments of ONE course
  CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
    SELECT score
    FROM   enrollments
    WHERE  course_id = p_course_id;

  v_course c_courses%ROWTYPE;

  -- per-course counters
  v_graded NUMBER;
  v_sum    NUMBER;
  v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;

  -- department totals
  t_courses NUMBER := 0;
  t_graded  NUMBER := 0;
  t_sum     NUMBER := 0;
  t_a NUMBER := 0; t_b NUMBER := 0; t_c NUMBER := 0; t_d NUMBER := 0; t_f NUMBER := 0;

  FUNCTION f_avg (p_sum IN NUMBER, p_n IN NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(TO_CHAR(ROUND(p_sum / NULLIF(p_n, 0), 2), 'FM990.00'), 'n/a');
  END f_avg;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== COURSE REPORT: ' || NVL(p_department, 'All departments') || ' ===');

  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_graded := 0; v_sum := 0;
    v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

    FOR r IN c_enr(v_course.course_id) LOOP
      IF r.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + r.score;

        CASE fn_letter_grade(r.score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          WHEN 'F' THEN v_f := v_f + 1;
          ELSE NULL;
        END CASE;
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 9) || v_course.course_name
                         || ' | Instructor: ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('         Seats left: ' || fn_seats_left(v_course.course_id)
                         || ' | Graded: ' || v_graded
                         || ' | Avg: ' || f_avg(v_sum, v_graded)
                         || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c
                         || ' D:' || v_d || ' F:' || v_f);

    t_courses := t_courses + 1;
    t_graded  := t_graded + v_graded;
    t_sum     := t_sum + v_sum;
    t_a := t_a + v_a; t_b := t_b + v_b; t_c := t_c + v_c;
    t_d := t_d + v_d; t_f := t_f + v_f;
  END LOOP;
  CLOSE c_courses;

  IF t_courses = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || p_department);
  ELSE
    DBMS_OUTPUT.PUT_LINE('>>> TOTAL ' || NVL(p_department, 'ALL DEPARTMENTS') || ': '
                         || t_courses || ' courses | Graded: ' || t_graded
                         || ' | Avg: ' || f_avg(t_sum, t_graded)
                         || ' | A:' || t_a || ' B:' || t_b || ' C:' || t_c
                         || ' D:' || t_d || ' F:' || t_f);
  END IF;
END pr_course_report;
/

-- Compilation check: first query returns NO rows, second shows VALID

SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type = 'PROCEDURE'
ORDER  BY object_name;

-- 3.1 Test: default call, then named notation (p_min_graded => 3).
-- ROLLBACK between the calls so both start from the same data.

DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
BEGIN
  -- default p_min_graded (= 1): OUT parameters must be named to skip it
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Default (min 1)     : changed = ' || v_changed || ', unchanged = ' || v_unchanged);
  ROLLBACK;

  -- named notation
  pr_recalculate_all_gpas(p_min_graded => 3,
                          p_changed    => v_changed,
                          p_unchanged  => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Named (min 3)       : changed = ' || v_changed || ', unchanged = ' || v_unchanged);
  ROLLBACK;
END;
/

-- Data must be untouched: 1001 = 3.80, 1010 = 2.80, no log rows
SELECT student_id, gpa FROM students WHERE student_id IN (1001, 1010) ORDER BY student_id;
SELECT COUNT(*) AS log_rows FROM registrar_log;

-- 3.2 Test: positional, named and no argument

BEGIN
  pr_course_report('Computer Science');          -- positional
END;
/
BEGIN
  pr_course_report(p_department => 'English');   -- named
END;
/
BEGIN
  pr_course_report;                              -- no argument: all departments
END;
/
