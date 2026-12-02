-- =====================================================================
-- FILE   : 05_report_pkg_audit.sql   (Phase 4)
-- Project: INSY 8311 - Assignment 6 - Guarding the Registrar Data
-- Re-creates report_pkg from Assignment 5 with audit_report added.
-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition calculation and printed reports
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report, audit_report (new)
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS

  FUNCTION tuition_for_credits (p_credits    IN NUMBER) RETURN NUMBER;
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

  PROCEDURE student_transcript (p_student_id IN NUMBER);
  PROCEDURE course_report      (p_department IN VARCHAR2 DEFAULT NULL);
  PROCEDURE audit_report       (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

  -- ---------------------------------------------------------------
  -- tuition_for_credits : credits * rate per credit (R10)
  -- ---------------------------------------------------------------
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- ---------------------------------------------------------------
  -- tuition_for_student : credits of the student's Active enrollments,
  -- priced by tuition_for_credits (R10). 0 if there are none.
  -- ---------------------------------------------------------------
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
    INTO   v_credits
    FROM   enrollments e
    JOIN   courses     c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status     = reg_constants_pkg.c_enrollment_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- ---------------------------------------------------------------
  -- student_transcript : one line per enrollment (cursor FOR loop),
  -- then GPA, total credits and tuition
  -- ---------------------------------------------------------------
  PROCEDURE student_transcript (p_student_id IN NUMBER) IS
    v_name          VARCHAR2(200);
    v_gpa           students.gpa%TYPE;
    v_total_credits NUMBER := 0;
  BEGIN
    BEGIN
      SELECT reg_util_pkg.student_name(student_id), gpa
      INTO   v_name, v_gpa
      FROM   students
      WHERE  student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
        RETURN;
    END;

    DBMS_OUTPUT.PUT_LINE('===== TRANSCRIPT: ' || v_name || ' (' || p_student_id || ') =====');

    FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                     e.score, e.grade, e.status
              FROM   enrollments e
              JOIN   courses     c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER  BY c.course_code)
    LOOP
      DBMS_OUTPUT.PUT_LINE(r.course_code || ' | ' || r.course_name || ' | ' ||
                           r.credits || ' cr | ' ||
                           NVL(TO_CHAR(r.score), 'Not graded') || ' | ' ||
                           NVL(r.grade, '-'));
      IF r.status = reg_constants_pkg.c_enrollment_active THEN
        v_total_credits := v_total_credits + NVL(r.credits, 0);
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa), 'N/A'));
    DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition       : ' ||
                         reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  END student_transcript;

  -- ---------------------------------------------------------------
  -- course_report : explicit outer cursor over courses, inner cursor
  -- with a parameter over each course's enrollments
  -- ---------------------------------------------------------------
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS

    CURSOR c_courses IS
      SELECT course_id, course_code, course_name, instructor, department
      FROM   courses
      WHERE  p_department IS NULL
         OR  LOWER(department) = LOWER(p_department)
      ORDER  BY course_code;

    CURSOR c_enrollments (p_course_id NUMBER) IS
      SELECT score
      FROM   enrollments
      WHERE  course_id = p_course_id;

    v_course  c_courses%ROWTYPE;
    v_grade   VARCHAR2(2);
    v_a PLS_INTEGER; v_b PLS_INTEGER; v_c PLS_INTEGER;
    v_d PLS_INTEGER; v_f PLS_INTEGER; v_ungraded PLS_INTEGER;
    v_total_courses PLS_INTEGER := 0;
  BEGIN
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;

      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

      FOR r IN c_enrollments(v_course.course_id) LOOP
        v_grade := reg_util_pkg.letter_grade(r.score);
        CASE v_grade
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          WHEN 'F' THEN v_f := v_f + 1;
          ELSE          v_ungraded := v_ungraded + 1;
        END CASE;
      END LOOP;

      DBMS_OUTPUT.PUT_LINE('--------------------------------');
      DBMS_OUTPUT.PUT_LINE('Course     : ' || v_course.course_code || ' - ' || v_course.course_name);
      DBMS_OUTPUT.PUT_LINE('Instructor : ' || REPLACE(v_course.instructor, CHR(10), ' '));
      DBMS_OUTPUT.PUT_LINE('Department : ' || v_course.department);
      DBMS_OUTPUT.PUT_LINE('Seats left : ' || reg_util_pkg.seats_left(v_course.course_id));
      DBMS_OUTPUT.PUT_LINE('A:' || v_a || ' B:' || v_b || ' C:' || v_c ||
                           ' D:' || v_d || ' F:' || v_f || ' Ungraded:' || v_ungraded);

      v_total_courses := v_total_courses + 1;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('Total courses: ' || v_total_courses);
  END course_report;


  -- ---------------------------------------------------------------
  -- audit_report : explicit outer cursor (OPEN/FETCH/CLOSE) over the distinct
  -- enrollments with audit rows since p_since; inner cursor with a parameter
  -- (p_enrollment_id), cursor FOR loop, over their audit rows in order.
  -- Counts inserts, updates and deletes with a CASE inside the loop.
  -- ---------------------------------------------------------------
  PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS

    CURSOR c_enrollments IS
      SELECT DISTINCT enrollment_id, student_id, course_id
      FROM   enrollment_audit
      WHERE  changed_at >= p_since
      ORDER  BY enrollment_id;

    CURSOR c_changes (p_enrollment_id NUMBER) IS
      SELECT action, old_score, new_score, old_grade, new_grade,
             changed_by, changed_at
      FROM   enrollment_audit
      WHERE  enrollment_id = p_enrollment_id
      AND    changed_at   >= p_since
      ORDER  BY audit_id;

    v_enr         c_enrollments%ROWTYPE;
    v_course_code courses.course_code%TYPE;
    v_inserts     PLS_INTEGER := 0;
    v_updates     PLS_INTEGER := 0;
    v_deletes     PLS_INTEGER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('===== AUDIT REPORT since ' ||
                         TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ' =====');

    OPEN c_enrollments;
    LOOP
      FETCH c_enrollments INTO v_enr;
      EXIT WHEN c_enrollments%NOTFOUND;

      BEGIN
        SELECT course_code INTO v_course_code
        FROM   courses WHERE course_id = v_enr.course_id;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN v_course_code := '?';
      END;

      DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | ' ||
                           reg_util_pkg.student_name(v_enr.student_id) || ' | ' ||
                           v_course_code);

      FOR r IN c_changes(v_enr.enrollment_id) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || r.action ||
            ' | score ' || NVL(TO_CHAR(r.old_score), 'NULL') || ' -> ' || NVL(TO_CHAR(r.new_score), 'NULL') ||
            ' | grade ' || NVL(r.old_grade, 'NULL')           || ' -> ' || NVL(r.new_grade, 'NULL') ||
            ' | by ' || r.changed_by || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

        CASE r.action
          WHEN 'I' THEN v_inserts := v_inserts + 1;
          WHEN 'U' THEN v_updates := v_updates + 1;
          WHEN 'D' THEN v_deletes := v_deletes + 1;
        END CASE;
      END LOOP;
    END LOOP;
    CLOSE c_enrollments;

    DBMS_OUTPUT.PUT_LINE('Reported: ' || v_inserts || ' insert(s), ' ||
                         v_updates || ' update(s), ' || v_deletes || ' delete(s)');
  END audit_report;

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg
SHOW ERRORS PACKAGE BODY report_pkg

-- ---------------------------------------------------------------------
-- Test: create audit rows, print the report, then ROLLBACK
-- ---------------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
  v_enr NUMBER;
BEGIN
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (enrollment_seq.NEXTVAL, 1010, 103)
  RETURNING enrollment_id INTO v_enr;

  UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_enr;
  UPDATE enrollments SET score = score WHERE enrollment_id = 5;
  DELETE FROM enrollments WHERE enrollment_id = v_enr;

  report_pkg.audit_report;      -- default: since the start of today
  ROLLBACK;
END;
/