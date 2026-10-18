
-----SECTION A: Recap of previous Chapters
-- NAME: -Eric Kayihura 29719
         --Manzi Dickson 29703

-- A1 Summary: Lists students with an average score of 85 or above, showing their full name, 
-- count of graded courses, rounded average score, highest score, and RANK() ordered by rank.

SET SERVEROUTPUT on
select 
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS num_graded_courses,
    ROUND(AVG(e.score), 1) AS average_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS rank
from
    students s
join
    enrollments e ON s.student_id = e.student_id
where  
    e.score IS NOT NULL
GROUP BY 
    s.student_id, s.first_name, s.last_name
having
    AVG(e.score) >= 85
Order by 
    rank;
     
--- A2 Summary: Loops through course IDs 101 to 115 using SELECT INTO and %TYPE variables, 
-- prints course code, credits, enrollment count, and rounded fill rate, categorizes demand 
-- using CASE, counts each category using IF statements, and prints the final summary counts.
SET SERVEROUTPUT ON;

declare
    v_course_code      courses.course_code%TYPE;
    v_credits          courses.credits%TYPE;
    v_max_students     courses.max_students%TYPE;
    v_enrolled         NUMBER;
    v_fill_rate        NUMBER;
    v_label            VARCHAR2(30);
    
    v_low_count        NUMBER := 0;
    v_moderate_count   NUMBER := 0;
    v_high_count       NUMBER := 0;
begin
    FOR i IN 101..115 LOOP
        begin
            -- Fetch course details using SELECT INTO with %TYPE variables
            select course_code, credits, max_students
            into v_course_code, v_credits, v_max_students
            from courses
            where course_id = i;
            
            -- Count enrolled students for the course
            select count(*)
            into v_enrolled
            from enrollments
            where course_id = i;
            
            -- Calculate fill rate (handle potential division by zero if max_students is 0)
            IF v_max_students > 0 THEN
                v_fill_rate := ROUND((v_enrolled / v_max_students) * 100, 1);
            ELSE
                v_fill_rate := 0;
            END IF;
            
            -- Determine label using CASE based on fill rate
            v_label := CASE 
                WHEN v_fill_rate < 20 THEN 'Low Demand'
                WHEN v_fill_rate < 50 THEN 'Moderate Demand'
                ELSE 'High Demand'
            end;
            
            -- Use IF statements to keep a count for each label
            IF v_label = 'Low Demand' THEN
                v_low_count := v_low_count + 1;
            ELSIF v_label = 'Moderate Demand' THEN
                v_moderate_count := v_moderate_count + 1;
            ELSE
                v_high_count := v_high_count + 1;
            END IF;
            
            -- Print one line per course
            DBMS_OUTPUT.PUT_LINE('Course Code: ' || v_course_code || 
                                 ' | Credits: ' || v_credits || 
                                 ' | Enrolled: ' || v_enrolled || 
                                 ' | Fill Rate: ' || v_fill_rate || '%' || 
                                 ' | Demand: ' || v_label);
                                 
        exception
            when NO_DATA_FOUND then
                -- Skip if a course_id in the range 101..115 does not exist in the table
                null;
        end;
    end loop;
    
    -- Print the three counts after the loop
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('SUMMARY COUNTS OF COURSE DEMAND:');
    DBMS_OUTPUT.PUT_LINE('Low Demand (< 20%): ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand (20% to < 50%): ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand (>= 50%): ' || v_high_count);
end;
/     
     --SECTION B: Implicit Cursors

-- NAME: -Eric Kayihura 29719
         --Ntwari Bukombe Fiston 29703

     
 -- B1 Summary: Updates the status of graded enrollments in Mathematics department courses to 'Completed' 
-- using a subquery, checks and prints the affected row count using SQL%FOUND and SQL%ROWCOUNT, rolls back changes, and prints a confirmation message.

SET SERVEROUTPUT ON;

begin
    -- Perform the single UPDATE statement using a subquery for the Mathematics department
    update enrollments
    set status = 'Completed'
    where score IS NOT NULL
      AND course_id IN (
          select course_id 
          from courses 
          where department = 'Mathematics'
      );
    
    -- Check results using SQL%FOUND and SQL%ROWCOUNT
    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' enrollment(s) marked as Completed');
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    end if;
    
    -- Rollback changes as requested
    rollback;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');
end;
/
        
-- B2 Summary: Deletes an enrollment matching student and course ID variables, uses SQL%NOTFOUND 
-- to check if a row was affected and print the appropriate message, and rolls back the changes.

SET SERVEROUTPUT ON;

declare
    v_student_id   enrollments.student_id%TYPE := 1050; -- Change value here for second run (e.g., 105)
    v_course_id    enrollments.course_id%TYPE := 999;  -- Change value here for second run (e.g., 105)
begin
    -- Perform the DELETE statement matching both variables
    delete from enrollments
    where student_id = v_student_id
      and  course_id = v_course_id;
      
    -- Use SQL%NOTFOUND to check if any row was affected
    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    end if ;
    
    -- End run with ROLLBACK
    rollback;
end;
/
---- SECTION C: Open, Fetch, Close WITH %Rowtype

-- NAME: -Eric Kayihura 29719
        --Ntwari Bukombe Fiston 29703
        
--- C1:Declares an explicit cursor for the 2024-09-01 student cohort ordered by GPA, 
-- uses OPEN, a basic LOOP with FETCH and %NOTFOUND, and CLOSE to print a numbered list, 
-- total student count, and manually calculated average GPA.

SET SERVEROUTPUT ON;

declare
    -- Declare explicit cursor
    cursor c_cohort IS
        select student_id, first_name || ' ' || last_name AS full_name, email, gpa
        from students
        where enrollment_date = DATE '2024-09-01'
        order by gpa DESC;
        
    -- Declare record variable using %ROWTYPE
    v_student      c_cohort%ROWTYPE;
    
    -- Variables for numbering, total count, and manual average calculation
    v_counter      NUMBER := 0;
    v_total_gpa    NUMBER := 0;
    v_avg_gpa      NUMBER := 0;
begin
    -- Open the explicit cursor
    open c_cohort;
    
    -- Basic loop to fetch records
    loop
        fetch c_cohort INTO v_student;
        EXIT WHEN c_cohort%NOTFOUND;
        
        v_counter := v_counter + 1;
        
        -- Accumulate total GPA for manual average calculation inside the loop
        -- Handle potential NULL GPAs by treating them as 0 or skipping if needed
        v_total_gpa := v_total_gpa + NVL(v_student.gpa, 0);
        
        -- Print the numbered list line matching the required format
        DBMS_OUTPUT.PUT_LINE(v_counter || '. ' || v_student.full_name || 
                             ' (' || v_student.student_id || ') | ' || 
                             v_student.email || ' | GPA ' || 
                             TO_CHAR(v_student.gpa, '99.0'));
    END LOOP;
    
    -- Close the explicit cursor
    CLOSE c_cohort;
    
    -- Calculate cohort's average GPA manually (preventing division by zero if cohort is empty)
    IF v_counter > 0 THEN
        v_avg_gpa := v_total_gpa / v_counter;
    ELSE
        v_avg_gpa := 0;
    END IF;
    
    -- Print total number of students and average GPA summary
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students in Cohort: ' || v_counter);
    DBMS_OUTPUT.PUT_LINE('Cohort Average GPA: ' || TO_CHAR(v_avg_gpa, '99.0'));
END;
/
-- C2 Declares an explicit cursor over employees ordered by salary, checks %ISOPEN 
-- state before and after opening, uses %ROWCOUNT for line numbering and loop termination to print top 5 earners, 
-- prints final %ROWCOUNT value, closes the cursor, checks %ISOPEN a third time, and explains why %ROWCOUNT 
-- does not represent total table rows.

SET SERVEROUTPUT ON;

DECLARE
    -- Declare explicit cursor over employees ordered by salary descending
    CURSOR c_emp IS
        SELECT first_name || ' ' || last_name AS full_name, salary
        FROM employees
        ORDER BY salary DESC;
        
    v_emp          c_emp%ROWTYPE;
BEGIN
    -- 1. Before opening: check and print %ISOPEN state
    IF c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor State Before Open: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor State Before Open: FALSE');
    END IF;
    
    -- Open the cursor
    OPEN c_emp;
    
    -- 2. After opening: check and print %ISOPEN state
    IF c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor State After Open: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor State After Open: FALSE');
    END IF;
    
    DBMS_OUTPUT.PUT_LINE('--- Top 5 Earners ---');
    
    -- Loop using c_emp%ROWCOUNT to stop after 5 rows
    LOOP
        FETCH c_emp INTO v_emp;
        EXIT WHEN c_emp%NOTFOUND OR c_emp%ROWCOUNT > 5;
        
        -- Use c_emp%ROWCOUNT to number each line
        DBMS_OUTPUT.PUT_LINE(c_emp%ROWCOUNT || '. ' || v_emp.full_name || ' | Salary: ' || v_emp.salary);
    END LOOP;
    
    -- Print the value of %ROWCOUNT after the loop
    DBMS_OUTPUT.PUT_LINE('Value of %ROWCOUNT after loop: ' || c_emp%ROWCOUNT);
    
    -- Close the cursor
    CLOSE c_emp;
    
    -- 3. After closing: check and print %ISOPEN state a third time
    IF c_emp%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor State After Close: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor State After Close: FALSE');
    END IF;
END;
/


---SECTION D:Cursor For Loops and Cursors With Parameters
-- NAME: -Eric Kayihura 29719
         --Ntwari Bukombe Fiston 29703

-- D1 : Declares a parameterized cursor for student rosters ordered by score, uses a cursor 
-- FOR loop across specific courses (101, 103, 110) to print course headings, individual student scores/grades, 
-- and aggregate statistics including student count, graded count, and average graded score.

SET SERVEROUTPUT ON;

DECLARE
    -- Declare parameterized cursor
    CURSOR c_roster (p_course_id NUMBER) IS
        SELECT s.first_name || ' ' || s.last_name AS full_name, e.score, e.grade
        FROM enrollments e
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;
        
    v_course_name      courses.course_name%TYPE;
    v_total_students   NUMBER;
    v_graded_count     NUMBER;
    v_sum_score        NUMBER;
    v_avg_score        NUMBER;
    v_has_students     BOOLEAN;
BEGIN
    -- Loop through the specific course IDs: 101, 103, 110
    FOR r_course IN (SELECT course_id, course_name FROM courses WHERE course_id IN (101, 103, 110)) LOOP
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('Course: ' || r_course.course_name || ' (ID: ' || r_course.course_id || ')');
        DBMS_OUTPUT.PUT_LINE('========================================');
        
        v_total_students := 0;
        v_graded_count := 0;
        v_sum_score := 0;
        v_has_students := FALSE;
        
        -- Open and iterate through cursor FOR loop with parameter
        FOR r_student IN c_roster(r_course.course_id) LOOP
            v_has_students := TRUE;
            v_total_students := v_total_students + 1;
            
            -- Check if score is graded or NULL
            IF r_student.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_sum_score := v_sum_score + r_student.score;
                DBMS_OUTPUT.PUT_LINE('- ' || r_student.full_name || ' | Score: ' || r_student.score || ' | Grade: ' || r_student.grade);
            ELSE
                DBMS_OUTPUT.PUT_LINE('- ' || r_student.full_name || ' | Score: Not graded | Grade: ' || NVL(r_student.grade, 'N/A'));
            END IF;
        END LOOP;
        
        -- Handle course with no students vs summary statistics
        IF NOT v_has_students THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            IF v_graded_count > 0 THEN
                v_avg_score := v_sum_score / v_graded_count;
            ELSE
                v_avg_score := 0;
            END IF;
            
            DBMS_OUTPUT.PUT_LINE('----------------------------------------');
            DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_total_students);
            DBMS_OUTPUT.PUT_LINE('Number Graded: ' || v_graded_count);
            DBMS_OUTPUT.PUT_LINE('Average Graded Score: ' || TO_CHAR(v_avg_score, '999.9'));
        END IF;
        DBMS_OUTPUT.PUT_LINE(CHR(10)); -- Blank line between courses
    END LOOP;
END;
/
   -- D2: Uses an outer cursor FOR loop over departments to calculate average salary, 
-- opens a second parameterized cursor for employees earning above that average, prints employee 
-- details and salary difference, handles empty departments, and prints the total number of employees listed.


SET SERVEROUTPUT ON;

DECLARE
    -- Inner parameterized cursor for employees earning above department average
    CURSOR c_emp_above_avg (p_department VARCHAR2, p_min_salary NUMBER) IS
        SELECT first_name || ' ' || last_name AS full_name, salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;
        
    v_dept_avg         NUMBER;
    v_dept_staff_count NUMBER;
    v_total_listed     NUMBER := 0;
    v_has_staff        BOOLEAN;
    v_diff             NUMBER;
BEGIN
    -- Outer cursor FOR loop over departments
    FOR r_dept IN (SELECT DISTINCT department_name FROM departments) LOOP
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Department: ' || r_dept.department_name);
        
        -- Calculate average salary and check staff count for this department
        SELECT NVL(AVG(salary), 0), COUNT(*)
        INTO v_dept_avg, v_dept_staff_count
        FROM employees
        WHERE department = r_dept.department_name;
        
        IF v_dept_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Department Average Salary: ' || TO_CHAR(v_dept_avg, '999999.99'));
            
            v_has_staff := FALSE;
            
            -- Open second cursor passing department name and average salary as parameters
            FOR r_emp IN c_emp_above_avg(r_dept.department_name, v_dept_avg) LOOP
                v_has_staff := TRUE;
                v_total_listed := v_total_listed + 1;
                v_diff := r_emp.salary - v_dept_avg;
                
                DBMS_OUTPUT.PUT_LINE('  * ' || r_emp.full_name || 
                                     ' | Salary: ' || r_emp.salary || 
                                     ' | Above Avg by: ' || TO_CHAR(v_diff, '999999.99'));
            END LOOP;
            
            IF NOT v_has_staff THEN
                DBMS_OUTPUT.PUT_LINE('  (No staff earn above the department average)');
            END IF;
        END IF;
    END LOOP;
    
    -- Print total number of employees listed across all departments at the end
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Total Employees Listed Across All Departments: ' || v_total_listed);
END;
/


--SECTION E: One Cursor,Three reports

-- NAME: -Eric Kayihura 29719
         --Ntwari Bukombe Fiston 29703
         
-- E1: Declares a SYS_REFCURSOR variable and a report type selector, uses an IF/ELSIF block 
-- to dynamically open the cursor for different queries returning identical columns, fetches and prints 
-- records using a single common loop, displays total row count via %ROWCOUNT, and closes the cursor variable.

SET SERVEROUTPUT ON;

DECLARE
    -- Declare a weakly typed REF CURSOR variable
    v_cursor       SYS_REFCURSOR;
    
    -- Variable to hold the report type (change this to test 'HONOURS', 'PROBATION', 'NEW_INTAKE', or 'UNKNOWN')
    v_report       VARCHAR2(30) := 'HONOURS'; 
    
    -- Record structure to match the fetched columns (student_id, full name, gpa, enrollment_date)
    v_student_id   students.student_id%TYPE;
    v_full_name    VARCHAR2(101); -- adjustments based on first_name || ' ' || last_name
    v_gpa          students.gpa%TYPE;
    v_enr_date     students.enrollment_date%TYPE;
    
    v_is_opened    BOOLEAN := TRUE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('REPORT TYPE REQUESTED: ' || v_report);
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- Use IF/ELSIF to open the cursor variable FOR a different query depending on v_report
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR 
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;
            
    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR 
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;
            
    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR 
            SELECT student_id, first_name || ' ' || last_name AS full_name, gpa, enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;
            
    ELSE
        -- Any other value: print message without opening the cursor
        v_is_opened := FALSE;
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    -- If the cursor was successfully opened, fetch and print rows using one common loop
    IF v_is_opened THEN
        LOOP
            FETCH v_cursor INTO v_student_id, v_full_name, v_gpa, v_enr_date;
            EXIT WHEN v_cursor%NOTFOUND;
            
            DBMS_OUTPUT.PUT_LINE('- ID: ' || v_student_id || 
                                 ' | Name: ' || v_full_name || 
                                 ' | GPA: ' || NVL(TO_CHAR(v_gpa, '99.0'), 'N/A') || 
                                 ' | Enrolled: ' || TO_CHAR(v_enr_date, 'YYYY-MM-DD'));
        END LOOP;
        
        -- Print the total row count using the cursor variable's %ROWCOUNT before closing
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Total Rows Retrieved: ' || v_cursor%ROWCOUNT);
        
        -- Close the cursor variable
        CLOSE v_cursor;
    END IF;
    
    DBMS_OUTPUT.PUT_LINE(CHR(10));
END;
/

--SECTION F: Score Curve For Introduction To Programming
-- NAME: -Eric Kayihura 29719
         --Ntwari Bukombe Fiston 29703


-- F1: Declares an explicit cursor with FOR UPDATE over course 101 enrollments with scores below 80, 
-- applies a curve adding 3 extra points (capped at 100), recalculates letter grades based on the grading scale, 
-- updates rows using WHERE CURRENT OF, prints each change and the total count of curved enrollments, and rolls back the changes.

SET SERVEROUTPUT ON;

DECLARE
    -- Declare explicit cursor with FOR UPDATE clause locking score and grade columns
    CURSOR c_curve IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;
        
    v_new_score    enrollments.score%TYPE;
    v_new_grade    enrollments.grade%TYPE;
    v_count        NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('SCORE CURVE FOR COURSE 101');
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- Use a cursor FOR loop
    FOR r IN c_curve LOOP
        v_count := v_count + 1;
        
        -- Add 3 extra points, ensuring it never exceeds 100
        v_new_score := LEAST(r.score + 3, 100);
        
        -- Recalculate letter grade based on the scale provided
        IF v_new_score >= 90 THEN
            v_new_grade := 'A';
        ELSIF v_new_score >= 80 THEN
            v_new_grade := 'B';
        ELSIF v_new_score >= 70 THEN
            v_new_grade := 'C';
        ELSIF v_new_score >= 60 THEN
            v_new_grade := 'D';
        ELSE
            v_new_grade := 'F';
        END IF;
        
        -- Update using WHERE CURRENT OF cursor_name
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF c_curve;
        
        -- Print each change matching the requested output format
        DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' || 
                             r.score || ' (' || NVL(r.grade, 'N/A') || ') -> ' || 
                             v_new_score || ' (' || v_new_grade || ')');
    END LOOP;
    
    -- Print the total number of enrollments curved
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_count);
    
    -- End with ROLLBACK as requested
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back.');
END;
/


---SECTION G: Computer Science Course Performance Report
-- NAME: -Eric Kayihura 29719
         --Ntwari Bukombe Fiston 29703


-- G1: Uses an explicit outer cursor (OPEN, FETCH, CLOSE) over Computer Science courses ordered by course code, 
-- an inner parameterized cursor with a cursor FOR loop over enrollments, manually computes per-course score metrics, 
-- categorizes each course using a CASE statement based on average score, identifies below-average students, and prints a 
-- comprehensive performance report followed by a global summary.

SET SERVEROUTPUT ON;

DECLARE
    
    CURSOR c_cs_courses IS
        SELECT course_id, course_code, course_name, instructor, max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;
        
    
    CURSOR c_enrollments (p_course_id NUMBER) IS
        SELECT s.student_id, s.first_name || ' ' || s.last_name AS full_name, e.score
        FROM enrollments e
        JOIN students s ON e.student_id = s.student_id
        WHERE e.course_id = p_course_id;
        
   
    r_course           c_cs_courses%ROWTYPE;
    
   
    v_total_enrolled   NUMBER;
    v_graded_count     NUMBER;
    v_min_score        NUMBER;
    v_max_score        NUMBER;
    v_sum_score        NUMBER;
    v_avg_score        NUMBER;
    v_label            VARCHAR2(30);
    
   
    v_below_avg_names  VARCHAR2(4000);
    
    -- Global summary variables across all processed courses
    v_courses_processed   NUMBER := 0;
    v_total_below_avg_global NUMBER := 0;
    v_highest_avg_seen    NUMBER := -1;
    v_best_course_code    VARCHAR2(50) := 'None';
    v_best_course_name    VARCHAR2(100) := 'None';
    
    
    TYPE t_enrollment_rec IS RECORD (
        student_id   students.student_id%TYPE,
        full_name    VARCHAR2(101),
        score        enrollments.score%TYPE
    );
    TYPE t_enrollment_list IS TABLE OF t_enrollment_rec;
    v_enr_table        t_enrollment_list;
BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================================================');
    DBMS_OUTPUT.PUT_LINE('          COMPUTER SCIENCE DEPARTMENT PERFORMANCE REPORT            ');
    DBMS_OUTPUT.PUT_LINE('====================================================================');

    -- Open the explicit outer cursor
    OPEN c_cs_courses;
    
    LOOP
        FETCH c_cs_courses INTO r_course;
        EXIT WHEN c_cs_courses%NOTFOUND;
        
        v_courses_processed := v_courses_processed + 1;
        v_total_enrolled := 0;
        v_graded_count := 0;
        v_min_score := 999;
        v_max_score := -1;
        v_sum_score := 0;
        v_below_avg_names := '';
        
        -- Initialize collection for inner loop buffering
        v_enr_table := t_enrollment_list();
        
        -- Process inner cursor with parameter using a cursor FOR loop
        FOR r_enr IN c_enrollments(r_course.course_id) LOOP
            v_total_enrolled := v_total_enrolled + 1;
            
            -- Buffer the row into memory table
            v_enr_table.EXTEND;
            v_enr_table(v_enr_table.LAST).student_id := r_enr.student_id;
            v_enr_table(v_enr_table.LAST).full_name  := r_enr.full_name;
            v_enr_table(v_enr_table.LAST).score      := r_enr.score;
            
            -- Compute min, max, count, and sum for graded scores manually inside loop
            IF r_enr.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_sum_score := v_sum_score + r_enr.score;
                
                IF r_enr.score < v_min_score THEN
                    v_min_score := r_enr.score;
                END IF;
                IF r_enr.score > v_max_score THEN
                    v_max_score := r_enr.score;
                END IF;
            END IF;
        END LOOP;
        
        -- Compute average score
        IF v_graded_count > 0 THEN
            v_avg_score := v_sum_score / v_graded_count;
            
           
            IF v_avg_score >= 85 THEN
                v_label := 'Strong';
            ELSIF v_avg_score >= 75 THEN
                v_label := 'Satisfactory';
            ELSE
                v_label := 'Needs Attention';
            END IF;
            
           
            IF v_avg_score > v_highest_avg_seen THEN
                v_highest_avg_seen := v_avg_score;
                v_best_course_code := r_course.course_code;
                v_best_course_name := r_course.course_name;
            END IF;
        ELSE
            v_avg_score := 0;
            v_min_score := 0;
            v_max_score := 0;
            v_label := 'No results yet';
        END IF;
        
        -- Second pass over buffered rows to identify students scoring below the course average
        IF v_graded_count > 0 THEN
            FOR i IN 1..v_enr_table.COUNT LOOP
                IF v_enr_table(i).score IS NOT NULL AND v_enr_table(i).score < v_avg_score THEN
                    v_total_below_avg_global := v_total_below_avg_global + 1;
                    IF v_below_avg_names IS NULL THEN
                        v_below_avg_names := v_enr_table(i).full_name;
                    ELSE
                        v_below_avg_names := v_below_avg_names || ', ' || v_enr_table(i).full_name;
                    END IF;
                END IF;
            END LOOP;
        END IF;
        
        IF v_below_avg_names IS NULL THEN
            v_below_avg_names := 'None';
        END IF;
        

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Course Code & Name : ' || r_course.course_code || ' - ' || r_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor         : ' || NVL(r_course.instructor, 'TBA'));
        DBMS_OUTPUT.PUT_LINE('Enrollment Status  : ' || v_total_enrolled || ' enrolled / ' || r_course.max_students || ' max allowed');
        DBMS_OUTPUT.PUT_LINE('Graded Count       : ' || v_graded_count);
        DBMS_OUTPUT.PUT_LINE('Score Metrics      : Min = ' || v_min_score || ' | Max = ' || v_max_score || ' | Avg = ' || TO_CHAR(v_avg_score, '999.9'));
        DBMS_OUTPUT.PUT_LINE('Performance Label  : ' || v_label);
        DBMS_OUTPUT.PUT_LINE('Below Average Std. : ' || v_below_avg_names);
    END LOOP;
    
  
    CLOSE c_cs_courses;
    
    
    DBMS_OUTPUT.PUT_LINE('====================================================================');
    DBMS_OUTPUT.PUT_LINE('                     GLOBAL PERFORMANCE SUMMARY                     ');
    DBMS_OUTPUT.PUT_LINE('====================================================================');
    DBMS_OUTPUT.PUT_LINE('Total Courses Processed        : ' || v_courses_processed);
    
    IF v_courses_processed > 0 AND v_highest_avg_seen >= 0 THEN
        DBMS_OUTPUT.PUT_LINE('Highest Average Score Course   : ' || v_best_course_code || ' - ' || v_best_course_name || ' (Avg: ' || TO_CHAR(v_highest_avg_seen, '999.9') || ')');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Highest Average Score Course   : N/A');
    END IF;
    
    DBMS_OUTPUT.PUT_LINE('Total Below-Average Students   : ' || v_total_below_avg_global);
    DBMS_OUTPUT.PUT_LINE('====================================================================');
END;
/




















     
    