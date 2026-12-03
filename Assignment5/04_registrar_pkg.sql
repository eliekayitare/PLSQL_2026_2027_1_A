-- phase 3: registrar_pkg
-- Purpose: enrollment, scores and GPA (R1-R9) with session counters
-- Public: enroll_student (2 versions), record_score, recalculate_gpa, print_session_summary, reset_session
-- 3.1 The specification
CREATE OR REPLACE PACKAGE registrar_pkg AS
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2);
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2);
PROCEDURE record_score(p_enrollment_id IN  NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2);
PROCEDURE recalculate_gpa(p_student_id IN  NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER);
PROCEDURE print_session_summary;
PROCEDURE reset_session;
END;
/


-- 3.2 Private routines 
CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
g_enrolled NUMBER := 0;
g_rejected NUMBER := 0;
g_scores_saved NUMBER := 0;
g_scores_rejected NUMBER := 0;
g_gpa_updates NUMBER := 0;
-- log_action (PRIVATE)
-- Purpose: write one row to REGISTRAR_LOG. No COMMIT (R9).
-- Parameters: p_action, p_student_id, p_course_id, p_details, they are all in parameters
-- Rules: R8
PROCEDURE log_action(p_action IN VARCHAR2, p_student_id IN NUMBER, p_course_id IN NUMBER,
p_details IN VARCHAR2) IS
BEGIN
INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, SUBSTR(p_details, 1, 400));
END;
-- can_enroll (PRIVATE)
-- Purpose: 'OK' or the FIRST failing rule, in the required order.
-- Parameters: p_student_id, p_course_id (IN) parameters
-- Rules: R1 (Active), R2 (not twice), R3 (seats), R4 (500-level GPA)
FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
v_status students.status%TYPE;
v_gpa students.gpa%TYPE;
v_code courses.course_code%TYPE;
v_already NUMBER;
v_level NUMBER;
BEGIN
BEGIN
SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
END;
IF v_status IS NULL OR NOT (v_status = reg_constants_pkg.c_status_active) THEN
RETURN 'STUDENT NOT ACTIVE';
END IF;
BEGIN
SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
END;
SELECT COUNT(*) INTO v_already FROM enrollments WHERE student_id = p_student_id AND course_id  = p_course_id
AND status = reg_constants_pkg.c_status_active;
IF v_already > 0 THEN RETURN 'ALREADY ENROLLED';
END IF;
IF NOT (reg_util_pkg.seats_left(p_course_id) > 0) THEN
RETURN 'COURSE FULL';
END IF;
v_level := TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+'));
IF v_level >= reg_constants_pkg.c_level_500_min
AND NOT (NVL(v_gpa, 0) >= reg_constants_pkg.c_gpa_500_min) THEN
RETURN 'GPA TOO LOW';
END IF;
RETURN 'OK';
END;

-- enroll_student, by course code
-- Purpose: find the course_id, then call the ID version.
-- Parameters: p_student_id (IN), p_course_code (IN); p_message (OUT)
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2) IS
v_course_id courses.course_id%TYPE;
BEGIN
BEGIN
SELECT course_id INTO v_course_id FROM courses WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_message := 'Rejected: COURSE NOT FOUND';
g_rejected := g_rejected + 1;
log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, NULL, p_message || ' (code ' || p_course_code || ')');
RETURN;
END;
enroll_student(p_student_id, v_course_id, p_message);
END;
-- TODO stubs: replaced in 3.3 and 3.4
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2) IS
BEGIN
p_message := 'TODO';
END;
PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2) IS
BEGIN
p_message := 'TODO';
END;
PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER) IS
BEGIN
p_old_gpa := NULL;
p_new_gpa := NULL;
END;
PROCEDURE print_session_summary IS
BEGIN
NULL;
END;
PROCEDURE reset_session IS
BEGIN
NULL;
END;
END;
/
SHOW ERRORS PACKAGE BODY registrar_pkg

-- 3.2 and 3.3
CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
-- Session counters (private)
g_enrolled NUMBER := 0;
g_rejected NUMBER := 0;
g_scores_saved NUMBER := 0;
g_scores_rejected NUMBER := 0;
g_gpa_updates NUMBER := 0;
-- Current semester (private). Filled by the initialization section in 3.4.
g_semester VARCHAR2(50);
-- log_action (PRIVATE)
-- Purpose: write one row to REGISTRAR_LOG. No COMMIT (R9).
-- Parameters: p_action, p_student_id, p_course_id, p_details (all are IN parameters)
-- Rules: R8
  PROCEDURE log_action(p_action IN VARCHAR2, p_student_id IN NUMBER, p_course_id IN NUMBER,
p_details IN VARCHAR2) IS
BEGIN
INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,
SUBSTR(p_details, 1, 400));
END;
-- can_enroll (PRIVATE)
-- Purpose: 'OK' or the FIRST failing rule, in the required order.
-- Parameters: p_student_id, p_course_id they are (IN) parameters
-- Rules: R1 (Active), R2 (not twice), R3 (seats), R4 (500-level GPA)
FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id  IN NUMBER) RETURN VARCHAR2 IS
v_status students.status%TYPE;
v_gpa students.gpa%TYPE;
v_code courses.course_code%TYPE;
v_already NUMBER;
v_level NUMBER;
BEGIN
BEGIN
SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
END;
IF v_status IS NULL OR NOT (v_status = reg_constants_pkg.c_status_active) THEN
RETURN 'STUDENT NOT ACTIVE';
END IF;
BEGIN
SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
END;
SELECT COUNT(*) INTO v_already FROM enrollments
WHERE student_id = p_student_id AND course_id = p_course_id AND status = reg_constants_pkg.c_status_active;
IF v_already > 0 THEN
RETURN 'ALREADY ENROLLED';
END IF;
IF NOT (reg_util_pkg.seats_left(p_course_id) > 0) THEN
RETURN 'COURSE FULL';
END IF;
v_level := TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+'));
IF v_level >= reg_constants_pkg.c_level_500_min
AND NOT (NVL(v_gpa, 0) >= reg_constants_pkg.c_gpa_500_min) THEN
RETURN 'GPA TOO LOW';
END IF;
RETURN 'OK';
END;
-- enroll_student, by course ID (the ONLY place with enrollment logic)
-- Purpose: check the rules, insert the enrollment, log, count.
-- Parameters: p_student_id, p_course_id (IN); p_message (OUT)
-- Rules: R1-R4, R8, R9
PROCEDURE enroll_student(p_student_id IN  NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2) IS
v_reason VARCHAR2(30);
v_code courses.course_code%TYPE;
BEGIN
v_reason := can_enroll(p_student_id, p_course_id);
IF v_reason != 'OK' THEN
p_message := 'Rejected: ' || v_reason;
g_rejected := g_rejected + 1;
log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, p_course_id, p_message);
ELSE
-- ADAPT: use the same enrollment_id mechanism as in Assignment 4
-- (sequence, identity column or trigger). MAX+1 is a stand-in.
INSERT INTO enrollments (enrollment_id, student_id, course_id, status)
VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments), p_student_id, p_course_id,
reg_constants_pkg.c_status_active);
SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
|| ' in ' || v_code || ' (' || g_semester || ')';
g_enrolled := g_enrolled + 1;
log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id, p_message);
END IF;
END;
-- enroll_student, by course code
-- Purpose: find the course_id, then call the ID version.
-- Parameters: p_student_id, p_course_code (IN); p_message (OUT)
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2) IS
v_course_id courses.course_id%TYPE;
BEGIN
BEGIN
SELECT course_id INTO v_course_id FROM courses WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_message := 'Rejected: COURSE NOT FOUND';
g_rejected := g_rejected + 1;
log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, NULL, p_message || ' (code ' || p_course_code || ')');
RETURN;
END;
enroll_student(p_student_id, v_course_id, p_message);
END;
-- record_score
-- Purpose: validate, round to 0.5 and store a score with its letter grade.
-- Parameters: p_enrollment_id, p_score (IN); p_message (OUT)
-- Rules: R5 (range and rounding), R6 (grade), R8 (log), R9
PROCEDURE record_score(p_enrollment_id IN  NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2) IS
v_student_id enrollments.student_id%TYPE;
v_course_id enrollments.course_id%TYPE;
v_old_score NUMBER;
v_rounded NUMBER;
v_grade VARCHAR2(2);
BEGIN
BEGIN
SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score FROM enrollments
WHERE enrollment_id = p_enrollment_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_message := 'Rejected: ENROLLMENT NOT FOUND';
g_scores_rejected := g_scores_rejected + 1;
log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL,
p_message || ' (enrollment ' || p_enrollment_id || ')');
RETURN;
END;
IF p_score IS NULL OR NOT (p_score BETWEEN reg_constants_pkg.c_score_min
AND reg_constants_pkg.c_score_max) THEN
p_message := 'Rejected: score must be between ' || reg_constants_pkg.c_score_min || ' and '
|| reg_constants_pkg.c_score_max;
g_scores_rejected := g_scores_rejected + 1;
log_action(reg_constants_pkg.c_log_score_rejected, v_student_id, v_course_id,
p_message || ' (got ' || NVL(TO_CHAR(p_score), 'NULL')
|| ', enrollment ' || p_enrollment_id || ')');
 RETURN;
END IF;
v_rounded := reg_util_pkg.round_score(p_score);
v_grade := reg_util_pkg.letter_grade(v_rounded);
UPDATE enrollments
SET score = v_rounded, grade = v_grade WHERE enrollment_id = p_enrollment_id;
p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';
g_scores_saved := g_scores_saved + 1;
log_action(reg_constants_pkg.c_log_score, v_student_id, v_course_id, 'Enrollment ' || p_enrollment_id || ': '
|| NVL(TO_CHAR(v_old_score), 'none') || ' to ' || v_rounded || ' (' || v_grade || ')');
END;
-- recalculate_gpa
-- Purpose: GPA = average of graded scores / 25, 2 decimals, never above 4.00.
-- Parameters: p_student_id (IN); p_old_gpa, p_new_gpa (OUT)
-- Rules: R7 (only when at least one course is graded), R8, R9
PROCEDURE recalculate_gpa(p_student_id IN  NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER) IS
v_avg NUMBER;
v_graded NUMBER;
BEGIN
BEGIN
SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_old_gpa := NULL;
p_new_gpa := NULL;
RETURN;
END;
SELECT AVG(score), COUNT(score) INTO v_avg, v_graded FROM enrollments
WHERE student_id = p_student_id AND score IS NOT NULL;
 IF v_graded = 0 THEN
p_new_gpa := p_old_gpa;
ELSE
p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2), reg_constants_pkg.c_gpa_max);
UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
g_gpa_updates := g_gpa_updates + 1;
log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, NULL,'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'none')
|| ' to ' || TO_CHAR(p_new_gpa, 'FM0.00'));
END IF;
END;
-- TODO stubs: replaced in 3.4
PROCEDURE print_session_summary IS
BEGIN
NULL;
END;
PROCEDURE reset_session IS
BEGIN
NULL;
END;
END;
/
SHOW ERRORS PACKAGE BODY registrar_pkg


-- 3.2 + 3.3 + 3.4 registrar_pkg body (no less-than signs used anywhere)
CREATE OR REPLACE PACKAGE BODY registrar_pkg AS
-- Session counters (private)
g_enrolled NUMBER := 0;
g_rejected NUMBER := 0;
g_scores_saved NUMBER := 0;
g_scores_rejected NUMBER := 0;
g_gpa_updates NUMBER := 0;
-- Current semester and session start time (private).
-- Both are filled by the initialization section at the end of the body.
g_semester VARCHAR2(50);
g_session_start TIMESTAMP;
-- log_action (PRIVATE)
-- Purpose: write one row to REGISTRAR_LOG. No COMMIT (R9).
-- Parameters: p_action, p_student_id, p_course_id, p_details (all IN)
-- Rules: R8
PROCEDURE log_action(p_action IN VARCHAR2, p_student_id IN NUMBER, p_course_id IN NUMBER,
p_details IN VARCHAR2) IS
BEGIN
INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, SUBSTR(p_details, 1, 400));
END;
-- can_enroll (PRIVATE)
-- Purpose: 'OK' or the FIRST failing rule, in the required order.
-- Parameters: p_student_id, p_course_id (IN)
-- Rules: R1 (Active), R2 (not twice), R3 (seats), R4 (500-level GPA)
FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
v_status students.status%TYPE;
v_gpa students.gpa%TYPE;
v_code courses.course_code%TYPE;
v_already NUMBER;
v_level NUMBER;
BEGIN
BEGIN
SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN 'STUDENT NOT FOUND';
END;
IF v_status IS NULL
OR NOT (v_status = reg_constants_pkg.c_status_active) THEN
RETURN 'STUDENT NOT ACTIVE';
END IF;
BEGIN
SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
END;
SELECT COUNT(*) INTO v_already FROM enrollments WHERE student_id = p_student_id
AND course_id  = p_course_id AND status = reg_constants_pkg.c_status_active;
IF v_already > 0 THEN
RETURN 'ALREADY ENROLLED';
END IF;
IF NOT (reg_util_pkg.seats_left(p_course_id) > 0) THEN
RETURN 'COURSE FULL';
END IF;
v_level := TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+'));
IF v_level >= reg_constants_pkg.c_level_500_min
AND NOT (NVL(v_gpa, 0) >= reg_constants_pkg.c_gpa_500_min) THEN
RETURN 'GPA TOO LOW';
END IF;
RETURN 'OK';
END;
-- enroll_student, by course ID (the ONLY place with enrollment logic)
-- Purpose: check the rules, insert the enrollment, log, count.
-- Parameters: p_student_id (IN), p_course_id (IN); p_message (OUT)
-- Rules: R1-R4, R8, R9
PROCEDURE enroll_student(p_student_id IN  NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2) IS
v_reason VARCHAR2(30);
v_code courses.course_code%TYPE;
BEGIN
v_reason := can_enroll(p_student_id, p_course_id);
IF v_reason != 'OK' THEN
p_message  := 'Rejected: ' || v_reason;
g_rejected := g_rejected + 1;
log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, p_course_id, p_message);
ELSE
-- ADAPT: use the same enrollment_id mechanism as in Assignment 4
INSERT INTO enrollments (enrollment_id, student_id, course_id, status)
VALUES ((SELECT NVL(MAX(enrollment_id), 0) + 1 FROM enrollments), p_student_id, p_course_id,
reg_constants_pkg.c_status_active);
SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
p_message  := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
|| ' in ' || v_code || ' (' || g_semester || ')';
g_enrolled := g_enrolled + 1;
log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id, p_message);
END IF;
END;
-- enroll_student, by course code
-- Purpose: find the course_id, then call the ID version.
-- Parameters: p_student_id (IN), p_course_code (IN); p_message (OUT)
PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2) IS
v_course_id courses.course_id%TYPE;
BEGIN
BEGIN
SELECT course_id INTO v_course_id FROM courses WHERE UPPER(course_code) = UPPER(TRIM(p_course_code));
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_message := 'Rejected: COURSE NOT FOUND';
g_rejected := g_rejected + 1;
log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, NULL,
p_message || ' (code ' || p_course_code || ')');
RETURN;
END;
enroll_student(p_student_id, v_course_id, p_message);
END;
-- record_score
-- Purpose: validate, round to 0.5 and store a score with its letter grade.
-- Parameters: p_enrollment_id (IN), p_score (IN); p_message (OUT)
-- Rules: R5 (range and rounding), R6 (grade), R8 (log), R9
PROCEDURE record_score(p_enrollment_id IN  NUMBER, p_score IN NUMBER,
p_message OUT VARCHAR2) IS
v_student_id enrollments.student_id%TYPE;
v_course_id enrollments.course_id%TYPE;
v_old_score NUMBER;
v_rounded NUMBER;
v_grade VARCHAR2(2);
BEGIN
BEGIN
SELECT student_id, course_id, score INTO v_student_id, v_course_id, v_old_score
FROM enrollments WHERE enrollment_id = p_enrollment_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_message := 'Rejected: ENROLLMENT NOT FOUND';
g_scores_rejected := g_scores_rejected + 1;
log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL,
p_message || ' (enrollment ' || p_enrollment_id || ')');
RETURN;
END;
IF p_score IS NULL OR NOT (p_score BETWEEN reg_constants_pkg.c_score_min
AND reg_constants_pkg.c_score_max) THEN
p_message := 'Rejected: score must be between ' || reg_constants_pkg.c_score_min || ' and '
|| reg_constants_pkg.c_score_max;
g_scores_rejected := g_scores_rejected + 1;
log_action(reg_constants_pkg.c_log_score_rejected, v_student_id, v_course_id, p_message
|| ' (got ' || NVL(TO_CHAR(p_score), 'NULL') || ', enrollment ' || p_enrollment_id || ')');
RETURN;
END IF;
v_rounded := reg_util_pkg.round_score(p_score);
v_grade := reg_util_pkg.letter_grade(v_rounded);
UPDATE enrollments SET score = v_rounded, grade = v_grade WHERE enrollment_id = p_enrollment_id;
p_message := 'Score saved: ' || TO_CHAR(v_rounded, 'FM990.0') || ' (' || v_grade || ')';
g_scores_saved := g_scores_saved + 1;
log_action(reg_constants_pkg.c_log_score, v_student_id, v_course_id, 'Enrollment ' || p_enrollment_id || ': '
|| NVL(TO_CHAR(v_old_score), 'none') || ' to ' || v_rounded || ' (' || v_grade || ')');
END;
-- recalculate_gpa
-- Purpose: GPA = average of graded scores / 25, 2 decimals, never above 4.00.
-- Parameters: p_student_id (IN), p_old_gpa (OUT), p_new_gpa (OUT)
-- Rules: R7 (only when at least one course is graded), R8, R9
PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER) IS
v_avg NUMBER;
v_graded NUMBER;
BEGIN
BEGIN
SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
p_old_gpa := NULL;
p_new_gpa := NULL;
RETURN;
END;
SELECT AVG(score), COUNT(score) INTO v_avg, v_graded FROM enrollments
WHERE student_id = p_student_id AND score IS NOT NULL;
IF v_graded = 0 THEN
p_new_gpa := p_old_gpa;
ELSE
p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2), reg_constants_pkg.c_gpa_max);
UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
g_gpa_updates := g_gpa_updates + 1;
log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, NULL, 'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'none')
|| ' to ' || TO_CHAR(p_new_gpa, 'FM0.00'));
END IF;
END;
-- print_session_summary
-- Purpose: print the session counters and the session start time.
-- Writes nothing to the database.
PROCEDURE print_session_summary IS
BEGIN
DBMS_OUTPUT.PUT_LINE('Registrar session summary');
DBMS_OUTPUT.PUT_LINE('Session started: '|| TO_CHAR(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
DBMS_OUTPUT.PUT_LINE('Enrolled:' || g_enrolled);
DBMS_OUTPUT.PUT_LINE('Rejected:' || g_rejected);
DBMS_OUTPUT.PUT_LINE('Scores saved:' || g_scores_saved);
DBMS_OUTPUT.PUT_LINE('Scores rejected:' || g_scores_rejected);
DBMS_OUTPUT.PUT_LINE('GPA updates:' || g_gpa_updates);
END;
-- reset_session
-- Purpose: set all five counters back to zero.
PROCEDURE reset_session IS
BEGIN
g_enrolled := 0;
g_rejected := 0;
g_scores_saved := 0;
g_scores_rejected := 0;
g_gpa_updates := 0;
END;
-- Initialization section: runs ONCE per session, the first time anything
-- in registrar_pkg is used.
BEGIN
g_session_start := SYSTIMESTAMP;
SELECT MAX(semester) INTO g_semester FROM courses;
DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_semester);
END;
/
SHOW ERRORS PACKAGE BODY registrar_pkg
