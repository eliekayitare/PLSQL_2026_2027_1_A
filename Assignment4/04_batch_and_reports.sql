-- ===========================================
-- Script : 04_batch_and_reports.sql
-- Purpose : phase 3 - batch processing and reports using cursors
-- ===========================================

-- ===========================================
-- Procedure: pr_recalculate_all_gpas
-- Purpose : loops through active students and recalculates gpas
-- Params  : p_min_graded in number default 1, p_changed out number, p_unchanged out number
-- Rules   : r7, r8
-- ===========================================
create or replace procedure pr_recalculate_all_gpas (
    p_min_graded in number default 1,
    p_changed out number,
    p_unchanged out number
) is
    v_old_gpa students.gpa%type;
    v_new_gpa students.gpa%type;
    v_graded_count number;
begin
    p_changed := 0;
    p_unchanged := 0;
    
    for r_student in (select student_id from students where status = 'Active') loop
        select count(*) into v_graded_count
        from enrollments
        where student_id = r_student.student_id
          and score is not null;
          
        if v_graded_count >= p_min_graded then
            pr_recalculate_gpa(r_student.student_id, v_old_gpa, v_new_gpa);
            
            if v_old_gpa != v_new_gpa then
                p_changed := p_changed + 1;
            else
                p_unchanged := p_unchanged + 1;
            end if;
        end if;
    end loop;
end;
/


-- ===========================================
-- procedure: pr_course_report
-- purpose : prints course details, seats, and grade distribution for a department
-- params  : p_department in varchar2 default null
-- rules   : r3, r6
-- ===========================================
create or replace procedure pr_course_report (
    p_department in varchar2 default null
) is
    cursor c_courses is
        c.course_id, c.course_code, c.course_name, c.instructor, c.department
        from courses c
        where p_department is null or c.department = p_department;
        
    cursor c_enrollments (cp_course_id number) is
        select score, grade
        from enrollments
        where course_id = cp_course_id;
        
    v_seats number;
    v_graded_count number;
    v_avg_score number;
    v_a number; v_b number; v_c number; v_d number; v_f number;
    v_dept_total_courses number := 0;
begin
    dbms_output.put_line('==================================================');
    dbms_output.put_line('course report for department: ' || nvl(p_department, 'ALL DEPARTMENTS'));
    dbms_output.put_line('==================================================');
    
    for r_course in c_courses loop
        v_dept_total_courses := v_dept_total_courses + 1;
        v_seats := fn_seats_left(r_course.course_id);
        
        v_graded_count := 0;
        v_avg_score := 0;
        v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
        
        for r_enr in c_enrollments(r_course.course_id) loop
            if r_enr.score is not null then
                v_graded_count := v_graded_count + 1;
                v_avg_score := v_avg_score + r_enr.score;
                
                if r_enr.grade = 'A' then v_a := v_a + 1;
                elsif r_enr.grade = 'B' then v_b := v_b + 1;
                elsif r_enr.grade = 'C' then v_c := v_c + 1;
                elsif r_enr.grade = 'D' then v_d := v_d + 1;
                elsif r_enr.grade = 'F' then v_f := v_f + 1;
                end if;
            end if;
        end loop;
        
        if v_graded_count > 0 then
            v_avg_score := round(v_avg_score / v_graded_count, 2);
        end if;
        
        dbms_output.put_line('code: ' || r_course.course_code || ' | name: ' || r_course.course_name);
        dbms_output.put_line('instructor: ' || r_course.instructor || ' | seats left: ' || v_seats);
        dbms_output.put_line('graded: ' || v_graded_count || ' | avg score: ' || v_avg_score);
        dbms_output.put_line('grades -> a:' || v_a || ' b:' || v_b || ' c:' || v_c || ' d:' || v_d || ' f:' || v_f);
        dbms_output.put_line('--------------------------------------------------');
    end loop;
    
    dbms_output.put_line('total courses in report: ' || v_dept_total_courses);
    dbms_output.put_line('==================================================');
end;
/