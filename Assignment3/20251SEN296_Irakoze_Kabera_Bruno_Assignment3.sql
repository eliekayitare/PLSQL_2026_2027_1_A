-- ===========================================
-- TASK A1: Students with Average Score >= 85
-- ===========================================
set serveroutput on;
select
    full_name,
    graded_courses,
    round(average_score, 1) as average_score,
    highest_score,
    rank() over (order by average_score desc) as score_rank
from (
    select
        s.first_name || ' ' || s.last_name as full_name,
        count(e.score) as graded_courses,
        avg(e.score) as average_score,
        max(e.score) as highest_score
    from students s
    join enrollments e
        on s.student_id = e.student_id
    where e.score is not null
    group by s.student_id, s.first_name, s.last_name
    having avg(e.score) >= 85
)
order by score_rank;

-- ===========================================
-- TASK A2: Course Fill Rate
-- ===========================================

set serveroutput on;
declare
    v_course_code   courses.course_code%type;
    v_credits       courses.credits%type;
    v_max_students  courses.max_students%TYPE;
    v_enrolled      number;
    v_fill_rate     number;
    v_demand        varchar2(30);
    v_low_count     number := 0;
    v_moderate_count number := 0;
    v_high_count    number := 0;
begin

    for v_course_id in 101..115 loop

        select
            course_code,
            credits,
            max_students
        into
            v_course_code,
            v_credits,
            v_max_students
        from courses
        where course_id = v_course_id;

        select count(*)
        into v_enrolled
        from enrollments
        where course_id = v_course_id;

        v_fill_rate := round((v_enrolled / v_max_students) * 100,1);
        v_demand :=
            case
                when v_fill_rate < 20 then 'Low Demand'
                when v_fill_rate < 50 then 'Moderate Demand'
                else 'High Demand'
            end;

        if v_demand = 'Low Demand' then
            v_low_count := v_low_count + 1;
        elsif v_demand = 'Moderate Demand' then
            v_moderate_count := v_moderate_count + 1;
        else
            v_high_count := v_high_count + 1;
        end if;

        dbms_output.put_line(v_course_code || ' | Credits: ' || v_credits || ' | Enrolled: ' ||v_enrolled || ' | Fill Rate: ' ||v_fill_rate || '% | ' ||v_demand);

    end loop;
    dbms_output.put_line('--------------------------------');
    dbms_output.put_line('Low Demand: ' || v_low_count);
    dbms_output.put_line('Moderate Demand: ' || v_moderate_count);
    dbms_output.put_line('High Demand: ' || v_high_count);

end;
/

-- ===========================================
-- TASK B1: SQL%FOUND and SQL%ROWCOUNT
-- ===========================================
set serveroutput on;
begin

    update enrollments
    set status = 'Completed'
    where score is not null
      and course_id in (
          select course_id
          from courses
          where department = 'Mathematics'
      );

    if sql%found then
       dbms_output.put_line(sql%rowcount || ' enrollment(s) marked as Completed');
    else
        dbms_output.put_line('No enrollments updated');
    end if;

    rollback;

    dbms_output.put_line('Changes rolled back');

end;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND  (run 1: student 1050, course 999)
-- ===========================================
declare
  v_student_id enrollments.student_id%type := 1050;
  v_course_id  enrollments.course_id%type  := 999;
begin
  delete from enrollments
  where  student_id = v_student_id and course_id = v_course_id;

  if sql%notfound then
    dbms_output.put_line('No enrollment found for student ' || v_student_id ||' in course ' || v_course_id);
  else
    dbms_output.put_line('Enrollment removed');
  end if;
  -- SQL%ISOPEN is always FALSE because Oracle opens the implicit cursor,
  -- executes the statement and closes it automatically before control returns.
  -- COMMIT would have made the delete permanent.
  rollback;
end;
/

-- ===========================================
-- TASK B2: SQL%NOTFOUND  (run 2: student 1050, course 105)
-- ===========================================
declare
  v_student_id enrollments.student_id%type := 1050;
  v_course_id  enrollments.course_id%type  := 105;
begin
  delete from enrollments
  where  student_id = v_student_id and course_id = v_course_id;

  if sql%notfound then
    dbms_output.put_line('No enrollment found for student ' || v_student_id ||' in course ' || v_course_id);
  else
    dbms_output.put_line('Enrollment removed');
  end if;
  rollback;
end;
/


set serveroutput on;
-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- ===========================================

declare

    cursor student_cursor is
        select
            student_id,
            first_name || ' ' || last_name as full_name,
            email,
            gpa
        from students
        where enrollment_date = date '2024-09-01'
        order by gpa desc;

    v_student student_cursor%ROWTYPE;

    v_total number := 0;
    v_gpa_sum number := 0;

begin

    open student_cursor;

    loop

        fetch student_cursor into v_student;

        EXIT when student_cursor%NOTFOUND;

        v_total := v_total + 1;
        v_gpa_sum := v_gpa_sum + v_student.gpa;

        dbms_output.put_line(v_total || '. ' ||v_student.full_name ||' (' || v_student.student_id || ') | ' ||v_student.email ||' | GPA ' ||TO_CHAR(v_student.gpa, 'FM0.0') );

    end loop;

    close student_cursor;

    dbms_output.put_line('------------------------------');
    dbms_output.put_line('Total students: ' || v_total);

    if v_total > 0 then
        dbms_output.put_line('Average GPA: ' ||ROUND(v_gpa_sum / v_total, 2));
    else
        dbms_output.put_line('Average GPA: 0');
    end if;

end;
/


set serveroutput on;
-- ===========================================
-- TASK C2: Cursor Attributes
-- ===========================================

declare

    cursor employee_cursor is
        select
            employee_id,
            first_name,
            last_name,
            salary
        from employees
        order by salary desc;

    v_employee employee_cursor%ROWTYPE;

begin

    if employee_cursor%ISOPEN then
        dbms_output.put_line('Cursor is OPEN');
    else
        dbms_output.put_line('Cursor is CLOSED');
    end if;

    open employee_cursor;

    if employee_cursor%ISOPEN then
        dbms_output.put_line('Cursor is OPEN');
    end if;

    loop

        fetch employee_cursor into v_employee;

        EXIT when employee_cursor%NOTFOUND
              or employee_cursor%ROWCOUNT >= 5;

        dbms_output.put_line(employee_cursor%ROWCOUNT || '. ' ||v_employee.first_name || ' ' || v_employee.last_name ||' | Salary: ' ||v_employee.salary);

    end loop;

    dbms_output.put_line('Rows fetched: ' || employee_cursor%ROWCOUNT );

    close employee_cursor;

    if employee_cursor%ISOPEN then
        dbms_output.put_line('Cursor is OPEN');
    else
        dbms_output.put_line('Cursor is CLOSED');
    end if;

end;
/


set serveroutput on;
-- ===========================================
-- TASK D1: Parameterized Cursor - Course Roster
-- ===========================================

declare

    cursor roster_cursor (p_course_id courses.course_id%type) IS
        select
            s.first_name || ' ' || s.last_name AS full_name,
            e.score,
            e.grade
        from students s
        join enrollments e
            on s.student_id = e.student_id
        where e.course_id = p_course_id
        order by
            case when e.score is null then 1 else 0 end,
            e.score desc;

    v_course_name courses.course_name%type;

    v_total number;
    v_graded number;
    v_score_sum number;

begin

    for course_rec in (
        select course_id, course_name
        from courses
        where course_id IN (101, 103, 110)
        order by course_id
    ) loop

        dbms_output.put_line('Course: ' || course_rec.course_name);
        dbms_output.put_line('--------------------------------');

        v_total := 0;
        v_graded := 0;
        v_score_sum := 0;

        for student_rec in roster_cursor(course_rec.course_id) loop

            v_total := v_total + 1;

            if student_rec.score is null then

                dbms_output.put_line(student_rec.full_name ||' | Not graded');

            else
                v_graded := v_graded + 1;
                v_score_sum := v_score_sum + student_rec.score;
                dbms_output.put_line(student_rec.full_name ||' | Score: ' ||student_rec.score ||' | Grade: ' ||student_rec.grade);
            end if;
        end loop;
        if v_total = 0 then
            dbms_output.put_line('No students enrolled');
        else

            dbms_output.put_line('Number of students: ' || v_total);

            dbms_output.put_line('Number graded: ' || v_graded);

            if v_graded > 0 then
                dbms_output.put_line('Average score: ' ||ROUND(v_score_sum / v_graded, 1));
            else
                dbms_output.put_line('Average score: No graded scores');
            end if;

        end if;

    end loop;

end;
/


set serveroutput on;
-- ===========================================
-- TASK D2: Staff Above Department Average
-- ===========================================

declare

    cursor employee_cursor (
        p_department employees.department%type,
        p_min_salary employees.salary%type
    ) is
        select
            employee_id,
            first_name,
            last_name,
            salary
        from employees
        where department = p_department
          and salary > p_min_salary
        order by salary desc;

    v_average_salary number;
    v_found boolean;
    v_total_listed number := 0;

begin

    for dept_rec in (
        select department_name
        from departments
        order by department_name
    ) loop

        select avg(salary)
        into v_average_salary
        from employees
        where department = dept_rec.department_name;

        v_found := FALSE;

        dbms_output.put_line('Department: ' || dept_rec.department_name);
        dbms_output.put_line('Average salary: ' ||NVL(ROUND(v_average_salary, 2), 0));

        if v_average_salary is not null then

            for emp_rec in employee_cursor(
                dept_rec.department_name,
                v_average_salary
            ) loop

                v_found := TRUE;
                v_total_listed := v_total_listed + 1;

                dbms_output.put_line(emp_rec.first_name || ' ' ||emp_rec.last_name ||' | Salary: ' ||emp_rec.salary ||' | Above average by: ' ||ROUND(emp_rec.salary - v_average_salary,2));

            end loop;

        end if;

        if not v_found then
            dbms_output.put_line('No staff in this department');
        end if;

    end loop;

   
    dbms_output.put_line('Total employees listed: ' || v_total_listed);

end;
/


set serveroutput on;
-- ===========================================
-- TASK E1: SYS_REFCURSOR - Three Reports
-- ===========================================

declare

    v_cursor SYS_REFCURSOR;

    v_report varchar2(20) := 'HONOURS';

    v_student_id students.student_id%type;
    v_full_name varchar2(101);
    v_gpa students.gpa%type;
    v_enrollment_date students.enrollment_date%type;

begin

    if v_report = 'HONOURS' then

        open v_cursor for
            select
                student_id,
                first_name || ' ' || last_name,
                gpa,
                enrollment_date
            from students
            where gpa >= 3.7
            order by gpa desc;

    elsif v_report = 'PROBATION' then

        open v_cursor for
            select
                student_id,
                first_name || ' ' || last_name,
                gpa,
                enrollment_date
            from students
            where gpa < 3.0
            order by gpa asc;

    elsif v_report = 'NEW_INTAKE' then

        open v_cursor for
            select
                student_id,
                first_name || ' ' || last_name,
                gpa,
                enrollment_date
            from students
            where enrollment_date >= date '2024-09-01'
            order by enrollment_date desc;

    else

       dbms_output.put_line('Unknown report type');
        return;

    end if;


    loop

        fetch v_cursor into
            v_student_id,
            v_full_name,
            v_gpa,
            v_enrollment_date;

        exit when v_cursor%NOTFOUND;

        dbms_output.put_line(v_student_id || ' | ' ||v_full_name || ' | GPA ' ||v_gpa || ' | ' ||TO_CHAR(v_enrollment_date, 'YYYY-MM-DD'));

    end loop;

    dbms_output.put_line('Rows returned: ' || v_cursor%ROWCOUNT);

    close v_cursor;
end;
/

-- ===========================================
-- TASK F1: FOR UPDATE and WHERE CURRENT OF
-- ===========================================

DECLARE

    CURSOR curve_cursor IS
        SELECT
            student_id,
            score,
            grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score NUMBER;
    v_new_grade VARCHAR2(2);
    v_count NUMBER := 0;

BEGIN

    FOR rec IN curve_cursor LOOP

        v_new_score := LEAST(rec.score + 3, 100);

        v_new_grade :=
            CASE
                WHEN v_new_score >= 90 THEN 'A'
                WHEN v_new_score >= 80 THEN 'B'
                WHEN v_new_score >= 70 THEN 'C'
                WHEN v_new_score >= 60 THEN 'D'
                ELSE 'F'
            END;

        UPDATE enrollments
        SET
            score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF curve_cursor;

        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE('Student ' || rec.student_id ||': ' || rec.score ||' (' || rec.grade || ')' ||' -> ' || v_new_score ||' (' || v_new_grade || ')');

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Enrollments curved: ' || v_count);

    ROLLBACK;

END;
/


-- ===========================================
-- TASK G1: Computer Science Course Performance
-- ===========================================

DECLARE

    -- Outer explicit cursor.
    CURSOR course_cursor IS
        SELECT
            course_id,
            course_code,
            course_name,
            instructor,
            max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;


    -- Inner parameterized cursor.
    CURSOR enrollment_cursor (
        p_course_id enrollments.course_id%TYPE
    ) IS
        SELECT
            s.first_name || ' ' || s.last_name AS full_name,
            e.score
        FROM enrollments e
        JOIN students s
            ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id;


    v_course course_cursor%ROWTYPE;

    v_enrolled NUMBER;
    v_graded NUMBER;
    v_score_sum NUMBER;
    v_min_score NUMBER;
    v_max_score NUMBER;
    v_average NUMBER;

    v_below_average NUMBER;

    v_courses_processed NUMBER := 0;
    v_total_below_average NUMBER := 0;

    v_best_course VARCHAR2(100);
    v_best_average NUMBER := -1;

BEGIN

    OPEN course_cursor;

    LOOP

        FETCH course_cursor INTO v_course;

        EXIT WHEN course_cursor%NOTFOUND;

        v_courses_processed := v_courses_processed + 1;

        v_enrolled := 0;
        v_graded := 0;
        v_score_sum := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_average := NULL;
        v_below_average := 0;


        ------------------------------------------------
        -- First pass: calculate course statistics
        ------------------------------------------------

        FOR enrollment_rec IN
            enrollment_cursor(v_course.course_id)
        LOOP

            v_enrolled := v_enrolled + 1;

            IF enrollment_rec.score IS NOT NULL THEN

                v_graded := v_graded + 1;
                v_score_sum :=
                    v_score_sum + enrollment_rec.score;

                IF v_min_score IS NULL
                   OR enrollment_rec.score < v_min_score
                THEN
                    v_min_score := enrollment_rec.score;
                END IF;

                IF v_max_score IS NULL
                   OR enrollment_rec.score > v_max_score
                THEN
                    v_max_score := enrollment_rec.score;
                END IF;

            END IF;

        END LOOP;


        ------------------------------------------------
        -- Calculate average
        ------------------------------------------------

        IF v_graded > 0 THEN

            v_average :=
                v_score_sum / v_graded;

        END IF;


        ------------------------------------------------
        -- Print course information
        ------------------------------------------------

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code ||' - ' ||v_course.course_name);

        DBMS_OUTPUT.PUT_LINE('Instructor: ' ||v_course.instructor);

        DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled ||' / ' ||v_course.max_students);

        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);


        IF v_graded > 0 THEN

            DBMS_OUTPUT.PUT_LINE('Minimum: ' ||ROUND(v_min_score, 1));
                     DBMS_OUTPUT.PUT_LINE('Maximum: ' ||ROUND(v_max_score, 1));

            DBMS_OUTPUT.PUT_LINE('Average: ' || ROUND(v_average, 1));


            ------------------------------------------------
            -- Determine course label
            ------------------------------------------------

            CASE

                WHEN v_average >= 85 THEN
                    DBMS_OUTPUT.PUT_LINE('Label: Strong');

                WHEN v_average >= 75 THEN
                    DBMS_OUTPUT.PUT_LINE('Label: Satisfactory');

                ELSE
                    DBMS_OUTPUT.PUT_LINE('Label: Needs Attention');

            END CASE;


            ------------------------------------------------
            -- Find students below course average
            -- Second use of the same parameterized cursor
            ------------------------------------------------

            DBMS_OUTPUT.PUT_LINE('Students below average:');

            FOR enrollment_rec IN
                enrollment_cursor(v_course.course_id)
            LOOP

                IF enrollment_rec.score IS NOT NULL
                   AND enrollment_rec.score < v_average
                THEN

                    DBMS_OUTPUT.PUT_LINE('  - ' ||enrollment_rec.full_name ||' | ' ||enrollment_rec.score);

                    v_below_average :=
                        v_below_average + 1;

                END IF;

            END LOOP;


            v_total_below_average :=
                v_total_below_average +
                v_below_average;


            ------------------------------------------------
            -- Track highest average course
            ------------------------------------------------

            IF v_average > v_best_average THEN

                v_best_average := v_average;
                v_best_course := v_course.course_code ||' - ' || v_course.course_name;

            END IF;

        ELSE

            DBMS_OUTPUT.PUT_LINE('Minimum: No results');

            DBMS_OUTPUT.PUT_LINE('Maximum: No results');

            DBMS_OUTPUT.PUT_LINE('Average: No results');

            DBMS_OUTPUT.PUT_LINE('Label: No results yet');

        END IF;

    END LOOP;


    CLOSE course_cursor;


    ------------------------------------------------
    -- Final summary
    ------------------------------------------------

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(
        '========== SUMMARY =========='
    );

    DBMS_OUTPUT.PUT_LINE('Courses processed: ' ||v_courses_processed);

    IF v_best_course IS NOT NULL THEN

        DBMS_OUTPUT.PUT_LINE('Highest average course: ' || v_best_course ||' | Average: ' || ROUND(v_best_average, 1));

    ELSE

        DBMS_OUTPUT.PUT_LINE('Highest average course: No results');

    END IF;

    DBMS_OUTPUT.PUT_LINE('Total below-average students: ' ||v_total_below_average);

END;
/