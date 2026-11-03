
-- ==========================================
-- PHASE 0.1: REGISTRAR LOG SETUP
-- ==========================================

CREATE TABLE registrar_log (
    log_id NUMBER PRIMARY KEY,

    action VARCHAR2(30) NOT NULL,

    student_id NUMBER,

    course_id NUMBER,

    details VARCHAR2(400),

    logged_by VARCHAR2(30) DEFAULT USER,

    logged_at DATE DEFAULT SYSDATE,

    CONSTRAINT chk_registrar_action
    CHECK (
        action IN (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        )
    )
);

-- Generate unique log IDs
CREATE SEQUENCE registrar_log_seq
START WITH 1
INCREMENT BY 1;

-- ==========================================
-- PHASE 0.2: SQL BASELINE RECAP
-- ==========================================

-- PHASE 0.2.1: CAPACITY OVERVIEW


SELECT
    C.COURSE_NAME,
    C.COURSE_CODE,
    C.MAX_STUDENTS,

    COUNT(
        CASE WHEN E.STATUS = 'Active' THEN 1 END
    ) AS ACTIVE_COUNT,

    C.MAX_STUDENTS -
    COUNT(
        CASE WHEN E.STATUS = 'Active' THEN 1 END
    ) AS SEATS_LEFT,

    ROUND(
        COUNT(
            CASE WHEN E.STATUS = 'Active' THEN 1 END
        ) / C.MAX_STUDENTS * 100,
        1
    ) AS FILL_RATE

FROM COURSES C
LEFT JOIN ENROLLMENTS E
    ON E.COURSE_ID = C.COURSE_ID

GROUP BY
    C.COURSE_NAME,
    C.COURSE_CODE,
    C.MAX_STUDENTS

ORDER BY FILL_RATE DESC;


-- PHASE 0.2.1: GPA CHECK

SELECT
    S.STUDENT_ID,
    S.FIRST_NAME,
    S.LAST_NAME,
    S.GPA AS STORED_GPA,
    LEAST(ROUND(AVG(E.SCORE) / 25, 2), 4.00) AS RECALCULATED_GPA
FROM STUDENTS S
JOIN ENROLLMENTS E
    ON S.STUDENT_ID = E.STUDENT_ID
WHERE E.SCORE IS NOT NULL
GROUP BY
    S.STUDENT_ID,
    S.FIRST_NAME,
    S.LAST_NAME,
    S.GPA
HAVING ABS(
    S.GPA - LEAST(ROUND(AVG(E.SCORE) / 25, 2), 4.00)
) > 0.5;