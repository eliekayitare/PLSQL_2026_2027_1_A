-- phase 3: batch processing and course reports
-- purpose: recalculate gpas for students with enough graded enrollments
-- p_min_graded: in, minimum number of graded courses (default 1)
-- p_changed: out, number of students whose gpa changed
-- p_unchanged: out, number of eligible students whose gpa did not change
-- rules: uses a cursor for loop and the existing pr_recalculate_gpa procedure

SET SERVEROUTPUT ON;

create or replace procedure pr_recalculate_all_gpas (
    p_min_graded in number default 1,
    p_changed out number,
    p_unchanged out number
)
as
    v_old_gpa number;
    v_new_gpa number;
begin
    p_changed := 0;
    p_unchanged := 0;

    for student_record in (
        select s.student_id
        from students s
        join enrollments e on e.student_id = s.student_id
        where e.score is not null
        group by s.student_id
        having count(*) >= p_min_graded
        order by s.student_id
    ) loop
        pr_recalculate_gpa(student_record.student_id, v_old_gpa, v_new_gpa);

        if (v_old_gpa is null and v_new_gpa is not null)
           or (v_old_gpa is not null and v_new_gpa is null)
           or (v_old_gpa <> v_new_gpa) then
            p_changed := p_changed + 1;
        else
            p_unchanged := p_unchanged + 1;
        end if;
    end loop;
end;
/
create or replace procedure pr_course_report (
    p_department in varchar2 default null
)
as
    cursor course_cursor is
        select c.course_id, c.course_code, c.course_name, c.department,
               c.max_students
        from courses c
        where p_department is null or c.department = p_department
        order by c.course_code;

    cursor grade_cursor (p_course_id number) is
        select nvl(e.grade, 'Ungraded') as grade_label,
               count(*) as grade_count
        from enrollments e
        where e.course_id = p_course_id
          and e.status = 'Active'
        group by nvl(e.grade, 'Ungraded')
        order by grade_label;

    v_enrolled number;
    v_graded number;
    v_course_count number := 0;
    v_graded_total number := 0;
begin
    dbms_output.put_line('COURSE REPORT: ' || nvl(p_department, 'All departments'));

    for course_record in course_cursor loop
        v_course_count := v_course_count + 1;

        select count(*), count(e.score)
        into v_enrolled, v_graded
        from enrollments e
        where e.course_id = course_record.course_id
          and e.status = 'Active';

        v_graded_total := v_graded_total + v_graded;

        dbms_output.put_line('----------------------------------------');
        dbms_output.put_line(course_record.course_code || ' - ' || course_record.course_name);
        dbms_output.put_line('Department: ' || course_record.department);
        dbms_output.put_line('Enrolled: ' || v_enrolled || ' / ' || course_record.max_students);
        dbms_output.put_line('Graded: ' || v_graded);

        for grade_record in grade_cursor(course_record.course_id) loop
            dbms_output.put_line('  ' || grade_record.grade_label || ': ' || grade_record.grade_count);
        end loop;
    end loop;

    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Courses: ' || v_course_count);
    dbms_output.put_line('Graded records: ' || v_graded_total);
end;
/

select object_name, status
from user_objects
where object_type = 'PROCEDURE'
  and object_name in ('PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
order by object_name;
