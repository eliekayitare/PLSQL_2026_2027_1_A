-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : recalculates the GPA of every Active student with enough graded courses
-- Params   : p_min_graded IN NUMBER DEFAULT 1
--            p_changed    OUT NUMBER  (GPAs that changed)
--            p_unchanged  OUT NUMBER  (GPAs that stayed the same)
-- Rules    : R7, R8 (via pr_recalculate_gpa), R9 (no COMMIT/ROLLBACK)
-- Author   : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER
) IS
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  p_changed   := 0;
  p_unchanged := 0;

  FOR r IN (SELECT s.student_id
            FROM   students s
            WHERE  s.status = 'Active'
            AND    (SELECT COUNT(*)
                    FROM   enrollments e
                    WHERE  e.student_id = s.student_id
                    AND    e.score IS NOT NULL) >= p_min_graded
            ORDER  BY s.student_id)
  LOOP
    pr_recalculate_gpa(r.student_id, v_old, v_new);
    IF NVL(v_old, -1) <> NVL(v_new, -1) THEN
      p_changed := p_changed + 1;
    ELSE
      p_unchanged := p_unchanged + 1;
    END IF;
  END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose  : prints enrollment/grade statistics per course and a department total
-- Params   : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
-- Rules    : R6 (via fn_letter_grade), R9
-- Author   : Mugisha David ID: 28351
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN VARCHAR2 DEFAULT NULL
) IS
  -- outer explicit cursor
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor
    FROM   courses
    WHERE  p_department IS NULL OR department = p_department
    ORDER  BY course_code;

  -- inner cursor with a parameter
  CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
    SELECT enrollment_id, score
    FROM   enrollments
    WHERE  course_id = p_course_id;

  v_course  c_courses%ROWTYPE;
  v_graded  NUMBER;
  v_sum     NUMBER;
  v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
  v_letter  VARCHAR2(1);

  t_courses NUMBER := 0;
  t_graded  NUMBER := 0;
  t_sum     NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS') || ' ===');

  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_graded := 0; v_sum := 0;
    v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

    FOR e IN c_enr(v_course.course_id) LOOP
      IF e.score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum    := v_sum + e.score;
        v_letter := fn_letter_grade(e.score);
        CASE v_letter
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          ELSE          v_f := v_f + 1;
        END CASE;
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
      v_course.course_code || ' - ' || v_course.course_name ||
      ' | Instructor: ' || v_course.instructor ||
      ' | Seats left: ' || fn_seats_left(v_course.course_id) ||
      ' | Graded: ' || v_graded ||
      ' | Avg: ' || CASE WHEN v_graded > 0 THEN TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00') ELSE 'n/a' END ||
      ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);

    t_courses := t_courses + 1;
    t_graded  := t_graded + v_graded;
    t_sum     := t_sum + v_sum;
  END LOOP;
  CLOSE c_courses;

  DBMS_OUTPUT.PUT_LINE(
    'TOTAL ' || NVL(p_department, 'ALL DEPARTMENTS') ||
    ': courses=' || t_courses || ', graded=' || t_graded ||
    ', avg=' || CASE WHEN t_graded > 0 THEN TO_CHAR(ROUND(t_sum / t_graded, 2), 'FM990.00') ELSE 'n/a' END);
END pr_course_report;
/
---=======================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
  v_changed NUMBER; v_unchanged NUMBER;
BEGIN
  -- default p_min_graded: it comes first but has a default, so use NAMED notation for the OUT params
  pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Default: changed=' || v_changed || ', unchanged=' || v_unchanged);

  pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
  DBMS_OUTPUT.PUT_LINE('Min 3  : changed=' || v_changed || ', unchanged=' || v_unchanged);
END;
/
ROLLBACK;

BEGIN pr_course_report('Computer Science'); END;
/
BEGIN pr_course_report(p_department => 'English'); END;
/
BEGIN pr_course_report; END;
/