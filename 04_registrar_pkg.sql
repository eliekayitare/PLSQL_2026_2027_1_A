-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg IS
  PROCEDURE enroll_student(p_student_id IN  NUMBER,
                           p_course_id  IN  NUMBER,
                           p_message    OUT VARCHAR2);
  PROCEDURE enroll_student(p_student_id IN  NUMBER,
                           p_course_code IN VARCHAR2,
                           p_message    OUT VARCHAR2);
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

  g_enrolled        PLS_INTEGER := 0;
  g_rejected        PLS_INTEGER := 0;
  g_scores_saved    PLS_INTEGER := 0;
  g_scores_rejected PLS_INTEGER := 0;
  g_gpa_updates     PLS_INTEGER := 0;
  g_session_start   TIMESTAMP;
  g_semester        VARCHAR2(30);

  FUNCTION can_enroll(p_student_id NUMBER, p_course_id NUMBER) RETURN VARCHAR2 IS
    v_status VARCHAR2(20); v_gpa NUMBER; v_level NUMBER;
    v_cnt PLS_INTEGER; v_seats NUMBER;
  BEGIN
    BEGIN
      SELECT status, NVL(gpa,0) INTO v_status, v_gpa
        FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status <> reg_constants_pkg.c_status_active THEN
      RETURN 'STUDENT NOT ACTIVE';
    END IF;

    BEGIN
      SELECT NVL(max_students,0) INTO v_seats FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_cnt FROM enrollments
     WHERE student_id = p_student_id AND course_id = p_course_id
       AND status = reg_constants_pkg.c_status_active;
    IF v_cnt > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;

    IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN RETURN 'COURSE FULL'; END IF;

    SELECT TO_NUMBER(SUBSTR(course_code,3,1)) INTO v_level
      FROM courses WHERE course_id = p_course_id;
    IF v_level >= 5 AND v_gpa < reg_constants_pkg.c_gpa_500_min THEN
      RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
  END can_enroll;

  PROCEDURE log_action(p_action VARCHAR2, p_student_id NUMBER,
                       p_course_id NUMBER, p_details VARCHAR2) IS
  BEGIN
    INSERT INTO registrar_log(log_id, action, student_id, course_id, details)
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
  END log_action;

  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER,
                           p_message OUT VARCHAR2) IS
    v_reason VARCHAR2(40); v_code VARCHAR2(20); v_name VARCHAR2(200);
  BEGIN
    v_reason := can_enroll(p_student_id, p_course_id);
    IF v_reason <> 'OK' THEN
      g_rejected := g_rejected + 1;
      log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, p_course_id, v_reason);
      p_message := 'Rejected: ' || v_reason;
      RETURN;
    END IF;

    INSERT INTO enrollments(enrollment_id, student_id, course_id, score, grade, status)
    VALUES ((SELECT NVL(MAX(enrollment_id),0)+1 FROM enrollments),
            p_student_id, p_course_id, NULL, NULL, reg_constants_pkg.c_status_active);

    g_enrolled := g_enrolled + 1;
    SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
    v_name := reg_util_pkg.student_name(p_student_id);
    log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id,
               'Enrolled ' || v_name || ' in ' || v_code);
    p_message := 'Enrolled: ' || v_name || ' in ' || v_code || ' (' || g_semester || ')';
  END enroll_student;

  PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2,
                           p_message OUT VARCHAR2) IS
    v_id NUMBER;
  BEGIN
    BEGIN
      SELECT course_id INTO v_id FROM courses
       WHERE UPPER(course_code) = UPPER(p_course_code);
    EXCEPTION WHEN NO_DATA_FOUND THEN
      g_rejected := g_rejected + 1;
      log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, NULL, 'COURSE NOT FOUND');
      p_message := 'Rejected: COURSE NOT FOUND';
      RETURN;
    END;
    enroll_student(p_student_id, v_id, p_message);
  END enroll_student;

  PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER,
                         p_message OUT VARCHAR2) IS
    v_student_id NUMBER; v_course_id NUMBER; v_old_score NUMBER; v_new NUMBER;
  BEGIN
    BEGIN
      SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score
        FROM enrollments WHERE enrollment_id = p_enrollment_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      g_scores_rejected := g_scores_rejected + 1;
      log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL, 'ENROLLMENT NOT FOUND');
      p_message := 'Rejected: ENROLLMENT NOT FOUND';
      RETURN;
    END;

    IF p_score IS NULL OR p_score < reg_constants_pkg.c_score_min
       OR p_score > reg_constants_pkg.c_score_max THEN
      g_scores_rejected := g_scores_rejected + 1;
      log_action(reg_constants_pkg.c_log_score_rejected, v_student_id, v_course_id, 'SCORE OUT OF RANGE');
      p_message := 'Rejected: SCORE OUT OF RANGE';
      RETURN;
    END IF;

    v_new := reg_util_pkg.round_score(p_score);
    UPDATE enrollments SET score = v_new, grade = reg_util_pkg.letter_grade(v_new)
     WHERE enrollment_id = p_enrollment_id;
    g_scores_saved := g_scores_saved + 1;
    log_action(reg_constants_pkg.c_log_score, v_student_id, v_course_id, 'Score ' || v_new);
    p_message := 'Score saved: ' || v_new || ' (' || reg_util_pkg.letter_grade(v_new) || ')';
  END record_score;

  PROCEDURE recalculate_gpa(p_student_id IN NUMBER,
                            p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER) IS
    v_avg NUMBER; v_cnt PLS_INTEGER;
  BEGIN
    BEGIN
      SELECT NVL(gpa,0) INTO p_old_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      p_old_gpa := NULL; p_new_gpa := NULL; RETURN;
    END;

    SELECT COUNT(*), AVG(score) INTO v_cnt, v_avg
      FROM enrollments WHERE student_id = p_student_id AND score IS NOT NULL;
    IF v_cnt = 0 THEN p_new_gpa := p_old_gpa; RETURN; END IF;

    p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                       reg_constants_pkg.c_gpa_max);
    UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
    g_gpa_updates := g_gpa_updates + 1;
    log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, NULL,
               'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
  END recalculate_gpa;

  PROCEDURE print_session_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- session summary (started ' ||
                         TO_CHAR(g_session_start,'YYYY-MM-DD HH24:MI:SS') || ') ---');
    DBMS_OUTPUT.PUT_LINE('Enrolled         : ' || g_enrolled);
    DBMS_OUTPUT.PUT_LINE('Rejected         : ' || g_rejected);
    DBMS_OUTPUT.PUT_LINE('Scores saved     : ' || g_scores_saved);
    DBMS_OUTPUT.PUT_LINE('Scores rejected  : ' || g_scores_rejected);
    DBMS_OUTPUT.PUT_LINE('GPA updates      : ' || g_gpa_updates);
  END print_session_summary;

  PROCEDURE reset_session IS
  BEGIN
    g_enrolled := 0; g_rejected := 0;
    g_scores_saved := 0; g_scores_rejected := 0; g_gpa_updates := 0;
  END reset_session;

BEGIN
  g_session_start := SYSTIMESTAMP;
  BEGIN
    SELECT MAX(semester) INTO g_semester FROM courses;
  EXCEPTION WHEN OTHERS THEN g_semester := 'UNKNOWN';
  END;
  DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END registrar_pkg;
/