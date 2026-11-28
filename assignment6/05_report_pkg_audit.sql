-- ===========================================
-- PACKAGE : report_pkg (Assignment 6, Phase 4)
-- Purpose : tuition (R10), student transcript, course report and, new in
--           Assignment 6, the audit report
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report, audit_report
-- Uses    : reg_constants_pkg, reg_util_pkg, table ENROLLMENT_AUDIT
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- Note    : the first four routines are the Assignment 5 code, unchanged
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===================== PART A: re-create the package =====================
-- ---------- SPECIFICATION ----------
CREATE OR REPLACE PACKAGE report_pkg AS

  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

  PROCEDURE student_transcript (p_student_id IN NUMBER);

  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

  -- Assignment 6: changes of ENROLLMENTS recorded by the audit trigger since p_since
  PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/


-- ---------- BODY ----------
CREATE OR REPLACE PACKAGE BODY report_pkg AS

  -- tuition_for_credits: credits * tuition rate (R10). Reads the rate from
  -- reg_constants_pkg. Does not change data, so it can be used in SELECT.
  -- Parameters: p_credits IN NUMBER
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- tuition_for_student: total credits of the student's Active enrollments
  -- (R10), then calls tuition_for_credits. Returns 0 if there are none.
  -- Parameters: p_student_id IN NUMBER
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0)
    INTO   v_credits
    FROM   enrollments e
    JOIN   courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status     = reg_constants_pkg.c_enroll_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- student_transcript: prints one line per enrollment (cursor FOR loop),
  -- then GPA, total credits and tuition (Active enrollments, R10).
  -- Parameters: p_student_id IN NUMBER
  PROCEDURE student_transcript (p_student_id IN NUMBER) IS
    v_name    VARCHAR2(200);
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER := 0;
  BEGIN
    BEGIN
      SELECT gpa INTO v_gpa
      FROM   students
      WHERE  student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
        RETURN;
    END;

    v_name := reg_util_pkg.student_name(p_student_id);
    DBMS_OUTPUT.PUT_LINE('--- Transcript: ' || v_name || ' (ID ' || p_student_id || ') ---');

    FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                     e.score, e.status
              FROM   enrollments e
              JOIN   courses c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER BY c.course_code)
    LOOP
      DBMS_OUTPUT.PUT_LINE(
           RPAD(r.course_code, 8) || ' '
        || RPAD(r.course_name, 32) || ' '
        || LPAD(r.credits, 2) || ' cr  '
        || RPAD(NVL(TO_CHAR(r.score, 'FM990.0'), 'Not graded'), 10) || ' '
        || NVL(reg_util_pkg.letter_grade(r.score), '-'));
      IF r.status = reg_constants_pkg.c_enroll_active THEN
        v_credits := v_credits + r.credits;
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'none'));
    DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition       : '
                         || reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
  END student_transcript;

  -- course_report: outer explicit cursor over the courses of a department
  -- (all when NULL) and an inner cursor with a parameter over each course's
  -- enrollments. Prints seats left and the grade distribution (R6) using
  -- reg_util_pkg.letter_grade. All enrollments are counted, as in Phase 0.2b.
  -- Parameters: p_department IN VARCHAR2 DEFAULT NULL
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name, department
      FROM   courses
      WHERE  p_department IS NULL
         OR  UPPER(department) = UPPER(TRIM(p_department))
      ORDER BY course_code;

    CURSOR c_enr (p_course_id NUMBER) IS
      SELECT score
      FROM   enrollments
      WHERE  course_id = p_course_id;

    v_course  c_courses%ROWTYPE;
    v_a       NUMBER;
    v_b       NUMBER;
    v_c       NUMBER;
    v_d       NUMBER;
    v_f       NUMBER;
    v_ungr    NUMBER;
    v_grade   VARCHAR2(2);
    v_found   BOOLEAN := FALSE;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Course report: '
                         || NVL(p_department, 'All departments') || ' ---');
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;
      v_found := TRUE;
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungr := 0;

      FOR e IN c_enr(v_course.course_id) LOOP
        v_grade := reg_util_pkg.letter_grade(e.score);
        CASE v_grade
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          WHEN 'F' THEN v_f := v_f + 1;
          ELSE          v_ungr := v_ungr + 1;
        END CASE;
      END LOOP;

      DBMS_OUTPUT.PUT_LINE(
           RPAD(v_course.course_code, 8) || ' '
        || RPAD(v_course.course_name, 32)
        || ' Seats left: ' || LPAD(reg_util_pkg.seats_left(v_course.course_id), 3)
        || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c
        || ' D:' || v_d || ' F:' || v_f || ' Ungraded:' || v_ungr);
    END LOOP;
    CLOSE c_courses;

    IF NOT v_found THEN
      DBMS_OUTPUT.PUT_LINE('No courses found for this department.');
    END IF;
  END course_report;

  -- audit_report: explicit outer cursor over the distinct enrollments that have audit rows
  -- since p_since, and an inner cursor with a parameter (p_enrollment_id), read with a
  -- cursor FOR loop, over their audit rows in the order they happened.
  -- Ends with the number of inserts, updates and deletes reported.
  -- Parameters: p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
  PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
    CURSOR c_enr IS
      SELECT d.enrollment_id,
             reg_util_pkg.student_name(d.student_id) AS student_name,
             NVL((SELECT c.course_code FROM courses c WHERE c.course_id = d.course_id), '?') AS course_code
      FROM  (SELECT DISTINCT enrollment_id, student_id, course_id
             FROM   enrollment_audit
             WHERE  changed_at >= p_since) d
      ORDER BY d.enrollment_id;

    CURSOR c_aud (p_enrollment_id NUMBER) IS
      SELECT action, old_status, new_status, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
      FROM   enrollment_audit
      WHERE  enrollment_id = p_enrollment_id
      AND    changed_at   >= p_since
      ORDER BY audit_id;

    v_enr     c_enr%ROWTYPE;
    v_inserts NUMBER := 0;
    v_updates NUMBER := 0;
    v_deletes NUMBER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Audit report since '
                         || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ' ---');
    OPEN c_enr;
    LOOP
      FETCH c_enr INTO v_enr;
      EXIT WHEN c_enr%NOTFOUND;

      DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | '
                           || v_enr.student_name || ' | ' || v_enr.course_code);

      FOR r IN c_aud(v_enr.enrollment_id) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || r.action
          || ' | status ' || NVL(r.old_status, '-') || ' -> ' || NVL(r.new_status, '-')
          || ' | score '  || NVL(TO_CHAR(r.old_score, 'FM990.0'), '-')
                          || ' -> ' || NVL(TO_CHAR(r.new_score, 'FM990.0'), '-')
          || ' | grade '  || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-')
          || ' | by ' || r.changed_by || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

        v_inserts := v_inserts + CASE WHEN r.action = 'I' THEN 1 ELSE 0 END;
        v_updates := v_updates + CASE WHEN r.action = 'U' THEN 1 ELSE 0 END;
        v_deletes := v_deletes + CASE WHEN r.action = 'D' THEN 1 ELSE 0 END;
      END LOOP;
    END LOOP;
    CLOSE c_enr;

    IF v_inserts + v_updates + v_deletes = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No audit rows since this time.');
    ELSE
      DBMS_OUTPUT.PUT_LINE('Reported: ' || v_inserts || ' insert(s), '
                           || v_updates || ' update(s), ' || v_deletes || ' delete(s)');
    END IF;
  END audit_report;

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg
SHOW ERRORS PACKAGE BODY report_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER BY object_type;

-- ===================== PART B: the Assignment 5 routines still work =====================
PROMPT === Tuition, transcript and course report ===
SELECT report_pkg.tuition_for_student(1001) AS tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001)) AS tuition_text
FROM   dual;

BEGIN
  report_pkg.student_transcript(1001);
  report_pkg.course_report('Computer Science');
END;
/

-- ===================== PART C: audit_report on real changes =====================
-- Plain SQL. Everything stays uncommitted and is undone by the ROLLBACK of part D.
PROMPT === Changes ===
UPDATE enrollments SET score = score WHERE enrollment_id IN (2, 16);

INSERT INTO enrollments (enrollment_id, student_id, course_id)
VALUES ((SELECT MAX(enrollment_id) + 1 FROM enrollments), 1010, 103);

UPDATE enrollments SET score = 87.3
WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);

DELETE FROM enrollments
WHERE  enrollment_id = (SELECT MAX(enrollment_id) FROM enrollments);

UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

PROMPT === audit_report with the default of today ===
BEGIN
  report_pkg.audit_report;
END;
/

-- ===================== PART D: no rows, then ROLLBACK =====================
PROMPT === audit_report since one hour from now ===
BEGIN
  report_pkg.audit_report(SYSTIMESTAMP + INTERVAL '1' HOUR);
END;
/

ROLLBACK;

PROMPT === After ROLLBACK ===
BEGIN
  report_pkg.audit_report;
END;
/

SELECT (SELECT COUNT(*) FROM enrollments)      AS enrollments,
       (SELECT COUNT(*) FROM enrollment_audit) AS audit_rows,
       (SELECT status FROM students WHERE student_id = 1049) AS student_1049_status
FROM   dual;