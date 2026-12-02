-- ============================================================
-- Phase 3 : registrar_pkg
-- ============================================================
-- ============================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9), session counters
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary, reset_session
-- Author  : MUGISHA DAVID  ID: 28341
-- ============================================
CREATE OR REPLACE PACKAGE registrar_pkg AS
  PROCEDURE enroll_student(p_student_id IN  NUMBER,
                           p_course_id  IN  NUMBER,
                           p_message    OUT VARCHAR2);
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

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
  -- private session state
  g_enrolled       PLS_INTEGER := 0;
  g_rejected       PLS_INTEGER := 0;
  g_scores_saved   PLS_INTEGER := 0;
  g_scores_rejected PLS_INTEGER := 0;
  g_gpa_updates    PLS_INTEGER := 0;
  g_session_start  TIMESTAMP;
  g_semester       courses.semester%TYPE;

  ----------------------------------------------------------------
  -- log_action (private) | IN action, student, course, details | R8
  ----------------------------------------------------------------
  PROCEDURE log_action(p_action     IN VARCHAR2,
                       p_student_id IN NUMBER,
                       p_course_id  IN NUMBER,
                       p_details    IN VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400));
  END log_action;

  ----------------------------------------------------------------
  -- can_enroll (private) | IN student, course | R1-R4
  -- returns 'OK' or the first failing rule
  ----------------------------------------------------------------
  FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_cnt    PLS_INTEGER;
    v_level  PLS_INTEGER;
  BEGIN
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM   students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;
    IF v_status <> reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';                                  -- R1
    END IF;

    BEGIN
      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_cnt FROM enrollments
    WHERE  student_id = p_student_id AND course_id = p_course_id;
    IF v_cnt > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;            -- R2

    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
      RETURN 'COURSE FULL';                                         -- R3
    END IF;

    -- R4: level is derived from the numeric part of the course code
    v_level := TRUNC(TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+')) / 100) * 100;
    IF v_level = reg_constants_pkg.c_advanced_course_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_advanced THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;

  ----------------------------------------------------------------
  -- enroll_student (by id) | IN student, course | OUT message | R1-R4, R8
  -- The only place where the enrollment logic lives.
  ----------------------------------------------------------------
  PROCEDURE enroll_student(p_student_id IN  NUMBER,
                           p_course_id  IN  NUMBER,
                           p_message    OUT VARCHAR2) IS
    v_result VARCHAR2(30);
    v_code   courses.course_code%TYPE;
  BEGIN
    v_result := can_enroll(p_student_id, p_course_id);
    IF v_result = 'OK' THEN
      -- assumes enrollment_id is generated automatically; otherwise add the sequence
      INSERT INTO enrollments (student_id, course_id, enrollment_date, status)
      VALUES (p_student_id, p_course_id, TRUNC(SYSDATE),
              reg_constants_pkg.c_enrollment_active);
      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_code || ' (' || g_semester || ')';
      g_enrolled := g_enrolled + 1;
      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id, p_message);
    ELSE
      p_message := 'Rejected: ' || v_result;
      g_rejected := g_rejected + 1;
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, p_course_id, p_message);
    END IF;
  END enroll_student;

  ----------------------------------------------------------------
  -- enroll_student (by code) | IN student, course code | OUT message
  -- finds the id, then calls the id version
  ----------------------------------------------------------------
  PROCEDURE enroll_student(p_student_id  IN  NUMBER,
                           p_course_code IN  VARCHAR2,
                           p_message     OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id INTO v_course_id FROM courses WHERE course_code = p_course_code;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: COURSE NOT FOUND';
        g_rejected := g_rejected + 1;
        log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, NULL,
                   p_message || ' (' || p_course_code || ')');
        RETURN;
    END;
    enroll_student(p_student_id, v_course_id, p_message);
  END enroll_student;

  ----------------------------------------------------------------
  -- record_score | IN enrollment, score | OUT message | R5, R6, R8
  ----------------------------------------------------------------
  PROCEDURE record_score(p_enrollment_id IN  NUMBER,
                         p_score         IN  NUMBER,
                         p_message       OUT VARCHAR2) IS
    v_stu     enrollments.student_id%TYPE;
    v_crs     enrollments.course_id%TYPE;
    v_rounded NUMBER;
    v_grade   VARCHAR2(2);
  BEGIN
    BEGIN
      SELECT student_id, course_id INTO v_stu, v_crs
      FROM   enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: ENROLLMENT NOT FOUND';
        g_scores_rejected := g_scores_rejected + 1;
        log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                   p_message || ' (' || p_enrollment_id || ')');
        RETURN;
    END;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      p_message := 'Rejected: score must be between ' || reg_constants_pkg.c_score_min
                   || ' and ' || reg_constants_pkg.c_score_max;
      g_scores_rejected := g_scores_rejected + 1;
      log_action(reg_constants_pkg.c_act_score_rejected, v_stu, v_crs,
                 p_message || ' (enrollment ' || p_enrollment_id || ')');
      RETURN;
    END IF;

    v_rounded := reg_util_pkg.round_score(p_score);
    v_grade   := reg_util_pkg.letter_grade(v_rounded);
    UPDATE enrollments SET score = v_rounded, grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';
    g_scores_saved := g_scores_saved + 1;
    log_action(reg_constants_pkg.c_act_score, v_stu, v_crs,
               p_message || ' (enrollment ' || p_enrollment_id || ')');
  END record_score;

  ----------------------------------------------------------------
  -- recalculate_gpa | IN student | OUT old, new | R7, R8
  -- only recalculates when at least one course is graded
  ----------------------------------------------------------------
  PROCEDURE recalculate_gpa(p_student_id IN  NUMBER,
                            p_old_gpa    OUT NUMBER,
                            p_new_gpa    OUT NUMBER) IS
    v_avg NUMBER;
    v_cnt PLS_INTEGER;
  BEGIN
    BEGIN
      SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL; p_new_gpa := NULL; RETURN;
    END;

    SELECT AVG(score), COUNT(score) INTO v_avg, v_cnt
    FROM   enrollments WHERE student_id = p_student_id;

    IF v_cnt = 0 THEN
      p_new_gpa := p_old_gpa;                      -- nothing graded: unchanged
    ELSE
      p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                         reg_constants_pkg.c_gpa_max);
      UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
      g_gpa_updates := g_gpa_updates + 1;
      log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                 'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
    END IF;
  END recalculate_gpa;

  ----------------------------------------------------------------
  -- print_session_summary | counters and session start time
  ----------------------------------------------------------------
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('Session started at ' || TO_CHAR(g_session_start, 'HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Enrolled ' || g_enrolled
      || ', Rejected ' || g_rejected
      || ', Scores saved ' || g_scores_saved
      || ', Scores rejected ' || g_scores_rejected
      || ', GPA updates ' || g_gpa_updates);
  END print_session_summary;

  ----------------------------------------------------------------
  -- reset_session | counters to zero, new start time
  ----------------------------------------------------------------
  PROCEDURE reset_session IS
  BEGIN
    g_enrolled := 0; g_rejected := 0; g_scores_saved := 0;
    g_scores_rejected := 0; g_gpa_updates := 0;
    g_session_start := SYSTIMESTAMP;
  END reset_session;

BEGIN
  -- initialization section: runs once per session, on the first call to the package
  g_session_start := SYSTIMESTAMP;
  -- "current semester" taken as the latest semester value in COURSES (adjust if needed)
  SELECT MAX(semester) INTO g_semester FROM courses;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/