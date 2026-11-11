
-- =========================================================
-- INSY 8311 - ASSIGNMENT 4
-- THE AUCA REGISTRAR MODULE
-- FILE: 01_setup_and_baseline.sql
-- Author: Familoni Isaac Enioluwa | ID: 26835
-- =========================================================

SET SERVEROUTPUT ON;

-- =========================================================
-- PHASE 0.1: CREATE REGISTRAR_LOG TABLE IF IT DOES NOT EXIST
-- Purpose: Records enrollment, score and GPA activities.
-- Rule: R8
-- =========================================================

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM user_tables
    WHERE table_name = 'REGISTRAR_LOG';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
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
                        ''ENROLL'',
                        ''ENROLL_REJECTED'',
                        ''SCORE'',
                        ''SCORE_REJECTED'',
                        ''GPA_UPDATE''
                    )
                )
            )';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG table already exists.');
    END IF;
END;
/

-- =========================================================
-- PHASE 0.1: CREATE REGISTRAR_LOG_SEQ IF IT DOES NOT EXIST
-- Purpose: Generates unique log IDs.
-- Rule: R8
-- =========================================================

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM user_sequences
    WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE SEQUENCE registrar_log_seq
            START WITH 1
            INCREMENT BY 1
            NOCACHE';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ sequence created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ sequence already exists.');
    END IF;
END;
/

-- =========================================================
-- PHASE 0.2 - QUERY 1: COURSE CAPACITY OVERVIEW
-- Purpose: Shows active enrollments, available seats
-- and course fill rate, including courses with no
-- active enrollments.
-- =========================================================

SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left,
    ROUND(
        COUNT(e.enrollment_id) * 100 /
        NULLIF(c.max_students, 0),
        1
    ) AS fill_rate_percent
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
    AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY fill_rate_percent DESC NULLS LAST;

-- =========================================================
-- PHASE 0.2 - QUERY 2: GPA CHECK
-- Purpose: Identifies students whose stored GPA differs
-- from the calculated GPA by more than 0.5.
-- Rule: R7
-- =========================================================

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    ROUND(
        LEAST(AVG(e.score) / 25, 4.00),
        2
    ) AS calculated_gpa,
    ROUND(
        ABS(
            s.gpa -
            LEAST(AVG(e.score) / 25, 4.00)
        ),
        2
    ) AS gpa_difference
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
    s.gpa -
    LEAST(AVG(e.score) / 25, 4.00)
) > 0.5
ORDER BY gpa_difference DESC;

-- =========================================================
-- PHASE 0.2 - QUERY 3: STUDENTS WAITING FOR GRADES
-- Purpose: Lists students with ungraded courses and
-- counts their ungraded enrollments.
-- Uses EXISTS and a correlated subquery.
-- =========================================================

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

-- =========================================================
-- END OF FILE 01_SETUP_AND_BASELINE.SQL
-- =========================================================
