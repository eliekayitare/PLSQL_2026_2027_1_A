-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition, transcripts and course reports (R3, R6, R10)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================
create or replace package report_pkg
is
    function tuition_for_student(p_student_id in number) return number;

    function tuition_for_credits(p_credits in number) return number;

    procedure student_transcript(p_student_id in number);

    procedure course_report(p_department in varchar2 default null);
end report_pkg;
/

create or replace package body report_pkg
is
    -- -------------------------------------------
    -- FUNCTION : tuition_for_credits
    -- Purpose  : tuition for a number of credits
    -- Params   : p_credits (IN) number of credits
    -- Rules    : R10
    -- -------------------------------------------
    function tuition_for_credits(p_credits in number) return number
    is
    begin
        return p_credits * reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;

    -- -------------------------------------------
    -- FUNCTION : tuition_for_student
    -- Purpose  : tuition over the student's Active enrollments
    -- Params   : p_student_id (IN) the student
    -- Rules    : R10 (rate applied by tuition_for_credits)
    -- -------------------------------------------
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
    -- Params    : p_student_id (IN) the student
    -- Rules     : R6, R10
    -- -------------------------------------------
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
    -- Params    : p_department (IN) department name, NULL for all
    -- Rules     : R3, R6
    -- -------------------------------------------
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
end report_pkg;
/

set serveroutput on size unlimited
set linesize 200
set pagesize 100

select object_name, object_type, status
from user_objects
where object_name = 'REPORT_PKG'
order by object_type;

select b.student_id,
       b.baseline_tuition,
       report_pkg.tuition_for_student(b.student_id) as package_tuition,
       case
           when b.baseline_tuition = report_pkg.tuition_for_student(b.student_id) then 'MATCH'
           else 'DIFFERENT'
       end as check_result
from (select s.student_id,
             nvl(sum(c.credits), 0) * 150000 as baseline_tuition
      from STUDENTS s
      left join ENROLLMENTS e
          on e.student_id = s.student_id
          and e.status = 'Active'
      left join COURSES c
          on c.course_id = e.course_id
      where s.student_id between 1001 and 1010
      group by s.student_id) b
order by b.student_id;

begin
    report_pkg.student_transcript(1001);
    dbms_output.put_line('');
    report_pkg.student_transcript(1010);
    dbms_output.put_line('');
    report_pkg.student_transcript(9999);
end;
/

begin
    report_pkg.course_report('Computer Science');
end;
/

begin
    report_pkg.course_report;
end;
/
