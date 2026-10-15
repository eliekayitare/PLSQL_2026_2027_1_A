set serveroutput on

-- ===========================================
-- TASK A1: Top Students by Average Score
-- Student: Shema Remy | ID: 29059
-- ===========================================

-- Only graded enrollments are counted (score is not null).
-- HAVING keeps the 85+ averages and RANK() orders them from best to worst
select s.first_name || ' ' || s.last_name as full_name,
       count(e.score) as graded_courses,
       round(avg(e.score), 1) as average_score,
       max(e.score) as highest_score,
       rank() over (order by avg(e.score) desc) as score_rank
from students s
join enrollments e on e.student_id = s.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
having avg(e.score) >= 85
order by score_rank;








-- ===========================================
-- TASK A2: Course Demand Report (FOR loop + SELECT INTO)
-- Student: Shema Remy | ID: 29059
-- ===========================================

declare
    v_course_code courses.course_code%type;
    v_credits courses.credits%type;
    v_max_students courses.max_students%type;
    v_enrolled number;
    v_fill_rate number;
    v_demand varchar2(20);
    v_low_count number := 0;
    v_moderate_count number := 0;
    v_high_count number := 0;
begin
    for v_course_id in 101..115 loop
        -- one query for the course details and one to count its students
        select course_code, credits, max_students
        into v_course_code, v_credits, v_max_students
        from courses
        where course_id = v_course_id;

        select count(*) into v_enrolled
        from enrollments
        where course_id = v_course_id;

        v_fill_rate := round(v_enrolled / v_max_students * 100, 1);

        -- label from the fill rate
        v_demand :=
        case
            when v_fill_rate < 20 then 'Low Demand'
            when v_fill_rate < 50 then 'Moderate Demand'
            else 'High Demand'
        end;

        -- keep a count for each label
        if v_demand = 'Low Demand' then
            v_low_count := v_low_count + 1;
        elsif v_demand = 'Moderate Demand' then
            v_moderate_count := v_moderate_count + 1;
        else
            v_high_count := v_high_count + 1;
        end if;

        dbms_output.put_line(v_course_code || ' | Credits: ' || v_credits || ' | Enrolled: ' || v_enrolled || ' | Fill rate: ' || to_char(v_fill_rate, 'FM990.0') || '% | ' || v_demand);
    end loop;

    dbms_output.put_line('Low Demand: ' || v_low_count);
    dbms_output.put_line('Moderate Demand: ' || v_moderate_count);
    dbms_output.put_line('High Demand: ' || v_high_count);
end;
/







-- ===========================================
-- TASK B1: SQL%ROWCOUNT and SQL%FOUND
-- Student: Shema Remy | ID: 29059
-- ===========================================

begin
    -- the subquery finds the Mathematics courses so I don't type their ids
    update enrollments
    set status = 'Completed'
    where score is not null
    and course_id in (select course_id from courses where department = 'Mathematics');

    -- the implicit cursor attributes must be checked right after the UPDATE
    if sql%found then
        dbms_output.put_line(sql%rowcount || ' enrollment(s) marked as Completed');
    else
        dbms_output.put_line('No enrollments updated');
    end if;

    -- ROLLBACK undoes the update so the lab data stays the same.
    -- COMMIT would have saved the new status permanently for everyone
    rollback;
    dbms_output.put_line('Changes rolled back');
end;
/








-- ===========================================
-- TASK B2: SQL%NOTFOUND (run 1: student 1050, course 999)
-- Student: Shema Remy | ID: 29059
-- ===========================================

declare
    v_student_id enrollments.student_id%type := 1050;
    v_course_id enrollments.course_id%type := 999;
begin
    delete from enrollments
    where student_id = v_student_id
    and course_id = v_course_id;

    -- nothing deleted means the implicit cursor found no row
    if sql%notfound then
        dbms_output.put_line('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    else
        dbms_output.put_line('Enrollment removed');
    end if;

    -- SQL%ISOPEN is always FALSE because Oracle opens the implicit cursor,
    -- runs the statement and closes it automatically before we can check it.
    -- COMMIT would have made the delete permanent
    rollback;
end;
/








-- ===========================================
-- TASK B2: SQL%NOTFOUND (run 2: student 1050, course 105)
-- Student: Shema Remy | ID: 29059
-- ===========================================

declare
    v_student_id enrollments.student_id%type := 1050;
    v_course_id enrollments.course_id%type := 105;
begin
    delete from enrollments
    where student_id = v_student_id
    and course_id = v_course_id;

    if sql%notfound then
        dbms_output.put_line('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    else
        dbms_output.put_line('Enrollment removed');
    end if;

    -- same rule as run 1: ROLLBACK brings the enrollment back,
    -- COMMIT would have deleted it for good
    rollback;
end;
/








-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student: Shema Remy | ID: 29059
-- ===========================================

declare
    -- every student who joined on 2024-09-01, best GPA first
    cursor c_cohort is
        select student_id, first_name || ' ' || last_name as full_name, email, gpa
        from students
        where enrollment_date = date '2024-09-01'
        order by gpa desc;

    v_student c_cohort%rowtype;
    v_total_students number := 0;
    v_gpa_sum number := 0;
begin
    open c_cohort;

    loop
        fetch c_cohort into v_student;
        exit when c_cohort%notfound;

        -- keep the totals while we read each row
        v_total_students := v_total_students + 1;
        v_gpa_sum := v_gpa_sum + v_student.gpa;

        dbms_output.put_line(v_total_students || '. ' || v_student.full_name || ' (' || v_student.student_id || ') | ' || v_student.email || ' | GPA ' || to_char(v_student.gpa, 'FM0.0'));
    end loop;

    close c_cohort;

    dbms_output.put_line('Total students: ' || v_total_students);

    -- the average is worked out here, not with AVG
    if v_total_students > 0 then
        dbms_output.put_line('Average GPA: ' || to_char(v_gpa_sum / v_total_students, 'FM0.00'));
    end if;

exception
    -- if something fails while the cursor is open, close it before leaving
    when others then
        if c_cohort%isopen then
            close c_cohort;
        end if;
        raise;
end;
/







-- ===========================================
-- TASK C2: Cursor Attributes
-- Student: Shema Remy | ID: 29059
-- ===========================================

declare
    cursor c_top_earners is
        select first_name, last_name, salary
        from employees
        order by salary desc;

    v_employee c_top_earners%rowtype;

    -- small helper so I don't repeat the same IF three times
    procedure show_state is
    begin
        if c_top_earners%isopen then
            dbms_output.put_line('Cursor state: OPEN');
        else
            dbms_output.put_line('Cursor state: CLOSED');
        end if;
    end show_state;
begin
    show_state;
    open c_top_earners;
    show_state;

    loop
        fetch c_top_earners into v_employee;
        exit when c_top_earners%notfound;

        -- %rowcount is the line number
        dbms_output.put_line(c_top_earners%rowcount || '. ' || v_employee.first_name || ' ' || v_employee.last_name || ' | RWF ' || to_char(v_employee.salary, 'FM9,999,999'));

        -- and it also tells us when we reached the top 5
        exit when c_top_earners%rowcount = 5;
    end loop;

    -- %rowcount only counts the rows fetched so far. We stopped after 5,
    -- so it is not the number of employees in the table
    dbms_output.put_line('Rows fetched: ' || c_top_earners%rowcount);

    close c_top_earners;
    show_state;

exception
    when others then
        if c_top_earners%isopen then
            close c_top_earners;
        end if;
        raise;
end;
/







-- ===========================================
-- TASK D1: Course Roster (cursor with a parameter)
-- Student: Shema Remy | ID: 29059
-- ===========================================

declare
    -- ungraded students go last because of NULLS LAST
    cursor c_roster(p_course_id number) is
        select s.first_name || ' ' || s.last_name as full_name, e.score, e.grade
        from enrollments e
        join students s on s.student_id = e.student_id
        where e.course_id = p_course_id
        order by e.score desc nulls last;

    v_student_count number;
    v_graded_count number;
    v_score_sum number;
begin
    -- one pass for each course asked in the task
    for v_course in (select course_id, course_name
                     from courses
                     where course_id in (101, 103, 110)
                     order by course_id) loop

        dbms_output.put_line('===== ' || v_course.course_name || ' =====');

        -- reset the counters for every new course
        v_student_count := 0;
        v_graded_count := 0;
        v_score_sum := 0;

        for v_student in c_roster(v_course.course_id) loop
            v_student_count := v_student_count + 1;

            if v_student.score is not null then
                v_graded_count := v_graded_count + 1;
                v_score_sum := v_score_sum + v_student.score;
            end if;

            dbms_output.put_line(v_student.full_name || ' | Score: ' || nvl(to_char(v_student.score), 'Not graded') || ' | Grade: ' || nvl(v_student.grade, '-'));
        end loop;

        if v_student_count = 0 then
            dbms_output.put_line('No students enrolled');
        else
            dbms_output.put_line('Students: ' || v_student_count);
            dbms_output.put_line('Graded: ' || v_graded_count);

            -- only divide when at least one score exists
            if v_graded_count > 0 then
                dbms_output.put_line('Average graded score: ' || to_char(v_score_sum / v_graded_count, 'FM990.0'));
            else
                dbms_output.put_line('Average graded score: n/a');
            end if;
        end if;
    end loop;
end;
/







-- ===========================================
-- TASK D2: Staff Above Their Department Average
-- Student: Shema Remy | ID: 29059
-- ===========================================

declare
    -- gives the employees of one department who earn more than a limit
    cursor c_above_average(p_department varchar2, p_min_salary number) is
        select first_name, last_name, salary
        from employees
        where department = p_department
        and salary > p_min_salary
        order by salary desc;

    v_average_salary number;
    v_total_listed number := 0;
begin
    for v_department in (select department_name from departments order by department_name) loop

        dbms_output.put_line('===== ' || v_department.department_name || ' =====');

        -- AVG gives NULL when the department has no employees
        select avg(salary) into v_average_salary
        from employees
        where department = v_department.department_name;

        if v_average_salary is null then
            dbms_output.put_line('No staff in this department');
        else
            dbms_output.put_line('Average salary: RWF ' || to_char(v_average_salary, 'FM9,999,990.00'));

            -- the average becomes the minimum salary for the second cursor
            for v_employee in c_above_average(v_department.department_name, v_average_salary) loop
                v_total_listed := v_total_listed + 1;
                dbms_output.put_line(v_employee.first_name || ' ' || v_employee.last_name || ' | RWF ' || to_char(v_employee.salary, 'FM9,999,999') || ' | Above average by RWF ' || to_char(v_employee.salary - v_average_salary, 'FM9,999,990.00'));
            end loop;
        end if;
    end loop;

    dbms_output.put_line('Total employees listed: ' || v_total_listed);
end;
/






-- ===========================================
-- TASK E1: One Cursor, Three Reports
-- Student: Shema Remy | ID: 29059
-- ===========================================

-- To run the four cases, change v_report to 'HONOURS', 'PROBATION',
-- 'NEW_INTAKE' and then to something else like 'TEST'
declare
    v_cursor sys_refcursor;
    v_report varchar2(20) := 'HONOURS';
    v_student_id students.student_id%type;
    -- A concatenated first and last name has no single source column for %TYPE.
    v_full_name varchar2(100);
    v_gpa students.gpa%type;
    v_enrollment_date students.enrollment_date%type;
begin
    -- same columns in every query, so one fetch loop can read them all
    if v_report = 'HONOURS' then
        open v_cursor for
            select student_id, first_name || ' ' || last_name, gpa, enrollment_date
            from students
            where gpa >= 3.7
            order by gpa desc;
    elsif v_report = 'PROBATION' then
        open v_cursor for
            select student_id, first_name || ' ' || last_name, gpa, enrollment_date
            from students
            where gpa < 3.0
            order by gpa asc;
    elsif v_report = 'NEW_INTAKE' then
        open v_cursor for
            select student_id, first_name || ' ' || last_name, gpa, enrollment_date
            from students
            where enrollment_date >= date '2024-09-01'
            order by enrollment_date desc;
    else
        dbms_output.put_line('Unknown report type');
    end if;

    -- the cursor was only opened for the three known reports
    if v_cursor%isopen then
        dbms_output.put_line('Report: ' || v_report);

        loop
            fetch v_cursor into v_student_id, v_full_name, v_gpa, v_enrollment_date;
            exit when v_cursor%notfound;

            dbms_output.put_line(v_student_id || ' | ' || rpad(v_full_name, 20) || ' | GPA ' || to_char(v_gpa, 'FM0.0') || ' | ' || to_char(v_enrollment_date, 'DD-MON-YY'));
        end loop;

        dbms_output.put_line('Rows fetched: ' || v_cursor%rowcount);
        close v_cursor;
    end if;

exception
    when others then
        if v_cursor%isopen then
            close v_cursor;
        end if;
        raise;
end;
/





-- ===========================================
-- TASK F1: Score Curve with FOR UPDATE and WHERE CURRENT OF
-- Student: Shema Remy | ID: 29059
-- ===========================================

declare
    -- FOR UPDATE locks these rows while we work on them.
    -- It stops another session from changing the same scores at the same time.
    -- The locks are released when we COMMIT or ROLLBACK
    cursor c_curve is
        select student_id, score, grade
        from enrollments
        where course_id = 101
        and score is not null
        and score < 80
        for update of score, grade;

    v_new_score enrollments.score%type;
    v_new_grade enrollments.grade%type;
    v_curved number := 0;
begin
    for v_enrollment in c_curve loop
        -- add 3 points but never go above 100
        v_new_score := least(v_enrollment.score + 3, 100);

        -- grade scale from Assignment 2
        v_new_grade :=
        case
            when v_new_score >= 90 then 'A'
            when v_new_score >= 80 then 'B'
            when v_new_score >= 70 then 'C'
            when v_new_score >= 60 then 'D'
            else 'F'
        end;

        -- update the exact row the cursor is on
        update enrollments
        set score = v_new_score, grade = v_new_grade
        where current of c_curve;

        v_curved := v_curved + 1;

        dbms_output.put_line('Student ' || v_enrollment.student_id || ': ' || v_enrollment.score || ' (' || nvl(v_enrollment.grade, '-') || ') -> ' || v_new_score || ' (' || v_new_grade || ')');
    end loop;

    dbms_output.put_line('Enrollments curved: ' || v_curved);

    -- ROLLBACK undoes the curve and releases the locks.
    -- COMMIT would have saved the new scores for good
    rollback;
end;
/






-- ===========================================
-- TASK G1: Computer Science Course Performance Report
-- Student: Shema Remy | ID: 29059
-- ===========================================

declare
    -- outer cursor: the Computer Science courses in course code order
    cursor c_courses is
        select course_id, course_code, course_name, instructor, max_students
        from courses
        where department = 'Computer Science'
        order by course_code;

    -- inner cursor: the enrollments of one course
    cursor c_enrollments(p_course_id number) is
        select s.first_name || ' ' || s.last_name as full_name, e.score
        from enrollments e
        join students s on s.student_id = e.student_id
        where e.course_id = p_course_id;

    v_course c_courses%rowtype;
    v_enrolled number;
    v_graded number;
    v_score_sum number;
    v_min_score number;
    v_max_score number;
    v_average number;
    v_label varchar2(20);
    v_below_count number;

    -- numbers for the final summary
    v_courses_processed number := 0;
    v_best_course varchar2(100);
    v_best_average number;
    v_total_below number := 0;
begin
    open c_courses;

    loop
        fetch c_courses into v_course;
        exit when c_courses%notfound;

        v_courses_processed := v_courses_processed + 1;

        -- reset the figures for each course
        v_enrolled := 0;
        v_graded := 0;
        v_score_sum := 0;
        v_min_score := null;
        v_max_score := null;
        v_average := null;
        v_below_count := 0;

        -- first pass: count the students and collect the score figures
        for v_enrollment in c_enrollments(v_course.course_id) loop
            v_enrolled := v_enrolled + 1;

            if v_enrollment.score is not null then
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + v_enrollment.score;

                if v_min_score is null or v_enrollment.score < v_min_score then
                    v_min_score := v_enrollment.score;
                end if;

                if v_max_score is null or v_enrollment.score > v_max_score then
                    v_max_score := v_enrollment.score;
                end if;
            end if;
        end loop;

        if v_graded > 0 then
            v_average := v_score_sum / v_graded;
        end if;

        -- label from the average
        v_label :=
        case
            when v_graded = 0 then 'No results yet'
            when v_average >= 85 then 'Strong'
            when v_average >= 75 then 'Satisfactory'
            else 'Needs Attention'
        end;

        dbms_output.put_line('===== ' || v_course.course_code || ' - ' || v_course.course_name || ' =====');
        dbms_output.put_line('Instructor: ' || v_course.instructor);
        dbms_output.put_line('Enrolled: ' || v_enrolled || ' / ' || v_course.max_students);
        dbms_output.put_line('Graded: ' || v_graded);
        dbms_output.put_line('Minimum score: ' || nvl(to_char(v_min_score), 'n/a'));
        dbms_output.put_line('Maximum score: ' || nvl(to_char(v_max_score), 'n/a'));
        dbms_output.put_line('Average score: ' || nvl(to_char(v_average, 'FM990.00'), 'n/a'));
        dbms_output.put_line('Result: ' || v_label);

        -- second pass: the average is known now, so we can find who is below it
        if v_graded > 0 then
            dbms_output.put_line('Below the course average:');

            for v_enrollment in c_enrollments(v_course.course_id) loop
                if v_enrollment.score is not null and v_enrollment.score < v_average then
                    v_below_count := v_below_count + 1;
                    dbms_output.put_line('  ' || v_enrollment.full_name || ' (' || v_enrollment.score || ')');
                end if;
            end loop;

            if v_below_count = 0 then
                dbms_output.put_line('  None');
            end if;

            v_total_below := v_total_below + v_below_count;

            -- remember the course with the best average
            if v_best_average is null or v_average > v_best_average then
                v_best_average := v_average;
                v_best_course := v_course.course_code || ' - ' || v_course.course_name;
            end if;
        end if;
    end loop;

    close c_courses;

    dbms_output.put_line('===== SUMMARY =====');
    dbms_output.put_line('Courses processed: ' || v_courses_processed);
    dbms_output.put_line('Highest average: ' || nvl(v_best_course, 'n/a') || ' (' || nvl(to_char(v_best_average, 'FM990.00'), 'n/a') || ')');
    dbms_output.put_line('Below-average students: ' || v_total_below);

exception
    when others then
        if c_courses%isopen then
            close c_courses;
        end if;
        raise;
end;
/

