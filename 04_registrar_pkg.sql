-- =====================================================================
-- INSY 8311 - Assignment 5 : Registrar Module 2.0 (Packages)
-- Script  : 04_registrar_pkg.sql   (Phase 3)
-- Author  : Umubyeyi Alida | ID: 26459
-- =====================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action, student_average,
--           session counters, session start time, current semester
-- Uses    : reg_constants_pkg, reg_util_pkg
-- Author  : Umubyeyi Alida | ID: 26459
-- ===========================================
CREATE OR REPLACE PACKAGE registrar_pkg
IS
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

CREATE OR REPLACE PACKAGE BODY registrar_pkg
IS
   -- ---------------------------------------------------------------
   -- Private session state (one copy per database session)
   -- ---------------------------------------------------------------
   g_enrolled         PLS_INTEGER := 0;
   g_rejected         PLS_INTEGER := 0;
   g_scores_saved     PLS_INTEGER := 0;
   g_scores_rejected  PLS_INTEGER := 0;
   g_gpa_updates      PLS_INTEGER := 0;
   g_session_start    TIMESTAMP;
   g_semester         courses.semester%TYPE;

   -- -------------------------------------------
   -- log_action  (PRIVATE)
   -- Purpose : writes one row to REGISTRAR_LOG
   -- Params  : p_action IN, p_student_id IN,
   --           p_course_id IN DEFAULT NULL, p_details IN DEFAULT NULL
   -- Rules   : R8, R9
   -- -------------------------------------------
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

   -- -------------------------------------------
   -- can_enroll  (PRIVATE)
   -- Purpose : 'OK' or the first failing rule, in this order:
   --           STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
   --           ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
   -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
   -- Returns : VARCHAR2
   -- Rules   : R1, R2, R3 (reg_util_pkg.seats_left), R4
   -- -------------------------------------------
   FUNCTION can_enroll (p_student_id IN NUMBER,
                        p_course_id  IN NUMBER) RETURN VARCHAR2
   IS
      v_status  students.status%TYPE;
      v_gpa     students.gpa%TYPE;
      v_code    courses.course_code%TYPE;
      v_count   NUMBER;
   BEGIN
      BEGIN
         SELECT status, gpa INTO v_status, v_gpa
         FROM   students
         WHERE  student_id = p_student_id;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
      END;

      IF NVL(v_status, '?') != reg_constants_pkg.c_status_active THEN
         RETURN 'STUDENT NOT ACTIVE';
      END IF;

      BEGIN
         SELECT course_code INTO v_code
         FROM   courses
         WHERE  course_id = p_course_id;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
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

      IF REGEXP_SUBSTR(v_code, '[0-9]') = reg_constants_pkg.c_advanced_level_digit
         AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_advanced THEN
         RETURN 'GPA TOO LOW';
      END IF;

      RETURN 'OK';
   END can_enroll;

   -- -------------------------------------------
   -- student_average  (PRIVATE)
   -- Purpose : average of a student's graded scores
   -- Params  : p_student_id IN NUMBER
   -- Returns : NUMBER (2 dp) or NULL if nothing is graded
   -- Rules   : R7
   -- -------------------------------------------
   FUNCTION student_average (p_student_id IN NUMBER) RETURN NUMBER
   IS
      v_avg NUMBER;
   BEGIN
      SELECT ROUND(AVG(score), reg_constants_pkg.c_avg_decimals)
      INTO   v_avg
      FROM   enrollments
      WHERE  student_id = p_student_id
      AND    score IS NOT NULL;
      RETURN v_avg;
   END student_average;

   -- -------------------------------------------
   -- enroll_student (version 1: by course ID)
   -- Purpose : enrolls if can_enroll = 'OK', else rejects; always logs
   -- Params  : p_student_id IN, p_course_id IN, p_message OUT
   -- Rules   : R1-R4 (can_enroll), R8, R9
   -- -------------------------------------------
   PROCEDURE enroll_student (p_student_id IN  NUMBER,
                             p_course_id  IN  NUMBER,
                             p_message    OUT VARCHAR2)
   IS
      v_check  VARCHAR2(30);
      v_code   courses.course_code%TYPE;
   BEGIN
      v_check := can_enroll(p_student_id, p_course_id);

      IF v_check = 'OK' THEN
         SELECT course_code INTO v_code
         FROM   courses
         WHERE  course_id = p_course_id;

         INSERT INTO enrollments
                (enrollment_id, student_id, course_id, enrollment_date,
                 grade, score, status)
         VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, TRUNC(SYSDATE),
                 NULL, NULL, reg_constants_pkg.c_enrollment_active);

         p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                      || ' in ' || v_code || ' (' || g_semester || ')';
         log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id, p_message);
         g_enrolled := g_enrolled + 1;
      ELSE
         p_message := 'Rejected: ' || v_check;
         log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id,
                    p_course_id, v_check);
         g_rejected := g_rejected + 1;
      END IF;
   EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
         p_message := 'Rejected: ALREADY ENROLLED';
         log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id,
                    p_course_id, 'ALREADY ENROLLED');
         g_rejected := g_rejected + 1;
   END enroll_student;

   -- -------------------------------------------
   -- enroll_student (version 2: by course code)
   -- Purpose : finds the course_id for the code, then calls version 1
   --           (the enrollment logic exists only once)
   -- Params  : p_student_id IN, p_course_code IN, p_message OUT
   -- Rules   : R1-R4, R8, R9 (through version 1)
   -- -------------------------------------------
   PROCEDURE enroll_student (p_student_id  IN  NUMBER,
                             p_course_code IN  VARCHAR2,
                             p_message     OUT VARCHAR2)
   IS
      v_course_id courses.course_id%TYPE;
   BEGIN
      SELECT course_id INTO v_course_id
      FROM   courses
      WHERE  course_code = UPPER(TRIM(p_course_code));

      enroll_student(p_student_id, v_course_id, p_message);
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         p_message := 'Rejected: COURSE NOT FOUND';
         log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, NULL,
                    'COURSE NOT FOUND (code ' || p_course_code || ')');
         g_rejected := g_rejected + 1;
   END enroll_student;

   -- -------------------------------------------
   -- record_score
   -- Purpose : validates, rounds and saves a score and its grade
   -- Params  : p_enrollment_id IN, p_score IN, p_message OUT
   -- Rules   : R5, R6, R8, R9
   -- -------------------------------------------
   PROCEDURE record_score (p_enrollment_id IN  NUMBER,
                           p_score         IN  NUMBER,
                           p_message       OUT VARCHAR2)
   IS
      v_score       NUMBER;
      v_grade       enrollments.grade%TYPE;
      v_old_score   enrollments.score%TYPE;
      v_student_id  enrollments.student_id%TYPE;
      v_course_id   enrollments.course_id%TYPE;
   BEGIN
      -- MAX() never raises NO_DATA_FOUND; a missing ID is caught by
      -- SQL%ROWCOUNT after the UPDATE
      SELECT MAX(student_id), MAX(course_id), MAX(score)
      INTO   v_student_id, v_course_id, v_old_score
      FROM   enrollments
      WHERE  enrollment_id = p_enrollment_id;

      IF p_score IS NULL
         OR p_score < reg_constants_pkg.c_score_min
         OR p_score > reg_constants_pkg.c_score_max THEN
         p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL')
                      || ' is outside ' || reg_constants_pkg.c_score_min || '-'
                      || reg_constants_pkg.c_score_max || ', score unchanged';
         log_action(reg_constants_pkg.c_log_score_rejected, v_student_id, v_course_id,
                    'Enrollment ' || p_enrollment_id || ': score '
                    || NVL(TO_CHAR(p_score), 'NULL') || ' out of range');
         g_scores_rejected := g_scores_rejected + 1;
         RETURN;
      END IF;

      v_score := reg_util_pkg.round_score(p_score);
      v_grade := reg_util_pkg.letter_grade(v_score);

      UPDATE enrollments
      SET    score = v_score,
             grade = v_grade
      WHERE  enrollment_id = p_enrollment_id;

      IF SQL%ROWCOUNT = 0 THEN
         p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';
         log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL,
                    'Enrollment ' || p_enrollment_id || ' not found');
         g_scores_rejected := g_scores_rejected + 1;
      ELSE
         p_message := 'Score saved: ' || TO_CHAR(v_score) || ' (' || v_grade || ')';
         log_action(reg_constants_pkg.c_log_score, v_student_id, v_course_id,
                    'Enrollment ' || p_enrollment_id || ': old score '
                    || NVL(TO_CHAR(v_old_score), 'NULL') || ' -> new score '
                    || TO_CHAR(v_score) || ' (' || v_grade || ')');
         g_scores_saved := g_scores_saved + 1;
      END IF;
   END record_score;

   -- -------------------------------------------
   -- recalculate_gpa
   -- Purpose : applies R7; updates and logs only when the GPA changes
   -- Params  : p_student_id IN, p_old_gpa OUT, p_new_gpa OUT
   --           nothing graded -> both OUT = current GPA
   --           unknown student -> both OUT = NULL
   -- Rules   : R7, R8, R9
   -- -------------------------------------------
   PROCEDURE recalculate_gpa (p_student_id IN  NUMBER,
                              p_old_gpa    OUT NUMBER,
                              p_new_gpa    OUT NUMBER)
   IS
      v_avg NUMBER;
   BEGIN
      SELECT gpa INTO p_old_gpa
      FROM   students
      WHERE  student_id = p_student_id;

      v_avg := student_average(p_student_id);

      IF v_avg IS NULL THEN
         p_new_gpa := p_old_gpa;
         RETURN;
      END IF;

      p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor,
                               reg_constants_pkg.c_gpa_decimals),
                         reg_constants_pkg.c_gpa_max);

      IF p_old_gpa IS NULL OR p_new_gpa != p_old_gpa THEN
         UPDATE students
         SET    gpa = p_new_gpa
         WHERE  student_id = p_student_id;

         log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, NULL,
                    'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL')
                    || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));
         g_gpa_updates := g_gpa_updates + 1;
      END IF;
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         p_old_gpa := NULL;
         p_new_gpa := NULL;
   END recalculate_gpa;

   -- -------------------------------------------
   -- print_session_summary
   -- Purpose : prints the session counters and the session start time
   -- Params  : none
   -- Rules   : - (reads package state only, writes nothing)
   -- -------------------------------------------
   PROCEDURE print_session_summary
   IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE('--- registrar_pkg session summary ---');
      DBMS_OUTPUT.PUT_LINE('Session started : '
                           || TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
      DBMS_OUTPUT.PUT_LINE('Enrolled ' || g_enrolled
         || ', Rejected '        || g_rejected
         || ', Scores saved '    || g_scores_saved
         || ', Scores rejected ' || g_scores_rejected
         || ', GPA updates '     || g_gpa_updates);
   END print_session_summary;

   -- -------------------------------------------
   -- reset_session
   -- Purpose : sets all session counters back to zero
   -- Params  : none
   -- Rules   : -
   -- -------------------------------------------
   PROCEDURE reset_session
   IS
   BEGIN
      g_enrolled        := 0;
      g_rejected        := 0;
      g_scores_saved    := 0;
      g_scores_rejected := 0;
      g_gpa_updates     := 0;
   END reset_session;

-- ---------------------------------------------------------------
-- Initialization section: runs ONCE per session, the first time
-- anything in the package is referenced.
-- ---------------------------------------------------------------
BEGIN
   g_session_start := SYSTIMESTAMP;

   SELECT MAX(semester) INTO g_semester FROM courses;   -- MAX: no NO_DATA_FOUND

   DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || NVL(g_semester, 'unknown semester'));
END registrar_pkg;
/

-- Compilation check
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REGISTRAR_PKG'
ORDER  BY object_type;

SHOW ERRORS PACKAGE BODY registrar_pkg

-- ---------------------------------------------------------------------
-- Observation for README question 2: call the package twice in this
-- session. The 'loaded for' line appears only on the first call.
-- Then open a NEW connection/worksheet and run the block again: it
-- appears again there, because every session has its own state.
-- ---------------------------------------------------------------------
BEGIN
   DBMS_OUTPUT.PUT_LINE('First call in this session:');
   registrar_pkg.print_session_summary;
END;
/
BEGIN
   DBMS_OUTPUT.PUT_LINE('Second call in this session:');
   registrar_pkg.print_session_summary;
END;
/
