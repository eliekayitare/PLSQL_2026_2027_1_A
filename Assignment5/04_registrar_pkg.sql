-- ===========================================================
-- PACKAGE : registrar_pkg
-- Purpose : Core enrollment, scores, and GPA logic
-- Public  : enroll_student (2 versions), record_score, 
--           recalculate_gpa, print_session_summary, reset_session
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================================

CREATE OR REPLACE PACKAGE registrar_pkg IS
    -- Public Interface 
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
    
    v_session_start       TIMESTAMP;
    v_current_semester    VARCHAR2(20);
    v_enrolled_count      NUMBER := 0;
    v_rejected_count      NUMBER := 0;
    v_scores_saved        NUMBER := 0;
    v_scores_rejected     NUMBER := 0;
    v_gpa_updates         NUMBER := 0;

    
    FUNCTION can_enroll(p_student_id IN NUMBER, p_course_id IN NUMBER) RETURN VARCHAR2 IS
        v_status students.status%TYPE;
        v_gpa    students.gpa%TYPE;
        v_code   courses.course_code%TYPE;
        v_num    VARCHAR2(20);
        v_cnt    NUMBER;
        v_seats  NUMBER;
    BEGIN
        BEGIN
            SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND'; END;
        
        IF v_status <> reg_constants_pkg.c_status_active THEN RETURN 'STUDENT NOT ACTIVE'; END IF;

        BEGIN
            SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND'; END;

        SELECT COUNT(*) INTO v_cnt FROM enrollments 
        WHERE student_id = p_student_id AND course_id = p_course_id;
        IF v_cnt > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;

        v_seats := reg_util_pkg.seats_left(p_course_id);
        IF v_seats <= 0 THEN RETURN 'COURSE FULL'; END IF;

        
        v_num := REGEXP_SUBSTR(v_code, '[0-9]+');
        IF v_num IS NOT NULL AND SUBSTR(v_num, 1, 1) = '5' 
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_gpa_min_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';
    END can_enroll;

   
    PROCEDURE log_action(p_action IN VARCHAR2, p_student_id IN NUMBER, 
                         p_course_id IN NUMBER DEFAULT NULL, p_details IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        INSERT INTO registrar_log (log_id, action, student_id, course_id, details)
        VALUES (registrar_log_seq.NEXTVAL, p_action, p_student_id, p_course_id, p_details);
    END log_action;

    
    PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2) IS
        v_check VARCHAR2(30);
        v_name  VARCHAR2(100);
        v_code  courses.course_code%TYPE;
    BEGIN
        v_check := can_enroll(p_student_id, p_course_id);
        IF v_check = 'OK' THEN
            INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status, grade, score)
            VALUES (enrollment_seq.NEXTVAL, p_student_id, p_course_id, SYSDATE, reg_constants_pkg.c_status_active, NULL, NULL);
            
            log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id, 'Enrolled');
            
            v_name := reg_util_pkg.student_name(p_student_id);
            SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
            
            p_message := 'Enrolled: ' || v_name || ' in ' || v_code || ' (' || v_current_semester || ')';
            v_enrolled_count := v_enrolled_count + 1;
        ELSE
            log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, p_course_id, v_check);
            p_message := 'Rejected: ' || v_check;
            v_rejected_count := v_rejected_count + 1;
        END IF;
    END enroll_student;

    -- Overloaded version for course code
    PROCEDURE enroll_student(p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2) IS
        v_course_id NUMBER;
    BEGIN
        BEGIN
            SELECT course_id INTO v_course_id FROM courses WHERE course_code = p_course_code;
        EXCEPTION WHEN NO_DATA_FOUND THEN
            log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, NULL, 'COURSE NOT FOUND');
            p_message := 'Rejected: COURSE NOT FOUND';
            v_rejected_count := v_rejected_count + 1;
            RETURN;
        END;
        
        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;

    PROCEDURE record_score(p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2) IS
        v_old_score enrollments.score%TYPE;
        v_new_score NUMBER := p_score;
        v_grade     VARCHAR2(2);
    BEGIN
        IF p_score < reg_constants_pkg.c_score_min OR p_score > reg_constants_pkg.c_score_max THEN
            log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL, 'Invalid score ' || p_score);
            p_message := 'Rejected, score unchanged';
            v_scores_rejected := v_scores_rejected + 1;
            RETURN;
        END IF;

        BEGIN
            SELECT score INTO v_old_score FROM enrollments WHERE enrollment_id = p_enrollment_id;
        EXCEPTION WHEN NO_DATA_FOUND THEN
            log_action(reg_constants_pkg.c_log_score_rejected, NULL, NULL, 'Enrollment ' || p_enrollment_id || ' not found');
            p_message := 'Rejected, enrollment not found';
            v_scores_rejected := v_scores_rejected + 1;
            RETURN;
        END;

        v_new_score := reg_util_pkg.round_score(v_new_score);
        v_grade := reg_util_pkg.letter_grade(v_new_score);
        
        UPDATE enrollments SET score = v_new_score, grade = v_grade WHERE enrollment_id = p_enrollment_id;
        log_action(reg_constants_pkg.c_log_score, NULL, NULL, 'Enrollment ' || p_enrollment_id || ': ' || v_old_score || ' -> ' || v_new_score);
        
        p_message := 'Score saved: ' || v_new_score || ' (' || v_grade || ')';
        v_scores_saved := v_scores_saved + 1;
    END record_score;

    PROCEDURE recalculate_gpa(p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER) IS
        v_avg NUMBER;
    BEGIN
        SELECT gpa INTO p_old_gpa FROM students WHERE student_id = p_student_id;
        
        SELECT ROUND(AVG(score), 2) INTO v_avg FROM enrollments 
        WHERE student_id = p_student_id AND score IS NOT NULL;
        
        IF v_avg IS NULL THEN
            p_new_gpa := p_old_gpa;
            RETURN;
        END IF;

        p_new_gpa := LEAST(ROUND(v_avg / reg_constants_pkg.c_gpa_divisor, 2), reg_constants_pkg.c_gpa_max);

        IF NVL(p_old_gpa, -1) <> p_new_gpa THEN
            UPDATE students SET gpa = p_new_gpa WHERE student_id = p_student_id;
            log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, NULL, 'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
            v_gpa_updates := v_gpa_updates + 1;
        END IF;
    END recalculate_gpa;

    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- Session Summary ---');
        DBMS_OUTPUT.PUT_LINE('Started: ' || TO_CHAR(v_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled_count);
        DBMS_OUTPUT.PUT_LINE('Rejected: ' || v_rejected_count);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || v_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || v_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPA updates: ' || v_gpa_updates);
    END print_session_summary;

    PROCEDURE reset_session IS
    BEGIN
        v_enrolled_count := 0;
        v_rejected_count := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpa_updates := 0;
        DBMS_OUTPUT.PUT_LINE('Session counters reset.');
    END reset_session;


BEGIN
    v_session_start := SYSTIMESTAMP;
    -- Read current semester (just taking the first one we find for the demo)
    BEGIN
        SELECT semester INTO v_current_semester FROM courses WHERE ROWNUM = 1;
    EXCEPTION WHEN OTHERS THEN
        v_current_semester := 'Fall 2026'; -- fallback if empty
    END;
    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || v_current_semester);
END registrar_pkg;
/