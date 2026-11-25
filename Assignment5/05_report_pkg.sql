-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition calculation and printed reports (R7, R10)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : Kelly Tuyisenge | ID: 28417
-- ===========================================
create or replace package report_pkg
is
    function tuition_for_student (p_student_id in number) return number;
    function tuition_for_credits (p_credits in number) return number;

    procedure student_transcript (p_student_id in number);
    procedure course_report (p_department in varchar2 default null);
end report_pkg;
/

create or replace package body report_pkg
is
    -- -------------------------------------------------
    -- tuition_for_credits
    -- Purpose : tuition for a number of credits
    -- Param   : p_credits - total credits (null counts as 0)
    -- Rules   : R10 (rate from reg_constants_pkg)
    -- -------------------------------------------------
    function tuition_for_credits (p_credits in number) return number
    is
    begin
        return nvl(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;

    -- -------------------------------------------------
    -- tuition_for_student
    -- Purpose : tuition over the student's active enrollments
    -- Param   : p_student_id
    -- Rules   : R10; calls tuition_for_credits; 0 when no enrollments
    -- -------------------------------------------------
    function tuition_for_student (p_student_id in number) return number
    is
        v_credits number;
    begin
        select nvl(sum(c.credits), 0)
        into v_credits
        from enrollments e
        join courses c on c.course_id = e.course_id
        where e.student_id = p_student_id
          and e.status = reg_constants_pkg.c_enroll_status_active;

        return tuition_for_credits(v_credits);
    end tuition_for_student;

    -- -------------------------------------------------
    -- student_transcript
    -- Purpose : print one line per enrollment, then gpa, credits, tuition
    -- Param   : p_student_id
    -- Rules   : R6 (grade from score), R7, R10; cursor for loop
    -- -------------------------------------------------
    procedure student_transcript (p_student_id in number)
    is
        v_exists  number;
        v_gpa     students.gpa%type;
        v_credits number := 0;
    begin
        select count(*)
        into v_exists
        from students
        where student_id = p_student_id;

        if v_exists = 0 then
            dbms_output.put_line('Student ' || p_student_id || ' not found');
            return;
        end if;

        dbms_output.put_line('TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (id ' || p_student_id || ')');
        dbms_output.put_line(rpad('CODE', 10) || rpad('COURSE', 34)
                             || rpad('CR', 4) || rpad('SCORE', 12) || 'GRADE');

        for r in (select c.course_code, c.course_name, c.credits,
                         e.score, e.status
                  from enrollments e
                  join courses c on c.course_id = e.course_id
                  where e.student_id = p_student_id
                  order by c.course_code)
        loop
            dbms_output.put_line(
                rpad(nvl(r.course_code, '-'), 10)
                || rpad(substr(r.course_name, 1, 32), 34)
                || rpad(to_char(r.credits), 4)
                || rpad(nvl(to_char(r.score, 'FM990.0'), 'Not graded'), 12)
                || nvl(reg_util_pkg.letter_grade(r.score), '-'));

            if r.status = reg_constants_pkg.c_enroll_status_active then
                v_credits := v_credits + nvl(r.credits, 0);
            end if;
        end loop;

        select gpa
        into v_gpa
        from students
        where student_id = p_student_id;

        dbms_output.put_line('GPA           : ' || nvl(to_char(v_gpa, 'FM0.00'), 'n/a'));
        dbms_output.put_line('Total credits : ' || v_credits);
        dbms_output.put_line('Tuition       : '
                             || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    end student_transcript;

    -- -------------------------------------------------
    -- course_report
    -- Purpose : seats left and grade distribution for each course
    -- Param   : p_department - one department, or all when null
    -- Rules   : R6 (letter_grade); outer explicit cursor, inner cursor
    --           with a parameter
    -- -------------------------------------------------
    procedure course_report (p_department in varchar2 default null)
    is
        cursor c_courses (p_dept in varchar2) is
            select course_id, course_code, course_name, department
            from courses
            where p_dept is null
               or upper(department) = upper(p_dept)
            order by course_code;

        cursor c_enr (p_course_id in number) is
            select score
            from enrollments
            where course_id = p_course_id;

        v_course  c_courses%rowtype;
        v_letter  varchar2(2);
        v_a       number;
        v_b       number;
        v_c       number;
        v_d       number;
        v_f       number;
        v_ungr    number;
        v_printed number := 0;
    begin
        open c_courses(p_department);
        loop
            fetch c_courses into v_course;
            exit when c_courses%notfound;

            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungr := 0;

            for e in c_enr(v_course.course_id) loop
                v_letter := reg_util_pkg.letter_grade(e.score);
                case v_letter
                    when 'A' then v_a := v_a + 1;
                    when 'B' then v_b := v_b + 1;
                    when 'C' then v_c := v_c + 1;
                    when 'D' then v_d := v_d + 1;
                    when 'F' then v_f := v_f + 1;
                    else v_ungr := v_ungr + 1;
                end case;
            end loop;

            dbms_output.put_line(rpad(v_course.course_code, 10)
                || rpad(substr(v_course.course_name, 1, 28), 30)
                || 'seats left ' || lpad(to_char(reg_util_pkg.seats_left(v_course.course_id)), 3)
                || ' | A ' || v_a || ' B ' || v_b || ' C ' || v_c
                || ' D ' || v_d || ' F ' || v_f || ' ungraded ' || v_ungr);

            v_printed := v_printed + 1;
        end loop;
        close c_courses;

        if v_printed = 0 then
            dbms_output.put_line('No courses found for department: ' || p_department);
        end if;
    end course_report;
end report_pkg;
/

show errors package report_pkg
show errors package body report_pkg

select object_name, object_type, status
from user_objects
where object_name = 'REPORT_PKG'
order by object_type;

-- tuition for students 1001 to 1010, to compare with the phase 0 baseline
select s.student_id,
       reg_util_pkg.student_name(s.student_id) as full_name,
       report_pkg.tuition_for_student(s.student_id) as tuition
from students s
where s.student_id between 1001 and 1010
order by s.student_id;
