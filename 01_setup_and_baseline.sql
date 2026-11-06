-- ===========================================
-- Purpose : CREATING REGISTRAR_LOG TABLE AND A SEQUENCE
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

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
-- Purpose : CAPACITY OVERVIEW
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SELECT
    C.COURSE_CODE,
    C.COURSE_NAME,
    C.MAX_STUDENTS,
    COUNT(E.ENROLLMENT_ID) AS ACTIVE_ENROLLMENTS,
    C.MAX_STUDENTS - COUNT(E.ENROLLMENT_ID) AS SEATS_LEFT,
    ROUND(
        COUNT(E.ENROLLMENT_ID) / C.MAX_STUDENTS * 100,
        1
    ) AS FILL_RATE
FROM COURSES C
LEFT JOIN ENROLLMENTS E
    ON C.COURSE_ID = E.COURSE_ID
    AND E.STATUS = 'Active'
GROUP BY
    C.COURSE_ID,
    C.COURSE_CODE,
    C.COURSE_NAME,
    C.MAX_STUDENTS
ORDER BY FILL_RATE DESC;


-- ===========================================
-- Purpose : STUDENTS WAITING FOR GRADES
-- Author : MUGISHA INTWALI PRINCE | ID: 20253SEN036
-- ===========================================

SELECT  S.FIRST_NAME || ' ' || S.LAST_NAME AS NAME,
    (
        SELECT COUNT(*)
        FROM ENROLLMENTS E
        WHERE E.STUDENT_ID = S.STUDENT_ID
          AND E.SCORE IS NULL
    ) AS UNGRADED_COURSES
FROM STUDENTS S
WHERE EXISTS (
    SELECT 1
    FROM ENROLLMENTS E
    WHERE E.STUDENT_ID = S.STUDENT_ID
      AND E.SCORE IS NULL
);

-- ===========================================
-- FUNCTION: fn_letter_grade
-- Purpose : converts a score to a letter grade
-- Params : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules : R6
-- Author : [Your Name] | ID: [Your ID]
-- ===========================================