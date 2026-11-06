-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : [MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

create or replace function fn_letter_grade(p_score in number ) return varchar2 is
begin
if p_score is null then
return null;
end if;

if p_score >= 90 then
return 'A';

elsif p_score >= 80 then
return 'B';

elsif p_score >= 70 then
return 'C';

elsif p_score >= 60 then
return 'D';

else
return 'F';
end if;
end;

-- ===========================================
-- FUNCTION: fn_student_name
-- Purpose : getting student's name
-- Params : p_student_id IN NUMBER
-- Returns : VARCHAR2 (first_name and last_name), Unknown when p_student_id not found
-- Author : [MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

create or replace function fn_student_name(p_student_id in number) return varchar2 is
v_first_name varchar2(50);
v_last_name varchar2(50);

begin
select first_name, last_name into v_first_name, v_last_name from students where student_id = p_student_id;

return v_first_name || ' ' || v_last_name;

exception
when no_data_found then
return 'Unknown student';
end;

-- ===========================================
-- FUNCTION: fn_seats_left
-- Purpose : getting the number of seats left in a course
-- Params : p_course_id IN VARCHAR2
-- Returns : NUMBER (seats left), NULL when p_course_id not found
-- Rules : R3
-- Author : [MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE FUNCTION fn_seats_left(
p_course_id IN NUMBER
) RETURN NUMBER IS

v_count_active NUMBER;
v_max_students NUMBER;

BEGIN
SELECT COUNT(*)
INTO v_count_active
FROM enrollments
WHERE course_id = p_course_id
AND status = 'Active';

SELECT max_students
INTO v_max_students
FROM courses
WHERE course_id = p_course_id;

RETURN v_max_students - v_count_active;

EXCEPTION
WHEN NO_DATA_FOUND THEN
RETURN NULL;
END;
/


-- ===========================================
-- FUNCTION: fn_student_average
-- Purpose : getting the average grade for a student
-- Params : p_student_id IN NUMBER
-- Returns : NUMBER (average grade), NULL when nothing graded 
-- Rules: R7
-- Author : [MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================


create or replace function fn_student_average(p_student_id in number) return number is
v_average number;
begin
select avg(score) into v_average from enrollments where student_id = p_student_id and grade is not null;
if v_average is null then
return null;
end if;

return round(v_average, 2);

end;

-- ===========================================
-- FUNCTION: fn_can_enroll
-- Purpose : checking if a student can enroll in a course
-- Params : p_student_id IN NUMBER, p_course_id IN NUMBER
-- Returns : VARCHAR2 (result message)
-- Rules : R1, R2, R3 R4
-- Author : [ MUTANGANA Joseph ] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE FUNCTION fn_can_enroll(
p_student_id IN NUMBER,
p_course_id IN NUMBER
) RETURN VARCHAR2 IS

v_count NUMBER;
v_gpa STUDENTS.GPA%TYPE;
v_course_code COURSES.COURSE_CODE%TYPE;
v_seats_left NUMBER;

BEGIN

SELECT COUNT(*)
INTO v_count
FROM students
WHERE student_id = p_student_id;

IF v_count = 0 THEN
RETURN 'STUDENT NOT FOUND';
END IF;

SELECT COUNT(*)
INTO v_count
FROM students
WHERE student_id = p_student_id
AND status = 'Active';

IF v_count = 0 THEN
RETURN 'STUDENT NOT ACTIVE';
END IF;


SELECT COUNT(*)
INTO v_count
FROM courses
WHERE course_id = p_course_id;

IF v_count = 0 THEN
RETURN 'COURSE NOT FOUND';
END IF;


SELECT COUNT(*)
INTO v_count
FROM enrollments
WHERE student_id = p_student_id
AND course_id = p_course_id;

IF v_count > 0 THEN
RETURN 'ALREADY ENROLLED';
END IF;


v_seats_left := fn_seats_left(p_course_id);

IF v_seats_left <= 0 THEN
RETURN 'COURSE FULL';
END IF;


SELECT gpa
INTO v_gpa
FROM students
WHERE student_id = p_student_id;

SELECT course_code
INTO v_course_code
FROM courses
WHERE course_id = p_course_id;


IF SUBSTR(v_course_code, 3, 1) = '5'
AND (v_gpa IS NULL OR v_gpa < 3.0) THEN

RETURN 'GPA TOO LOW';
END IF;

RETURN 'OK';

END;
/