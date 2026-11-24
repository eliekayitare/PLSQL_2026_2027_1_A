
create or replace package report_pkg as

    function tuition_for_credits(p_credits number)
     return number deterministic;


    function tuition_for_student(p_student_id number)
     return number;


    procedure student_transcript(p_student_id in number);


    procedure course_report(p_department in varchar2 default null);



end report_pkg;

/


create or replace package body report_pkg as

    -- calculate tuition based on credits
    function tuition_for_credits(
        p_credits number
    ) return number deterministic
    is
    begin
        return p_credits *
            reg_constants_pkg.c_tuition_per_credit;
    end tuition_for_credits;


    -- calculate total student tuition
    function tuition_for_student(
        p_student_id number
    ) return number
    is
        v_credits number;
    begin
        select nvl(sum(c.credits), 0)
        into v_credits
        from enrollments e
        join courses c
            on e.course_id = c.course_id
        where e.student_id = p_student_id
          and e.status = reg_constants_pkg.c_status_active;

        return tuition_for_credits(v_credits);

    end tuition_for_student;


    -- display student transcript
    procedure student_transcript(
        p_student_id in number
    )
    is
        v_gpa number;
        v_total_credits number := 0;
    begin
        select gpa
        into v_gpa
        from students
        where student_id = p_student_id;

        dbms_output.put_line('STUDENT TRANSCRIPT');
        

        dbms_output.put_line('Student ID: ' || p_student_id);

        dbms_output.put_line('Student name: ' || reg_util_pkg.student_name(p_student_id));

        dbms_output.put_line('GPA: ' || v_gpa);

    

        for rec in (
            select c.course_code, c.credits,
                   e.score, e.grade
            from enrollments e
            join courses c
                on e.course_id = c.course_id
            where e.student_id = p_student_id
              and e.status = reg_constants_pkg.c_status_active
            order by c.course_code
        )
        loop
            dbms_output.put_line( rec.course_code || ' | Credits: ' || rec.credits || ' | Score: ' || nvl(to_char(rec.score), 'N/A') || ' | Grade: ' || nvl(rec.grade, 'Not Graded'));
            v_total_credits := v_total_credits + rec.credits;

        end loop;

        dbms_output.put_line(   'Total credits: ' || v_total_credits);

        dbms_output.put_line('Total tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));

    exception
        when no_data_found then
            dbms_output.put_line('STUDENT NOT FOUND');

    end student_transcript;


    procedure course_report(
        p_department in varchar2
    )
    is
        cursor cur_courses is
            select course_id, course_code,
                   department, max_students, credits
            from courses
            where p_department is null
               or upper(department) = upper(p_department)
            order by department, course_code;

    
        cursor cur_students(p_course_id number) is
            select s.student_id, s.first_name,
                   s.last_name, e.score, e.grade
            from students s
            join enrollments e
                on s.student_id = e.student_id
            where e.course_id = p_course_id
              and e.status = reg_constants_pkg.c_status_active
            order by s.student_id;

        v_course cur_courses%rowtype;
        v_student cur_students%rowtype;

    begin
        dbms_output.put_line('COURSE REPORT');

        dbms_output.put_line('Department: ' || nvl(p_department, 'All Departments'));

        open cur_courses;

        loop
            fetch cur_courses into v_course;
            exit when cur_courses%notfound;

            dbms_output.put_line('Course: ' || v_course.course_code);

            dbms_output.put_line(    'Department: ' || v_course.department);

            dbms_output.put_line(    'Credits: ' || v_course.credits);

            dbms_output.put_line(   'Maximum students: ' || v_course.max_students);

            dbms_output.put_line('Available seats: ' || reg_util_pkg.seats_left(v_course.course_id));

            open cur_students(v_course.course_id);

            loop
                fetch cur_students into v_student;
                exit when cur_students%notfound;

                dbms_output.put_line(v_student.student_id || ' | ' || reg_util_pkg.student_name(v_student.first_name,v_student.last_name) ||' | Score: ' ||nvl(to_char(v_student.score), 'N/A') ||' | Grade: ' ||nvl(v_student.grade, 'Not Graded'));

            end loop;
            close cur_students;

        end loop;

        close cur_courses;

    end course_report;


end report_pkg;


/
