-- ===========================================
-- script : 03_procedures.sql
-- purpose : phase 2 - core procedures for auca registrar module
-- ===========================================

-- ===========================================
-- procedure: pr_log_action
-- purpose : inserts an action row into registrar_log
-- params  : p_action in, p_student_id in, p_course_id in default null, p_details in default null
-- rules   : r8
-- ===========================================
create or replace procedure pr_log_action (
    p_action in registrar_log.action%type,
    p_student_id in registrar_log.student_id%type,
    p_course_id in registrar_log.course_id%type default null,
    p_details in registrar_log.details%type default null
) is
begin
    insert into registrar_log (log_id, action, student_id, course_id, details)
    values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id, p_details);
end;
/


-- ===========================================
-- procedure: pr_round_score
-- purpose : rounds score to nearest 0.5
-- params  : p_score in out number
-- rules   : r5
-- ===========================================
create or replace procedure pr_round_score (
    p_score in out number
) is
begin
    if p_score is not null then
        p_score := round(p_score * 2) / 2;
    end if;
end;
/


-- ===========================================
-- procedure: pr_enroll_student
-- purpose : enrolls a student in a course if valid, or logs rejection
-- params  : p_student_id in number, p_course_id in number, p_message out varchar2
-- rules   : r1, r2, r3, r4, r8, r9
-- ===========================================
create or replace procedure pr_enroll_student (
    p_student_id in students.student_id%type,
    p_course_id in courses.course_id%type,
    p_message out varchar2
) is
    v_check varchar2(100);
    v_name varchar2(100);
    v_code varchar2(20);
begin
    v_check := fn_can_enroll(p_student_id, p_course_id);
    
    if v_check = 'ok' then
        insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
        values (enrollment_seq.nextval, p_student_id, p_course_id, sysdate, 'Active');
        
        select first_name || ' ' || last_name into v_name from students where student_id = p_student_id;
        select course_code into v_code from courses where course_id = p_course_id;
        
        pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled successfully');
        p_message := 'Enrolled: ' || v_name || ' in ' || v_code;
    else
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
        p_message := 'Rejected: ' || v_check;
    end if;
end;
/


-- ===========================================
-- procedure: pr_record_score
-- purpose : records and rounds a score, updates letter grade, checks validity
-- params  : p_enrollment_id in number, p_score in number, p_message out varchar2
-- rules   : r5, r6, r8
-- ===========================================
create or replace procedure pr_record_score (
    p_enrollment_id in enrollments.enrollment_id%type,
    p_score in number,
    p_message out varchar2
) is
    v_s_id students.student_id%type;
    v_c_id courses.course_id%type;
    v_rounded number;
    v_grade varchar2(2);
begin
    if p_score < 0 or p_score > 100 then
        begin
            select student_id, course_id into v_s_id, v_c_id
            from enrollments where enrollment_id = p_enrollment_id;
        exception
            when no_data_found then v_s_id := null; v_c_id := null;
        end;
        pr_log_action('SCORE_REJECTED', v_s_id, v_c_id, 'Score out of range: ' || p_score);
        p_message := 'Rejected, score unchanged';
        return;
    end if;
    
    v_rounded := p_score;
    pr_round_score(v_rounded);
    v_grade := fn_letter_grade(v_rounded);
    
    update enrollments
    set score = v_rounded, grade = v_grade
    where enrollment_id = p_enrollment_id;
    
    if sql%rowcount = 0 then
        pr_log_action('SCORE_REJECTED', null, null, 'Enrollment ID not found: ' || p_enrollment_id);
        p_message := 'Rejected, enrollment not found';
    else
        select student_id, course_id into v_s_id, v_c_id
        from enrollments where enrollment_id = p_enrollment_id;
        
        pr_log_action('SCORE', v_s_id, v_c_id, 'Score saved: ' || v_rounded || ' (' || v_grade || ')');
        p_message := 'Score saved: ' || v_rounded || ' (' || v_grade || ')';
    end if;
end;
/


-- ===========================================
-- procedure: pr_recalculate_gpa
-- purpose : recalculates student gpa based on rule r7
-- params  : p_student_id in number, p_old_gpa out number, p_new_gpa out number
-- rules   : r7, r8
-- ===========================================
create or replace procedure pr_recalculate_gpa (
    p_student_id in students.student_id%type,
    p_old_gpa out students.gpa%type,
    p_new_gpa out students.gpa%type
) is
    v_avg number;
begin
    select nvl(gpa, 0) into p_old_gpa
    from students where student_id = p_student_id;
    
    v_avg := fn_student_average(p_student_id);
    
    if v_avg is null then
        p_new_gpa := p_old_gpa;
        return;
    end if;
    
    p_new_gpa := round(least(v_avg / 25, 4.00), 2);
    
    if p_old_gpa != p_new_gpa then
        update students
        set gpa = p_new_gpa
        where student_id = p_student_id;
        
        pr_log_action('GPA_UPDATE', p_student_id, null, 'GPA changed from ' || p_old_gpa || ' to ' || p_new_gpa);
    end if;
exception
    when no_data_found then
        p_old_gpa := null;
        p_new_gpa := null;
end;
/