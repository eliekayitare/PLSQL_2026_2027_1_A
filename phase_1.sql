--author justine_28782
CREATE OR REPLACE FUNCTION fn_letter_grade (
p_score IN NUMBER
) RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL THEN
        RETURN NULL;
    ELSIF p_score >= 90 THEN RETURN 'A';
    ELSIF p_score >= 80 THEN RETURN 'B';
    ELSIF p_score >= 70 THEN RETURN 'C';
    ELSIF p_score >= 60 THEN RETURN 'D';
    ELSE RETURN 'F';
    END IF;
END fn_letter_grade;
/

CREATE OR REPLACE FUNCTION fn_student_name (
    p_student_id IN students.student_id%TYPE
) RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name 
    INTO v_name 
    FROM students 
    WHERE student_id = p_student_id;
    
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown student';
END fn_student_name;
/

CREATE OR REPLACE FUNCTION fn_seats_left (
    p_course_id IN courses.course_id%TYPE
) RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    
    SELECT COUNT(*) INTO v_active FROM enrollments 
    WHERE course_id = p_course_id AND status = 'Active';
    
    RETURN (v_max - v_active);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN NULL;
END fn_seats_left;
/

CREATE OR REPLACE FUNCTION fn_student_average (
    p_student_id IN students.student_id%TYPE
) RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) INTO v_avg 
    FROM enrollments 
    WHERE student_id = p_student_id AND score IS NOT NULL;
    
    RETURN v_avg;
END fn_student_average;
/

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status students.status%TYPE;
    v_gpa students.gpa%TYPE;
    v_code courses.course_code%TYPE;
    v_count NUMBER;
    v_seats NUMBER;
BEGIN
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;
    
    IF v_status IS NULL OR v_status != 'Active' THEN RETURN 'STUDENT NOT ACTIVE'; END IF;

    BEGIN
        SELECT course_code INTO v_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    SELECT COUNT(*) INTO v_count FROM enrollments WHERE student_id = p_student_id AND course_id = p_course_id;
    IF v_count > 0 THEN RETURN 'ALREADY ENROLLED'; END IF;

    v_seats := fn_seats_left(p_course_id);
    IF v_seats <= 0 THEN RETURN 'COURSE FULL'; END IF;

    IF REGEXP_SUBSTR(v_code, '[0-9]') = '5' AND (v_gpa < 3.0 OR v_gpa IS NULL) THEN 
        RETURN 'GPA TOO LOW'; 
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/

SELECT 
    e.enrollment_id,
    fn_student_name(e.student_id) AS student,
    fn_letter_grade(e.score) AS grade,
    fn_seats_left(e.course_id) AS open_seats,
    fn_student_average(e.student_id) AS avg_score,
    fn_can_enroll(e.student_id, e.course_id) AS pipeline_check
FROM enrollments e 
WHERE ROWNUM <= 5;



