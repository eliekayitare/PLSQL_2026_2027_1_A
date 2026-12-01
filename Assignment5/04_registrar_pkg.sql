-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action, session counters,
--           g_start_time, g_semester
-- Author  : Keza NTIRIVAMUNDA Belyse | ID: 28953
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg IS

  PROCEDURE enroll_student (p_student_id IN  NUMBER,
                            p_course_id  IN  NUMBER,
                            p_message    OUT VARCHAR2);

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

CREATE OR REPLACE PACKAGE BODY registrar_pkg IS

  -- ---------------------------------------------------------------
  -- PRIVATE session state (lives for the current session only)
  -- Private so that only the public procedures can change the counters.
  -- ---------------------------------------------------------------
  g_enrolled        PLS_INTEGER := 0;
  g_enroll_rejected PLS_INTEGER := 0;
  g_scores_saved    PLS_INTEGER := 0;
  g_scores_rejected PLS_INTEGER := 0;
  g_gpa_updates     PLS_INTEGER := 0;
  g_start_time      TIMESTAMP;
  g_semester        courses.semester%TYPE;

  -- ---------------------------------------------------------------
  -- log_action (PRIVATE)
  -- Purpose : write one row to REGISTRAR_LOG (R8). No COMMIT (R9).
  -- Params  : p_action, p_student_id, p_course_id, p_details
  -- ---------------------------------------------------------------
  PROCEDURE log_action (p_action     IN VARCHAR2,
                        p_student_id IN NUMBER,
                        p_course_id  IN NUMBER   DEFAULT NULL,
                        p_details    IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    INSERT INTO registrar_log
           (log_id, action, student_id, course_id, details, logged_by, logged_at)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400), USER, SYSDATE);
  END log_action;

  -- ---------------------------------------------------------------
  -- can_enroll (PRIVATE)
  -- Purpose : 'OK' or the first failing rule, in this order:
  --           STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
  --           ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
  -- Rules   : R1, R2, R3, R4
  -- ---------------------------------------------------------------
  FUNCTION can_enroll (p_student_id IN NUMBER,
                       p_course_id  IN NUMBER) RETURN VARCHAR2 IS
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_count       NUMBER;
  BEGIN
    -- student must exist
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM   students
      WHERE  student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    -- R1: student must be Active
    IF v_status <> reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    -- course must exist
    BEGIN
      SELECT course_code INTO v_course_code
      FROM   courses
      WHERE  course_id = p_course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    -- R2: not already enrolled
    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id;
    IF v_count > 0 THEN
      RETURN 'ALREADY ENROLLED';
    END IF;

    -- R3: seats left
    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
      RETURN 'COURSE FULL';
    END IF;

    -- R4: 500-level courses need a minimum GPA
    IF SUBSTR(v_course_code, -3, 1) = reg_constants_pkg.c_advanced_digit
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;

  -- ---------------------------------------------------------------
  -- enroll_student (version 1, by course id) - PUBLIC
  -- Purpose : check eligibility, insert the enrollment, log it (R1-R4, R8)
  -- Params  : p_student_id IN, p_course_id IN, p_message OUT
  -- ---------------------------------------------------------------
  PROCEDURE enroll_student (p_student_id IN  NUMBER,
                            p_course_id  IN  NUMBER,
                            p_message    OUT VARCHAR2) IS
    v_result      VARCHAR2(50);
    v_course_code courses.course_code%TYPE;
  BEGIN
    v_result := can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN
      SELECT course_code INTO v_course_code
      FROM   courses
      WHERE  course_id = p_course_id;

      INSERT INTO enrollments
             (enrollment_id, student_id, course_id, enrollment_date, status, grade, score)
      VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE,
              reg_constants_pkg.c_enrollment_active, NULL, NULL);

      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id,
                 'Student enrolled successfully');
      g_enrolled := g_enrolled + 1;

      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id) ||
                   ' in ' || v_course_code || ' (' || g_semester || ')';
    ELSE
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, v_result);
      g_enroll_rejected := g_enroll_rejected + 1;
      p_message := 'Rejected: ' || v_result;
    END IF;
  END enroll_student;

  -- ---------------------------------------------------------------
  -- enroll_student (version 2, by course code) - PUBLIC
  -- Purpose : find the course id, then call version 1 so the enrollment
  --           logic exists only once
  -- Params  : p_student_id IN, p_course_code IN, p_message OUT
  -- ---------------------------------------------------------------
  PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                            p_course_code IN  VARCHAR2,
                            p_message     OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id INTO v_course_id
      FROM   courses
      WHERE  course_code = p_course_code;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, NULL,
                   'COURSE NOT FOUND: ' || p_course_code);
        g_enroll_rejected := g_enroll_rejected + 1;
        p_message := 'Rejected: COURSE NOT FOUND';
        RETURN;
    END;

    enroll_student(p_student_id, v_course_id, p_message);   -- calls version 1
  END enroll_student;

  -- ---------------------------------------------------------------
  -- record_score - PUBLIC
  -- Purpose : validate, round, store score and grade, log (R5, R6, R8)
  -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
  -- ---------------------------------------------------------------
  PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                          p_score         IN  NUMBER,
                          p_message       OUT VARCHAR2) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_new_score  NUMBER;
    v_grade      VARCHAR2(2);
  BEGIN
    -- find the enrollment (needed for the log in every case)
    BEGIN
      SELECT student_id, course_id, score
      INTO   v_student_id, v_course_id, v_old_score
      FROM   enrollments
      WHERE  enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                   'Enrollment not found: ' || p_enrollment_id);
        g_scores_rejected := g_scores_rejected + 1;
        p_message := 'Rejected: enrollment not found';
        RETURN;
    END;

    -- R5: score range
    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      log_action(reg_constants_pkg.c_act_score_rejected, v_student_id, v_course_id,
                 'Invalid score: ' || NVL(TO_CHAR(p_score), 'NULL'));
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: invalid score';
      RETURN;
    END IF;

    v_new_score := reg_util_pkg.round_score(p_score);
    v_grade     := reg_util_pkg.letter_grade(v_new_score);

    UPDATE enrollments
    SET    score = v_new_score,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
               'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
               ', New score: ' || TO_CHAR(v_new_score));
    g_scores_saved := g_scores_saved + 1;

    p_message := 'Score saved: ' || TO_CHAR(v_new_score) || ' (' || v_grade || ')';
  END record_score;

  -- ---------------------------------------------------------------
  -- recalculate_gpa - PUBLIC
  -- Purpose : GPA = average graded score / divisor, 2 decimals, capped (R7)
  --           updated and logged only if graded scores exist and GPA changed
  -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
  -- ---------------------------------------------------------------
  PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                             p_old_gpa    OUT NUMBER,
                             p_new_gpa    OUT NUMBER) IS
    v_average NUMBER;
  BEGIN
    BEGIN
      SELECT gpa INTO p_old_gpa
      FROM   students
      WHERE  student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
        RETURN;
    END;

    p_new_gpa := p_old_gpa;           -- unchanged unless something is graded

    SELECT AVG(score) INTO v_average
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    score IS NOT NULL;

    IF v_average IS NULL THEN         -- nothing graded: keep the GPA
      RETURN;
    END IF;

    p_new_gpa := LEAST(ROUND(v_average / reg_constants_pkg.c_gpa_divisor, 2),
                       reg_constants_pkg.c_gpa_max);

    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
      UPDATE students
      SET    gpa = p_new_gpa
      WHERE  student_id = p_student_id;

      log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                 'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                 ', New GPA: ' || TO_CHAR(p_new_gpa));
      g_gpa_updates := g_gpa_updates + 1;
    END IF;
  END recalculate_gpa;

  -- ---------------------------------------------------------------
  -- print_session_summary - PUBLIC
  -- Purpose : print the session counters and the session start time
  -- ---------------------------------------------------------------
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('===== SESSION SUMMARY =====');
    DBMS_OUTPUT.PUT_LINE('Session started : ' || TO_CHAR(g_start_time, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_enroll_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_updates);
  END print_session_summary;

  -- ---------------------------------------------------------------
  -- reset_session - PUBLIC
  -- Purpose : set all counters back to zero (start time is kept)
  -- ---------------------------------------------------------------
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled        := 0;
    g_enroll_rejected := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpa_updates     := 0;
  END reset_session;

-- ===================================================================
-- INITIALIZATION SECTION: runs once, the first time the package is
-- used in a session.
-- ===================================================================
BEGIN
  g_start_time := SYSTIMESTAMP;

  BEGIN
    SELECT MAX(semester) INTO g_semester FROM courses;
  EXCEPTION
    WHEN OTHERS THEN g_semester := NULL;
  END;

  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/

SHOW ERRORS PACKAGE registrar_pkg
SHOW ERRORS PACKAGE BODY registrar_pkg

-- ---------------------------------------------------------------------
-- Quick smoke test (everything is undone by the ROLLBACK at the end)
-- ---------------------------------------------------------------------
SET SERVEROUTPUT ON
DECLARE
  v_msg VARCHAR2(400);
  v_old NUMBER;
  v_new NUMBER;
BEGIN
  registrar_pkg.enroll_student(1001, 101, v_msg);       DBMS_OUTPUT.PUT_LINE(v_msg);
  registrar_pkg.enroll_student(1001, 'XX999', v_msg);   DBMS_OUTPUT.PUT_LINE(v_msg);
  registrar_pkg.record_score(5, 105, v_msg);            DBMS_OUTPUT.PUT_LINE(v_msg);
  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  DBMS_OUTPUT.PUT_LINE('GPA 1010: ' || v_old || ' -> ' || v_new);
  registrar_pkg.print_session_summary;
END;
/
ROLLBACK;