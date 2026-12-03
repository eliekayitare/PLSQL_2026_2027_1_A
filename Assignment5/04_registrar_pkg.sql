
-- ============================================================
-- 04_registrar_pkg.sql (Phase 3: Core Registrar Package)
-- AUCA Course: INSY 8311
--NAMESr: INEMA MARIE MERVEILLE   ID: 29137
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- PACKAGE SPECIFICATION: registrar_pkg
-- Purpose: Enrollment, scores, GPA and session management
-- ============================================================

CREATE OR REPLACE PACKAGE registrar_pkg AS

  PROCEDURE enroll_student(
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER,
    p_message    OUT VARCHAR2
  );

  PROCEDURE enroll_student(
    p_student_id  IN NUMBER,
    p_course_code IN VARCHAR2,
    p_message     OUT VARCHAR2
  );

  PROCEDURE record_score(
    p_enrollment_id IN NUMBER,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
  );

  PROCEDURE recalculate_gpa(
    p_student_id IN NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
  );

  PROCEDURE print_session_summary;

  PROCEDURE reset_session;

END registrar_pkg;
/

-- ============================================================
-- PACKAGE BODY: registrar_pkg
-- ============================================================

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

  -- Private session counters
  g_enrolled_cnt      NUMBER := 0;
  g_enroll_rej_cnt    NUMBER := 0;
  g_scores_saved_cnt  NUMBER := 0;
  g_scores_rej_cnt    NUMBER := 0;
  g_gpa_updated_cnt   NUMBER := 0;

  g_session_start     TIMESTAMP;
  g_current_semester  VARCHAR2(50);

  -- ==========================================================
  -- PRIVATE PROCEDURE: log_action
  -- Purpose: Record actions in REGISTRAR_LOG
  -- ==========================================================

  PROCEDURE log_action(
    p_action     IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER,
    p_details    IN VARCHAR2
  ) IS
  BEGIN

    INSERT INTO registrar_log (
      log_id,
      action,
      student_id,
      course_id,
      details
    )
    VALUES (
      registrar_log_seq.NEXTVAL,
      p_action,
      p_student_id,
      p_course_id,
      p_details
    );

  END log_action;


  -- ==========================================================
  -- PRIVATE FUNCTION: can_enroll
  -- Purpose: Check enrollment eligibility in rule order
  -- ==========================================================

  FUNCTION can_enroll(
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER
  ) RETURN VARCHAR2 IS

    v_status       students.status%TYPE;
    v_gpa          students.gpa%TYPE;
    v_course_code  courses.course_code%TYPE;
    v_course_num   NUMBER;
    v_dup_cnt      NUMBER;

  BEGIN

    -- 1. Check whether student exists
    BEGIN
      SELECT status, gpa
      INTO v_status, v_gpa
      FROM students
      WHERE student_id = p_student_id;

    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 'STUDENT NOT FOUND';
    END;

    -- 2. Check student status
    IF NVL(v_status, 'UNKNOWN') <>
       reg_constants_pkg.c_status_active THEN

      RETURN 'STUDENT NOT ACTIVE';

    END IF;

    -- 3. Check whether course exists
    BEGIN
      SELECT course_code
      INTO v_course_code
      FROM courses
      WHERE course_id = p_course_id;

    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 'COURSE NOT FOUND';
    END;

    -- 4. Check duplicate enrollment
    SELECT COUNT(*)
    INTO v_dup_cnt
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id = p_course_id;

    IF v_dup_cnt > 0 THEN
      RETURN 'ALREADY ENROLLED';
    END IF;

    -- 5. Check available seats
    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
      RETURN 'COURSE FULL';
    END IF;

    -- 6. Check GPA for 500-level courses
    v_course_num := NVL(
      TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+')),
      0
    );

    IF v_course_num >= reg_constants_pkg.c_level_500_min
       AND NVL(v_gpa, 0) <
           reg_constants_pkg.c_level_500_min_gpa THEN

      RETURN 'GPA TOO LOW';

    END IF;

    RETURN 'OK';

  END can_enroll;


  -- ==========================================================
  -- PUBLIC PROCEDURE: enroll_student BY COURSE ID
  -- Purpose: Enroll an eligible student or log rejection
  -- ==========================================================

  PROCEDURE enroll_student(
    p_student_id IN NUMBER,
    p_course_id  IN NUMBER,
    p_message    OUT VARCHAR2
  ) IS

    v_check        VARCHAR2(50);
    v_course_code  courses.course_code%TYPE;
    v_student_name VARCHAR2(200);

  BEGIN

    v_check := can_enroll(p_student_id, p_course_id);

    IF v_check <> 'OK' THEN

      p_message := 'Rejected: ' || v_check;

      g_enroll_rej_cnt := g_enroll_rej_cnt + 1;

      log_action(
        reg_constants_pkg.c_act_enroll_rej,
        p_student_id,
        p_course_id,
        p_message
      );

      RETURN;

    END IF;

    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = p_course_id;

    v_student_name :=
      reg_util_pkg.student_name(p_student_id);

    INSERT INTO enrollments (
      enrollment_id,
      student_id,
      course_id,
      status
    )
    VALUES (
      enrollment_seq.NEXTVAL,
      p_student_id,
      p_course_id,
      reg_constants_pkg.c_status_active
    );

    p_message := 'Enrolled: ' || v_student_name ||
                 ' in ' || v_course_code ||
                 ' (' || g_current_semester || ')';

    g_enrolled_cnt := g_enrolled_cnt + 1;

    log_action(
      reg_constants_pkg.c_act_enroll,
      p_student_id,
      p_course_id,
      p_message
    );

  END enroll_student;


  -- ==========================================================
  -- PUBLIC PROCEDURE: enroll_student BY COURSE CODE
  -- Purpose: Resolve course_code and call course_id version
  -- ==========================================================

  PROCEDURE enroll_student(
    p_student_id  IN NUMBER,
    p_course_code IN VARCHAR2,
    p_message     OUT VARCHAR2
  ) IS

    v_course_id courses.course_id%TYPE;

  BEGIN

    BEGIN

      SELECT course_id
      INTO v_course_id
      FROM courses
      WHERE UPPER(TRIM(course_code)) =
            UPPER(TRIM(p_course_code));

    EXCEPTION
      WHEN NO_DATA_FOUND THEN

        p_message := 'Rejected: COURSE NOT FOUND';

        g_enroll_rej_cnt := g_enroll_rej_cnt + 1;

        log_action(
          reg_constants_pkg.c_act_enroll_rej,
          p_student_id,
          NULL,
          p_message || ' (' || p_course_code || ')'
        );

        RETURN;

    END;

    enroll_student(
      p_student_id,
      v_course_id,
      p_message
    );

  END enroll_student;


  -- ==========================================================
  -- PUBLIC PROCEDURE: record_score
  -- Purpose: Validate, round and save student score
  -- ==========================================================

  PROCEDURE record_score(
    p_enrollment_id IN NUMBER,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
  ) IS

    v_student_id    enrollments.student_id%TYPE;
    v_course_id     enrollments.course_id%TYPE;
    v_rounded_score NUMBER;
    v_letter        VARCHAR2(1);

  BEGIN

    BEGIN

      SELECT student_id, course_id
      INTO v_student_id, v_course_id
      FROM enrollments
      WHERE enrollment_id = p_enrollment_id;

    EXCEPTION
      WHEN NO_DATA_FOUND THEN

        p_message := 'Rejected: ENROLLMENT NOT FOUND';

        g_scores_rej_cnt := g_scores_rej_cnt + 1;

        log_action(
          reg_constants_pkg.c_act_score_rej,
          NULL,
          NULL,
          p_message || ' (ID ' || p_enrollment_id || ')'
        );

        RETURN;

    END;

    -- Validate score range
    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN

      p_message := 'Rejected: score must be between ' ||
                   reg_constants_pkg.c_score_min ||
                   ' and ' ||
                   reg_constants_pkg.c_score_max;

      g_scores_rej_cnt := g_scores_rej_cnt + 1;

      log_action(
        reg_constants_pkg.c_act_score_rej,
        v_student_id,
        v_course_id,
        p_message
      );

      RETURN;

    END IF;

    -- Round score and calculate letter grade
    v_rounded_score := reg_util_pkg.round_score(p_score);

    v_letter := reg_util_pkg.letter_grade(v_rounded_score);

    -- Save score and letter grade
    UPDATE enrollments
    SET score = v_rounded_score,
        grade = v_letter
    WHERE enrollment_id = p_enrollment_id;

    p_message := 'Score saved: ' ||
                 TO_CHAR(v_rounded_score, 'FM990.0') ||
                 ' (' || v_letter || ')';

    g_scores_saved_cnt := g_scores_saved_cnt + 1;

    log_action(
      reg_constants_pkg.c_act_score,
      v_student_id,
      v_course_id,
      p_message
    );

  END record_score;


  -- ==========================================================
  -- PUBLIC PROCEDURE: recalculate_gpa
  -- Purpose: Recompute student GPA from graded enrollments
  -- ==========================================================

  PROCEDURE recalculate_gpa(
    p_student_id IN NUMBER,
    p_old_gpa    OUT NUMBER,
    p_new_gpa    OUT NUMBER
  ) IS

    v_graded_cnt NUMBER;
    v_avg_score  NUMBER;

  BEGIN

    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    -- Count enrollments that have a score
    SELECT COUNT(*), AVG(score)
    INTO v_graded_cnt, v_avg_score
    FROM enrollments
    WHERE student_id = p_student_id
      AND score IS NOT NULL;

    -- Do not update GPA if no graded courses exist
    IF v_graded_cnt = 0 THEN
      p_new_gpa := p_old_gpa;
      RETURN;
    END IF;

    -- Calculate GPA and keep it within the maximum
    p_new_gpa := LEAST(
      ROUND(
        v_avg_score / reg_constants_pkg.c_gpa_divisor,
        reg_constants_pkg.c_gpa_decimals
      ),
      reg_constants_pkg.c_gpa_max
    );

    -- Update the student's GPA
    UPDATE students
    SET gpa = p_new_gpa
    WHERE student_id = p_student_id;

    g_gpa_updated_cnt := g_gpa_updated_cnt + 1;

    -- Record GPA update
    log_action(
      reg_constants_pkg.c_act_gpa_update,
      p_student_id,
      NULL,
      'GPA changed from ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
      ' to ' || TO_CHAR(p_new_gpa)
    );

  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL;
      p_new_gpa := NULL;

  END recalculate_gpa;


  -- ==========================================================
  -- PUBLIC PROCEDURE: print_session_summary
  -- Purpose: Display activity during the current session
  -- ==========================================================

  PROCEDURE print_session_summary IS
  BEGIN

    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('REGISTRAR SESSION SUMMARY');
    DBMS_OUTPUT.PUT_LINE('====================================');

    DBMS_OUTPUT.PUT_LINE(
      'Session started: ' ||
      TO_CHAR(g_session_start, 'DD-MON-YYYY HH24:MI:SS')
    );

    DBMS_OUTPUT.PUT_LINE(
      'Students enrolled: ' || g_enrolled_cnt
    );

    DBMS_OUTPUT.PUT_LINE(
      'Enrollments rejected: ' || g_enroll_rej_cnt
    );

    DBMS_OUTPUT.PUT_LINE(
      'Scores saved: ' || g_scores_saved_cnt
    );

    DBMS_OUTPUT.PUT_LINE(
      'Scores rejected: ' || g_scores_rej_cnt
    );

    DBMS_OUTPUT.PUT_LINE(
      'GPAs updated: ' || g_gpa_updated_cnt
    );

    DBMS_OUTPUT.PUT_LINE('====================================');

  END print_session_summary;


  -- ==========================================================
  -- PUBLIC PROCEDURE: reset_session
  -- Purpose: Reset all session activity counters
  -- ==========================================================

  PROCEDURE reset_session IS
  BEGIN

    g_enrolled_cnt     := 0;
    g_enroll_rej_cnt   := 0;
    g_scores_saved_cnt := 0;
    g_scores_rej_cnt   := 0;
    g_gpa_updated_cnt  := 0;

    g_session_start := SYSTIMESTAMP;

    DBMS_OUTPUT.PUT_LINE('Registrar session counters reset.');

  END reset_session;


  -- ==========================================================
  -- PACKAGE INITIALIZATION
  -- Purpose: Set session start time and current semester
  -- ==========================================================

BEGIN

  g_session_start := SYSTIMESTAMP;

  SELECT NVL(MAX(semester), 'Current Semester')
  INTO g_current_semester
  FROM courses;

  DBMS_OUTPUT.PUT_LINE(
    'registrar_pkg loaded for ' || g_current_semester
  );

END registrar_pkg;
/


