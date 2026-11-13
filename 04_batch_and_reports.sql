-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose  : recalculates the GPA of every Active student who has
--            at least p_min_graded graded courses, and counts how
--            many GPAs changed and how many stayed the same
-- Params   : p_min_graded IN  NUMBER DEFAULT 1
--            p_changed    OUT NUMBER
--            p_unchanged  OUT NUMBER
-- Rules    : R7, R8, R9 (through pr_recalculate_gpa; no COMMIT or ROLLBACK)
-- Author   : IRAKOZE Nicole Promesse | ID: 29185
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

  FOR rec IN (SELECT s.student_id,
                     (SELECT COUNT(*)
                      FROM   enrollments e
                      WHERE  e.student_id = s.student_id
                      AND    e.score IS NOT NULL) AS graded_courses
              FROM   students s
              WHERE  s.status = 'Active'
              ORDER BY s.student_id)
  LOOP
    IF rec.graded_courses >= p_min_graded THEN
      pr_recalculate_gpa(rec.student_id, v_old, v_new);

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
-- Purpose  : prints a report per course (instructor, seats left, number
--            graded, average score, A-F distribution) and a department total
-- Params   : p_department IN courses.department%TYPE DEFAULT NULL
--            (NULL means all departments)
-- Rules    : R3 (via fn_seats_left), R6 (via fn_letter_grade), R9
-- Author   : IRAKOZE Nicole Promesse | ID: 29185
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
  p_department IN courses.department%TYPE DEFAULT NULL
) IS
  -- outer explicit cursor: the courses of the department (NULL = all)
  CURSOR c_courses IS
    SELECT course_id, course_code, course_name, instructor
    FROM   courses
    WHERE  p_department IS NULL
       OR  department = p_department
    ORDER BY course_code;

  -- inner cursor with a parameter: the enrollments of one course
  CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
    SELECT score
    FROM   enrollments
    WHERE  course_id = p_course_id;

  v_course  c_courses%ROWTYPE;
  v_graded  NUMBER;
  v_sum     NUMBER;
  v_a       NUMBER;
  v_b       NUMBER;
  v_c       NUMBER;
  v_d       NUMBER;
  v_f       NUMBER;
  v_avg     VARCHAR2(10);

  -- department totals
  v_courses NUMBER := 0;
  t_graded  NUMBER := 0;
  t_sum     NUMBER := 0;
  t_a       NUMBER := 0;
  t_b       NUMBER := 0;
  t_c       NUMBER := 0;
  t_d       NUMBER := 0;
  t_f       NUMBER := 0;
BEGIN
  DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || NVL(p_department, 'All departments'));
  DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');

  OPEN c_courses;
  LOOP
    FETCH c_courses INTO v_course;
    EXIT WHEN c_courses%NOTFOUND;

    v_graded := 0;  v_sum := 0;
    v_a := 0;  v_b := 0;  v_c := 0;  v_d := 0;  v_f := 0;

    FOR e IN c_enr(v_course.course_id) LOOP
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

    IF v_graded > 0 THEN
      v_avg := TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00');
    ELSE
      v_avg := 'n/a';
    END IF;

    DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' ' || v_course.course_name
      || ' | ' || v_course.instructor
      || ' | Seats left: ' || fn_seats_left(v_course.course_id)
      || ' | Graded: ' || v_graded
      || ' | Avg: ' || v_avg
      || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c || ' D:' || v_d || ' F:' || v_f);

    v_courses := v_courses + 1;
    t_graded  := t_graded + v_graded;
    t_sum     := t_sum + v_sum;
    t_a := t_a + v_a;  t_b := t_b + v_b;  t_c := t_c + v_c;
    t_d := t_d + v_d;  t_f := t_f + v_f;
  END LOOP;
  CLOSE c_courses;

  DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
  IF v_courses = 0 THEN
    DBMS_OUTPUT.PUT_LINE('No courses found for department ' || p_department);
  ELSE
    IF t_graded > 0 THEN
      v_avg := TO_CHAR(ROUND(t_sum / t_graded, 2), 'FM990.00');
    ELSE
      v_avg := 'n/a';
    END IF;
    DBMS_OUTPUT.PUT_LINE('TOTAL ' || NVL(p_department, 'All departments')
      || ': ' || v_courses || ' courses | Graded: ' || t_graded
      || ' | Avg: ' || v_avg
      || ' | A:' || t_a || ' B:' || t_b || ' C:' || t_c || ' D:' || t_d || ' F:' || t_f);
  END IF;
END pr_course_report;
/