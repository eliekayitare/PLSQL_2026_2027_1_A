-- =====================================================================
-- INSY 8311 - Assignment 5 : Registrar Module 2.0 (Packages)
-- Script  : 05_report_pkg.sql   (Phase 4)
-- Author  : Umubyeyi Alida | ID: 26459
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript and course report
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Uses    : reg_constants_pkg, reg_util_pkg
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg
IS
   FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

   FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

   PROCEDURE student_transcript (p_student_id IN NUMBER);

   PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg
IS
   -- -------------------------------------------
   -- active_credits  (PRIVATE)
   -- Purpose : total credits of a student's Active enrollments
   --           (shared by tuition_for_student and student_transcript)
   -- Params  : p_student_id IN NUMBER
   -- Returns : NUMBER (0 when none)
   -- Rules   : R10
   -- -------------------------------------------
   FUNCTION active_credits (p_student_id IN NUMBER) RETURN NUMBER
   IS
      v_credits NUMBER;
   BEGIN
      SELECT NVL(SUM(c.credits), 0)
      INTO   v_credits
      FROM   enrollments e
             JOIN courses c ON c.course_id = e.course_id
      WHERE  e.student_id = p_student_id
      AND    e.status     = reg_constants_pkg.c_enrollment_active;
      RETURN v_credits;
   END active_credits;

   -- -------------------------------------------
   -- tuition_for_credits
   -- Purpose : credits * tuition rate
   -- Params  : p_credits IN NUMBER
   -- Returns : NUMBER (NULL credits count as 0)
   -- Rules   : R10
   -- -------------------------------------------
   FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER
   IS
   BEGIN
      RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
   END tuition_for_credits;

   -- -------------------------------------------
   -- tuition_for_student
   -- Purpose : tuition over the student's Active enrollments
   -- Params  : p_student_id IN NUMBER
   -- Returns : NUMBER (0 when no Active enrollments)
   -- Rules   : R10 (calls tuition_for_credits)
   -- -------------------------------------------
   FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER
   IS
   BEGIN
      RETURN tuition_for_credits(active_credits(p_student_id));
   END tuition_for_student;

   -- -------------------------------------------
   -- student_transcript
   -- Purpose : one line per course, then GPA, total credits and tuition
   -- Params  : p_student_id IN NUMBER
   -- Rules   : R6 (letter_grade), R10
   -- -------------------------------------------
   PROCEDURE student_transcript (p_student_id IN NUMBER)
   IS
      v_gpa      students.gpa%TYPE;
      v_lines    PLS_INTEGER := 0;
   BEGIN
      BEGIN
         SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Transcript: student ' || p_student_id || ' not found');
            RETURN;
      END;

      DBMS_OUTPUT.PUT_LINE('TRANSCRIPT - ' || p_student_id || ' '
                           || reg_util_pkg.student_name(p_student_id));
      DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));

      FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                       e.score, e.status
                FROM   enrollments e
                       JOIN courses c ON c.course_id = e.course_id
                WHERE  e.student_id = p_student_id
                ORDER  BY c.course_code)
      LOOP
         v_lines := v_lines + 1;
         DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9)
            || RPAD(r.course_name, 30)
            || RPAD(r.credits || ' cr', 6)
            || RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12)
            || NVL(reg_util_pkg.letter_grade(r.score), '-')
            || CASE WHEN r.status != reg_constants_pkg.c_enrollment_active
                    THEN '  (' || r.status || ')' END);
      END LOOP;

      IF v_lines = 0 THEN
         DBMS_OUTPUT.PUT_LINE('No enrollments.');
      END IF;

      DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));
      DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
      DBMS_OUTPUT.PUT_LINE('Total credits : ' || active_credits(p_student_id)
                           || ' (Active enrollments)');
      DBMS_OUTPUT.PUT_LINE('Tuition       : '
                           || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
   END student_transcript;

   -- -------------------------------------------
   -- course_report
   -- Purpose : per course: instructor, seats left, graded, average,
   --           A-F distribution (+ ungraded); total line per department
   -- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all)
   -- Rules   : R3 (seats_left), R6 (letter_grade)
   -- -------------------------------------------
   PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL)
   IS
      CURSOR c_courses IS
         SELECT course_id, course_code, course_name, instructor, department
         FROM   courses
         WHERE  p_department IS NULL
         OR     department = p_department
         ORDER  BY department, course_code;

      CURSOR c_enroll (p_course_id NUMBER) IS
         SELECT score
         FROM   enrollments
         WHERE  course_id = p_course_id;

      v_course     c_courses%ROWTYPE;
      v_curr_dept  courses.department%TYPE;
      v_found      BOOLEAN := FALSE;

      v_graded NUMBER; v_ungraded NUMBER; v_sum NUMBER;
      v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;

      d_courses NUMBER := 0; d_graded NUMBER := 0; d_ungraded NUMBER := 0;
      d_sum NUMBER := 0;
      d_a NUMBER := 0; d_b NUMBER := 0; d_c NUMBER := 0; d_d NUMBER := 0; d_f NUMBER := 0;

      PROCEDURE print_dept_total IS
      BEGIN
         DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
         DBMS_OUTPUT.PUT_LINE('TOTAL ' || v_curr_dept || ': ' || d_courses
            || ' course(s), graded ' || d_graded || ', ungraded ' || d_ungraded
            || ', avg '
            || NVL(TO_CHAR(ROUND(d_sum / NULLIF(d_graded, 0), 2), 'FM990.00'), 'n/a')
            || ' | A=' || d_a || ' B=' || d_b || ' C=' || d_c
            || ' D=' || d_d || ' F=' || d_f);
         DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));
         d_courses := 0; d_graded := 0; d_ungraded := 0; d_sum := 0;
         d_a := 0; d_b := 0; d_c := 0; d_d := 0; d_f := 0;
      END print_dept_total;
   BEGIN
      DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || NVL(p_department, 'ALL DEPARTMENTS'));
      DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));

      OPEN c_courses;
      LOOP
         FETCH c_courses INTO v_course;
         EXIT WHEN c_courses%NOTFOUND;
         v_found := TRUE;

         IF v_curr_dept IS NULL OR v_course.department != v_curr_dept THEN
            IF v_curr_dept IS NOT NULL THEN
               print_dept_total;
            END IF;
            v_curr_dept := v_course.department;
            DBMS_OUTPUT.PUT_LINE('Department: ' || v_curr_dept);
         END IF;

         v_graded := 0; v_ungraded := 0; v_sum := 0;
         v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

         FOR e IN c_enroll(v_course.course_id) LOOP
            IF e.score IS NULL THEN
               v_ungraded := v_ungraded + 1;
            ELSE
               v_graded := v_graded + 1;
               v_sum    := v_sum + e.score;
            END IF;

            CASE reg_util_pkg.letter_grade(e.score)
               WHEN 'A' THEN v_a := v_a + 1;
               WHEN 'B' THEN v_b := v_b + 1;
               WHEN 'C' THEN v_c := v_c + 1;
               WHEN 'D' THEN v_d := v_d + 1;
               WHEN 'F' THEN v_f := v_f + 1;
               ELSE NULL;
            END CASE;
         END LOOP;

         DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_course.course_code, 9)
            || RPAD(v_course.course_name, 30) || ' Instructor: ' || v_course.instructor);
         DBMS_OUTPUT.PUT_LINE('    Seats left: ' || reg_util_pkg.seats_left(v_course.course_id)
            || ' | Graded: ' || v_graded || ' | Ungraded: ' || v_ungraded
            || ' | Avg: '
            || NVL(TO_CHAR(ROUND(v_sum / NULLIF(v_graded, 0), 2), 'FM990.00'), 'n/a')
            || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c
            || ' D=' || v_d || ' F=' || v_f);

         d_courses  := d_courses + 1;
         d_graded   := d_graded + v_graded;
         d_ungraded := d_ungraded + v_ungraded;
         d_sum      := d_sum + v_sum;
         d_a := d_a + v_a; d_b := d_b + v_b; d_c := d_c + v_c;
         d_d := d_d + v_d; d_f := d_f + v_f;
      END LOOP;
      CLOSE c_courses;

      IF v_found THEN
         print_dept_total;
      ELSE
         DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || p_department);
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;
         RAISE;
   END course_report;
END report_pkg;
/

-- Compilation check
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER  BY object_type;

-- 4.1 tuition_for_student in SQL - compare with the Phase 0 baseline
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)                         AS student_name,
       report_pkg.tuition_for_student(s.student_id)                    AS tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS tuition_text
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER  BY s.student_id;

-- 4.2 and 4.3
BEGIN
   report_pkg.student_transcript(1001);
   DBMS_OUTPUT.PUT_LINE(CHR(10));
   report_pkg.course_report('Computer Science');   -- must match Phase 0 (b)
   DBMS_OUTPUT.PUT_LINE(CHR(10));
   report_pkg.course_report(p_department => 'English');
   DBMS_OUTPUT.PUT_LINE(CHR(10));
   report_pkg.course_report;
END;
/
