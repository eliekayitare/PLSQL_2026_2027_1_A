-- ============================================================================
-- Database Development with PL/SQL
-- Assignment 3:
-- Semigabo Irakoze Klevis IDs: 27974 and Ishimwe Divin 29524
-- ============================================================================
-- ############ Section A: ############
-- ===========================================
-- TASK A1: 
-- ===========================================
/* We joined STUDENTS to ENROLLMENTS, keeping only where SCORE is not null  in WHERE, then GROUP BY student. 
We used  85 filter with HAVING because it depends on an aggregate. RANK() OVER (ORDER BY AVG(score) DESC) is evaluated after 
grouping, so it can rank the grouped rows directly. Students with the same average receive the same rank because we used RANK */
SELECT s.first_name || ' ' || s.last_name   AS full_name,
COUNT(e.score) AS graded_courses,
ROUND(AVG(e.score), 1) AS avg_score,
MAX(e.score) AS highest_score,
RANK() OVER (ORDER BY AVG(e.score) DESC) AS avg_rank   -
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL                  
GROUP  BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85     
ORDER  BY avg_rank, full_name;

-- ===========================================
-- TASK A2: 
-- ===========================================
/*The code uses a FOR loop where it reads details for courses with course_id from 101 to 105. 
It reads the course ID, credits, and maximum number of students per course for each course and then for each course, 
we used CASE WHEN to label each course by how many students are enrolled in the course (FROM the enrollments table) 
compared to the maximum students a course can have. We also added an IF to always add courses according to their label 
so that the program counts courses in each label category. */
DECLARE
v_course_id courses.course_id%TYPE;
v_credits courses.credits%TYPE;
v_max courses.max_students%TYPE;
v_enrolled NUMBER;
fill_rate NUMBER;
v_label VARCHAR2(100);
v_low NUMBER:=0;
v_moderate NUMBER:=0;
v_high NUMBER:=0;

BEGIN
FOR i IN 101..105 LOOP
SELECT course_id,credits,max_students INTO v_course_id,v_credits,v_max FROM courses WHERE course_id=i;
SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id=i;
fill_rate:=ROUND((v_enrolled/v_max)*100,1);
v_label:= CASE 
WHEN fill_rate<20 THEN 'Low Demand'
WHEN fill_rate BETWEEN 20 AND 49.9 THEN 'Moderate Demand'
WHEN fill_rate>=50 THEN 'High Demand'
END;
IF v_label='Low Demand' THEN
v_low:=v_low+1;
ELSIF v_label='Moderate Demand' THEN
v_moderate:=v_moderate+1;
ELSIF v_label='High Demand' THEN 
v_high:=v_high+1;
END IF;
DBMS_OUTPUT.PUT_LINE('Course Code: '||v_course_id||' '||'Credits: '||v_credits||' '||'Number of enrolled students: '||v_enrolled||' '
||'Fill rate: '||fill_rate||' '||'Label: '||v_label);
END LOOP;
DBMS_OUTPUT.PUT_LINE('LOW DEMAND COURSES: '||v_low);
DBMS_OUTPUT.PUT_LINE('MODERATE DEMAND COURSES: '||v_moderate);
DBMS_OUTPUT.PUT_LINE('HIGH DEMAND COURSES: '||v_high);
END;
/

-- ############ Section B: Implicit Cursors ############

-- ===========================================
-- TASK B1: 
-- ===========================================
/*As the assignment says, we update the enrollments table and change the status for enrollments for graded enrollments(these are 
enrollments that have grades that are not null) and the department is Mathematics. So we also used the subquery instead of 
doing any join or setting the course id numbers. Here we had to use implicit cursors like SQL%FOUND that returns TRUE when the 
SQL statement has run and SQL%ROWCOUNT returns a number of rows that have been affected by the sql statement. We used a ROLLBACK 
that reverses what we had done before. The update statement is reversed and it returns the original state of the enrollments. */
DECLARE
v_rows NUMBER:=0;
BEGIN
UPDATE enrollments SET status='Completed' WHERE grade IS NOT NULL AND course_id 
IN (SELECT course_id FROM courses WHERE department='Mathematics');
IF SQL%FOUND THEN 
    v_rows:=SQL%ROWCOUNT;
    DBMS_OUTPUT.PUT_LINE(v_rows||' enrollments(s) marked as Completed');
ELSE 
    DBMS_OUTPUT.PUT_LINE('No enrollments updated');
END IF;
ROLLBACK;
 DBMS_OUTPUT.PUT_LINE('Changes rolled back');
END;
/

-- ===========================================
-- TASK B2:
-- ===========================================
/*We declare the two variables for each run but with the first the student_id is 1050 and course_id is 999 then the second 
we change the course_id to 105. Using implicit cursors, the first run didn’t find the student with those values so it 
displayed the message as seen in the output but luckily the second run found some values and it made then run and displayed 
as seen in the output. Why SQL%ISOPEN is always FALSE: an implicit cursor is opened, executed and closed automatically so
it will always be false*/
DECLARE  ------RUN 1 
v_student_id enrollments.student_id%TYPE:=1050;
v_course_id enrollments.course_id%TYPE:=999;
BEGIN 
DELETE FROM enrollments WHERE student_id=v_student_id AND course_id=v_course_id; 
IF SQL%NOTFOUND THEN 
    dbms_output.put_line('No enrollment found for student '||v_student_id||' in course '||v_course_id);
ELSIF SQL%FOUND THEN 
    dbms_output.put_line('Enrollment Removed');
END IF;
ROLLBACK;
END;
/
DECLARE ----RUN 2
v_student_id enrollments.student_id%TYPE:=1050;
v_course_id enrollments.course_id%TYPE:=105;
BEGIN 
DELETE FROM enrollments WHERE student_id=v_student_id AND course_id=v_course_id; 
IF SQL%NOTFOUND THEN 
    dbms_output.put_line('No enrollment found for student '||v_student_id||' in course '||v_course_id);
ELSIF SQL%FOUND THEN 
    dbms_output.put_line('Enrollment Removed');
END IF;
ROLLBACK;
END;
/
-- ############ Section C:############

-- ===========================================
-- TASK C1: 
-- ===========================================
/* We used the explicit cursor on this question. The cursor followed the DECLARE,OPEN,FETCH,CLOSE inside the LOOP.  */
DECLARE
CURSOR c_cohort IS SELECT student_id,first_name,last_name,email,gpa FROM students
WHERE enrollment_date= DATE '2024-09-01' ORDER BY gpa DESC;
v_rec c_cohort%ROWTYPE;
v_count_students NUMBER:=0;
avg_gpa NUMBER;
total_gpa NUMBER:=0;
BEGIN
OPEN c_cohort;
LOOP
FETCH c_cohort INTO v_rec;
EXIT WHEN c_cohort%NOTFOUND;
v_count_students:=v_count_students+1;
total_gpa:=total_gpa+v_rec.gpa;
dbms_output.put_line(v_count_students||'. '||v_rec.first_name||' '||v_rec.last_name||' '||v_rec.student_id||' | '||v_rec.email
||' | GPA: '||v_rec.gpa);
END LOOP;
CLOSE c_cohort;
avg_gpa:=total_gpa/v_count_students;
dbms_output.put_line('--------------------------------------');
dbms_output.put_line('Total number of students: '||v_count_students);
dbms_output.put_line('Cohort''s Average GPA: '||avg_gpa);
END;
/

-- ===========================================
-- TASK C2: 
-- ===========================================
--We declared the cursor but before opening the cursor we used an implicit cursor to check if it is open
--We used %ROWCOUNT to list the top 5 earners and to exit the loop

DECLARE
CURSOR emp_c IS SELECT first_name,last_name,salary FROM employees ORDER BY salary DESC;
v_rec emp_c%ROWTYPE;
BEGIN
IF emp_c%ISOPEN THEN
DBMS_OUTPUT.PUT_LINE('The cursor is open');
ELSE
DBMS_OUTPUT.PUT_LINE('The cursor is not yet open');
END IF;
OPEN emp_c;
IF emp_c%ISOPEN THEN
DBMS_OUTPUT.PUT_LINE('The cursor is now open');
END IF;
LOOP 
FETCH emp_c INTO v_rec;
EXIT WHEN emp_c%NOTFOUND;
dbms_output.put_line(emp_c%ROWCOUNT||' '||v_rec.first_name||' '||v_rec.last_name||' '||v_rec.salary);
EXIT WHEN emp_c%ROWCOUNT>=5;
END LOOP;
dbms_output.put_line('The count of %ROWCOUNT after closing the cursor: '||emp_c%ROWCOUNT);
CLOSE emp_c;
END;
/

-- ############ Section D:  ############

-- ===========================================
-- TASK D1: 
-- ===========================================
/*We used parameterised cursor that accepts a course ID and returns the full name, score and grade of each enrolled student 
and also ORDER BY DESC NULLS LAST sorts scores from highest to lowest, placing ungraded students last.The average 
is calculated using graded scores only, and division by zero is avoided by checking whether any students have been graded.*/

DECLARE
CURSOR pmt_c(p_course_id courses.course_id%TYPE) IS
SELECT s.first_name || ' ' || s.last_name AS full_name,e.score,e.grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
WHERE e.course_id = p_course_id
ORDER BY e.score DESC NULLS LAST;
v_course_name courses.course_name%TYPE;
v_count       NUMBER;
v_graded      NUMBER;
v_total_score NUMBER;
v_average     NUMBER;

BEGIN
FOR i IN 101..110 LOOP
IF i IN (101, 103, 110) THEN
SELECT course_name INTO v_course_name FROM courses WHERE course_id = i;
v_count := 0;
v_graded := 0;
v_total_score := 0;
DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('------------------------------');

FOR r IN pmt_c(i) LOOP
v_count := v_count + 1;

IF r.score IS NOT NULL THEN
v_graded := v_graded + 1;
v_total_score := v_total_score + r.score;
DBMS_OUTPUT.PUT_LINE(r.full_name || ' | Score: ' || r.score ||' | Grade: ' || r.grade);
ELSE
DBMS_OUTPUT.PUT_LINE(r.full_name || ' | Score: Not graded' ||' | Grade: ' || r.grade);
END IF;
END LOOP;
IF v_count = 0 THEN
DBMS_OUTPUT.PUT_LINE('No students enrolled');
ELSE
IF v_graded > 0 THEN
v_average := v_total_score / v_graded;
DBMS_OUTPUT.PUT_LINE('Average score: ' || ROUND(v_average, 2));
ELSE
DBMS_OUTPUT.PUT_LINE('Average score: No graded scores');
END IF;
DBMS_OUTPUT.PUT_LINE('Number of students: ' || v_count);
DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);
END IF;
DBMS_OUTPUT.PUT_LINE(' ');
END IF;
END LOOP;
END;
/


-- ===========================================
-- TASK D2: 
-- ===========================================
/*We use an outer cursor FOR loop to process every department. A parameterized cursor accepts the department name and
minimum salary, returning employees earning more than their department's average salary. We calculate the average salary
for each department and pass it to the parameterized cursor. The cursor FOR loop automatically opens, fetches and closes
the cursor. Departments without staff display the required message. Finally, we print the total number of employees listed.*/

DECLARE
CURSOR c_high_salary(p_department departments.department_name%TYPE,
p_min_salary employees.salary%TYPE) IS
SELECT first_name, last_name, salary
FROM employees WHERE department = p_department AND salary > p_min_salary;
v_average_salary employees.salary%TYPE;
v_count NUMBER := 0;
v_department_count NUMBER;
BEGIN
FOR d IN (SELECT department_name FROM departments) LOOP
SELECT AVG(salary), COUNT(*)INTO v_average_salary, v_department_count
FROM employees
WHERE department = d.department_name;
DBMS_OUTPUT.PUT_LINE('Department: ' || d.department_name);
DBMS_OUTPUT.PUT_LINE('------------------------------');
IF v_department_count = 0 THEN
DBMS_OUTPUT.PUT_LINE('No staff in this department');
ELSE
FOR e IN c_high_salary(d.department_name,v_average_salary) LOOP
DBMS_OUTPUT.PUT_LINE(e.first_name || ' ' || e.last_name ||' | Salary: ' 
|| e.salary ||' | Above average by: ' ||ROUND(e.salary - v_average_salary, 2));
v_count := v_count + 1;
END LOOP;
END IF;
DBMS_OUTPUT.PUT_LINE(' ');
END LOOP;
DBMS_OUTPUT.PUT_LINE('Total employees listed: ' || v_count);
END;
/



-- ############ Section E: ############

-- ===========================================
-- TASK E1 
-- ===========================================
/*We use SYS_REFCURSOR because one cursor variable can be opened for different queries depending on the value of v_report. 
    IF/ELSIF selects the correct query, and all queries return the same four columns so they can be fetched using one 
common loop. We use FETCH to retrieve each row into variables and EXIT WHEN v_cursor%NOTFOUND to stop when there are
 no more rows. The %ROWCOUNT attribute gives the number of rows fetched. The cursor is closed after printing the 
results. If the report type is invalid, the program prints 'Unknown report type' without opening or fetching from the 
cursor. We will just change the line to HONOURS, PROBATION,NEW_INTAKE and unknown value
*/
DECLARE
v_cursor SYS_REFCURSOR;
v_report VARCHAR2(20) := 'XYZ';
v_student_id students.student_id%TYPE;
v_full_name VARCHAR2(100);
v_gpa students.gpa%TYPE;
v_enrollment_date students.enrollment_date%TYPE;

BEGIN
IF v_report = 'HONOURS' THEN
OPEN v_cursor FOR
SELECT student_id,first_name || ' ' || last_name AS full_name,gpa,enrollment_date FROM students
WHERE gpa >= 3.7 ORDER BY gpa DESC;
ELSIF v_report = 'PROBATION' THEN
OPEN v_cursor FOR
SELECT student_id,first_name || ' ' || last_name AS full_name,gpa,enrollment_date FROM students
WHERE gpa < 3.0 ORDER BY gpa ASC;
ELSIF v_report = 'NEW_INTAKE' THEN
OPEN v_cursor FOR
SELECT student_id,first_name || ' ' || last_name AS full_name,gpa,enrollment_date FROM students
WHERE enrollment_date >= DATE '2024-09-01' ORDER BY enrollment_date DESC;
ELSE
DBMS_OUTPUT.PUT_LINE('Unknown report type');
END IF;
IF v_report IN ('HONOURS', 'PROBATION', 'NEW_INTAKE') THEN
LOOP
FETCH v_cursor
INTO v_student_id, v_full_name, v_gpa, v_enrollment_date;
EXIT WHEN v_cursor%NOTFOUND;
DBMS_OUTPUT.PUT_LINE(v_student_id || ' | ' ||v_full_name || ' | GPA: ' ||v_gpa || ' | Enrolled: ' ||TO_CHAR(v_enrollment_date, 'DD-MON-YYYY'));
END LOOP;
DBMS_OUTPUT.PUT_LINE('Total rows: ' || v_cursor%ROWCOUNT);
CLOSE v_cursor;
END IF;
END;
/

-- ############ Section F: ############

-- ===========================================
-- TASK F1: 
-- ===========================================
/* We declare a cursor for graded enrollments in course 101 with scores below 80 and use FOR UPDATE OF score, grade to lock 
the selected rows so other transactions cannot modify them while we apply the curve. In the cursor FOR loop, we add 3 
points without allowing the score to exceed 100, recalculate the letter grade using the given scale, and use WHERE 
CURRENT OF to update the exact row currently  fetched by the cursor. SQL%ROWCOUNT counts the enrollments updated. 
ROLLBACK undoes the changes and releases the row locks; otherwise, the locks remain until the transaction is committed 
or rolled back.
*/

DECLARE
CURSOR c_curve IS SELECT student_id, score, grade
FROM enrollments WHERE course_id = 101 AND score IS NOT NULL
AND score < 80 FOR UPDATE OF score, grade;

v_new_score enrollments.score%TYPE;
v_new_grade enrollments.grade%TYPE;
v_count NUMBER := 0;
BEGIN
FOR r IN c_curve LOOP
v_new_score := LEAST(r.score + 3, 100);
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
UPDATE enrollments SET score = v_new_score, grade = v_new_grade WHERE CURRENT OF c_curve;
DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ': ' ||r.score || ' (' || r.grade || ') -> ' ||
v_new_score || ' (' || v_new_grade || ')');
v_count := v_count + 1;
END LOOP;
DBMS_OUTPUT.PUT_LINE('Total enrollments curved: ' || v_count);
ROLLBACK;
END;
/


-- ############ Section G: ############

-- ===========================================
-- TASK G1:
-- ===========================================
/*We used an explicit outer cursor with OPEN, FETCH and CLOSE to process Computer Science courses in course_code order, 
and a  parameterized inner cursor FOR loop to retrieve each course's enrollments. Inside the loops, we count enrolled and 
graded students, calculate the minimum, maximum and average of graded scores, and identify students scoring below the course
average. CASE assigns a performance label based on the average, or 'No results yet' if no scores are graded. We also track 
the number of courses processed, the course with the highest average, and the total number of below-average students for the 
final summary. All statistics are calculated inside the loops without a separate aggregate query.*/
DECLARE
CURSOR c_courses IS
SELECT course_id, course_code, course_name,instructor, max_students
FROM courses WHERE department = 'Computer Science' ORDER BY course_code;
CURSOR c_enrollments(p_course_id courses.course_id%TYPE) IS
SELECT s.first_name, s.last_name, e.score FROM enrollments e
JOIN students s ON e.student_id = s.student_id WHERE e.course_id = p_course_id;
v_course_id courses.course_id%TYPE;
v_course_code courses.course_code%TYPE;
v_course_name courses.course_name%TYPE;
v_instructor courses.instructor%TYPE;
v_max_students courses.max_students%TYPE;
v_enrolled NUMBER;
v_graded_count NUMBER;
v_total_score NUMBER;
v_average NUMBER;
v_min_score NUMBER;
v_max_score NUMBER;
v_label VARCHAR2(30);
v_below_count NUMBER;
v_total_below NUMBER := 0;
v_courses_processed NUMBER := 0;
v_highest_average NUMBER := -1;
v_highest_course VARCHAR2(100) := 'None';
BEGIN
OPEN c_courses;
FETCH c_courses INTO v_course_id, v_course_code, v_course_name, v_instructor, v_max_students;
WHILE c_courses%FOUND LOOP
v_courses_processed := v_courses_processed + 1;
v_enrolled := 0;
v_graded_count := 0;
v_total_score := 0;
v_min_score := NULL;
v_max_score := NULL;
v_average := NULL;
v_below_count := 0;

FOR r IN c_enrollments(v_course_id) LOOP
v_enrolled := v_enrolled + 1;

IF r.score IS NOT NULL THEN
v_graded_count := v_graded_count + 1;
v_total_score := v_total_score + r.score;

IF v_min_score IS NULL OR r.score < v_min_score THEN
v_min_score := r.score;
END IF;

IF v_max_score IS NULL OR r.score > v_max_score THEN
v_max_score := r.score;
END IF;
END IF;
END LOOP;

IF v_graded_count > 0 THEN
v_average := v_total_score / v_graded_count;

CASE
WHEN v_average >= 85 THEN
v_label := 'Strong';
WHEN v_average >= 75 THEN
v_label := 'Satisfactory';
ELSE
v_label := 'Needs Attention';
END CASE;

IF v_average > v_highest_average THEN
v_highest_average := v_average;
v_highest_course := v_course_code;
END IF;
ELSE
v_label := 'No results yet';
END IF;

DBMS_OUTPUT.PUT_LINE('----------------------------------------');
DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code || ' - ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled ||
' / ' || v_max_students);
DBMS_OUTPUT.PUT_LINE('Graded students: ' || v_graded_count);

IF v_graded_count > 0 THEN
DBMS_OUTPUT.PUT_LINE('Minimum score: ' || v_min_score);
DBMS_OUTPUT.PUT_LINE('Maximum score: ' || v_max_score);
DBMS_OUTPUT.PUT_LINE('Average score: ' ||
ROUND(v_average, 2));
ELSE
DBMS_OUTPUT.PUT_LINE('Minimum score: N/A');
DBMS_OUTPUT.PUT_LINE('Maximum score: N/A');
DBMS_OUTPUT.PUT_LINE('Average score: N/A');
END IF;

DBMS_OUTPUT.PUT_LINE('Performance: ' || v_label);
DBMS_OUTPUT.PUT_LINE('Students scoring below average:');

IF v_graded_count > 0 THEN
FOR r IN c_enrollments(v_course_id) LOOP
IF r.score IS NOT NULL AND r.score < v_average THEN
DBMS_OUTPUT.PUT_LINE('  ' || r.first_name ||
     ' ' || r.last_name ||
     ' - ' || r.score);
v_below_count := v_below_count + 1;
END IF;
END LOOP;
END IF;

IF v_below_count = 0 THEN
DBMS_OUTPUT.PUT_LINE('  None');
END IF;

v_total_below := v_total_below + v_below_count;

FETCH c_courses INTO
v_course_id, v_course_code, v_course_name,
v_instructor, v_max_students;
END LOOP;

CLOSE c_courses;

DBMS_OUTPUT.PUT_LINE(CHR(10) || '========== OVERALL SUMMARY ==========');
DBMS_OUTPUT.PUT_LINE('Courses processed: ' || v_courses_processed);
DBMS_OUTPUT.PUT_LINE('Course with highest average: ' ||
v_highest_course);

IF v_highest_average >= 0 THEN
DBMS_OUTPUT.PUT_LINE('Highest average: ' ||
ROUND(v_highest_average, 2));
ELSE
DBMS_OUTPUT.PUT_LINE('Highest average: No results yet');
END IF;

DBMS_OUTPUT.PUT_LINE('Total below-average students found: ' ||
v_total_below);
END;
/

