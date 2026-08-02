NAMES:MUREKATETE Joyce ID:20252SEN475
      MURISA Francine ID:20252SEN235

         PL/SQL ASSIGNMENT3



HOW WE OPERATED ON ASSIGNMENT 3 AND THE RESULTS WE GOT

SECTION A: SQL Queries and Loops
A1-- Student Performance Analysis
Query used:SELECT
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.score) AS graded_courses,
       ROUND(AVG(e.score), 1) AS average_score,
       MAX(e.score) AS highest_score,
       RANK() OVER (
           ORDER BY AVG(e.score) DESC
       ) AS student_rank
   FROM students s
   JOIN enrollments e
       ON s.student_id = e.student_id
   WHERE e.score IS NOT NULL
   GROUP BY
       s.student_id,
      s.first_name,
       s.last_name
   HAVING AVG(e.score) >= 85
   ORDER BY student_rank;

RESULTS:The query returned 22 students who met the average-score requirement. Chloe Lopez ranked first with an average score of 94.5

A2-- Course Enrollment Analysis

Query used: DECLARE
    v_course_code courses.course_code%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_fill_rate NUMBER;
    v_demand VARCHAR2(20);

    v_low_count NUMBER := 0;
    v_moderate_count NUMBER := 0;
    v_high_count NUMBER := 0;

BEGIN
    FOR i IN 101..115 LOOP

        SELECT c.course_code,
               c.credits,
               c.max_students,
               (SELECT COUNT(*)
                FROM enrollments e
                WHERE e.course_id = c.course_id)
        INTO v_course_code,
             v_credits,
             v_max_students,
             v_enrolled
        FROM courses c
        WHERE c.course_id = i;

        v_fill_rate := ROUND(
            v_enrolled / v_max_students * 100, 1
        );

        CASE
            WHEN v_fill_rate < 20 THEN
                v_demand := 'Low Demand';
            WHEN v_fill_rate < 50 THEN
                v_demand := 'Moderate Demand';
            ELSE
                v_demand := 'High Demand';
        END CASE;

        IF v_demand = 'Low Demand' THEN
            v_low_count := v_low_count + 1;
        ELSIF v_demand = 'Moderate Demand' THEN
            v_moderate_count := v_moderate_count + 1;
        ELSE
            v_high_count := v_high_count + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code ||
            ' | Credits: ' || v_credits ||
            ' | Enrolled: ' || v_enrolled ||
            ' | Fill Rate: ' || v_fill_rate || '%' ||
            ' | ' || v_demand
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-----------------------------');
    DBMS_OUTPUT.PUT_LINE('Low Demand courses: ' || v_low_count);
    DBMS_OUTPUT.PUT_LINE('Moderate Demand courses: ' || v_moderate_count);
    DBMS_OUTPUT.PUT_LINE('High Demand courses: ' || v_high_count);

END;
/

RESULTS:Course: CS101 | Credits: 3 | Enrolled: 8 | Fill Rate: 22.9% | Moderate Demand
Course: CS201 | Credits: 4 | Enrolled: 7 | Fill Rate: 23.3% | Moderate Demand
Course: CS202 | Credits: 3 | Enrolled: 8 | Fill Rate: 32% | Moderate Demand
Course: CS301 | Credits: 4 | Enrolled: 5 | Fill Rate: 16.7% | Low Demand
Course: CS302 | Credits: 3 | Enrolled: 5 | Fill Rate: 14.3% | Low Demand
Course: CS401 | Credits: 4 | Enrolled: 3 | Fill Rate: 12% | Low Demand
Course: CS402 | Credits: 3 | Enrolled: 4 | Fill Rate: 13.3% | Low Demand
Course: CS403 | Credits: 3 | Enrolled: 4 | Fill Rate: 14.3% | Low Demand
Course: CS404 | Credits: 4 | Enrolled: 3 | Fill Rate: 10% | Low Demand
Course: CS501 | Credits: 4 | Enrolled: 2 | Fill Rate: 10% | Low Demand
Course: MATH101 | Credits: 4 | Enrolled: 3 | Fill Rate: 7.5% | Low Demand
Course: MATH201 | Credits: 3 | Enrolled: 3 | Fill Rate: 8.6% | Low Demand
Course: BUS101 | Credits: 3 | Enrolled: 2 | Fill Rate: 5% | Low Demand
Course: PSY101 | Credits: 3 | Enrolled: 1 | Fill Rate: 2.2% | Low Demand
Course: ENG101 | Credits: 3 | Enrolled: 2 | Fill Rate: 5.7% | Low Demand
-----------------------------
Low Demand courses: 12
Moderate Demand courses: 3
High Demand courses: 0

SECTION B: Implicit Cursors
B1--Update Enrollment Status

Query used:BEGIN
    UPDATE enrollments
    SET status = 'Completed'
    WHERE score IS NOT NULL
      AND course_id IN (
          SELECT course_id
          FROM courses
          WHERE department = 'Mathematics'
      );

    IF SQL%FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            SQL%ROWCOUNT || ' enrollment(s) marked as Completed'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No enrollments updated');
    END IF;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('Changes rolled back');

END;
/

RESULTS:[Enter the actual number of enrollments updated from your execution.]

The transaction was rolled back after the result was displayed.

B2--Delete an Enrollment

Query used:DECLARE
    v_student_id enrollments.student_id%TYPE := 1050;
v_course_id enrollments.course_id%TYPE := 105;
BEGIN
    DELETE FROM enrollments
    WHERE student_id = v_student_id
      AND course_id = v_course_id;

    IF SQL%NOTFOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No enrollment found for student ' ||
            v_student_id || ' in course ' || v_course_id
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Enrollment removed');
    END IF;

    -- COMMIT would permanently save the deletion.
    ROLLBACK;
END;
/

RESULTS:For student 1050 and course 999: No enrollment found for student 1050 in course 999.

For student 1050 and course 105: No enrollment found for student 1050 in course 105.

The transaction was rolled back.

SECTIONC:Explicit Cursors
C1--Student Information and GPA Statistics

Query used:
DECLARE
    -- Cursor retrieves students in the specified cohort.
    CURSOR student_cursor IS
        SELECT student_id,
               first_name || ' ' || last_name AS full_name,
               email,
               gpa
        FROM students
        WHERE enrollment_date = DATE '2024-09-01'
        ORDER BY gpa DESC;

    -- Record has the same structure as the cursor query.
    v_student student_cursor%ROWTYPE;

    v_count NUMBER := 0;
    v_total_gpa NUMBER := 0;
    v_average_gpa NUMBER;

BEGIN
    OPEN student_cursor;

    LOOP
        FETCH student_cursor INTO v_student;

        EXIT WHEN student_cursor%NOTFOUND;

        v_count := v_count + 1;
        v_total_gpa := v_total_gpa + v_student.gpa;

        DBMS_OUTPUT.PUT_LINE(
            v_count || '. ' ||
            v_student.full_name || ' (' ||
            v_student.student_id || ') | ' ||
            v_student.email || ' | GPA ' ||
            TO_CHAR(v_student.gpa, 'FM990.0')
        );
    END LOOP;

    CLOSE student_cursor;

    IF v_count > 0 THEN
        v_average_gpa := v_total_gpa / v_count;

        DBMS_OUTPUT.PUT_LINE('Total students: ' || v_count);
        DBMS_OUTPUT.PUT_LINE(
            'Average GPA: ' ||
            TO_CHAR(v_average_gpa, 'FM990.00')
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Total students: 0');
        DBMS_OUTPUT.PUT_LINE('No students found in this cohort.');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF student_cursor%ISOPEN THEN
            CLOSE student_cursor;
        END IF;

        RAISE;
END;
/

RESULTS: The cursor displayed the matching students' IDs, names, email addresses, and GPAs in descending GPA order. It also calculated the total number of students and their average GPA.

C2--Top Five Highest-Paid Employees
Query used: 
SET SERVEROUTPUT ON;

DECLARE
    CURSOR employee_cursor IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        ORDER BY salary DESC;

    v_employee employee_cursor%ROWTYPE;

BEGIN
    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open before OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed before OPEN');
    END IF;

    OPEN employee_cursor;

    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open after OPEN');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed after OPEN');
    END IF;

    LOOP
        EXIT WHEN employee_cursor%ROWCOUNT >= 5;

        FETCH employee_cursor INTO v_employee;

        EXIT WHEN employee_cursor%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(
            employee_cursor%ROWCOUNT || '. ' ||
            v_employee.first_name || ' ' ||
            v_employee.last_name ||
            ' | Salary: ' || v_employee.salary
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Rows fetched: ' || employee_cursor%ROWCOUNT
    );

    CLOSE employee_cursor;

    IF employee_cursor%ISOPEN THEN
        DBMS_OUTPUT.PUT_LINE('Cursor is open after CLOSE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Cursor is closed after CLOSE');
    END IF;

  

EXCEPTION
    WHEN OTHERS THEN
        IF employee_cursor%ISOPEN THEN
            CLOSE employee_cursor;
        END IF;
        RAISE;
END;
/

RESULTS:The query displayed the five highest-paid employees. The final row count was 5, and the cursor was closed after processing.

SECTION D:Parameterized Cursors
D1--Course Student Rosters

Query used:DECLARE
        CURSOR roster_cursor(p_course_id courses.course_id%TYPE) IS
        SELECT s.first_name,
               s.last_name,
               e.score,
               e.grade
        FROM enrollments e
        JOIN students s
            ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY e.score DESC NULLS LAST;

    v_total_students NUMBER;
    v_graded_students NUMBER;
    v_total_score NUMBER;
    v_average_score NUMBER;

BEGIN
    -- Process the three course IDs specified by the lecturer.
    FOR course_rec IN (
        SELECT course_id, course_name
        FROM courses
        WHERE course_id IN (101, 103, 110)
        ORDER BY course_id
    ) LOOP

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || course_rec.course_name ||
            ' (' || course_rec.course_id || ')'
        );

        v_total_students := 0;
        v_graded_students := 0;
        v_total_score := 0;

        -- The parameter passes the current course ID.
        FOR student_rec IN roster_cursor(course_rec.course_id) LOOP

            v_total_students := v_total_students + 1;

            IF student_rec.score IS NULL THEN
                DBMS_OUTPUT.PUT_LINE(
                    student_rec.first_name || ' ' ||
                    student_rec.last_name || ' | Not graded'
                );
            ELSE
                v_graded_students := v_graded_students + 1;
                v_total_score := v_total_score + student_rec.score;

                DBMS_OUTPUT.PUT_LINE(
                    student_rec.first_name || ' ' ||
                    student_rec.last_name ||
                    ' | Score: ' || student_rec.score ||
                    ' | Grade: ' || student_rec.grade
                );
            END IF;

        END LOOP;

        IF v_total_students = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No students enrolled');
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'Total students: ' || v_total_students
            );
            DBMS_OUTPUT.PUT_LINE(
                'Number graded: ' || v_graded_students
            );

            IF v_graded_students > 0 THEN
                v_average_score :=
                    v_total_score / v_graded_students;

                DBMS_OUTPUT.PUT_LINE(
                    'Average score: ' ||
                    ROUND(v_average_score, 1)
                );
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'Average score: No graded scores'
                );
            END IF;
        END IF;

    END LOOP;
END;
/

RESULTS:The cursor displayed student rosters and statistics for course IDs 101, 103, and 110, including enrollment counts, graded counts, and average scores.

D2--Employees Earning Above Department Average

Query used:DECLARE
    CURSOR department_cursor IS
        SELECT DISTINCT department
        FROM employees
        ORDER BY department;

    CURSOR employee_cursor (
        p_department employees.department%TYPE,
        p_min_salary employees.salary%TYPE
    ) IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        WHERE department = p_department
          AND salary > p_min_salary
        ORDER BY salary DESC;

    v_avg_salary employees.salary%TYPE;
    v_staff_count NUMBER;
    v_department_listed NUMBER;
    v_total_listed NUMBER := 0;
BEGIN
    FOR dept_rec IN department_cursor LOOP
        SELECT COUNT(*), AVG(salary)
        INTO v_staff_count, v_avg_salary
        FROM employees
        WHERE department = dept_rec.department;

        DBMS_OUTPUT.PUT_LINE(
            CHR(10) || 'Department: ' || dept_rec.department
        );

        v_department_listed := 0;

        IF v_staff_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No staff in this department');
        ELSE
            FOR emp_rec IN employee_cursor(
                dept_rec.department,
                v_avg_salary
            ) LOOP
                v_department_listed := v_department_listed + 1;
                v_total_listed := v_total_listed + 1;

                DBMS_OUTPUT.PUT_LINE(
                    emp_rec.first_name || ' ' ||
                    emp_rec.last_name ||
                    ' | Salary: ' || emp_rec.salary ||
                    ' | Above average by: ' ||
                    ROUND(emp_rec.salary - v_avg_salary, 2)
                );
            END LOOP;

            IF v_department_listed = 0 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'No employees earn above the department average'
                );
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                'Department average salary: ' ||
                ROUND(v_avg_salary, 2)
            );
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        CHR(10) || 'Total employees listed: ' || v_total_listed
    );
END;
/
RESULTS:The query processed the departments found in the employees table: Computer Science, Engineering, Mathematics, and Psychology. It displayed qualifying employees and summarized the results

SECTION E:REF CURSOR
E1--Student Reports

QUERY USED:DECLARE
    v_cursor SYS_REFCURSOR;

    -- Change this value for each report run.
    v_report VARCHAR2(20) := 'HONOURS';

    v_student_id students.student_id%TYPE;
    v_full_name VARCHAR2(101);
    v_gpa students.gpa%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;

    v_row_count NUMBER := 0;
BEGIN
    -- Open the same cursor variable for a different query
    -- depending on the selected report type.
    IF v_report = 'HONOURS' THEN
        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE gpa >= 3.7
            ORDER BY gpa DESC;

    ELSIF v_report = 'PROBATION' THEN
        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE gpa < 3.0
            ORDER BY gpa ASC;

    ELSIF v_report = 'NEW_INTAKE' THEN
        OPEN v_cursor FOR
            SELECT student_id,
                   first_name || ' ' || last_name AS full_name,
                   gpa,
                   enrollment_date
            FROM students
            WHERE enrollment_date >= DATE '2024-09-01'
            ORDER BY enrollment_date DESC;

    ELSE
        DBMS_OUTPUT.PUT_LINE('Unknown report type');
    END IF;

    -- Use one common FETCH loop for all valid reports.
    IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
        DBMS_OUTPUT.PUT_LINE('Report: ' || v_report);

        LOOP
            FETCH v_cursor
            INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;

            EXIT WHEN v_cursor%NOTFOUND;

            v_row_count := v_row_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                v_student_id || ' | ' ||
                v_full_name || ' | GPA: ' ||
                v_gpa || ' | Enrolled: ' ||
                TO_CHAR(v_enrollment_date, 'YYYY-MM-DD')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);

        CLOSE v_cursor;
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF v_cursor%ISOPEN THEN
            CLOSE v_cursor;
        END IF;

        RAISE;
END;
/

RESULTS:The report displayed students matching the selected report criteria. 
Report: HONOURS
1019 | Sara Robinson | GPA: 3.9 | Enrolled: 2023-09-01
1029 | Chloe Lopez | GPA: 3.9 | Enrolled: 2024-09-01
1011 | Kate Thomas | GPA: 3.9 | Enrolled: 2023-09-01
1005 | Emma Davis | GPA: 3.9 | Enrolled: 2024-09-01
1035 | Iris Gonzalez | GPA: 3.8 | Enrolled: 2024-01-15
1023 | Wendy Walker | GPA: 3.8 | Enrolled: 2023-09-01
1013 | Mia Martin | GPA: 3.8 | Enrolled: 2024-09-01
1001 | Alice Johnson | GPA: 3.8 | Enrolled: 2023-09-01
1007 | Grace Wilson | GPA: 3.7 | Enrolled: 2023-09-01
1031 | Ella Scott | GPA: 3.7 | Enrolled: 2024-01-15
1037 | Kara Carter | GPA: 3.7 | Enrolled: 2024-09-01
1015 | Olivia Perez | GPA: 3.7 | Enrolled: 2023-09-01
1025 | Yara Allen | GPA: 3.7 | Enrolled: 2024-09-01
Total rows: 13

Section F: Cursor FOR UPDATE

F1--Adjust Student Scores

Query used:
DECLARE
    CURSOR score_cursor IS
        SELECT student_id, score, grade
        FROM enrollments
        WHERE course_id = 101
          AND score IS NOT NULL
          AND score < 80
        FOR UPDATE OF score, grade;

    v_new_score enrollments.score%TYPE;
    v_new_grade enrollments.grade%TYPE;
    v_count NUMBER := 0;
BEGIN
    FOR rec IN score_cursor LOOP
        v_new_score := LEAST(rec.score + 3, 100);

      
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

      
        UPDATE enrollments
        SET score = v_new_score,
            grade = v_new_grade
        WHERE CURRENT OF score_cursor;

        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || rec.student_id || ': ' ||
            rec.score || ' (' || rec.grade || ') -> ' ||
            v_new_score || ' (' || v_new_grade || ')'
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Total enrollments curved: ' || v_count
    );

 
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Changes rolled back');

  
END;
/

RESULTS:Result We Got:

Student 1008: 78.5 (B) → 81.5 (B).

Total enrollments curved: 1.

Changes rolled back.

Section G: Integrated Course Performance Report

G1--Computer Science Course Report
Query used:DECLARE
       CURSOR course_cursor IS
        SELECT course_id, course_code, course_name,
               instructor, max_students
        FROM courses
        WHERE department = 'Computer Science'
        ORDER BY course_code;

   CURSOR enrollment_cursor (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT s.student_id, s.first_name, s.last_name, e.score
        FROM enrollments e
        JOIN students s ON s.student_id = e.student_id
        WHERE e.course_id = p_course_id
        ORDER BY s.last_name, s.first_name;

    v_course course_cursor%ROWTYPE;
    v_enrolled NUMBER;
    v_graded NUMBER;
    v_total_score NUMBER;
    v_min_score enrollments.score%TYPE;
    v_max_score enrollments.score%TYPE;
    v_average_score NUMBER;
    v_below_count NUMBER;
    v_below_total NUMBER := 0;
    v_course_count NUMBER := 0;

    v_highest_average NUMBER := -1;
    v_highest_course VARCHAR2(200) := 'None';

    v_performance VARCHAR2(30);
BEGIN
    OPEN course_cursor;

    LOOP
        FETCH course_cursor INTO v_course;
        EXIT WHEN course_cursor%NOTFOUND;

        v_course_count := v_course_count + 1;

        -- Reset statistics for the current course.
        v_enrolled := 0;
        v_graded := 0;
        v_total_score := 0;
        v_min_score := NULL;
        v_max_score := NULL;
        v_average_score := NULL;
        v_below_count := 0;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '================================');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);

        -- First pass: calculate enrollment and score statistics.
        FOR student_rec IN enrollment_cursor(v_course.course_id) LOOP
            v_enrolled := v_enrolled + 1;

            IF student_rec.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + student_rec.score;

                IF v_min_score IS NULL
                   OR student_rec.score < v_min_score THEN
                    v_min_score := student_rec.score;
                END IF;

                IF v_max_score IS NULL
                   OR student_rec.score > v_max_score THEN
                    v_max_score := student_rec.score;
                END IF;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'Enrolled: ' || v_enrolled ||
            ' / ' || v_course.max_students
        );
        DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded);

        IF v_graded > 0 THEN
            v_average_score := v_total_score / v_graded;

            CASE
                WHEN v_average_score >= 85 THEN
                    v_performance := 'Strong';
                WHEN v_average_score >= 75 THEN
                    v_performance := 'Satisfactory';
                ELSE
                    v_performance := 'Needs Attention';
            END CASE;

            DBMS_OUTPUT.PUT_LINE('Minimum score: ' || v_min_score);
            DBMS_OUTPUT.PUT_LINE('Maximum score: ' || v_max_score);
            DBMS_OUTPUT.PUT_LINE(
                'Average score: ' || ROUND(v_average_score, 2)
            );
            DBMS_OUTPUT.PUT_LINE('Performance: ' || v_performance);

                        IF v_average_score > v_highest_average THEN
                v_highest_average := v_average_score;
                v_highest_course :=
                    v_course.course_code || ' - ' ||
                    v_course.course_name;
            END IF;

            DBMS_OUTPUT.PUT_LINE('Students below course average:');

                        FOR student_rec IN enrollment_cursor(v_course.course_id) LOOP
                IF student_rec.score IS NOT NULL
                   AND student_rec.score < v_average_score THEN

                    DBMS_OUTPUT.PUT_LINE(
                        student_rec.first_name || ' ' ||
                        student_rec.last_name ||
                        ' (ID: ' || student_rec.student_id ||
                        ', Score: ' || student_rec.score || ')'
                    );

                    v_below_count := v_below_count + 1;
                    v_below_total := v_below_total + 1;
                END IF;
            END LOOP;

            IF v_below_count = 0 THEN
                DBMS_OUTPUT.PUT_LINE('None');
            END IF;

        ELSE
            v_performance := 'No results yet';
            DBMS_OUTPUT.PUT_LINE('Minimum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Maximum score: N/A');
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
            DBMS_OUTPUT.PUT_LINE('Performance: ' || v_performance);
            DBMS_OUTPUT.PUT_LINE('No graded students to compare.');
        END IF;
    END LOOP;

    CLOSE course_cursor;

  
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== FINAL SUMMARY ==========');
    DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_course_count);
    DBMS_OUTPUT.PUT_LINE('Course with highest average: ' || v_highest_course);

    IF v_highest_average >= 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Highest average score: ' || ROUND(v_highest_average, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Highest average score: N/A');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Total below-average students found: ' || v_below_total
    );

EXCEPTION
    WHEN OTHERS THEN
        IF course_cursor%ISOPEN THEN
            CLOSE course_cursor;
        END IF;
        RAISE;
END;
/
RESULTS:Courses processed: 10.

Course with the highest average: CS501 – Machine Learning.

Highest average score: 93.75.

Total below-average students found: 23.

The report also displayed course instructors, enrollment statistics, performance categories, and students below their course averages.


COnclusion :This assignment provided practical experience with SQL queries, PL/SQL loops, implicit and explicit cursors, parameterized cursors, REF CURSORs, cursor-based updates, and integrated reporting. Testing the tasks helped develop an understanding of retrieving, processing, updating, and reporting data in Oracle Database.







