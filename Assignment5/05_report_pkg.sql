-- ===========================================================
-- PACKAGE : report_pkg
-- Purpose : Reports, transcripts, and tuition calculations
-- Public  : tuition_for_student, tuition_for_credits, 
--           student_transcript, course_report
-- Author  : [Cyubahiro Ivan] | ID: [28314]
-- ===========================================================


CREATE OR REPLACE PACKAGE report_pkg IS
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
    PROCEDURE student_transcript(p_student_id IN NUMBER);
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- R10: Calculate tuition from credits
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_rate;
    END tuition_for_credits;

    -- R10: Calculate tuition for a specific student 
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0) INTO v_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id 
          AND e.status = reg_constants_pkg.c_status_active;
          
        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- 4.2
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_name VARCHAR2(100);
        v_gpa  NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;
    BEGIN
        v_name := reg_util_pkg.student_name(p_student_id);
        DBMS_OUTPUT.PUT_LINE('--- Transcript for ' || v_name || ' ---');
        
        FOR r IN (
            SELECT c.course_code, c.course_name, c.credits, e.score, e.grade, e.status
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.course_code, 10) || ' | ' ||
                RPAD(r.course_name, 30) || ' | ' ||
                'Credits: ' || r.credits || ' | ' ||
                'Score: ' || NVL(TO_CHAR(r.score), 'Not graded') || ' | ' ||
                'Grade: ' || NVL(r.grade, '-')
            );
            
            IF r.status = reg_constants_pkg.c_status_active THEN
                v_total_credits := v_total_credits + r.credits;
            END IF;
        END LOOP;
        
        SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
        v_tuition := tuition_for_student(p_student_id);
        
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || v_gpa);
        DBMS_OUTPUT.PUT_LINE('Total Active Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Total Tuition: ' || reg_util_pkg.format_rwf(v_tuition));
    END student_transcript;

    -- 4.3
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        -- Outer cursor: courses
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name
            FROM courses
            WHERE p_department IS NULL OR department = p_department
            ORDER BY course_code;
            
        -- Inner cursor: enrollments for a specific course
        CURSOR c_enrollments(cp_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = cp_course_id AND status = reg_constants_pkg.c_status_active;
            
        v_course_rec c_courses%ROWTYPE;
        v_enr_rec    c_enrollments%ROWTYPE;
        v_seats      NUMBER;
        v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER; v_ungraded NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- Course Report: ' || NVL(p_department, 'All Departments') || ' ---');
        
        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course_rec;
            EXIT WHEN c_courses%NOTFOUND;
            
            -- Reset counters 
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;
            
            v_seats := reg_util_pkg.seats_left(v_course_rec.course_id);
            
           
            OPEN c_enrollments(v_course_rec.course_id);
            LOOP
                FETCH c_enrollments INTO v_enr_rec;
                EXIT WHEN c_enrollments%NOTFOUND;
                
                IF v_enr_rec.score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    CASE reg_util_pkg.letter_grade(v_enr_rec.score)
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        WHEN 'F' THEN v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;
            CLOSE c_enrollments;
            
            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course_rec.course_code, 10) || ' | ' ||
                RPAD(v_course_rec.course_name, 25) || ' | ' ||
                'Seats: ' || v_seats || ' | ' ||
                'A:' || v_a || ' B:' || v_b || ' C:' || v_c || ' D:' || v_d || ' F:' || v_f || ' Ungraded:' || v_ungraded
            );
        END LOOP;
        CLOSE c_courses;
    END course_report;

END report_pkg;
/