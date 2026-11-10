--Phase3 Batch_and_report.sql
-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpa
---cursor_forloop
-- Parameter  : p_min_grade in number default1,p_change out number,p_unchage out number;
-- author; Gashemeza james || 20252SEN062
---==========================================
create or replace procedure pr_recalculate_all_gpa(p_min_grade in number default 1,
p_changed out number,p_unchanged out number)is
cursor stud_cursor is select * from students where status='Active';
    v_old_gpa number;
    v_new_gpa number;
    v_count number;
BEGIN
    p_changed := 0;
    p_unchanged := 0;
for i in stud_cursor loop
select count(*) into v_count from enrollments where student_id=i.student_id
and score is not null;
if v_count>=p_min_grade then
pr_recalculate_gpa(i.student_id,v_old_gpa,v_new_gpa );
if NVL(v_old_gpa, 0) != NVL(v_new_gpa, 0) then
 p_changed := p_changed + 1;
    else
    p_unchanged := p_unchanged + 1;
    end if;
    end if;
end loop;
end;
/

-- ===========================================
-- PROCEDURE: pr_course_report
-- Parameter  : p_department in varchar2 default 1;
---explicit_cursor;
-- author; Gashemeza james || 20252SEN062
---==========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR course_cursor IS
        SELECT course_id, course_code, course_name,
               instructor, department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department;
    CURSOR enrollment_cursor(p_course_id NUMBER) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = 'Active';
    v_course course_cursor%ROWTYPE;
    v_graded NUMBER;
    v_total_graded NUMBER := 0;
    v_average NUMBER;
    v_total_score NUMBER;
    v_A NUMBER;
    v_B NUMBER;
    v_C NUMBER;
    v_D NUMBER;
    v_F NUMBER;
BEGIN
    OPEN course_cursor;
    LOOP
        FETCH course_cursor INTO v_course;
        EXIT WHEN course_cursor%NOTFOUND;
        v_graded := 0;
        v_total_score := 0;
        v_A := 0;
        v_B := 0;
        v_C := 0;
        v_D := 0;
        v_F := 0;
        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code);
        DBMS_OUTPUT.PUT_LINE('Name: ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || fn_seats_left(v_course.course_id));
        FOR enr IN enrollment_cursor(v_course.course_id) LOOP
            IF enr.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + enr.score ;
                CASE fn_letter_grade(enr.score)
                    WHEN 'A' THEN v_A := v_A + 1;
                    WHEN 'B' THEN v_B := v_B + 1;
                    WHEN 'C' THEN v_C := v_C + 1;
                    WHEN 'D' THEN v_D := v_D + 1;
                    WHEN 'F' THEN v_F := v_F + 1;
                END CASE;
            END IF;
        END LOOP;
        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE('Average score: ' || NVL(TO_CHAR(v_average), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('A: ' || v_A);
        DBMS_OUTPUT.PUT_LINE('B: ' || v_B);
        DBMS_OUTPUT.PUT_LINE('C: ' || v_C);
        DBMS_OUTPUT.PUT_LINE('D: ' || v_D);
        DBMS_OUTPUT.PUT_LINE('F: ' || v_F);
        v_total_graded := v_total_graded + v_graded;
    END LOOP;
    CLOSE course_cursor;
    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('Department total graded: ' || v_total_graded);
END;
/

---calling part
----calling_of_pr_course_report
SET SERVEROUTPUT ON

BEGIN

    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report;
END;
/




