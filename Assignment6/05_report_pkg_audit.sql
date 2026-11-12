/* ============================================================================
   ASSIGNMENT 6 - GUARDING THE REGISTRAR DATA (TRIGGERS)
   Script  : 05_report_pkg_audit.sql   (Phase 4 - audit report)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   Note    : re-creates report_pkg from Assignment 5 (specification and body)
             with the new public procedure audit_report added. The other
             routines are unchanged.
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript, course report and
--           (new in Assignment 6) the enrollment audit report
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report, audit_report
-- Private : none at package level (see README)
-- Uses    : reg_constants_pkg, reg_util_pkg
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg
IS
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

  PROCEDURE student_transcript (p_student_id IN NUMBER);

  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

  PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg
IS
  -- -------------------------------------------------------------------------
  -- tuition_for_credits
  -- Purpose : applies the tuition rate to a number of credits
  -- Params  : p_credits IN NUMBER
  -- Returns : NUMBER (credits * rate)
  -- Rules   : R10
  -- -------------------------------------------------------------------------
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER
  IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- -------------------------------------------------------------------------
  -- tuition_for_student
  -- Purpose : tuition of one student over his Active enrollments
  -- Params  : p_student_id IN NUMBER
  -- Returns : NUMBER (0 when no Active enrollment, NULL for unknown student)
  -- Rules   : R10 (through tuition_for_credits)
  -- -------------------------------------------------------------------------
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER
  IS
    v_exists  NUMBER;
    v_credits NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_exists
      FROM students
     WHERE student_id = p_student_id;

    IF v_exists = 0 THEN
      RETURN NULL;
    END IF;

    SELECT NVL(SUM(c.credits), 0)
      INTO v_credits
      FROM enrollments e
      JOIN courses c ON c.course_id = e.course_id
     WHERE e.student_id = p_student_id
       AND e.status     = reg_constants_pkg.c_enroll_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- -------------------------------------------------------------------------
  -- student_transcript
  -- Purpose : prints one line per course, then GPA, credits and tuition
  -- Params  : p_student_id IN NUMBER
  -- Rules   : R6 (reg_util_pkg.letter_grade), R10
  -- -------------------------------------------------------------------------
  PROCEDURE student_transcript (p_student_id IN NUMBER)
  IS
    v_gpa      students.gpa%TYPE;
    v_credits  NUMBER := 0;
    v_lines    PLS_INTEGER := 0;
  BEGIN
    SELECT gpa INTO v_gpa
      FROM students
     WHERE student_id = p_student_id;

    DBMS_OUTPUT.PUT_LINE('TRANSCRIPT - ' || reg_util_pkg.student_name(p_student_id)
                         || ' (' || p_student_id || ')');
    DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 32) || RPAD('Cr', 4)
                         || RPAD('Score', 12) || 'Grade');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 62, '-'));

    FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.status
                FROM enrollments e
                JOIN courses c ON c.course_id = e.course_id
               WHERE e.student_id = p_student_id
               ORDER BY c.course_code)
    LOOP
      v_lines := v_lines + 1;
      IF r.status = reg_constants_pkg.c_enroll_active THEN
        v_credits := v_credits + r.credits;
      END IF;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9)
                           || RPAD(SUBSTR(r.course_name, 1, 30), 32)
                           || RPAD(r.credits, 4)
                           || RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12)
                           || NVL(reg_util_pkg.letter_grade(r.score), '-'));
    END LOOP;

    IF v_lines = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no enrollments)');
    END IF;

    DBMS_OUTPUT.PUT_LINE(RPAD('-', 62, '-'));
    DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition       : '
                         || reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
  END student_transcript;

  -- -------------------------------------------------------------------------
  -- course_report
  -- Purpose : per-course report (seats left, graded, average, A-F) with a
  --           total line per department
  -- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
  -- Rules   : R3 (reg_util_pkg.seats_left), R6 (reg_util_pkg.letter_grade)
  -- -------------------------------------------------------------------------
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL)
  IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name,
             REPLACE(instructor, CHR(10), ' ') AS instructor, department
        FROM courses
       WHERE p_department IS NULL OR department = p_department
       ORDER BY department, course_code;

    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS
      SELECT score
        FROM enrollments
       WHERE course_id = p_course_id;

    v_course    c_courses%ROWTYPE;
    v_prev_dept courses.department%TYPE;

    v_graded NUMBER; v_ungraded NUMBER; v_sum NUMBER;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;

    t_courses NUMBER := 0; t_graded NUMBER := 0; t_sum NUMBER := 0;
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
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || NVL(p_department, 'ALL DEPARTMENTS'));
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));

    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;

      IF v_prev_dept IS NOT NULL AND v_course.department != v_prev_dept THEN
        print_dept_total;
      END IF;
      IF v_prev_dept IS NULL OR v_course.department != v_prev_dept THEN
        DBMS_OUTPUT.PUT_LINE('Department: ' || v_course.department);
      END IF;
      v_prev_dept := v_course.department;

      v_graded := 0; v_ungraded := 0; v_sum := 0;
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

      FOR e IN c_enrollments(v_course.course_id) LOOP
        IF e.score IS NULL THEN
          v_ungraded := v_ungraded + 1;
        ELSE
          v_graded := v_graded + 1;
          v_sum    := v_sum + e.score;
          CASE reg_util_pkg.letter_grade(e.score)
            WHEN reg_constants_pkg.c_grade_a THEN v_a := v_a + 1;
            WHEN reg_constants_pkg.c_grade_b THEN v_b := v_b + 1;
            WHEN reg_constants_pkg.c_grade_c THEN v_c := v_c + 1;
            WHEN reg_constants_pkg.c_grade_d THEN v_d := v_d + 1;
            ELSE                                  v_f := v_f + 1;
          END CASE;
        END IF;
      END LOOP;

      DBMS_OUTPUT.PUT_LINE('  ' || v_course.course_code || ' - ' || v_course.course_name);
      DBMS_OUTPUT.PUT_LINE('    Instructor : ' || v_course.instructor
                           || ' | Seats left: ' || reg_util_pkg.seats_left(v_course.course_id));
      DBMS_OUTPUT.PUT_LINE('    Graded     : ' || v_graded
                           || ' | Ungraded: ' || v_ungraded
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
  END course_report;

  -- -------------------------------------------------------------------------
  -- audit_report  (new in Assignment 6)
  -- Purpose : prints every enrollment changed since p_since, one line per
  --           change in the order they happened, then the I/U/D totals
  -- Params  : p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP) (today)
  -- Rules   : R7 (reads ENROLLMENT_AUDIT)
  -- -------------------------------------------------------------------------
  PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP))
  IS
    -- Outer explicit cursor: the distinct enrollments with audit rows
    CURSOR c_changed IS
      SELECT a.enrollment_id,
             MAX(a.student_id) AS student_id,
             MAX(c.course_code) AS course_code,
             MIN(a.audit_id)   AS first_audit
        FROM enrollment_audit a
        LEFT JOIN courses c ON c.course_id = a.course_id
       WHERE a.changed_at >= p_since
       GROUP BY a.enrollment_id
       ORDER BY first_audit;

    -- Inner cursor with a parameter: the audit rows of one enrollment
    CURSOR c_rows (p_enrollment_id enrollment_audit.enrollment_id%TYPE) IS
      SELECT action, old_status, new_status, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
        FROM enrollment_audit
       WHERE enrollment_id = p_enrollment_id
         AND changed_at   >= p_since
       ORDER BY audit_id;

    v_enr       c_changed%ROWTYPE;
    v_inserts   PLS_INTEGER := 0;
    v_updates   PLS_INTEGER := 0;
    v_deletes   PLS_INTEGER := 0;

    FUNCTION pair (p_old IN VARCHAR2, p_new IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
      RETURN NVL(p_old, '-') || ' -> ' || NVL(p_new, '-');
    END pair;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT since '
                         || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '='));

    OPEN c_changed;
    LOOP
      FETCH c_changed INTO v_enr;
      EXIT WHEN c_changed%NOTFOUND;

      DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | '
                           || reg_util_pkg.student_name(v_enr.student_id) || ' | '
                           || NVL(v_enr.course_code, '?'));

      FOR r IN c_rows(v_enr.enrollment_id) LOOP
        CASE r.action
          WHEN 'I' THEN v_inserts := v_inserts + 1;
          WHEN 'U' THEN v_updates := v_updates + 1;
          ELSE          v_deletes := v_deletes + 1;
        END CASE;

        DBMS_OUTPUT.PUT_LINE('  ' || r.action
          || ' | score '  || pair(TO_CHAR(r.old_score), TO_CHAR(r.new_score))
          || ' | grade '  || pair(r.old_grade, r.new_grade)
          || ' | status ' || pair(r.old_status, r.new_status)
          || ' | by ' || r.changed_by || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));
      END LOOP;
    END LOOP;

    IF c_changed%ROWCOUNT = 0 THEN
      DBMS_OUTPUT.PUT_LINE('(no changes since then)');
    END IF;
    CLOSE c_changed;

    DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
    DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts || ' | Updates: ' || v_updates
                         || ' | Deletes: ' || v_deletes);
  EXCEPTION
    WHEN OTHERS THEN
      IF c_changed%ISOPEN THEN
        CLOSE c_changed;
      END IF;
      RAISE;
  END audit_report;
END report_pkg;
/

SHOW ERRORS

-- ============================================================================
-- Phase 4 test: make a few changes, print the audit report, roll back
-- ============================================================================
DECLARE
  v_since TIMESTAMP := SYSTIMESTAMP;
  v_id    enrollments.enrollment_id%TYPE;
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (enrollment_seq.NEXTVAL, 1010, 103)
  RETURNING enrollment_id INTO v_id;
  UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_id;
  UPDATE enrollments SET score = score WHERE enrollment_id = 16;
  DELETE FROM enrollments WHERE enrollment_id = v_id;

  report_pkg.audit_report(v_since);
  ROLLBACK;
END;
/

-- Default parameter (changes since midnight today; after the ROLLBACK
-- above only committed audit rows remain)
BEGIN
  report_pkg.audit_report;
END;
/
