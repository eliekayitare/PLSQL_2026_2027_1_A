/* ============================================================================
   ASSIGNMENT 4 - THE AUCA REGISTRAR MODULE
   Script  : 04_batch_and_reports.sql   (Phase 3 - Batch processing and
             reports with cursors)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : batch GPA recalculation for every Active student
-- Params  : p_min_graded IN  NUMBER DEFAULT 1  (minimum graded courses needed)
--           p_changed    OUT NUMBER            (GPAs that changed)
--           p_unchanged  OUT NUMBER            (GPAs that stayed the same)
-- Rules   : R7 and R8 (through pr_recalculate_gpa), R9
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
)
IS
  -- The number of graded courses is computed in the cursor query, so the
  -- loop body does not need an extra SELECT for every student.
  CURSOR c_active IS
    SELECT s.student_id,
           (SELECT COUNT(*)
              FROM enrollments e
             WHERE e.student_id = s.student_id
               AND e.score IS NOT NULL) AS graded_count
      FROM students s
     WHERE s.status = 'Active'
     ORDER BY s.student_id;

  v_old  students.gpa%TYPE;
  v_new  students.gpa%TYPE;
BEGIN
  p_changed   := 0;
  p_unchanged := 0;

  FOR r IN c_active LOOP
    IF r.graded_count >= p_min_graded THEN
      pr_recalculate_gpa(r.student_id, v_old, v_new);

      IF (v_old IS NULL AND v_new IS NOT NULL) OR v_new != v_old THEN
        p_changed := p_changed + 1;
      ELSE
        p_unchanged := p_unchanged + 1;
      END IF;
    END IF;
  END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a per-course report (seats, grading, grade distribution)
--           with a total line for each department
-- Params  : p_department IN courses.department%TYPE DEFAULT NULL
--           (NULL = all departments)
-- Rules   : R3 (fn_seats_left), R6 (fn_letter_grade)
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN courses.department%TYPE DEFAULT NULL
)
IS
  -- Outer explicit cursor: courses of one department, or all of them.
  CURSOR c_courses IS
    -- REPLACE: some instructor names in the data contain a line break
    -- (e.g. 'Dr.'||CHR(10)||'Brown'), which would split the printed line.
    SELECT course_id, course_code, course_name,
           REPLACE(instructor, CHR(10), ' ') AS instructor, department
      FROM courses
     WHERE p_department IS NULL OR department = p_department
     ORDER BY department, course_code;

  -- Inner cursor with a parameter: enrollments of one course.
  CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
    SELECT score
      FROM enrollments
     WHERE course_id = p_course_id;

  v_course     c_courses%ROWTYPE;
  v_prev_dept  courses.department%TYPE;

  -- per-course counters
  v_graded     NUMBER;
  v_sum        NUMBER;
  v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;

  -- per-department counters
  t_courses    NUMBER := 0;
  t_graded     NUMBER := 0;
  t_sum        NUMBER := 0;
  t_a NUMBER := 0; t_b NUMBER := 0; t_c NUMBER := 0;
  t_d NUMBER := 0; t_f NUMBER := 0;

  PROCEDURE print_dept_total IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL (' || v_prev_dept || '): '
      || t_courses || ' course(s), ' || t_graded || ' graded, average '
      || NVL(TO_CHAR(ROUND(t_sum / NULLIF(t_graded, 0), 2)), 'n/a')
      || ' | A=' || t_a || ' B=' || t_b || ' C=' || t_c
      || ' D=' || t_d || ' F=' || t_f);
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
    t_courses := 0; t_graded := 0; t_sum := 0;
    t_a := 0; t_b := 0; t_c := 0; t_d := 0; t_f := 0;
  END print_dept_total;
BEGIN
  DBMS_OUTPUT.PUT_LINE('COURSE REPORT - '
                       || NVL(p_department, 'ALL DEPARTMENTS'));
  DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));

  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    -- Department break: close the previous department before a new one.
    IF v_prev_dept IS NOT NULL AND v_course.department != v_prev_dept THEN
      print_dept_total;
    END IF;
    IF v_prev_dept IS NULL OR v_course.department != v_prev_dept THEN
      DBMS_OUTPUT.PUT_LINE('Department: ' || v_course.department);
    END IF;
    v_prev_dept := v_course.department;

    v_graded := 0; v_sum := 0;
    v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

    FOR e IN c_enrollments(v_course.course_id) LOOP
      IF e.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + e.score;
        CASE fn_letter_grade(e.score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          ELSE          v_f := v_f + 1;
        END CASE;
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('  ' || v_course.course_code || ' - '
                         || v_course.course_name);
    DBMS_OUTPUT.PUT_LINE('    Instructor : ' || v_course.instructor
                         || ' | Seats left: ' || fn_seats_left(v_course.course_id));
    DBMS_OUTPUT.PUT_LINE('    Graded     : ' || v_graded
                         || ' | Average: '
                         || NVL(TO_CHAR(ROUND(v_sum / NULLIF(v_graded, 0), 2)), 'n/a')
                         || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c
                         || ' D=' || v_d || ' F=' || v_f);

    t_courses := t_courses + 1;
    t_graded  := t_graded + v_graded;
    t_sum     := t_sum + v_sum;
    t_a := t_a + v_a; t_b := t_b + v_b; t_c := t_c + v_c;
    t_d := t_d + v_d; t_f := t_f + v_f;
  END LOOP;

  IF c_courses%ROWCOUNT = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || p_department);
  ELSE
    print_dept_total;
  END IF;

  CLOSE c_courses;
EXCEPTION
  WHEN OTHERS THEN
    IF c_courses%ISOPEN THEN
      CLOSE c_courses;
    END IF;
    RAISE;
END pr_course_report;
/

SHOW ERRORS

-- ============================================================================
-- Tests for Phase 3
-- ============================================================================

-- 3.1  Batch GPA - once with the default, once with named notation.
--      ROLLBACK between the two runs so both start from the same data
--      (otherwise the second run would see GPAs already fixed by the first).
DECLARE
  v_changed   NUMBER;
  v_unchanged NUMBER;
BEGIN
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Default (p_min_graded = 1): changed = ' || v_changed
                       || ', unchanged = ' || v_unchanged);
  ROLLBACK;

  pr_recalculate_all_gpas(p_min_graded => 3,
                          p_changed    => v_changed,
                          p_unchanged  => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Named (p_min_graded => 3) : changed = ' || v_changed
                       || ', unchanged = ' || v_unchanged);
  ROLLBACK;
END;
/

-- 3.2  Course report - positional, named, and no argument
BEGIN
  pr_course_report('Computer Science');                 -- positional
  DBMS_OUTPUT.PUT_LINE(CHR(10));
  pr_course_report(p_department => 'English');          -- named
  DBMS_OUTPUT.PUT_LINE(CHR(10));
  pr_course_report;                                     -- default (all)
END;
/
