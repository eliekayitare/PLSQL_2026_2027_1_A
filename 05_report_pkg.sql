-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition calculation and printed reports
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Rules   : R3, R6, R10
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

CREATE OR REPLACE PACKAGE report_pkg IS

  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

  PROCEDURE student_transcript (p_student_id IN NUMBER);

  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

  -- ---------------------------------------------
  -- FUNCTION tuition_for_credits
  -- Purpose : credits * the tuition rate constant
  -- Params  : p_credits IN NUMBER
  -- Rules   : R10
  -- ---------------------------------------------
  FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;

  -- ---------------------------------------------
  -- FUNCTION tuition_for_student
  -- Purpose : tuition of the student's Active enrollments; it calls
  --           tuition_for_credits. Reads only, usable in a SELECT.
  -- Params  : p_student_id IN NUMBER
  -- Rules   : R10
  -- ---------------------------------------------
  FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0) INTO v_credits
    FROM   enrollments e
    JOIN   courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status     = reg_constants_pkg.c_enrollment_active;

    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;

  -- ---------------------------------------------
  -- PROCEDURE student_transcript
  -- Purpose : one line per course of the student, then GPA, total credits
  --           (Active enrollments) and tuition
  -- Params  : p_student_id IN NUMBER
  -- Rules   : R10 (through tuition_for_student)
  -- ---------------------------------------------
  PROCEDURE student_transcript (p_student_id IN NUMBER) IS
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER := 0;
    v_found   BOOLEAN := FALSE;
  BEGIN
    BEGIN
      SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
        RETURN;
    END;

    DBMS_OUTPUT.PUT_LINE('===== TRANSCRIPT: ' ||
                         reg_util_pkg.student_name(p_student_id) ||
                         ' (' || p_student_id || ') =====');

    FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                     e.score, e.status
              FROM   enrollments e
              JOIN   courses c ON c.course_id = e.course_id
              WHERE  e.student_id = p_student_id
              ORDER BY c.course_code) LOOP
      v_found := TRUE;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9) || RPAD(r.course_name, 32) ||
                           LPAD(r.credits, 2) || ' cr  ' ||
                           RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 11) ||
                           NVL(reg_util_pkg.letter_grade(r.score), '-'));
      IF r.status = reg_constants_pkg.c_enrollment_active THEN
        v_credits := v_credits + NVL(r.credits, 0);
      END IF;
    END LOOP;

    IF NOT v_found THEN
      DBMS_OUTPUT.PUT_LINE('(no enrollments)');
    END IF;

    DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
    DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Tuition       : ' ||
                         reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  END student_transcript;

  -- ---------------------------------------------
  -- PROCEDURE course_report
  -- Purpose : per course: seats left and the A-F distribution (plus the
  --           ungraded count); NULL department means all departments
  -- Params  : p_department IN VARCHAR2 DEFAULT NULL
  -- Rules   : R3 (through seats_left), R6 (through letter_grade)
  -- ---------------------------------------------
  PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS

    -- explicit outer cursor
    CURSOR c_courses IS
      SELECT course_id, course_code, course_name
      FROM   courses
      WHERE  p_department IS NULL OR department = p_department
      ORDER BY course_code;

    -- inner cursor with a parameter
    CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
      SELECT score FROM enrollments WHERE course_id = p_course_id;

    v_course  c_courses%ROWTYPE;
    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER; v_none NUMBER;
    t_courses NUMBER := 0;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: ' ||
                         NVL(p_department, 'ALL DEPARTMENTS') || ' =====');
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO v_course;
      EXIT WHEN c_courses%NOTFOUND;

      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_none := 0;

      FOR r IN c_enr(v_course.course_id) LOOP
        CASE reg_util_pkg.letter_grade(r.score)
          WHEN 'A' THEN v_a := v_a + 1;
          WHEN 'B' THEN v_b := v_b + 1;
          WHEN 'C' THEN v_c := v_c + 1;
          WHEN 'D' THEN v_d := v_d + 1;
          WHEN 'F' THEN v_f := v_f + 1;
          ELSE          v_none := v_none + 1;       -- NULL score: not graded
        END CASE;
      END LOOP;

      DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 9) ||
                           RPAD(v_course.course_name, 30) ||
                           ' Seats left: ' || reg_util_pkg.seats_left(v_course.course_id) ||
                           ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c ||
                           ' D:' || v_d || ' F:' || v_f || ' | Ungraded: ' || v_none);
      t_courses := t_courses + 1;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('--- ' || t_courses || ' course(s) ---');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;
      RAISE;
  END course_report;

END report_pkg;
/

SHOW ERRORS

-- ===== 4.1 Tuition in a SELECT for students 1001-1010 (compare with the Phase 0 baseline) =====
COLUMN student_name FORMAT a25
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)              AS student_name,
       report_pkg.tuition_for_student(s.student_id)         AS tuition_rwf,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS tuition_text
FROM   students s
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

-- ===== 4.2 Transcripts =====
BEGIN report_pkg.student_transcript(1001); END;
/
BEGIN report_pkg.student_transcript(1010); END;
/
BEGIN report_pkg.student_transcript(9999); END;
/

-- ===== 4.3 Course reports (positional, named, default) =====
BEGIN report_pkg.course_report('Computer Science'); END;
/
BEGIN report_pkg.course_report(p_department => 'English'); END;
/
BEGIN report_pkg.course_report; END;
/
