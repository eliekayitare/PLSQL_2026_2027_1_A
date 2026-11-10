-- =========================================================
--  AUCA REGISTRAR MODULE - ASSIGNMENT 4
--  Phase 0: Setup and SQL Baseline
--  Student: Gusenga Arnold
-- =========================================================

-- SECTION 1: CREATE REGISTRAR_LOG TABLE


CREATE TABLE REGISTRAR_LOG (
    LOG_ID     NUMBER PRIMARY KEY,
    ACTION     VARCHAR2(30) NOT NULL,
    STUDENT_ID NUMBER,
    COURSE_ID  NUMBER,
    DETAILS    VARCHAR2(400),
    LOGGED_BY  VARCHAR2(30) DEFAULT USER,
    LOGGED_AT  DATE DEFAULT SYSDATE,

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

-- SECTION 2: CREATE REGISTRAR_LOG_SEQ SEQUENCE

CREATE SEQUENCE REGISTRAR_LOG_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;

-- SECTION 3: SQL BASELINE QUERIES

-- QUERY 1: CAPACITY OVERVIEW

SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)  AS active_enrollments,
       c.max_students - COUNT(e.enrollment_id) AS seats_left,
       ROUND(COUNT(e.enrollment_id)
             / NULLIF(c.max_students, 0) * 100, 1) AS fill_rate_pct
FROM   courses c
LEFT JOIN enrollments e
       ON  e.course_id = c.course_id
       AND e.status    = 'Active'
GROUP BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER BY fill_rate_pct DESC;

-- QUERY 2: GPA CHECK
-- Students whose stored GPA differs by more than 0.5
-- from the GPA calculated using Rule R7.

SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.gpa    AS stored_gpa,
       g.calculated_gpa
FROM   students s
JOIN  (SELECT student_id,
              LEAST(ROUND(AVG(score) / 25, 2), 4.00) AS calculated_gpa
       FROM   enrollments
       WHERE  score IS NOT NULL
       GROUP BY student_id) g
       ON g.student_id = s.student_id
WHERE  ABS(s.gpa - g.calculated_gpa) > 0.5
ORDER BY s.student_id;

-- QUERY 3: WAITING FOR GRADES
-- Students with at least one enrollment without a score.
-- Uses EXISTS and a correlated subquery, NOT a JOIN.


-- =======================================================
-- QUERY 3: STUDENTS WAITING FOR GRADES
-- Find students with at least one enrollment without SCORE
-- Use EXISTS instead of JOIN
-- =======================================================

SELECT
    S.STUDENT_ID,
    S.FIRST_NAME,
    S.LAST_NAME,

    (SELECT COUNT(*)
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
)

ORDER BY S.STUDENT_ID;
