

phase 0

SET SERVEROUTPUT ON; 
SET PAGESIZE 100; 
SET LINESIZE 200; 
COLUMN column_name         FORMAT A12 
COLUMN data_type           FORMAT A10 
COLUMN data_default        FORMAT A10 
COLUMN constraint_name     FORMAT A26 
COLUMN search_condition_vc FORMAT A90 
COLUMN course_name         FORMAT A28 
COLUMN student_name        FORMAT A20 
 
-- ------------------------------------------------------------ 
-- 0.1 The log table and its sequence 
-- The DROP block lets the script be run again on the same 
-- database (ORA-00942 / ORA-02289 = object does not exist yet). -- -- BEGIN 
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE'; 
EXCEPTION 
    WHEN OTHERS THEN 
        IF SQLCODE != -942 THEN 
            RAISE; 
        END IF; 
END; 
/ 
 
BEGIN 
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq'; 
EXCEPTION 
    WHEN OTHERS THEN 
        IF SQLCODE != -2289 THEN 
            RAISE; 
        END IF; 
END; 
/ 
 
CREATE TABLE registrar_log ( 
    log_id      NUMBER        CONSTRAINT registrar_log_pk PRIMARY KEY,     action      VARCHAR2(30)  NOT NULL 
                CONSTRAINT registrar_log_action_chk 
                CHECK (action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 
                                  'SCORE_REJECTED', 'GPA_UPDATE')),     student_id  NUMBER,     course_id   NUMBER,     details     VARCHAR2(400), 
    logged_by   VARCHAR2(30)  DEFAULT USER,     logged_at   DATE          DEFAULT SYSDATE 
); 
 
CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1;  
-- Show the structure that was created 
SELECT column_name, data_type, data_length, nullable, data_default 
FROM   user_tab_columns 
WHERE  table_name = 'REGISTRAR_LOG' 
ORDER  BY column_id; 
 
SELECT constraint_name, constraint_type, search_condition_vc 
FROM   user_constraints 
WHERE  table_name = 'REGISTRAR_LOG'; 
 
-- ------------------------------------------------------------ 
-- 0.2 (a) Capacity overview 
-- LEFT JOIN with the status filter in the ON clause keeps the 
-- courses that have no Active enrollments. 
-- ------------------------------------------------------------ 
SELECT c.course_code,        c.course_name, 
       c.max_students, 
       COUNT(e.enrollment_id)                                   AS active_enrollments, 
       c.max_students - COUNT(e.enrollment_id)                  AS seats_left,        ROUND(COUNT(e.enrollment_id) * 100 / c.max_students, 1)  AS fill_rate_pct FROM   courses c 
LEFT JOIN enrollments e 
       ON  e.course_id = c.course_id 
       AND e.status    = 'Active' 
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students 
ORDER  BY fill_rate_pct DESC, c.course_code; 
 
-- ------------------------------------------------------------ 
-- 0.2 (b) GPA check 
-- R7: GPA = average graded score / 25, 2 decimals, max 4.00. 
-- Only students with at least one graded course are compared. 
-- ------------------------------------------------------------ 
SELECT s.student_id, 
       s.first_name || ' ' || s.last_name  AS student_name, 
       s.gpa                               AS stored_gpa, 
       g.r7_gpa, 
       ROUND(ABS(s.gpa - g.r7_gpa), 2)     AS difference 
FROM   students s 
JOIN  (SELECT student_id, 
              LEAST(ROUND(AVG(score) / 25, 2), 4) AS r7_gpa 
       FROM   enrollments 
       WHERE  score IS NOT NULL 
       GROUP  BY student_id) g 
       ON g.student_id = s.student_id 
WHERE  ABS(s.gpa - g.r7_gpa) > 0.5 
ORDER  BY difference DESC, s.student_id; 
 
-- ------------------------------------------------------------ 
-- 0.2 (c) Waiting for grades 
-- EXISTS + scalar subquery, no join. 
-- ------------------------------------------------------------ 
SELECT s.student_id, 
       s.first_name || ' ' || s.last_name AS student_name, 
       (SELECT COUNT(*) 
        FROM   enrollments e 
        WHERE  e.student_id = s.student_id 
        AND    e.score IS NULL)           AS ungraded_courses 
FROM   students s 
WHERE  EXISTS (SELECT 1 
               FROM   enrollments e 
               WHERE  e.student_id = s.student_id 
               AND    e.score IS NULL) 
ORDER  BY s.student_id; 
---PHASE 1

SET SERVEROUTPUT ON; 
SET PAGESIZE 100; 
SET LINESIZE 200; 
COLUMN student_name     FORMAT A20 
COLUMN avg_letter       FORMAT A10 
COLUMN can_enroll_cs501 FORMAT A20 
COLUMN unknown_student  FORMAT A16 
COLUMN null_score_grade FORMAT A16 
COLUMN check_9999       FORMAT A18 
COLUMN check_1001_101   FORMAT A18 
COLUMN check_1030_999   FORMAT A18 
 
-- =========================================== 
-- FUNCTION: fn_letter_grade 

CREATE OR REPLACE FUNCTION fn_letter_grade (     p_score IN NUMBER 
) RETURN VARCHAR2 
IS 
BEGIN 
    RETURN CASE 
               WHEN p_score IS NULL THEN NULL 
               WHEN p_score >= 90   THEN 'A' 
               WHEN p_score >= 80   THEN 'B' 
               WHEN p_score >= 70   THEN 'C' 
               WHEN p_score >= 60   THEN 'D' 
               ELSE 'F' 
           END; 
END fn_letter_grade; 
/ 
 CREATE OR REPLACE FUNCTION fn_student_name (     p_student_id IN students.student_id%TYPE 
) RETURN VARCHAR2 IS 
    v_name VARCHAR2(101); 
BEGIN 
    SELECT first_name || ' ' || last_name 
    INTO   v_name 
    FROM   students 
    WHERE  student_id = p_student_id; 
 
    RETURN v_name; 
EXCEPTION 
    WHEN NO_DATA_FOUND THEN 
        RETURN 'Unknown student'; 
END fn_student_name; 
/ 
 
CREATE OR REPLACE FUNCTION fn_seats_left (     p_course_id IN courses.course_id%TYPE 
) RETURN NUMBER IS 
    v_max    courses.max_students%TYPE; 
    v_active NUMBER; 
BEGIN 
    SELECT max_students 
    INTO   v_max 
    FROM   courses 
    WHERE  course_id = p_course_id; 
 
    SELECT COUNT(*) 
    INTO   v_active 
    FROM   enrollments 
    WHERE  course_id = p_course_id 
    AND    status    = 'Active'; 
 
    RETURN v_max - v_active; 
EXCEPTION 
    WHEN NO_DATA_FOUND THEN 
        RETURN NULL; 
END fn_seats_left; 
/ 
 

CREATE OR REPLACE FUNCTION fn_student_average (     p_student_id IN students.student_id%TYPE 
) RETURN NUMBER IS 
    v_avg NUMBER; 
BEGIN 
    -- AVG ignores NULL scores and returns NULL when no row is graded     SELECT ROUND(AVG(score), 2) 
    INTO   v_avg 
    FROM   enrollments 
    WHERE  student_id = p_student_id; 
 
    RETURN v_avg; 
END fn_student_average; 
/ 
 

 CREATE OR REPLACE FUNCTION fn_can_enroll (     p_student_id IN students.student_id%TYPE,     p_course_id  IN courses.course_id%TYPE 
) RETURN VARCHAR2 IS 
    c_min_gpa_500 CONSTANT students.gpa%TYPE := 3.0;   -- R4 threshold     v_status      students.status%TYPE; 

    v_gpa         students.gpa%TYPE;     v_course_code courses.course_code%TYPE; 
    v_count       NUMBER; 
BEGIN 
    -- Student exists? (R1 needs the status) 
    BEGIN 
        SELECT status, gpa 
        INTO   v_status, v_gpa 
        FROM   students 
        WHERE  student_id = p_student_id; 
    EXCEPTION 
        WHEN NO_DATA_FOUND THEN 
            RETURN 'STUDENT NOT FOUND'; 
    END; 
 
    -- R1 
    IF NVL(v_status, 'X') != 'Active' THEN 
        RETURN 'STUDENT NOT ACTIVE'; 
    END IF; 
 
    -- Course exists? 
    BEGIN 
        SELECT course_code 
        INTO   v_course_code 
        FROM   courses 
        WHERE  course_id = p_course_id; 
    EXCEPTION 
        WHEN NO_DATA_FOUND THEN 
            RETURN 'COURSE NOT FOUND'; 
    END; 
 
    -- R2 
    SELECT COUNT(*) 
    INTO   v_count 
    FROM   enrollments 
    WHERE  student_id = p_student_id 
    AND    course_id  = p_course_id; 
 
    IF v_count > 0 THEN 
        RETURN 'ALREADY ENROLLED'; 
    END IF; 
 
    -- R3 
    IF fn_seats_left(p_course_id) <= 0 THEN 
        RETURN 'COURSE FULL'; 
    END IF; 
 
    -- R4: first digit of the number in the course code (CS501 -> 5) 
    IF REGEXP_SUBSTR(v_course_code, '[0-9]') = '5' 
       AND NVL(v_gpa, 0) < c_min_gpa_500 THEN 
        RETURN 'GPA TOO LOW'; 
    END IF; 
 
    RETURN 'OK'; 
END fn_can_enroll; 
/ 
 
-- ------------------------------------------------------------ 
-- Proof that the functions work inside SQL 
-- ------------------------------------------------------------ SELECT s.student_id, 
       fn_student_name(s.student_id)                     AS student_name,        s.gpa,        fn_student_average(s.student_id)                  AS avg_score,        fn_letter_grade(fn_student_average(s.student_id)) AS avg_letter,        fn_seats_left(110)                                AS cs501_seats_left,        fn_can_enroll(s.student_id, 110)                  AS can_enroll_cs501 FROM   students s 
WHERE  s.student_id BETWEEN 1001 AND 1016 
ORDER  BY s.student_id; 
 
-- Edge cases: unknown IDs and a NULL score 
SELECT fn_student_name(9999)    AS unknown_student,        fn_seats_left(999)       AS unknown_course_seats,        fn_letter_grade(NULL)    AS null_score_grade, 
       fn_student_average(9999) AS no_grades_average,        fn_can_enroll(9999, 101) AS check_9999,        fn_can_enroll(1001, 101) AS check_1001_101,        fn_can_enroll(1030, 999) AS check_1030_999 
FROM   dual; 
 SET SERVEROUTPUT ON; 

 
CREATE OR REPLACE PROCEDURE pr_log_action (     p_action     IN registrar_log.action%TYPE,     p_student_id IN registrar_log.student_id%TYPE, 
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,     p_details    IN registrar_log.details%TYPE   DEFAULT NULL ) 
IS 
BEGIN 
    INSERT INTO registrar_log (log_id, action, student_id, course_id,                                details, logged_by, logged_at) 
    VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id,             SUBSTR(p_details, 1, 400), USER, SYSDATE); END pr_log_action; 
/ 
 
 CREATE OR REPLACE PROCEDURE pr_round_score (     p_score IN OUT NUMBER 
) 
IS BEGIN 
    p_score := ROUND(p_score * 2) / 2; 
END pr_round_score; 
/ 
 

 CREATE OR REPLACE PROCEDURE pr_enroll_student (     p_student_id IN  students.student_id%TYPE,     p_course_id  IN  courses.course_id%TYPE,     p_message    OUT VARCHAR2 
) IS 
    v_result      VARCHAR2(30); 
    v_course_code courses.course_code%TYPE; BEGIN 
    v_result := fn_can_enroll(p_student_id, p_course_id);  
    IF v_result = 'OK' THEN 
        SELECT course_code 
        INTO   v_course_code 
        FROM   courses 
        WHERE  course_id = p_course_id; 
 
        INSERT INTO enrollments (enrollment_id, student_id, course_id,                                  enrollment_date, grade, score, status) 
        VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, 
                TRUNC(SYSDATE), NULL, NULL, 'Active'); 
 
        pr_log_action('ENROLL', p_student_id, p_course_id,                       'Enrolled in ' || v_course_code); 
        p_message := 'Enrolled: ' || fn_student_name(p_student_id) 
                     || ' in ' || v_course_code;     ELSE 
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result); 
        p_message := 'Rejected: ' || v_result; 
    END IF; EXCEPTION 
    -- safety net: the UNIQUE(student_id, course_id) constraint fired     WHEN DUP_VAL_ON_INDEX THEN 

        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 
                      'ALREADY ENROLLED'); 
        p_message := 'Rejected: ALREADY ENROLLED'; 
END pr_enroll_student; 
/ 
 
CREATE OR REPLACE PROCEDURE pr_record_score (     p_enrollment_id IN  enrollments.enrollment_id%TYPE,     p_score         IN  enrollments.score%TYPE,     p_message       OUT VARCHAR2 
) IS 
    v_score      enrollments.score%TYPE := p_score;     v_old_score  enrollments.score%TYPE;     v_grade      enrollments.grade%TYPE;     v_student_id enrollments.student_id%TYPE;     v_course_id  enrollments.course_id%TYPE; 
BEGIN 
    -- Read the current row for the log. MAX() always returns one row, 
    -- so a missing ID is detected later by SQL%ROWCOUNT, not here. 
    SELECT MAX(score), MAX(student_id), MAX(course_id) 
    INTO   v_old_score, v_student_id, v_course_id 
    FROM   enrollments 
    WHERE  enrollment_id = p_enrollment_id; 
 
    -- R5: range check 
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN         pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,                       'Enrollment ' || p_enrollment_id || ': score ' 
                      || NVL(TO_CHAR(p_score), 'NULL') 
                      || ' is outside 0-100, score unchanged'); 
        p_message := 'Rejected: score ' || NVL(TO_CHAR(p_score), 'NULL') 
                     || ' must be between 0 and 100'; 
        RETURN; 
    END IF; 
 
    pr_round_score(v_score); 
    v_grade := fn_letter_grade(v_score); 
 
    UPDATE enrollments     SET    score = v_score,            grade = v_grade 
    WHERE  enrollment_id = p_enrollment_id; 
 
    IF SQL%ROWCOUNT = 0 THEN 
        pr_log_action('SCORE_REJECTED', NULL, NULL, 
                      'Enrollment ' || p_enrollment_id || ' not found'); 
        p_message := 'Rejected: enrollment ' || p_enrollment_id || ' not found';     ELSE 
        pr_log_action('SCORE', v_student_id, v_course_id, 
                      'Enrollment ' || p_enrollment_id || ': old score ' 
                      || NVL(TO_CHAR(v_old_score), 'NULL') 
                      || ' -> new score ' || v_score || ' (' || v_grade || ')');         p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';     END IF; 
END pr_record_score; 
/ 
 
 CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (     p_student_id IN  students.student_id%TYPE,     p_old_gpa    OUT students.gpa%TYPE,     p_new_gpa    OUT students.gpa%TYPE 
) IS 
    c_score_per_point CONSTANT NUMBER := 25;   -- R7: average / 25     c_max_gpa         CONSTANT NUMBER := 4;    -- R7: never above 4.00     v_avg             NUMBER; 
BEGIN 
    SELECT gpa 
    INTO   p_old_gpa 
    FROM   students 
    WHERE  student_id = p_student_id; 
 
    v_avg := fn_student_average(p_student_id); 
 
    -- no graded course: nothing changes     IF v_avg IS NULL THEN         p_new_gpa := p_old_gpa; 
        RETURN; 
    END IF; 
 
    p_new_gpa := LEAST(ROUND(v_avg / c_score_per_point, 2), c_max_gpa); 
 
    IF p_old_gpa IS NULL OR p_new_gpa != p_old_gpa THEN 
        UPDATE students 
        SET    gpa = p_new_gpa 
        WHERE  student_id = p_student_id; 
 
        pr_log_action('GPA_UPDATE', p_student_id, NULL, 
                      'GPA ' || NVL(TO_CHAR(p_old_gpa, 'FM0.00'), 'NULL') 
                      || ' -> ' || TO_CHAR(p_new_gpa, 'FM0.00'));     END IF; 
EXCEPTION 
    WHEN NO_DATA_FOUND THEN   -- unknown student: nothing to do         p_old_gpa := NULL;         p_new_gpa := NULL; 
END pr_recalculate_gpa; 
/ 
 
-- ============================================================ 
-- Phase 2 tests (everything is rolled back at the end) 
-- ============================================================  
-- 2.2 pr_round_score: 87.3 must become 87.5 DECLARE 
    v_score NUMBER := 87.3; 
BEGIN 
    DBMS_OUTPUT.PUT_LINE('Before pr_round_score: ' || v_score);     pr_round_score(v_score); 
    DBMS_OUTPUT.PUT_LINE('After  pr_round_score: ' || v_score); END; 
/ 
 
-- 2.1, 2.3, 2.4, 2.5 together DECLARE     v_msg     VARCHAR2(200);     v_old_gpa students.gpa%TYPE;     v_new_gpa students.gpa%TYPE; 
    v_enr_id  enrollments.enrollment_id%TYPE; 
BEGIN 
    DBMS_OUTPUT.PUT_LINE('--- pr_log_action (named notation, defaults used) ---'); 
    pr_log_action(p_action => 'ENROLL', p_student_id => 1001); 
    DBMS_OUTPUT.PUT_LINE('pr_log_action called with only 2 of 4 parameters'); 
 
    DBMS_OUTPUT.PUT_LINE('--- pr_enroll_student ---'); 
    pr_enroll_student(1012, 103, v_msg); 
    DBMS_OUTPUT.PUT_LINE('1012 in 103 : ' || v_msg);     pr_enroll_student(1012, 103, v_msg); 
    DBMS_OUTPUT.PUT_LINE('1012 in 103 : ' || v_msg); 
    pr_enroll_student(p_student_id => 9999, p_course_id => 101, p_message => v_msg); 
    DBMS_OUTPUT.PUT_LINE('9999 in 101 : ' || v_msg);  
 
    DBMS_OUTPUT.PUT_LINE('--- pr_record_score ---'); 
    SELECT enrollment_id INTO v_enr_id 
    FROM   enrollments 
    WHERE  student_id = 1012 AND course_id = 103;     pr_record_score(v_enr_id, 78.8, v_msg); 
    DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr_id || ' score 78.8 : ' || v_msg);     pr_record_score(v_enr_id, -4, v_msg); 
    DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr_id || ' score -4   : ' || v_msg);     pr_record_score(9999, 50, v_msg); 
    DBMS_OUTPUT.PUT_LINE('Enrollment 9999 score 50      : ' || v_msg);  
    DBMS_OUTPUT.PUT_LINE('--- pr_recalculate_gpa ---');     pr_recalculate_gpa(1012, v_old_gpa, v_new_gpa); 
    DBMS_OUTPUT.PUT_LINE('1012 GPA: ' || TO_CHAR(v_old_gpa, 'FM0.00')                          || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00')); 
    pr_recalculate_gpa(9999, v_old_gpa, v_new_gpa);     DBMS_OUTPUT.PUT_LINE('9999 GPA (unknown student): ' 
                         || NVL(TO_CHAR(v_old_gpa, 'FM0.00'), 'NULL') || ' -> ' 
                         || NVL(TO_CHAR(v_new_gpa, 'FM0.00'), 'NULL')); 
END; 
/ 
 
-- What the procedures wrote to the log in this test 
SELECT log_id, action, student_id, course_id, details, logged_by,        TO_CHAR(logged_at, 'YYYY-MM-DD HH24:MI:SS') AS logged_at 
FROM   registrar_log 
ORDER  BY log_id; 
 
-- R9: the caller decides. Undo the test. 
ROLLBACK; 

-- ============================================================ 
SET SERVEROUTPUT ON; 
SET PAGESIZE 100; 
 
 CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (     p_min_graded IN  NUMBER DEFAULT 1,     p_changed    OUT NUMBER,     p_unchanged  OUT NUMBER 
) 
IS 
    CURSOR c_students IS 
        SELECT s.student_id, 
               (SELECT COUNT(e.score) 
                FROM   enrollments e 
                WHERE  e.student_id = s.student_id) AS graded_count 
        FROM   students s 
        WHERE  s.status = 'Active' 
        ORDER  BY s.student_id; 
 
    v_old_gpa students.gpa%TYPE;     v_new_gpa students.gpa%TYPE; BEGIN     p_changed   := 0;     p_unchanged := 0; 
 
    FOR r_student IN c_students LOOP 
        IF r_student.graded_count >= p_min_graded THEN 
            pr_recalculate_gpa(r_student.student_id, v_old_gpa, v_new_gpa); 
 
            IF (v_old_gpa = v_new_gpa) 
               OR (v_old_gpa IS NULL AND v_new_gpa IS NULL) THEN 
                p_unchanged := p_unchanged + 1;             ELSE 
                p_changed := p_changed + 1; 
            END IF; 
        END IF; 
    END LOOP; 
END pr_recalculate_all_gpas; 
/ 
 
 CREATE OR REPLACE PROCEDURE pr_course_report ( 
    p_department IN courses.department%TYPE DEFAULT NULL ) 
IS 
    -- outer cursor: explicit OPEN / FETCH / CLOSE 
    CURSOR c_courses IS 
        SELECT course_id, course_code, course_name, instructor, department 
        FROM   courses 
        WHERE  p_department IS NULL 
        OR     department = p_department 
        ORDER  BY department, course_code; 
 
    -- inner cursor with a parameter 
    CURSOR c_enrollments (p_course_id courses.course_id%TYPE) IS 
        SELECT score 
        FROM   enrollments 
        WHERE  course_id = p_course_id; 
 
    r_course   c_courses%ROWTYPE;     v_dept     courses.department%TYPE;     v_courses  NUMBER := 0; 
 
    -- per-course counters     v_graded   NUMBER;     v_sum      NUMBER; 

    v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;  
    -- per-department counters     t_seats    NUMBER;     t_graded   NUMBER;     t_sum      NUMBER; 
    t_a NUMBER; t_b NUMBER; t_c NUMBER; t_d NUMBER; t_f NUMBER;     t_courses  NUMBER; 
 
    PROCEDURE print_dept_total IS 
    BEGIN 
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-')); 
        DBMS_OUTPUT.PUT_LINE('TOTAL ' || v_dept || ': ' || t_courses || ' course(s)' 
            || ' | seats left ' || t_seats 
            || ' | graded ' || t_graded 
            || ' | avg ' || NVL(TO_CHAR(ROUND(t_sum / NULLIF(t_graded, 0), 2)), 'n/a') 
            || ' | A ' || t_a || ' B ' || t_b || ' C ' || t_c 
            || ' D ' || t_d || ' F ' || t_f); 
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '=')); 
    END print_dept_total; 
BEGIN 
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT - ' || NVL(p_department, 'ALL DEPARTMENTS')); 
    DBMS_OUTPUT.PUT_LINE(RPAD('=', 78, '=')); 
 
    OPEN c_courses; 
    LOOP 
        FETCH c_courses INTO r_course; 
        EXIT WHEN c_courses%NOTFOUND; 
 
        -- department break: close the previous department, open the next 
        IF v_dept IS NULL OR v_dept != r_course.department THEN 
            IF v_dept IS NOT NULL THEN                 print_dept_total;             END IF; 
            v_dept    := r_course.department; 
            t_courses := 0; t_seats := 0; t_graded := 0; t_sum := 0;             t_a := 0; t_b := 0; t_c := 0; t_d := 0; t_f := 0;             DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept); 
        END IF; 
 
        v_graded := 0; v_sum := 0; 
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;  
        FOR r_enr IN c_enrollments(r_course.course_id) LOOP 
            IF r_enr.score IS NOT NULL THEN                 v_graded := v_graded + 1;                 v_sum    := v_sum + r_enr.score;                 CASE fn_letter_grade(r_enr.score) 
                    WHEN 'A' THEN v_a := v_a + 1; 
                    WHEN 'B' THEN v_b := v_b + 1; 
                    WHEN 'C' THEN v_c := v_c + 1; 
                    WHEN 'D' THEN v_d := v_d + 1; 
                    ELSE          v_f := v_f + 1; 
                END CASE; 
            END IF; 
        END LOOP; 
 
        DBMS_OUTPUT.PUT_LINE('  ' || r_course.course_code || ' - ' || r_course.course_name 
                             || ' (' || r_course.instructor || ')'); 
        DBMS_OUTPUT.PUT_LINE('     seats left ' || fn_seats_left(r_course.course_id)             || ' | graded ' || v_graded 
            || ' | avg ' || NVL(TO_CHAR(ROUND(v_sum / NULLIF(v_graded, 0), 2)), 'n/a') 
            || ' | A ' || v_a || ' B ' || v_b || ' C ' || v_c 
            || ' D ' || v_d || ' F ' || v_f); 
 
        v_courses := v_courses + 1;         t_courses := t_courses + 1; 
        t_seats   := t_seats + NVL(fn_seats_left(r_course.course_id), 0);         t_graded  := t_graded + v_graded;         t_sum     := t_sum + v_sum; 
        t_a := t_a + v_a; t_b := t_b + v_b; t_c := t_c + v_c; 
        t_d := t_d + v_d; t_f := t_f + v_f; 
    END LOOP; 
    CLOSE c_courses; 
 
    IF v_courses = 0 THEN 
        DBMS_OUTPUT.PUT_LINE('No courses found for department ' || p_department);     ELSE 
        print_dept_total; 
    END IF; 
END pr_course_report; 
/ 
 
-- ============================================================ 
-- Phase 3 tests 
-- ============================================================  
-- 3.1 default p_min_graded (= 1), then undo DECLARE     v_changed   NUMBER;     v_unchanged NUMBER; BEGIN 
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged); 
    DBMS_OUTPUT.PUT_LINE('Default (min 1 graded) : changed ' || v_changed 
                         || ', unchanged ' || v_unchanged); END; 
/ 
ROLLBACK; 
 
-- 3.1 named notation p_min_graded => 3, then undo DECLARE     v_changed   NUMBER;     v_unchanged NUMBER; BEGIN 
    pr_recalculate_all_gpas(p_min_graded => 3,                             p_changed    => v_changed,                             p_unchanged  => v_unchanged); 
    DBMS_OUTPUT.PUT_LINE('p_min_graded => 3      : changed ' || v_changed 
                         || ', unchanged ' || v_unchanged); END; 
/ 
ROLLBACK; 
 
-- 3.2 positional notation BEGIN 
    pr_course_report('Computer Science'); 
END; 
/ 
 
-- 3.2 named notation BEGIN 
    pr_course_report(p_department => 'English'); 
END; 
/ 
 
-- 3.2 no argument (all departments) BEGIN 
    pr_course_report; 
END; 
/ 
----PHASE 4

 
-- highest log_id before this run; rows of this run have a larger id 
VARIABLE g_last_log_id NUMBER 
 
BEGIN 
    SELECT NVL(MAX(log_id), 0) INTO :g_last_log_id FROM registrar_log; END; 
/ 
 DECLARE 
    v_msg     VARCHAR2(200); 
    v_enr_id  enrollments.enrollment_id%TYPE;     v_old_gpa students.gpa%TYPE;     v_new_gpa students.gpa%TYPE; 
 
    -- Step 2: the seven enrollment requests 
    CURSOR c_requests IS 
        SELECT test_id, student_id, course_id 
        FROM  (SELECT 1 AS req_no, 'T1' AS test_id, 1010 AS student_id, 103 AS course_id FROM dual UNION ALL 
               SELECT 2, 'T2', 1001, 101 FROM dual UNION ALL 
               SELECT 3, 'T3', 1016, 110 FROM dual UNION ALL 
               SELECT 4, 'T4', 1049, 104 FROM dual UNION ALL 
               SELECT 5, 'T5', 1020, 115 FROM dual UNION ALL 
               SELECT 6, 'T6', 9999, 101 FROM dual UNION ALL 
               SELECT 7, 'T7', 1030, 999 FROM dual) 
        ORDER BY req_no; 
BEGIN 
    -- Step 1: test conditions 
    DBMS_OUTPUT.PUT_LINE('=== Step 1: test conditions ==='); 
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049; 
    DBMS_OUTPUT.PUT_LINE('Student 1049 set to Suspended (' || SQL%ROWCOUNT || ' row)'); 
    UPDATE courses SET max_students = 3 WHERE course_id = 115; 
    DBMS_OUTPUT.PUT_LINE('Course 115 max_students set to 3 (' || SQL%ROWCOUNT || ' row)'); 
 
    -- Step 2: enrollment requests 
    DBMS_OUTPUT.PUT_LINE('=== Step 2: enrollment requests ===');     FOR r IN c_requests LOOP 
        pr_enroll_student(r.student_id, r.course_id, v_msg); 
        DBMS_OUTPUT.PUT_LINE(r.test_id || ' Enroll ' || r.student_id || ' in ' 
                             || r.course_id || ' -> ' || v_msg); 
    END LOOP; 
 
    -- Step 3: scores 
    DBMS_OUTPUT.PUT_LINE('=== Step 3: scores ==='); 
    SELECT enrollment_id 
    INTO   v_enr_id 
    FROM   enrollments 
    WHERE  student_id = 1010 
    AND    course_id  = 103; 
 
    pr_record_score(v_enr_id, 87.3, v_msg); 
    DBMS_OUTPUT.PUT_LINE('T8  Score 87.3 for enrollment ' || v_enr_id || ' -> ' || v_msg);     pr_record_score(3, 91.2, v_msg); 
    DBMS_OUTPUT.PUT_LINE('T9  Score 91.2 for enrollment 3 -> ' || v_msg);     pr_record_score(5, 105, v_msg); 
    DBMS_OUTPUT.PUT_LINE('T10 Score 105 for enrollment 5 -> ' || v_msg);     pr_record_score(9999, 80, v_msg); 
    DBMS_OUTPUT.PUT_LINE('T11 Score 80 for enrollment 9999 -> ' || v_msg); 
 
    -- Step 4: GPA 
    DBMS_OUTPUT.PUT_LINE('=== Step 4: GPA ===');     pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa); 
    DBMS_OUTPUT.PUT_LINE('T12 GPA of 1001: ' || TO_CHAR(v_old_gpa, 'FM0.00') 
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00')); 
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa); 
    DBMS_OUTPUT.PUT_LINE('T13 GPA of 1010: ' || TO_CHAR(v_old_gpa, 'FM0.00') 
                         || ' -> ' || TO_CHAR(v_new_gpa, 'FM0.00'));  
    -- Step 5: report 
    DBMS_OUTPUT.PUT_LINE('=== Step 5: report ==='); 
    pr_course_report('Computer Science'); 
END; 
/ 
 
-- Step 6: verification (T14) - log rows of this run per action 
SELECT action, COUNT(*) AS log_rows 
FROM   registrar_log 
WHERE  log_id > :g_last_log_id 
GROUP  BY action 
ORDER  BY action; 
 
-- Step 6: all module objects are VALID 
SELECT object_name, object_type, status 
FROM   user_objects 
WHERE  object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 
                       'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 
                       'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 
                       'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 
                       'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT') 
ORDER  BY object_type, object_name; 
 
-- Step 7: clean up (T15) 
ROLLBACK; 
 
SELECT COUNT(*) AS enrollment_rows FROM enrollments; 
 
SELECT COUNT(*) AS test_rows_left_in_log 
FROM   registrar_log 
WHERE  log_id > :g_last_log_id; 

