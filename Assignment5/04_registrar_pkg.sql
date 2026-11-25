-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SET SERVEROUTPUT ON

-- ---------- 3.1 SPECIFICATION: the public interface ----------
CREATE OR REPLACE PACKAGE registrar_pkg AS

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

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

  -- ---------- 3.4 SESSION STATE: private counters, start time, semester ----------
  v_enrolled         NUMBER := 0;
  v_enroll_rejected  NUMBER := 0;
  v_scores_saved     NUMBER := 0;
  v_scores_rejected  NUMBER := 0;
  v_gpa_updates      NUMBER := 0;
  v_session_start    TIMESTAMP;
  v_semester         courses.semester%TYPE;

  -- ---------- 3.2 PRIVATE ROUTINES: only in the body, not callable from outside ----------
  -- log_action (private): writes one row to REGISTRAR_LOG (R8), no COMMIT (R9).
  -- Parameters: p_action, p_student_id, p_course_id, p_details (all IN)
  PROCEDURE log_action (p_action     IN VARCHAR2,
                        p_student_id IN NUMBER,
                        p_course_id  IN NUMBER,
                        p_details    IN VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
            SUBSTR(p_details, 1, 400));
  END log_action;

  -- can_enroll (private): returns 'OK' or the first failing rule (R1-R4).
  -- Parameters: p_student_id IN NUMBER, p_course_id IN NUMBER
  FUNCTION can_enroll (p_student_id IN NUMBER,
                       p_course_id  IN NUMBER) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_count  NUMBER;
  BEGIN
    BEGIN
      SELECT status, gpa INTO v_status, v_gpa
      FROM   students
      WHERE  student_id = p_student_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status IS NULL OR v_status <> reg_constants_pkg.c_student_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
      SELECT course_code INTO v_code
      FROM   courses
      WHERE  course_id = p_course_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_count
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    course_id  = p_course_id;
    IF v_count > 0 THEN
      RETURN 'ALREADY ENROLLED';
    END IF;

    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
      RETURN 'COURSE FULL';
    END IF;

    IF TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+')) >= reg_constants_pkg.c_advanced_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500_level THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;

  -- reject_enrollment (private): builds the rejection message, counts it and
  -- logs it, so both enroll_student versions reject in the same way (R8).
  -- Parameters: p_student_id, p_course_id, p_reason IN; p_message OUT
  PROCEDURE reject_enrollment (p_student_id IN  NUMBER,
                               p_course_id  IN  NUMBER,
                               p_reason     IN  VARCHAR2,
                               p_message    OUT VARCHAR2) IS
  BEGIN
    p_message := 'Rejected: ' || p_reason;
    v_enroll_rejected := v_enroll_rejected + 1;
    log_action(reg_constants_pkg.c_act_enroll_rejected,
               p_student_id, p_course_id, p_reason);
  END reject_enrollment;

  -- ---------- 3.3 PUBLIC PROCEDURES ----------
  -- enroll_student (by course id): enrolls a student after can_enroll
  -- approves (R1-R4), logs it (R8), counts it, never commits (R9).
  -- Parameters: p_student_id, p_course_id IN; p_message OUT
  PROCEDURE enroll_student (p_student_id IN  NUMBER,
                            p_course_id  IN  NUMBER,
                            p_message    OUT VARCHAR2) IS
    v_result        VARCHAR2(30);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_code          courses.course_code%TYPE;
  BEGIN
    v_result := can_enroll(p_student_id, p_course_id);

    IF v_result <> 'OK' THEN
      reject_enrollment(p_student_id, p_course_id, v_result, p_message);
    ELSE
      SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enrollment_id FROM enrollments;
      SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;

      INSERT INTO enrollments (enrollment_id, student_id, course_id,
                               enrollment_date, status)
      VALUES (v_enrollment_id, p_student_id, p_course_id,
              SYSDATE, reg_constants_pkg.c_enroll_active);

      v_enrolled := v_enrolled + 1;
      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id,
                 'Enrolled in ' || v_code || ' (' || v_semester || ')');
      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_code || ' (' || v_semester || ')';
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      v_enroll_rejected := v_enroll_rejected + 1;
      p_message := 'Rejected: UNEXPECTED ERROR ' || SQLERRM;
  END enroll_student;

  -- enroll_student (by course code): finds the course id and calls the id
  -- version, so the enrollment logic exists only once.
  -- Parameters: p_student_id, p_course_code IN; p_message OUT
  PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                            p_course_code IN  VARCHAR2,
                            p_message     OUT VARCHAR2) IS
    v_course_id courses.course_id%TYPE;
  BEGIN
    BEGIN
      SELECT course_id INTO v_course_id
      FROM   courses
      WHERE  UPPER(course_code) = UPPER(TRIM(p_course_code));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        reject_enrollment(p_student_id, NULL, 'COURSE NOT FOUND', p_message);
        RETURN;
    END;
    enroll_student(p_student_id, v_course_id, p_message);
  END enroll_student;

  -- record_score: validates (R5), rounds (R5), stores the score and its
  -- letter grade (R6), logs it (R8), never commits (R9).
  -- Parameters: p_enrollment_id, p_score IN; p_message OUT
  PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                          p_score         IN  NUMBER,
                          p_message       OUT VARCHAR2) IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_rounded    NUMBER;
    v_grade      VARCHAR2(2);
  BEGIN
    BEGIN
      SELECT student_id, course_id, score
      INTO   v_student_id, v_course_id, v_old_score
      FROM   enrollments
      WHERE  enrollment_id = p_enrollment_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: ENROLLMENT NOT FOUND (score unchanged)';
        v_scores_rejected := v_scores_rejected + 1;
        log_action(reg_constants_pkg.c_act_score_rejected, NULL, NULL,
                   'Enrollment ' || p_enrollment_id || ' not found');
        RETURN;
    END;

    IF p_score IS NULL
       OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      p_message := 'Rejected: score must be between '
                   || reg_constants_pkg.c_score_min || ' and '
                   || reg_constants_pkg.c_score_max || ' (score unchanged)';
      v_scores_rejected := v_scores_rejected + 1;
      log_action(reg_constants_pkg.c_act_score_rejected, v_student_id, v_course_id,
                 'Enrollment ' || p_enrollment_id || ': invalid score '
                 || NVL(TO_CHAR(p_score), 'NULL'));
      RETURN;
    END IF;

    v_rounded := reg_util_pkg.round_score(p_score);
    v_grade   := reg_util_pkg.letter_grade(v_rounded);

    UPDATE enrollments
    SET    score = v_rounded,
           grade = v_grade
    WHERE  enrollment_id = p_enrollment_id;

    v_scores_saved := v_scores_saved + 1;
    log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
               'Enrollment ' || p_enrollment_id || ': '
               || NVL(TO_CHAR(v_old_score, 'FM990.0'), 'none') || ' -> '
               || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')');
    p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0')
                 || ' (' || v_grade || ')';
  EXCEPTION
    WHEN OTHERS THEN
      v_scores_rejected := v_scores_rejected + 1;
      p_message := 'Rejected: UNEXPECTED ERROR ' || SQLERRM;
  END record_score;

  -- recalculate_gpa: GPA = average of graded scores / divisor, rounded to
  -- 2 decimals, capped at the maximum (R7); only when at least one score
  -- exists. Logs the change (R8), never commits (R9).
  -- Parameters: p_student_id IN; p_old_gpa, p_new_gpa OUT
  PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                             p_old_gpa    OUT NUMBER,
                             p_new_gpa    OUT NUMBER) IS
    v_avg    NUMBER;
    v_graded NUMBER;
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

    SELECT AVG(score), COUNT(score)
    INTO   v_avg, v_graded
    FROM   enrollments
    WHERE  student_id = p_student_id
    AND    score IS NOT NULL;

    IF v_graded = 0 THEN
      p_new_gpa := p_old_gpa;
    ELSE
      p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                         reg_constants_pkg.c_gpa_max);
      UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
      v_gpa_updates := v_gpa_updates + 1;
      log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, NULL,
                 'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'none') || ' -> '
                 || TO_CHAR(p_new_gpa, 'FM0.00'));
    END IF;
  END recalculate_gpa;

  -- ---------- 3.4 SESSION SUMMARY AND RESET ----------
  -- print_session_summary: prints the session counters and the start time.
  -- Does not write to the database.
  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Registrar session summary ---');
    DBMS_OUTPUT.PUT_LINE('Session started : '
                         || TO_CHAR(v_session_start, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected        : ' || v_enroll_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || v_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || v_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || v_gpa_updates);
  END print_session_summary;

  -- reset_session: sets all session counters back to zero.
  PROCEDURE reset_session IS
  BEGIN
    v_enrolled        := 0;
    v_enroll_rejected := 0;
    v_scores_saved    := 0;
    v_scores_rejected := 0;
    v_gpa_updates     := 0;
  END reset_session;

-- ---------- 3.4 INITIALIZATION SECTION: runs once per session, on the first call ----------
BEGIN
  v_session_start := SYSTIMESTAMP;
  SELECT MAX(semester) INTO v_semester FROM courses;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || v_semester);
END registrar_pkg;
/

SHOW ERRORS PACKAGE registrar_pkg
SHOW ERRORS PACKAGE BODY registrar_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG')
ORDER BY object_name, object_type;