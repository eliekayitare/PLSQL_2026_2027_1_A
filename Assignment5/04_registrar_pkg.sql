/* ============================================================================
   ASSIGNMENT 5 - REGISTRAR MODULE 2.0 (PACKAGES)
   Script  : 04_registrar_pkg.sql   (Phase 3 - private routines, session
             state and initialization)
   Author  : Rutaro Ngabonziza Didace | ID: 26591
   ============================================================================ */

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED

-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action, student_average,
--           session counters, session start time, current semester
-- Uses    : reg_constants_pkg, reg_util_pkg
-- Author  : Rutaro Ngabonziza Didace | ID: 26591
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg
IS
  PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                            p_course_id   IN  NUMBER,
                            p_message     OUT VARCHAR2);

  PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                            p_course_code IN  VARCHAR2,
                            p_message     OUT VARCHAR2);

  PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                          p_score         IN  NUMBER,
                          p_message       OUT VARCHAR2);

  PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                             p_old_gpa    OUT NUMBER,
                             p_new_gpa    OUT NUMBER);

  PROCEDURE print_session_summary;

  PROCEDURE reset_session;
END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg
IS
  -- =========================================================================
  -- Private session state (one copy per database session)
  -- =========================================================================
  g_enrolled         PLS_INTEGER := 0;
  g_rejected         PLS_INTEGER := 0;
  g_scores_saved     PLS_INTEGER := 0;
  g_scores_rejected  PLS_INTEGER := 0;
  g_gpa_updates      PLS_INTEGER := 0;
  g_session_start    TIMESTAMP WITH TIME ZONE;
  g_semester         courses.semester%TYPE;

  -- -------------------------------------------------------------------------
  -- log_action  (PRIVATE)
  -- Purpose : writes one row to REGISTRAR_LOG
  -- Params  : p_action IN, p_student_id IN, p_course_id IN DEFAULT NULL,
  --           p_details IN DEFAULT NULL
  -- Rules   : R8, R9
  -- -------------------------------------------------------------------------
  PROCEDURE log_action (p_action     IN registrar_log.action%TYPE,
                        p_student_id IN registrar_log.student_id%TYPE,
                        p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
                        p_details    IN registrar_log.details%TYPE   DEFAULT NULL)
  IS
  BEGIN
    INSERT INTO registrar_log
           (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400), USER, SYSDATE);
  END log_action;

  -- -------------------------------------------------------------------------
  -- can_enroll  (PRIVATE)
  -- Purpose : checks every enrollment rule for one student / course pair
  -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
  -- Returns : 'OK' or the first failing rule, in this order:
  --           STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
  --           ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
  -- Rules   : R1, R2, R3 (reg_util_pkg.seats_left), R4
  -- -------------------------------------------------------------------------
  FUNCTION can_enroll (p_student_id IN NUMBER,
                       p_course_id  IN NUMBER) RETURN VARCHAR2
  IS
    v_status       students.status%TYPE;
    v_gpa          students.gpa%TYPE;
    v_course_code  courses.course_code%TYPE;
    v_existing     NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa
        INTO v_status, v_gpa
        FROM students
       WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 'STUDENT NOT FOUND';
    END;

    IF NVL(v_status, '-') != reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
      SELECT course_code
        INTO v_course_code
        FROM courses
       WHERE course_id = p_course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*)
      INTO v_existing
      FROM enrollments
     WHERE student_id = p_student_id
       AND course_id  = p_course_id;

    IF v_existing > 0 THEN
      RETURN 'ALREADY ENROLLED';
    END IF;

    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
      RETURN 'COURSE FULL';
    END IF;

    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = reg_constants_pkg.c_level_500_digit
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;

  -- -------------------------------------------------------------------------
  -- student_average  (PRIVATE)
  -- Purpose : average of a student's graded scores (input for R7)
  -- Params  : p_student_id IN NUMBER
  -- Returns : NUMBER rounded to 2 decimals, NULL when nothing is graded
  -- Rules   : R7
  -- -------------------------------------------------------------------------
  FUNCTION student_average (p_student_id IN NUMBER) RETURN NUMBER
  IS
    v_avg NUMBER;
  BEGIN
    SELECT ROUND(AVG(score), reg_constants_pkg.c_gpa_decimals)
      INTO v_avg
      FROM enrollments
     WHERE student_id = p_student_id
       AND score IS NOT NULL;
    RETURN v_avg;
  END student_average;

  -- =========================================================================
  -- Public routines
  -- =========================================================================

  -- -------------------------------------------------------------------------
  -- enroll_student (by course ID)
  -- Purpose : enrolls a student after checking all rules; logs the result
  -- Params  : p_student_id IN, p_course_id IN, p_message OUT
  --           'Enrolled: <name> in <code> (<semester>)' / 'Rejected: <reason>'
  -- Rules   : R1-R4 (can_enroll), R8 (log_action), R9
  -- -------------------------------------------------------------------------
  PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                            p_course_id   IN  NUMBER,
                            p_message     OUT VARCHAR2)
  IS
    v_check        VARCHAR2(30);
    v_course_code  courses.course_code%TYPE;
  BEGIN
    v_check := can_enroll(p_student_id, p_course_id);

    IF v_check = 'OK' THEN
      INSERT INTO enrollments
             (enrollment_id, student_id, course_id, enrollment_date,
              grade, score, status)
      VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE),
              NULL, NULL, reg_constants_pkg.c_enroll_active);

      SELECT course_code INTO v_course_code
        FROM courses
       WHERE course_id = p_course_id;

      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_course_code || ' (' || g_semester || ')';
      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id, p_message);
      g_enrolled := g_enrolled + 1;
    ELSE
      p_message := 'Rejected: ' || v_check;
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, v_check);
      g_rejected := g_rejected + 1;
    END IF;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      p_message := 'Rejected: ALREADY ENROLLED';
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id,
                 'ALREADY ENROLLED (DUP_VAL_ON_INDEX)');
      g_rejected := g_rejected + 1;
  END enroll_student;

  -- -------------------------------------------------------------------------
  -- enroll_student (by course code)
  -- Purpose : finds the course_id for a code and calls the ID version, so
  --           the enrollment logic exists only once
  -- Params  : p_student_id IN, p_course_code IN, p_message OUT
  -- Rules   : R1-R4, R8 (through the ID version)
  -- -------------------------------------------------------------------------
  PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                            p_course_code IN  VARCHAR2,
                            p_message     OUT VARCHAR2)
  IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    SELECT course_id
      INTO v_course_id
      FROM courses
     WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));

    enroll_student(p_student_id, v_course_id, p_message);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_message := 'Rejected: COURSE NOT FOUND';
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, NULL,
                 'COURSE NOT FOUND (code ' || p_course_code || ')');
      g_rejected := g_rejected + 1;
  END enroll_student;

  -- -------------------------------------------------------------------------
  -- record_score
  -- Purpose : validates, rounds and saves a score and its letter grade
  -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
  --           e.g. 'Score saved: 87.5 (B)'
  -- Rules   : R5 (range + reg_util_pkg.round_score), R6, R8, R9
  -- -------------------------------------------------------------------------
  PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                          p_score         IN  NUMBER,
                          p_message       OUT VARCHAR2)
  IS
    v_score      NUMBER;
    v_grade      enrollments.grade%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT score, student_id, course_id
        INTO v_old_score, v_student_id, v_course_id
        FROM enrollments
       WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        NULL;   -- detected below through SQL%ROWCOUNT
    END;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                   || ' is outside ' || reg_constants_pkg.c_score_min || '-'
                   || reg_constants_pkg.c_score_max || ', score unchanged';
      log_action(reg_constants_pkg.c_act_score_rejected, v_student_id, v_course_id,
                 'Enrollment ' || p_enrollment_id || ': ' || p_message);
      g_scores_rejected := g_scores_rejected + 1;
      RETURN;
    END IF;

    v_score := reg_util_pkg.round_score(p_score);
    v_grade := reg_util_pkg.letter_grade(v_score);

    UPDATE enrollments
       SET score = v_score,
           grade = v_grade
     WHERE enrollment_id = p_enrollment_id;

    IF SQL%ROWCOUNT = 0 THEN
      p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
      log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL, p_message);
      g_scores_rejected := g_scores_rejected + 1;
    ELSE
      p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
      log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                 'Enrollment ' || p_enrollment_id
                 || ': old score ' || NVL(TO_CHAR(v_old_score), 'NULL')
                 || ', new score ' || v_score || ' (' || v_grade || ')');
      g_scores_saved := g_scores_saved + 1;
    END IF;
  END record_score;

  -- -------------------------------------------------------------------------
  -- recalculate_gpa
  -- Purpose : recalculates and stores a student's GPA
  -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
  -- Rules   : R7, R8, R9
  -- -------------------------------------------------------------------------
  PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                             p_old_gpa    OUT NUMBER,
                             p_new_gpa    OUT NUMBER)
  IS
    v_avg NUMBER;
  BEGIN
    SELECT gpa INTO p_old_gpa
      FROM students
     WHERE student_id = p_student_id;

    v_avg := student_average(p_student_id);

    IF v_avg IS NULL THEN
      p_new_gpa := p_old_gpa;      -- nothing graded: no change
      RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor,
                             reg_constants_pkg.c_gpa_decimals),
                       reg_constants_pkg.c_gpa_max);

    IF p_old_gpa IS NULL OR p_new_gpa != p_old_gpa THEN
      UPDATE students
         SET gpa = p_new_gpa
       WHERE student_id = p_student_id;

      log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                 'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
                 || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));
      g_gpa_updates := g_gpa_updates + 1;
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL;
      p_new_gpa := NULL;
  END recalculate_gpa;

  -- -------------------------------------------------------------------------
  -- print_session_summary
  -- Purpose : prints the session counters and the session start time
  --           (reads package state only - nothing is written to the database)
  -- -------------------------------------------------------------------------
  PROCEDURE print_session_summary
  IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Registrar session summary ---');
    DBMS_OUTPUT.PUT_LINE('Session started : '
                         || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Semester        : ' || g_semester);
    DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updates);
  END print_session_summary;

  -- -------------------------------------------------------------------------
  -- reset_session
  -- Purpose : sets every session counter back to zero
  -- -------------------------------------------------------------------------
  PROCEDURE reset_session
  IS
  BEGIN
    g_enrolled        := 0;
    g_rejected        := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpa_updates     := 0;
  END reset_session;

-- ===========================================================================
-- Initialization section: runs once per session, the first time any element
-- of the package is referenced.
-- ===========================================================================
BEGIN
  g_session_start := SYSTIMESTAMP;

  -- Current semester = the semester shared by most courses.
  BEGIN
    SELECT semester
      INTO g_semester
      FROM (SELECT semester
              FROM courses
             WHERE semester IS NOT NULL
             GROUP BY semester
             ORDER BY COUNT(*) DESC, semester DESC)
     WHERE ROWNUM = 1;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      g_semester := NULL;
  END;

  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

SHOW ERRORS

-- ============================================================================
-- Phase 3 test: initialization section and session state
-- ============================================================================
-- First call in this session -> the initialization section runs and prints
-- 'registrar_pkg loaded for ...'.
BEGIN
  DBMS_OUTPUT.PUT_LINE('First call in this session:');
  registrar_pkg.print_session_summary;
END;
/

-- Second call in the SAME session -> no 'loaded' line: the package is already
-- instantiated and keeps its state.
DECLARE
  v_msg VARCHAR2(400);
BEGIN
  DBMS_OUTPUT.PUT_LINE('Second call in the same session:');
  registrar_pkg.enroll_student(1001, 'CS101', v_msg);
  DBMS_OUTPUT.PUT_LINE('  ' || v_msg);
  registrar_pkg.print_session_summary;
  registrar_pkg.reset_session;
  ROLLBACK;
END;
/

-- New session -> the package state is discarded and the initialization
-- section runs again. DBMS_SESSION.RESET_PACKAGE throws away all package
-- state of this session (the same as starting a new session), so the next
-- call re-runs the initialization section. It also resets DBMS_OUTPUT,
-- which is why SERVEROUTPUT is switched on again.
-- (You can also test this by opening a new connection in SQL Developer.)
BEGIN
  DBMS_SESSION.RESET_PACKAGE;
END;
/

SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED

BEGIN
  DBMS_OUTPUT.PUT_LINE('First call after the package state was reset:');
  registrar_pkg.print_session_summary;
END;
/
