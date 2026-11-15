
SELECT USER FROM DUAL;
SELECT TABLE_NAME
FROM USER_TABLES
ORDER BY TABLE_NAME;

SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME IN (
    'STUDENTS',
    'COURSES',
    'ENROLLMENTS',
    'EMPLOYEES',
    'DEPARTMENTS'
)
ORDER BY TABLE_NAME, COLUMN_ID;

SELECT SEQUENCE_NAME
FROM USER_SEQUENCES
ORDER BY SEQUENCE_NAME;
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME IN (
    'STUDENTS',
    'COURSES',
    'ENROLLMENTS',
    'EMPLOYEES',
    'DEPARTMENTS'
)
ORDER BY TABLE_NAME, COLUMN_ID;

CREATE TABLE REGISTRAR_LOG (
    LOG_ID NUMBER PRIMARY KEY,
    ACTION VARCHAR2(30) NOT NULL,
    STUDENT_ID NUMBER,
    COURSE_ID NUMBER,
    DETAILS VARCHAR2(400),
    LOGGED_BY VARCHAR2(30) DEFAULT USER,
    LOGGED_AT DATE DEFAULT SYSDATE,

    CONSTRAINT CHK_REGISTRAR_ACTION
    CHECK (
        ACTION IN (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        )
    )
);


CREATE SEQUENCE REGISTRAR_LOG_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;



SELECT * FROM REGISTRAR_LOG;

SELECT SEQUENCE_NAME
FROM USER_SEQUENCES
WHERE SEQUENCE_NAME = 'REGISTRAR_LOG_SEQ';


SELECT REGISTRAR_LOG_SEQ.NEXTVAL
FROM DUAL;


SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(
        CASE
            WHEN e.status = 'Active' THEN 1
        END
    ) AS active_enrollments,
    c.max_students - COUNT(
        CASE
            WHEN e.status = 'Active' THEN 1
        END
    ) AS seats_left,
    ROUND(
        COUNT(
            CASE
                WHEN e.status = 'Active' THEN 1
            END
        ) / NULLIF(c.max_students, 0) * 100,
        1
    ) AS fill_rate
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY fill_rate DESC NULLS LAST;


SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    ROUND(
        LEAST(4.00, AVG(e.score) / 25),
        2
    ) AS calculated_gpa,
    ROUND(
        ABS(
            s.gpa - LEAST(4.00, AVG(e.score) / 25)
        ),
        2
    ) AS difference
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING ABS(
    s.gpa - LEAST(4.00, AVG(e.score) / 25)
) > 0.5
ORDER BY difference DESC;


SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    (
        SELECT COUNT(*)
        FROM enrollments e
        WHERE e.student_id = s.student_id
        AND e.score IS NULL
    ) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1
    FROM enrollments e
    WHERE e.student_id = s.student_id
    AND e.score IS NULL
)
ORDER BY s.student_id;





 







