-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition, transcripts, course reports and the
--           enrollment audit report (R3, R6, R7, R10)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report, audit_report
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================
create or replace package report_pkg
is
    function tuition_for_student(p_student_id in number) return number;

    function tuition_for_credits(p_credits in number) return number;

    procedure student_transcript(p_student_id in number);

    procedure course_report(p_department in varchar2 default null);

    procedure audit_report(p_since in timestamp default trunc(systimestamp));
end report_pkg;
/


create or replace package body report_pkg
is
   
    function tuition_for_credits(p_credits in number) return number
    is
    begin
        return p_credits * reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;

    
    function tuition_for_student(p_student_id in number) return number
    is
        v_credits number;
    begin
        select nvl(sum(c.credits), 0)
        into v_credits
        from ENROLLMENTS e
        join COURSES c
            on c.course_id = e.course_id
        where e.student_id = p_student_id
        and e.status = reg_constants_pkg.c_enrollment_active;

        return tuition_for_credits(v_credits);
    end tuition_for_student;

    -- -------------------------------------------
    -- PROCEDURE : student_transcript
    -- Purpose   : prints one line per course, then GPA, credits, tuition
    
    procedure student_transcript(p_student_id in number)
    is
        cursor c_enrollments is
            select c.course_code, c.course_name, c.credits, e.score, e.status
            from ENROLLMENTS e
            join COURSES c
                on c.course_id = e.course_id
            where e.student_id = p_student_id
            order by c.course_code;

        v_gpa           STUDENTS.gpa%type;
        v_total_credits number := 0;
        v_course_count  number := 0;
        v_score_text    varchar2(20);
    begin
        begin
            select gpa
            into v_gpa
            from STUDENTS
            where student_id = p_student_id;
        exception
            when no_data_found then
                dbms_output.put_line('Transcript: student ' || p_student_id || ' not found');
                return;
        end;

        dbms_output.put_line('Transcript: ' || reg_util_pkg.student_name(p_student_id) || ' (' || p_student_id || ')');
        dbms_output.put_line(rpad('Code', 10) || rpad('Course', 32) || rpad('Credits', 9) || rpad('Score', 12) || 'Grade');

        for r in c_enrollments loop
            v_course_count := v_course_count + 1;

            if r.score is null then
                v_score_text := 'Not graded';
            else
                v_score_text := to_char(r.score);
            end if;

            if r.status = reg_constants_pkg.c_enrollment_active then
                v_total_credits := v_total_credits + r.credits;
            end if;

            dbms_output.put_line(rpad(r.course_code, 10) || rpad(r.course_name, 32) || rpad(r.credits, 9)
                                 || rpad(v_score_text, 12) || nvl(reg_util_pkg.letter_grade(r.score), '-'));
        end loop;

        if v_course_count = 0 then
            dbms_output.put_line('No enrollments');
        end if;

        dbms_output.put_line('GPA           : ' || nvl(to_char(v_gpa, 'fm0.00'), 'none'));
        dbms_output.put_line('Total credits : ' || v_total_credits);
        dbms_output.put_line('Tuition       : ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    end student_transcript;

    -- -------------------------------------------
    -- PROCEDURE : course_report
    -- Purpose   : seats left and grade distribution per course
   
    procedure course_report(p_department in varchar2 default null)
    is
        cursor c_courses is
            select course_id, course_code, course_name
            from COURSES
            where p_department is null
            or department = p_department
            order by course_code;

        cursor c_enrollments(cp_course_id number) is
            select score
            from ENROLLMENTS
            where course_id = cp_course_id
            and status = reg_constants_pkg.c_enrollment_active;

        v_course_id    COURSES.course_id%type;
        v_course_code  COURSES.course_code%type;
        v_course_name  COURSES.course_name%type;
        v_a            number;
        v_b            number;
        v_c            number;
        v_d            number;
        v_f            number;
        v_ungraded     number;
        v_course_count number := 0;
    begin
        dbms_output.put_line('Course report: ' || nvl(p_department, 'All departments'));

        open c_courses;
        loop
            fetch c_courses into v_course_id, v_course_code, v_course_name;
            exit when c_courses%notfound;

            v_course_count := v_course_count + 1;
            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            for r in c_enrollments(v_course_id) loop
                if r.score is null then
                    v_ungraded := v_ungraded + 1;
                else
                    case reg_util_pkg.letter_grade(r.score)
                        when 'A' then v_a := v_a + 1;
                        when 'B' then v_b := v_b + 1;
                        when 'C' then v_c := v_c + 1;
                        when 'D' then v_d := v_d + 1;
                        when 'F' then v_f := v_f + 1;
                        else null;
                    end case;
                end if;
            end loop;

            dbms_output.put_line(rpad(v_course_code, 10) || rpad(v_course_name, 32)
                                 || 'Seats left: ' || reg_util_pkg.seats_left(v_course_id));
            dbms_output.put_line('    A ' || v_a || ' | B ' || v_b || ' | C ' || v_c || ' | D ' || v_d
                                 || ' | F ' || v_f || ' | Not graded ' || v_ungraded);
        end loop;
        close c_courses;

        if v_course_count = 0 then
            dbms_output.put_line('No courses found for this department');
        end if;
    end course_report;

    -- -------------------------------------------
    -- PROCEDURE : audit_report
    -- Purpose   : prints every change to each audited enrollment since p_since
  
    procedure audit_report(p_since in timestamp default trunc(systimestamp))
    is
        cursor c_enrollments is
            select distinct a.enrollment_id, a.student_id, c.course_code
            from ENROLLMENT_AUDIT a
            left join COURSES c
                on c.course_id = a.course_id
            where a.changed_at >= p_since
            order by a.enrollment_id;

        cursor c_changes(p_enrollment_id number) is
            select action, old_status, new_status, old_score, new_score,
                   old_grade, new_grade, changed_by, changed_at
            from ENROLLMENT_AUDIT
            where enrollment_id = p_enrollment_id
            and changed_at >= p_since
            order by changed_at, audit_id;

        v_enrollment_id ENROLLMENT_AUDIT.enrollment_id%type;
        v_student_id    ENROLLMENT_AUDIT.student_id%type;
        v_course_code   COURSES.course_code%type;
        v_inserts       number := 0;
        v_updates       number := 0;
        v_deletes       number := 0;
        v_enrollments   number := 0;
    begin
        dbms_output.put_line('Audit report since ' || to_char(p_since, 'dd-mon-yyyy hh24:mi:ss'));

        open c_enrollments;
        loop
            fetch c_enrollments into v_enrollment_id, v_student_id, v_course_code;
            exit when c_enrollments%notfound;

            v_enrollments := v_enrollments + 1;
            dbms_output.put_line('Enrollment ' || v_enrollment_id || ' | '
                                 || reg_util_pkg.student_name(v_student_id) || ' | ' || nvl(v_course_code, '-'));

            for r in c_changes(v_enrollment_id) loop
                case r.action
                    when 'I' then v_inserts := v_inserts + 1;
                    when 'U' then v_updates := v_updates + 1;
                    when 'D' then v_deletes := v_deletes + 1;
                    else null;
                end case;

                dbms_output.put_line('    ' || r.action
                                     || ' | status ' || nvl(r.old_status, '-') || ' -> ' || nvl(r.new_status, '-')
                                     || ' | score ' || nvl(to_char(r.old_score), '-') || ' -> ' || nvl(to_char(r.new_score), '-')
                                     || ' | grade ' || nvl(r.old_grade, '-') || ' -> ' || nvl(r.new_grade, '-')
                                     || ' | by ' || r.changed_by || ' at ' || to_char(r.changed_at, 'hh24:mi:ss'));
            end loop;
        end loop;
        close c_enrollments;

        if v_enrollments = 0 then
            dbms_output.put_line('No audit rows since ' || to_char(p_since, 'dd-mon-yyyy hh24:mi:ss'));
        end if;

        dbms_output.put_line('Inserts: ' || v_inserts || ' | Updates: ' || v_updates || ' | Deletes: ' || v_deletes);
    end audit_report;
end report_pkg;
/

set serveroutput on size unlimited
set linesize 200
set pagesize 100

select object_name, object_type, status
from user_objects
where object_name = 'REPORT_PKG'
order by object_type;

declare
    v_enrollment_id ENROLLMENTS.enrollment_id%type;
begin
    update ENROLLMENTS set score = score where enrollment_id = 16;

    insert into ENROLLMENTS (enrollment_id, student_id, course_id)
    values (enrollment_seq.nextval, 1010, 103);

    select enrollment_id
    into v_enrollment_id
    from ENROLLMENTS
    where student_id = 1010
    and course_id = 103;

    update ENROLLMENTS set score = 87.3 where enrollment_id = v_enrollment_id;
    delete from ENROLLMENTS where enrollment_id = v_enrollment_id;

    report_pkg.audit_report;
    dbms_output.put_line('');
    report_pkg.student_transcript(1001);
end;
/

rollback;

select count(*) as audit_rows_after_rollback from ENROLLMENT_AUDIT;
