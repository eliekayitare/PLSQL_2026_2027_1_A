-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 6 (Project): Guarding the Registrar Data - Triggers
-- Phase 4 : Audit report in report_pkg (10 pts)
-- Script  : 05_report_pkg_audit.sql
-- Author  : Cedrick Rukundo | ID: 27946
-- ============================================================
-- report_pkg of Assignment 5 is created again, with the same four
-- public subprograms and the new procedure audit_report.
-- Nothing in the package changes data or contains COMMIT / ROLLBACK.
-- The test blocks change data on purpose and end with ROLLBACK.
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript, course report and
--           (Assignment 6) the audit report of ENROLLMENT_AUDIT
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report, audit_report
-- Private : (body only) c_nls, fmt_number
-- Uses    : reg_constants_pkg, reg_util_pkg
-- Author  : Cedrick Rukundo | ID: 27946
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS

 -- Tuition of a number of credits (credits * rate). Callable from SQL.
 FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

 -- Tuition of a student: credits of the Active enrollments * rate.
 -- Callable from SQL. It calls tuition_for_credits.
 FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

 -- Prints the transcript of one student
 PROCEDURE student_transcript (p_student_id IN NUMBER);

 -- Prints the report of the courses of a department (all when NULL)
 PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

 -- NEW (Assignment 6): prints the changes recorded in ENROLLMENT_AUDIT
 -- since p_since (default: the start of today), enrollment by enrollment
 PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

 -- PRIVATE constant: decimal point format for TO_CHAR
  c_nls CONSTANT VARCHAR2(40) := 'NLS_NUMERIC_CHARACTERS=''.,''';

 -- ============================================
 -- PRIVATE FUNCTION: fmt_number
 -- Purpose : writes a number without useless zeros
 --           (91 -> '91', 87.5 -> '87.5')
 -- Params  : p_number IN NUMBER
 -- Returns : text, or NULL when p_number is NULL
 -- ============================================
 FUNCTION fmt_number (p_number IN NUMBER) RETURN VARCHAR2 IS
 BEGIN
 IF p_number IS NULL THEN
 RETURN NULL;
 END IF;
 RETURN RTRIM(TO_CHAR(p_number, 'FM990.99', c_nls), '.');
 END fmt_number;

 -- ============================================
 -- FUNCTION: tuition_for_credits
 -- Purpose : tuition for a number of credits
 -- Params  : p_credits IN NUMBER
 -- Returns : p_credits * tuition rate (0 when p_credits is NULL)
 -- Rules   : R10 (the rate is reg_constants_pkg.c_tuition_per_credit)
 -- ============================================
 FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
 BEGIN
 RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
 END tuition_for_credits;

 -- ============================================
 -- FUNCTION: tuition_for_student
 -- Purpose : tuition of a student
 -- Params  : p_student_id IN NUMBER
 -- Returns : tuition of the credits of the student's Active
 --           enrollments (0 when there is none)
 -- Uses    : tuition_for_credits
 -- Rules   : R10
 -- ============================================
 FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
 v_credits NUMBER;
 BEGIN
 SELECT NVL(SUM(c.credits), 0)
 INTO v_credits
 FROM enrollments e
 JOIN courses c ON c.course_id = e.course_id
 WHERE e.student_id = p_student_id
 AND e.status     = reg_constants_pkg.c_enrollment_active;

 RETURN tuition_for_credits(v_credits);
 END tuition_for_student;

 -- ============================================
 -- PROCEDURE: student_transcript
 -- Purpose : prints one line per course of the student (code, name,
 --           credits, score or 'Not graded', grade), then the GPA,
 --           the total credits and the tuition
 -- Params  : p_student_id IN NUMBER
 -- Cursor  : cursor FOR loop over the student's enrollments
 -- Uses    : reg_util_pkg.letter_grade, reg_util_pkg.student_name,
 --           reg_util_pkg.format_rwf, tuition_for_student
 -- Rules   : R6 (grade from the score), R7 (GPA shown), R10
 -- ============================================
 PROCEDURE student_transcript (p_student_id IN NUMBER) IS
 v_found         NUMBER;
 v_gpa           students.gpa%TYPE;
 v_total_credits NUMBER := 0;
 v_score_text    VARCHAR2(20);
 v_grade_text    VARCHAR2(2);
 BEGIN
 SELECT COUNT(*)
 INTO v_found
 FROM students
 WHERE student_id = p_student_id;

 IF v_found = 0 THEN
 DBMS_OUTPUT.PUT_LINE('Transcript: student ' || p_student_id || ' not found');
 RETURN;
 END IF;

 SELECT gpa
 INTO   v_gpa
 FROM   students
 WHERE  student_id = p_student_id;

 DBMS_OUTPUT.PUT_LINE('==================================================');
 DBMS_OUTPUT.PUT_LINE('TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (ID ' || p_student_id || ')');
 DBMS_OUTPUT.PUT_LINE('==================================================');

 FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                         e.score, e.status
 FROM   enrollments e
 JOIN   courses c ON c.course_id = e.course_id
 WHERE  e.student_id = p_student_id
 ORDER BY c.course_code) LOOP

 IF r.score IS NULL THEN
 v_score_text := 'Not graded';
 v_grade_text := '-';
 ELSE
 v_score_text := fmt_number(r.score);
 v_grade_text := reg_util_pkg.letter_grade(r.score);
 END IF;

 DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9) || RPAD(r.course_name, 30)
 || LPAD(r.credits, 2) || ' cr   '
 || RPAD(v_score_text, 11) || v_grade_text);

 IF r.status = reg_constants_pkg.c_enrollment_active THEN
 v_total_credits := v_total_credits + r.credits;
 END IF;
 END LOOP;

 DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
 DBMS_OUTPUT.PUT_LINE('GPA           : '
 || NVL(TO_CHAR(v_gpa, 'FM0.00', c_nls), 'not available'));
 DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_total_credits);
 DBMS_OUTPUT.PUT_LINE('Tuition       : '
 || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
 END student_transcript;

 -- ============================================
 -- PROCEDURE: course_report
 -- Purpose : prints a report of the courses of a department
 -- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all)
 -- Prints  : per course: code and name, instructor, seats left,
 --           number graded, average score, grade distribution
 --           A to F; at the end a total line
 -- Cursors : explicit outer cursor (OPEN, FETCH, CLOSE) over the
 --           courses; inner cursor with the parameter p_course_id
 --           over the enrollments of each course
 -- Uses    : reg_util_pkg.seats_left, reg_util_pkg.letter_grade
 -- Rules   : R3 (seats), R6 (letters calculated from the score)
 -- ============================================
 PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
 -- Outer cursor: the courses of the department (all when NULL)
 CURSOR c_courses IS
 SELECT course_id, course_code, course_name, instructor
 FROM   courses
 WHERE  p_department IS NULL
 OR  department = p_department
 ORDER BY course_code;

 -- Inner cursor with a parameter: the enrollments of one course
 CURSOR c_enrollments (p_course_id enrollments.course_id%TYPE) IS
 SELECT score
 FROM   enrollments
WHERE  course_id = p_course_id;

 v_course c_courses%ROWTYPE;

 -- Figures of the current course
 v_enrolled NUMBER;
 v_graded NUMBER;
 v_sum NUMBER;
 v_count_a NUMBER;
 v_count_b NUMBER;
 v_count_c NUMBER;
 v_count_d NUMBER;
 v_count_f NUMBER;

 -- Totals of the report
 v_total_courses  NUMBER := 0;
 v_total_enrolled NUMBER := 0;
 v_total_graded NUMBER := 0;
 v_total_sum NUMBER := 0;

 v_title VARCHAR2(100);
 BEGIN
 v_title := NVL(p_department, 'All departments');
 DBMS_OUTPUT.PUT_LINE('==================================================');
 DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || v_title);
 DBMS_OUTPUT.PUT_LINE('==================================================');

 OPEN c_courses;
 LOOP
 FETCH c_courses INTO v_course;
 EXIT WHEN c_courses%NOTFOUND;   -- right after the FETCH

 v_enrolled := 0;
 v_graded   := 0;
 v_sum      := 0;
 v_count_a  := 0;
 v_count_b  := 0;
 v_count_c  := 0;
 v_count_d  := 0;
 v_count_f  := 0;

 -- Inner cursor (with parameter) over this course's enrollments
 FOR r IN c_enrollments(v_course.course_id) LOOP
 v_enrolled := v_enrolled + 1;

 IF r.score IS NOT NULL THEN
 v_graded := v_graded + 1;
 v_sum := v_sum + r.score;

 CASE reg_util_pkg.letter_grade(r.score)
WHEN 'B' THEN v_count_b := v_count_b + 1;
 WHEN 'C' THEN v_count_c := v_count_c + 1;
 WHEN 'D' THEN v_count_d := v_count_d + 1;
 ELSE v_count_f := v_count_f + 1;
 END CASE;
 END IF;
 END LOOP;

 DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name);
 DBMS_OUTPUT.PUT_LINE('  Instructor    : ' || v_course.instructor);
 DBMS_OUTPUT.PUT_LINE('  Seats left    : '
 || reg_util_pkg.seats_left(v_course.course_id));
 DBMS_OUTPUT.PUT_LINE('  Graded        : ' || v_graded || ' of ' || v_enrolled
 || ' enrollments');
 IF v_graded > 0 THEN
 DBMS_OUTPUT.PUT_LINE('  Average score : '
 || TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00', c_nls));
 ELSE
 DBMS_OUTPUT.PUT_LINE('  Average score : no graded score yet');
 END IF;
 DBMS_OUTPUT.PUT_LINE('  Grades        : A=' || v_count_a || '  B=' || v_count_b
 || '  C=' || v_count_c || '  D=' || v_count_d
 || '  F=' || v_count_f);
 DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');

 v_total_courses  := v_total_courses + 1;
 v_total_enrolled := v_total_enrolled + v_enrolled;
 v_total_graded   := v_total_graded + v_graded;
 v_total_sum      := v_total_sum + v_sum;
 END LOOP;
 CLOSE c_courses;

 -- Total line
 IF v_total_courses = 0 THEN
 DBMS_OUTPUT.PUT_LINE('No courses found for: ' || v_title);
 ELSE
 DBMS_OUTPUT.PUT_LINE('TOTAL ' || v_title || ': ' || v_total_courses
 || ' course(s), ' || v_total_enrolled || ' enrollments, '
 || v_total_graded || ' graded, average score '
 || CASE WHEN v_total_graded > 0
 THEN TO_CHAR(ROUND(v_total_sum / v_total_graded, 2),
 'FM990.00', c_nls)
 ELSE 'n/a'
 END);
 END IF;
 END course_report;


 -- ============================================
 -- PROCEDURE: audit_report
 -- Purpose : prints the audit trail of the enrollments that changed
 --           since p_since: one header per enrollment (student name
 --           and course code), then one line per change, then the
 --           number of inserts, updates and deletes reported
 -- Params  : p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
 --           (NULL = the whole audit table)
 -- Cursors : explicit outer cursor (OPEN, FETCH, CLOSE) over the
 --           distinct enrollments with audit rows; inner cursor with
 --           the parameter p_enrollment_id, in a cursor FOR loop, over
 --           the audit rows of one enrollment in the order they happened
 -- Uses    : reg_util_pkg.student_name, fmt_number
 -- Rules   : R7 (reads the trail written by trg_enrollments_audit)
 -- ============================================
 PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
 -- Outer cursor: the distinct enrollments that have audit rows
 CURSOR c_enrollments IS
 SELECT DISTINCT a.enrollment_id, a.student_id, a.course_id
 FROM   enrollment_audit a
 WHERE  p_since IS NULL
 OR a.changed_at >= p_since
 ORDER BY a.enrollment_id;

 -- Inner cursor with a parameter: the audit rows of one enrollment
 CURSOR c_changes (p_enrollment_id enrollment_audit.enrollment_id%TYPE) IS
 SELECT audit_id, action, old_status, new_status,
 old_score, new_score, old_grade, new_grade,
 changed_by, changed_at
 FROM enrollment_audit
 WHERE enrollment_id = p_enrollment_id
 AND (p_since IS NULL OR changed_at >= p_since)
 ORDER BY changed_at, audit_id;

 v_enr c_enrollments%ROWTYPE;
 v_course_code  courses.course_code%TYPE;
 v_line VARCHAR2(400);

 v_enrollments NUMBER := 0;
 v_inserts NUMBER := 0;
 v_updates NUMBER := 0;
 v_deletes NUMBER := 0;
 BEGIN
 DBMS_OUTPUT.PUT_LINE('==================================================');
 DBMS_OUTPUT.PUT_LINE('AUDIT REPORT since '
 || NVL(TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'), 'the beginning'));
 DBMS_OUTPUT.PUT_LINE('==================================================');

 OPEN c_enrollments;
 LOOP
 FETCH c_enrollments INTO v_enr;
 EXIT WHEN c_enrollments%NOTFOUND;   -- right after the FETCH

 v_enrollments := v_enrollments + 1;

 -- MAX gives NULL (no error) if the course no longer exists
 SELECT MAX(course_code)
 INTO   v_course_code
 FROM   courses
 WHERE  course_id = v_enr.course_id;

 DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | '
 || reg_util_pkg.student_name(v_enr.student_id) || ' | '
 || NVL(v_course_code, '?'));

 FOR r IN c_changes(v_enr.enrollment_id) LOOP
 -- count the actions with a CASE
 CASE r.action
 WHEN 'I' THEN v_inserts := v_inserts + 1;
 WHEN 'U' THEN v_updates := v_updates + 1;
 WHEN 'D' THEN v_deletes := v_deletes + 1;
 END CASE;

 v_line := '  ' || r.action || ' | ';

 -- the status is shown for I and D, and for an U that changes it
 IF r.action <> 'U'
 OR NVL(r.old_status, '~') <> NVL(r.new_status, '~') THEN
 v_line := v_line || 'status ' || NVL(r.old_status, '-')
 || ' -> ' || NVL(r.new_status, '-') || ' | ';
 END IF;

 v_line := v_line
 || 'score ' || NVL(fmt_number(r.old_score), '-')
 || ' -> '   || NVL(fmt_number(r.new_score), '-')
 || ' | grade ' || NVL(r.old_grade, '-')
 || ' -> '      || NVL(r.new_grade, '-')
 || ' | by ' || r.changed_by
 || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS');

 DBMS_OUTPUT.PUT_LINE(v_line);
 END LOOP;
 END LOOP;
 CLOSE c_enrollments;

 DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
 IF v_enrollments = 0 THEN
 DBMS_OUTPUT.PUT_LINE('No audit rows found.');
 ELSE
 DBMS_OUTPUT.PUT_LINE('Enrollments reported: ' || v_enrollments);
 END IF;
 DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts || ' | Updates: ' || v_updates
 || ' | Deletes: ' || v_deletes);
 END audit_report;

END report_pkg;
/

-- ============================================================
-- Compile check: specification and body VALID, USER_ERRORS empty
-- ============================================================
COLUMN object_name FORMAT A25
COLUMN object_type FORMAT A15
COLUMN status FORMAT A8
COLUMN name FORMAT A25
COLUMN text FORMAT A80

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;

SELECT name, type, line, text
FROM user_errors
WHERE name = 'REPORT_PKG';

-- ============================================================
-- The old procedures still work (Assignment 5 interface is unchanged)
-- ============================================================
SELECT report_pkg.tuition_for_student(1001) AS tuition_1001,
report_pkg.tuition_for_credits(10) AS tuition_10_credits
FROM dual;

-- ============================================================
-- Test 1: audit_report when the audit table is empty
-- ============================================================
BEGIN
report_pkg.audit_report;
END;
/

-- ============================================================
-- Test 2: make 3 kinds of change with plain SQL, then print the report.
-- Enrollment 16 (Henry Moore, CS101) has score 78.5 and grade B: the
-- trigger corrects the grade to C, which is the U line of the example
-- in the assignment.
-- ============================================================
DECLARE
v_id enrollments.enrollment_id%TYPE;
BEGIN
UPDATE enrollments SET score = score WHERE enrollment_id = 16;       -- U

INSERT INTO enrollments (enrollment_id, student_id, course_id)
VALUES (enrollment_seq.NEXTVAL, 1010, 103)
RETURNING enrollment_id INTO v_id;                                   -- I

UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_id;      -- U

 DELETE FROM enrollments WHERE enrollment_id = v_id;                  -- D

report_pkg.audit_report;                  -- default p_since (today)
END;
/

-- ============================================================
-- Test 3: audit_report with p_since in NAMED notation (last hour),
-- then with a time in the future (nothing to report)
-- ============================================================
BEGIN
report_pkg.audit_report(p_since => SYSTIMESTAMP - INTERVAL '1' HOUR);
report_pkg.audit_report(p_since => SYSTIMESTAMP + INTERVAL '1' DAY);
END;
/

-- ============================================================
-- Undo the test changes and prove it
-- ============================================================
ROLLBACK;

SELECT (SELECT COUNT(*) FROM enrollments) AS enrollments,
(SELECT COUNT(*) FROM enrollment_audit) AS audit_rows
FROM dual;
