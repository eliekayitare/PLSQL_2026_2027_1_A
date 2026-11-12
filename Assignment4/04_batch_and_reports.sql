-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Displays course performance reports
--           for a selected department or all
--           departments.
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Returns : Course details, grade distribution
--           and department totals through
--           DBMS_OUTPUT.
-- Rules   : R3, R6
-- Author  : MUTWARE Shammah | ID: 20253SEN015
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL)
IS
    -- Outer explicit cursor: retrieves courses
    -- belonging to the selected department.
    CURSOR c_courses IS
        SELECT
            course_id,
            course_code,
            course_name,
            instructor,department FROM courses WHERE p_department IS NULL OR UPPER(department) = UPPER(p_department) ORDER BY department, course_code;
    -- Inner parameterized cursor: retrieves
    -- graded enrollments for one course.
    CURSOR c_enrollments (  p_course_id IN enrollments.course_id%TYPE) IS
        SELECT score FROM enrollments WHERE course_id = p_course_id AND score IS NOT NULL;
    -- Variables for the outer cursor
    v_course c_courses%ROWTYPE;

    -- Course-level calculations
    v_course_graded NUMBER;
    v_course_score_sum NUMBER;
    v_course_average NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    -- Department-level totals
    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_total_score_sum NUMBER := 0;

    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('          COURSE PERFORMANCE REPORT');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Department: ' || NVL(p_department, 'ALL DEPARTMENTS')  );
    -- Explicitly open the outer cursor
    OPEN c_courses;
    LOOP
        -- Fetch one course
        FETCH c_courses INTO v_course;
        -- Stop when there are no more courses
        EXIT WHEN c_courses%NOTFOUND;
        -- Initialize counters for each course
        v_course_graded := 0;
        v_course_score_sum := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;
        -- Process the enrollments of the current course
        FOR e IN c_enrollments(v_course.course_id)
 LOOP
   v_course_graded := v_course_graded + 1;  v_course_score_sum := v_course_score_sum + e.score;
            -- Count grades using CASE
            CASE fn_letter_grade(e.score)WHEN 'A' THEN  v_a := v_a + 1; WHEN 'B' THEN v_b := v_b + 1;WHEN 'C' THEN
  v_c := v_c + 1;  WHEN 'D' THENv_d := v_d + 1;WHEN 'F' THEN v_f := v_f + 1;
            END CASE;
        END LOOP;
        -- Calculate average score for the course
        IF v_course_graded > 0 THEN  v_course_average := ROUND(v_course_score_sum / v_course_graded, 2);
        ELSE v_course_average := NULL;
        END IF;
        -- Display course information
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code ||' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || NVL(v_course.instructor, 'Not assigned')  );
        DBMS_OUTPUT.PUT_LINE(  'Seats Left: ' ||  NVL(TO_CHAR(fn_seats_left(v_course.course_id)), 'N/A')   );
        DBMS_OUTPUT.PUT_LINE('Number Graded: ' || v_course_graded);
        DBMS_OUTPUT.PUT_LINE(  'Average Score: ' ||NVL(TO_CHAR(v_course_average), 'N/A'));
        DBMS_OUTPUT.PUT_LINE(
            'Grade Distribution: A=' || v_a ||  ', B=' || v_b ||', C=' || v_c ||', D=' || v_d ||', F=' || v_f);
        -- Add course values to department totals
        v_total_courses := v_total_courses + 1;
        v_total_graded := v_total_graded + v_course_graded;
        v_total_score_sum :=
            v_total_score_sum + v_course_score_sum;
        v_total_a := v_total_a + v_a;
        v_total_b := v_total_b + v_b;
        v_total_c := v_total_c + v_c;
        v_total_d := v_total_d + v_d;
        v_total_f := v_total_f + v_f;
    END LOOP;
  -- Explicitly close the outer cursor
    CLOSE c_courses;
    -- Display department totals
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('           DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(  'Total Courses: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE(   'Total Graded Enrollments: ' || v_total_graded);
    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(   'Department Average Score: ' || ROUND(v_total_score_sum / v_total_graded, 2)  );ELSE
        DBMS_OUTPUT.PUT_LINE('Department Average Score: N/A');
    END IF;
    DBMS_OUTPUT.PUT_LINE(  'Total Grades: A=' || v_total_a ||', B=' || v_total_b ||', C=' || v_total_c ||', D=' || v_total_d ||  ', F=' || v_total_f);
    DBMS_OUTPUT.PUT_LINE('========================================');
EXCEPTION
    WHEN OTHERS THEN IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;
        RAISE;
END pr_course_report;
/
--- tests 
---TEST 1 : position notation :
SET SERVEROUTPUT ON;
BEGIN
    PR_COURSE_REPORT('Computer Science');
END;
/
--- Test 2 – Named notation:
SET SERVEROUTPUT ON;
BEGIN
    PR_COURSE_REPORT(   p_department => 'English');
END;
/
--- Test 3 – Default parameter:
SET SERVEROUTPUT ON;
BEGIN
    PR_COURSE_REPORT;
END;
/

