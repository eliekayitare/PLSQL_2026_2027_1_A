-- =====================================================================
-- INSY 8311 - Assignment 4 : AUCA Registrar Module
-- Script  : 04_batch_and_reports.sql   (Phase 3 - cursors)
-- Author  : Umubyeyi Alida | ID: 26459

-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : batch GPA recalculation for all Active students
-- Params  : p_min_graded IN  NUMBER DEFAULT 1  (minimum graded courses a
--                                               student needs to be
--                                               processed)
--           p_changed    OUT NUMBER  (GPAs that changed)
--           p_unchanged  OUT NUMBER  (GPAs recalculated but identical)
-- Rules   : R7 and R8 (through pr_recalculate_gpa), R9
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
   p_min_graded IN  NUMBER DEFAULT 1,
   p_changed    OUT NUMBER,
   p_unchanged  OUT NUMBER
)
IS
   v_old_gpa  students.gpa%TYPE;
   v_new_gpa  students.gpa%TYPE;

   CURSOR c_active IS
      SELECT s.student_id,
             (SELECT COUNT(*)
              FROM   enrollments e
              WHERE  e.student_id = s.student_id
              AND    e.score IS NOT NULL) AS graded_count
      FROM   students s
      WHERE  s.status = 'Active'
      ORDER  BY s.student_id;
BEGIN
   p_changed   := 0;
   p_unchanged := 0;

   FOR r IN c_active LOOP
      IF r.graded_count >= p_min_graded THEN
         pr_recalculate_gpa(r.student_id, v_old_gpa, v_new_gpa);

         IF (v_old_gpa IS NULL AND v_new_gpa IS NOT NULL)
            OR v_new_gpa != v_old_gpa THEN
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
-- Purpose : per-course report (instructor, seats left, graded count,
--           average score, A-F distribution) with a total line per
--           department
-- Params  : p_department IN VARCHAR2 DEFAULT NULL  (NULL = all departments)
-- Rules   : R3 (fn_seats_left), R6 (fn_letter_grade); read-only
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
   p_department IN VARCHAR2 DEFAULT NULL
)
IS
   -- outer explicit cursor: courses of the department (or all)
   CURSOR c_courses IS
      SELECT course_id, course_code, course_name, instructor, department
      FROM   courses
      WHERE  p_department IS NULL
      OR     department = p_department
      ORDER  BY department, course_code;

   -- inner cursor with a parameter: enrollments of one course
   CURSOR c_enroll (p_course_id courses.course_id%TYPE) IS
      SELECT enrollment_id, score
      FROM   enrollments
      WHERE  course_id = p_course_id
      ORDER  BY enrollment_id;

   v_course     c_courses%ROWTYPE;
   v_curr_dept  courses.department%TYPE;
   v_found      BOOLEAN := FALSE;

   -- per course
   v_enrolled  NUMBER; v_graded NUMBER; v_sum NUMBER;
   v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;

   -- per department
   d_courses  NUMBER := 0; d_enrolled NUMBER := 0; d_graded NUMBER := 0;
   d_sum      NUMBER := 0;
   d_a NUMBER := 0; d_b NUMBER := 0; d_c NUMBER := 0; d_d NUMBER := 0; d_f NUMBER := 0;

   -- grand total (all departments)
   g_courses  NUMBER := 0; g_enrolled NUMBER := 0; g_graded NUMBER := 0;
   g_sum      NUMBER := 0;

   PROCEDURE print_dept_total IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
      DBMS_OUTPUT.PUT_LINE('TOTAL ' || v_curr_dept || ': ' || d_courses
         || ' course(s), ' || d_enrolled || ' enrolled, ' || d_graded || ' graded, avg '
         || NVL(TO_CHAR(ROUND(d_sum / NULLIF(d_graded, 0), 2), 'FM990.00'), 'n/a')
         || ' | A=' || d_a || ' B=' || d_b || ' C=' || d_c
         || ' D=' || d_d || ' F=' || d_f);
      DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));

      g_courses  := g_courses  + d_courses;
      g_enrolled := g_enrolled + d_enrolled;
      g_graded   := g_graded   + d_graded;
      g_sum      := g_sum      + d_sum;

      d_courses := 0; d_enrolled := 0; d_graded := 0; d_sum := 0;
      d_a := 0; d_b := 0; d_c := 0; d_d := 0; d_f := 0;
   END print_dept_total;
BEGIN
   DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || NVL(p_department, 'ALL DEPARTMENTS')
                        || ' - ' || TO_CHAR(SYSDATE, 'DD-MON-YYYY HH24:MI'));
   DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));

   OPEN c_courses;
   LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;
      v_found := TRUE;

      -- department break
      IF v_curr_dept IS NULL THEN
         v_curr_dept := v_course.department;
         DBMS_OUTPUT.PUT_LINE('Department: ' || v_curr_dept);
      ELSIF v_course.department != v_curr_dept THEN
         print_dept_total;
         v_curr_dept := v_course.department;
         DBMS_OUTPUT.PUT_LINE('Department: ' || v_curr_dept);
      END IF;

      v_enrolled := 0; v_graded := 0; v_sum := 0;
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

      FOR e IN c_enroll(v_course.course_id) LOOP
         v_enrolled := v_enrolled + 1;
         IF e.score IS NOT NULL THEN
            v_graded := v_graded + 1;
            v_sum    := v_sum + e.score;
         END IF;

         CASE fn_letter_grade(e.score)
            WHEN 'A' THEN v_a := v_a + 1;
            WHEN 'B' THEN v_b := v_b + 1;
            WHEN 'C' THEN v_c := v_c + 1;
            WHEN 'D' THEN v_d := v_d + 1;
            WHEN 'F' THEN v_f := v_f + 1;
            ELSE NULL;                       -- not graded yet
         END CASE;
      END LOOP;

      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_course.course_code, 8)
         || RPAD(v_course.course_name, 30) || ' Instructor: ' || v_course.instructor);
      DBMS_OUTPUT.PUT_LINE('    Seats left: ' || fn_seats_left(v_course.course_id)
         || ' | Enrolled: ' || v_enrolled
         || ' | Graded: '   || v_graded
         || ' | Avg score: '
         || NVL(TO_CHAR(ROUND(v_sum / NULLIF(v_graded, 0), 2), 'FM990.00'), 'n/a')
         || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c
         || ' D=' || v_d || ' F=' || v_f);

      d_courses  := d_courses + 1;
      d_enrolled := d_enrolled + v_enrolled;
      d_graded   := d_graded + v_graded;
      d_sum      := d_sum + v_sum;
      d_a := d_a + v_a; d_b := d_b + v_b; d_c := d_c + v_c;
      d_d := d_d + v_d; d_f := d_f + v_f;
   END LOOP;
   CLOSE c_courses;

   IF NOT v_found THEN
      DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || p_department);
      RETURN;
   END IF;

   print_dept_total;                         -- last department

   IF p_department IS NULL THEN
      DBMS_OUTPUT.PUT_LINE('GRAND TOTAL: ' || g_courses || ' course(s), '
         || g_enrolled || ' enrolled, ' || g_graded || ' graded, avg '
         || NVL(TO_CHAR(ROUND(g_sum / NULLIF(g_graded, 0), 2), 'FM990.00'), 'n/a'));
   END IF;
EXCEPTION
   WHEN OTHERS THEN
      IF c_courses%ISOPEN THEN
         CLOSE c_courses;
      END IF;
      RAISE;
END pr_course_report;
/

-- ---------------------------------------------------------------------
-- Compilation check
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- ---------------------------------------------------------------------
-- Test 3.1 : batch GPA recalculation, default and named notation
-- ---------------------------------------------------------------------
DECLARE
   v_changed    NUMBER;
   v_unchanged  NUMBER;
BEGIN
   -- 1) p_min_graded left out -> its DEFAULT (1) is used.
   --    (Because p_min_graded is the first parameter, the OUT
   --    parameters after it have to be passed by name.)
   pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
   DBMS_OUTPUT.PUT_LINE('Default (min 1 graded) : changed = ' || v_changed
                        || ', unchanged = ' || v_unchanged);
   ROLLBACK;   -- undo, so the second call starts from the same baseline

   -- 2) named notation
   pr_recalculate_all_gpas(p_min_graded => 3,
                           p_changed    => v_changed,
                           p_unchanged  => v_unchanged);
   DBMS_OUTPUT.PUT_LINE('Named (min 3 graded)   : changed = ' || v_changed
                        || ', unchanged = ' || v_unchanged);
   ROLLBACK;
END;
/

-- ---------------------------------------------------------------------
-- Test 3.2 : course report, three ways of calling it
-- ---------------------------------------------------------------------
BEGIN
   DBMS_OUTPUT.PUT_LINE('*** 1) positional notation: Computer Science');
   pr_course_report('Computer Science');

   DBMS_OUTPUT.PUT_LINE(CHR(10) || '*** 2) named notation: English');
   pr_course_report(p_department => 'English');

   DBMS_OUTPUT.PUT_LINE(CHR(10) || '*** 3) no argument (default NULL = all)');
   pr_course_report;
END;
/