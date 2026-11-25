-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript and course report
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Uses    : reg_constants_pkg, reg_util_pkg
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON

-- ---------- SPECIFICATION ----------
CREATE OR REPLACE PACKAGE report_pkg AS

  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

  PROCEDURE student_transcript (p_student_id IN NUMBER);

  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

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

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg
SHOW ERRORS PACKAGE BODY report_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER BY object_type;

-- ---------- 4.1 TUITION vs PHASE 0 BASELINE ----------
PROMPT === 4.1 Tuition with report_pkg (compare with Phase 0.2a) ===
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)           AS full_name,
       report_pkg.tuition_for_student(s.student_id)      AS tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS tuition_text
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

-- ---------- 4.2 TRANSCRIPTS ----------
PROMPT === 4.2 Transcripts ===
BEGIN
  report_pkg.student_transcript(1001);
  report_pkg.student_transcript(1010);
  report_pkg.student_transcript(9999);
END;
/

-- ---------- 4.3 COURSE REPORT ----------
PROMPT === 4.3 Course report, Computer Science (compare with Phase 0.2b) ===
BEGIN
  report_pkg.course_report('Computer Science');
END;
/