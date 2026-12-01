-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9), with private helper routines
--           and a private session summary.
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action and the session counters
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE registrar_pkg IS

  PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                           p_course_id   IN  NUMBER,
                           p_message     OUT VARCHAR2);

  PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                           p_course_code IN  VARCHAR2,
                           p_message     OUT VARCHAR2);

  PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                         p_score         IN  NUMBER,
                         p_message       OUT VARCHAR2);

  PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER);

  PROCEDURE print_session_summary;

  PROCEDURE reset_session;

END registrar_pkg;
/

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

  -- ---------------------------------------------
  -- Private state: session counters, start time and current semester.
  -- They live in the session memory, not in the database.
  -- ---------------------------------------------
  g_start_time     TIMESTAMP;
  g_semester       courses.semester%TYPE;
  g_enrolled       NUMBER := 0;
  g_enr_rejected   NUMBER := 0;
  g_scores_saved   NUMBER := 0;
  g_scores_rejected NUMBER := 0;
  g_gpa_updated    NUMBER := 0;

  c_ok CONSTANT VARCHAR2(2) := 'OK';

  -- ---------------------------------------------
  -- PRIVATE PROCEDURE log_action
  -- Purpose : writes one row to REGISTRAR_LOG (no COMMIT)
  -- Params  : p_action, p_student_id, p_course_id, p_details
  -- Rules   : R8, R9
  -- ---------------------------------------------
  PROCEDURE log_action(p_action     IN VARCHAR2,
                       p_student_id IN NUMBER,
                       p_course_id  IN NUMBER   DEFAULT NULL,
                       p_details    IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400));
  END log_action;

  -- ---------------------------------------------
  -- PRIVATE FUNCTION can_enroll
  -- Purpose : returns 'OK' or the first failing rule, in this order:
  --           STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
  --           ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
  -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
  -- Rules   : R1, R2, R3, R4
  -- ---------------------------------------------
  FUNCTION can_enroll(p_student_id IN NUMBER,
                      p_course_id  IN NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_count  NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF NVL(v_status, 'x') <> reg_constants_pkg.c_student_active THEN      -- R1
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
      SELECT course_code INTO v_code
      FROM   courses WHERE course_id = p_course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  student_id = p_student_id AND course_id = p_course_id;
    IF v_count > 0 THEN                                                    -- R2
      RETURN 'ALREADY ENROLLED';
    END IF;

    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN                      -- R3
      RETURN 'COURSE FULL';
    END IF;

    -- R4: first digit of the number in the course code (CS501 -> 5)
    IF TO_NUMBER(SUBSTR(REGEXP_SUBSTR(v_code, '[0-9]+'), 1, 1))
         = reg_constants_pkg.c_restricted_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN c_ok;
  END can_enroll;

  -- ---------------------------------------------
  -- PUBLIC PROCEDURE enroll_student (by course ID)
  -- Purpose : enrolls the student when can_enroll says OK, otherwise logs
  --           the rejection. This is the only place with the enrollment logic.
  -- Params  : p_student_id IN, p_course_id IN, p_message OUT
  -- Rules   : R1-R4, R8, R9
  -- ---------------------------------------------
  PROCEDURE enroll_student(p_student_id IN  NUMBER,
                           p_course_id  IN  NUMBER,
                           p_message    OUT VARCHAR2) IS
    v_reason VARCHAR2(30);
    v_code   courses.course_code%TYPE;
  BEGIN
    v_reason := can_enroll(p_student_id, p_course_id);

    IF v_reason = c_ok THEN
      INSERT INTO enrollments (enrollment_id, student_id, course_id,
                               enrollment_date, status)
      VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id,
              TRUNC(SYSDATE), reg_constants_pkg.c_enrollment_active);

      SELECT course_code INTO v_code
      FROM   courses WHERE course_id = p_course_id;

      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id,
                 'Enrolled in ' || v_code);
      g_enrolled := g_enrolled + 1;
      p_message  := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id) ||
                    ' in ' || v_code || ' (' || g_semester || ')';
    ELSE
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id,
                 p_course_id, v_reason);
      g_enr_rejected := g_enr_rejected + 1;
      p_message      := 'Rejected: ' || v_reason;
    END IF;
  END enroll_student;

  -- ---------------------------------------------
  -- PUBLIC PROCEDURE enroll_student (by course code)
  -- Purpose : finds the course_id of the code and calls the ID version
  -- Params  : p_student_id IN, p_course_code IN, p_message OUT
  -- Rules   : R1-R4, R8, R9
  -- ---------------------------------------------
  PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                           p_course_code IN  VARCHAR2,
                           p_message     OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id INTO v_course_id
      FROM   courses WHERE course_code = p_course_code;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN v_course_id := NULL;
    END;

    IF v_course_id IS NULL THEN
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, NULL,
                 'COURSE NOT FOUND: ' || p_course_code);
      g_enr_rejected := g_enr_rejected + 1;
      p_message      := 'Rejected: COURSE NOT FOUND';
    ELSE
      enroll_student(p_student_id, v_course_id, p_message);   -- NUMBER: ID version
    END IF;
  END enroll_student;

  -- ---------------------------------------------
  -- PUBLIC PROCEDURE record_score
  -- Purpose : validates, rounds and stores a score and its letter grade
  -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
  -- Rules   : R5, R6, R8, R9
  -- ---------------------------------------------
  PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                         p_score         IN  NUMBER,
                         p_message       OUT VARCHAR2) IS
    v_student enrollments.student_id%TYPE;
    v_course  enrollments.course_id%TYPE;
    v_old     enrollments.score%TYPE;
    v_score   NUMBER;
    v_grade   VARCHAR2(2);
  BEGIN
    -- old values for the log; they stay NULL when the enrollment does not exist
    BEGIN
      SELECT student_id, course_id, score
      INTO   v_student, v_course, v_old
      FROM   enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN NULL;
    END;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN                     -- R5
      log_action(reg_constants_pkg.c_act_score_rejected, v_student, v_course,
                 'Enrollment ' || p_enrollment_id || ': invalid score ' || p_score);
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: score must be between ' ||
                   reg_constants_pkg.c_score_min || ' and ' ||
                   reg_constants_pkg.c_score_max || ', score unchanged';
    ELSE
      v_score := reg_util_pkg.round_score(p_score);
      v_grade := reg_util_pkg.letter_grade(v_score);                       -- R6

      UPDATE enrollments
      SET    score = v_score, grade = v_grade
      WHERE  enrollment_id = p_enrollment_id;

      IF SQL%ROWCOUNT = 0 THEN        -- checked right after the UPDATE
        log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                   'Enrollment ' || p_enrollment_id || ' not found');
        g_scores_rejected := g_scores_rejected + 1;
        p_message := 'Rejected: enrollment not found';
      ELSE
        log_action(reg_constants_pkg.c_act_score, v_student, v_course,
                   'Enrollment ' || p_enrollment_id || ': ' ||
                   NVL(TO_CHAR(v_old), 'NULL') || ' -> ' || v_score);
        g_scores_saved := g_scores_saved + 1;
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
      END IF;
    END IF;
  END record_score;

  -- ---------------------------------------------
  -- PUBLIC PROCEDURE recalculate_gpa
  -- Purpose : GPA = average graded score / divisor, 2 decimals, capped at the
  --           maximum. Changes the student only when the value is different,
  --           and only if at least one course is graded.
  -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
  -- Rules   : R7, R8, R9
  -- ---------------------------------------------
  PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER) IS
    v_avg NUMBER;
    v_new NUMBER;
  BEGIN
    BEGIN
      SELECT gpa INTO p_old_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
        RETURN;
    END;

    SELECT ROUND(AVG(score), reg_constants_pkg.c_gpa_decimals) INTO v_avg
    FROM   enrollments
    WHERE  student_id = p_student_id AND score IS NOT NULL;

    IF v_avg IS NULL THEN                       -- nothing graded: no change
      p_new_gpa := p_old_gpa;
    ELSE
      v_new := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor,
                           reg_constants_pkg.c_gpa_decimals),
                     reg_constants_pkg.c_gpa_max);
      IF p_old_gpa IS NULL OR v_new <> p_old_gpa THEN
        UPDATE students SET gpa = v_new WHERE student_id = p_student_id;
        log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                   'GPA ' || NVL(TO_CHAR(p_old_gpa), 'NULL') || ' -> ' || v_new);
        g_gpa_updated := g_gpa_updated + 1;
      END IF;
      p_new_gpa := v_new;
    END IF;
  END recalculate_gpa;

  -- ---------------------------------------------
  -- PUBLIC PROCEDURE print_session_summary
  -- Purpose : prints the session counters and the session start time.
  --           Reads package memory only, writes nothing to the database.
  -- ---------------------------------------------
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('===== SESSION SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Session started   : ' ||
                         TO_CHAR(g_start_time, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Enrolled          : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected          : ' || g_enr_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved      : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected   : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates       : ' || g_gpa_updated);
  END print_session_summary;

  -- ---------------------------------------------
  -- PUBLIC PROCEDURE reset_session
  -- Purpose : sets all session counters back to zero
  -- ---------------------------------------------
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled        := 0;
    g_enr_rejected    := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpa_updated     := 0;
  END reset_session;

-- ---------------------------------------------
-- Initialization section: runs once per session, the first time
-- the package is used.
-- ---------------------------------------------
BEGIN
  g_start_time := SYSTIMESTAMP;
  SELECT MAX(semester) INTO g_semester FROM courses;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

SHOW ERRORS
