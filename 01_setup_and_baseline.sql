-- ===========================================
-- Phase 0: Setup and Baseline
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

--The REGISTRAR_LOG and REGISTRAR_LOG_SEQ have already been created in assignment4
CREATE TABLE REGISTRAR_LOG (
    LOG_ID NUMBER PRIMARY KEY,
    ACTION VARCHAR2(30) NOT NULL
        CHECK (ACTION IN (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        )),
    STUDENT_ID NUMBER,
    COURSE_ID NUMBER,
    DETAILS VARCHAR2(400),
    LOGGED_BY VARCHAR2(30) DEFAULT USER,
    LOGGED_AT DATE DEFAULT SYSDATE
);

CREATE SEQUENCE REGISTRAR_LOG_SEQ
START WITH 1
INCREMENT BY 1; 

-- ===========================================
-- SQL : Tuition Baseline
-- Purpose : Checking current tuition status
-- Author : MUGISHA INTWALI  Prince | ID: 20253SEN036
-- ===========================================

select 
    s.student_id, s.first_name ||' '|| s.last_name as Full_name, 
    count(e.enrollment_id) as Active_enrollments, 
    sum(c.credits) as Total_credits, 
    (sum(c.credits)*150000) as Tuition 

from students s join enrollments e on s.student_id = e.student_id
join courses c on c.course_id = e.course_id
group by s.student_id, s.first_name, s.last_name 
having s.student_id between 1001 and 1010;

-- ===========================================
-- SQL : Grade Distribution
-- Purpose : Checking current grade distribution
-- Author : MUGISHA INTWALI  Prince | ID: 20253SEN036
-- ===========================================

SELECT
    C.COURSE_CODE, C.COURSE_NAME,
    COUNT(CASE WHEN E.SCORE >= 90 THEN 1 END) AS GRADE_A,
    COUNT(CASE WHEN E.SCORE >= 80 AND E.SCORE < 90 THEN 1 END) AS GRADE_B,
    COUNT(CASE WHEN E.SCORE >= 70 AND E.SCORE < 80 THEN 1 END) AS GRADE_C,
    COUNT(CASE WHEN E.SCORE >= 60 AND E.SCORE < 70 THEN 1 END) AS GRADE_D,
    COUNT(CASE WHEN E.SCORE < 60 THEN 1 END) AS GRADE_F,
    COUNT(CASE WHEN E.SCORE IS NULL THEN 1 END) AS UNGRADED

FROM COURSES C
LEFT JOIN ENROLLMENTS E ON C.COURSE_ID = E.COURSE_ID
WHERE C.DEPARTMENT = 'Computer Science'
GROUP BY C.COURSE_CODE, c.course_name
ORDER BY C.COURSE_CODE;


-- ===========================================
-- SQL : Current Objects
-- Purpose : Checking current objects status
-- Author : MUGISHA INTWALI  Prince | ID: 20253SEN036
-- ===========================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN ('FUNCTION', 'PROCEDURE')
ORDER BY OBJECT_TYPE, OBJECT_NAME;
