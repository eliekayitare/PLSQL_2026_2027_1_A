-- ===========================================
-- PHASE 3: Batch processing and reports with cursors
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has at least
--           p_min_graded graded courses, and counts changed / unchanged GPAs
-- Params : p_min_graded IN NUMBER DEFAULT 1,
--          p_changed    OUT NUMBER,
--          p_unchanged  OUT NUMBER
-- Rules : R7, R8, R9
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
  p_min_graded IN  NUMBER DEFAULT 1,
  p_changed    OUT NUMBER,
  p_unchanged  OUT NUMBER)
IS
  v_old students.gpa%TYPE;
  v_new students.gpa%TYPE;
BEGIN
  p_changed   := 0;
  p_unchanged := 0;

  -- cursor FOR loop over all Active students
  FOR r IN (SELECT s.student_id,
                   (SELECT COUNT(*) FROM enrollments e
                     WHERE e.student_id = s.student_id
                     AND   e.score IS NOT NULL) AS graded
            FROM   students s
            WHERE  s.status = 'Active')
  LOOP
    IF r.graded >= p_min_graded THEN
      pr_recalculate_gpa(r.student_id, v_old, v_new);
      IF v_old = v_new OR (v_old IS NULL AND v_new IS NULL) THEN
        p_unchanged := p_unchanged + 1;
      ELSE
        p_changed := p_changed + 1;
      END IF;
    END IF;
  END LOOP;
END pr_recalculate_all_gpas;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a performance report per course and a department total
-- Params : p_department IN courses.department%TYPE DEFAULT NULL (NULL = all departments)
-- Rules : R3 (through fn_seats_left), R6 (through fn_letter_grade)
-- Author : AHISHAKIYE Levis | ID: 27972
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN courses.department%TYPE DEFAULT NULL)
IS
  -- explicit outer cursor
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor
    FROM   courses
    WHERE  p_department IS NULL OR department = p_department
    ORDER BY course_code;

  -- inner cursor with a parameter
  CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
    SELECT score FROM enrollments WHERE course_id = p_course_id;

  v_course  c_courses%ROWTYPE;
  v_graded  NUMBER;
  v_sum     NUMBER;
  v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
  t_courses NUMBER := 0;
  t_graded  NUMBER := 0;
  t_sum     NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: ' ||
                       NVL(p_department, 'ALL DEPARTMENTS') || ' =====');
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
          ELSE          v_f := v_f + 1;
        END CASE;
      END IF;
    END LOOP;

    t_courses := t_courses + 1;
    t_graded  := t_graded + v_graded;
    t_sum     := t_sum + v_sum;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name ||
                         ' | Instructor: ' || v_course.instructor);
    DBMS_OUTPUT.PUT_LINE('  Seats left: ' || fn_seats_left(v_course.course_id) ||
                         ' | Graded: ' || v_graded ||
                         ' | Average: ' ||
                         CASE WHEN v_graded > 0 THEN TO_CHAR(ROUND(v_sum / v_graded, 2))
                              ELSE 'n/a' END);
    DBMS_OUTPUT.PUT_LINE('  Grades -> A:' || v_a || ' B:' || v_b || ' C:' || v_c ||
                         ' D:' || v_d || ' F:' || v_f);
  END LOOP;
  CLOSE c_courses;

  DBMS_OUTPUT.PUT_LINE('--- TOTAL: ' || t_courses || ' course(s), ' || t_graded ||
                       ' graded, average ' ||
                       CASE WHEN t_graded > 0 THEN TO_CHAR(ROUND(t_sum / t_graded, 2))
                            ELSE 'n/a' END || ' ---');
EXCEPTION
  WHEN OTHERS THEN
    IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;
    RAISE;
END pr_course_report;
/

SHOW ERRORS

-- ===== Test calls =====
-- 3.1 Both calls run in the same transaction, then ROLLBACK restores the lab GPAs.
-- The OUT parameters follow a defaulted parameter, so named notation is used.
DECLARE
  v_ch NUMBER;
  v_un NUMBER;
BEGIN
  pr_recalculate_all_gpas(p_changed => v_ch, p_unchanged => v_un);                    -- default (min 1)
  DBMS_OUTPUT.PUT_LINE('Default: changed=' || v_ch || ', unchanged=' || v_un);

  pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_ch, p_unchanged => v_un); -- named notation
  DBMS_OUTPUT.PUT_LINE('Min 3  : changed=' || v_ch || ', unchanged=' || v_un);
END;
/
ROLLBACK;

-- 3.2 Course reports: positional, named, and no argument
BEGIN pr_course_report('Computer Science'); END;               -- positional
/
BEGIN pr_course_report(p_department => 'English'); END;        -- named
/
BEGIN pr_course_report; END;                                   -- no argument (all departments)
/
