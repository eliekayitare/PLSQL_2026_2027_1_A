
-- ============================================================
-- ASSIGNMENT 6 - PHASE 4
-- EXTEND REPORT_PKG WITH AUDIT REPORT
-- Student ID: 29820
-- Student: Arnold Gusenga
-- ============================================================

SET SERVEROUTPUT ON;

-- ============================================================
-- PACKAGE SPECIFICATION
-- ============================================================

CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    PROCEDURE course_report;

    -- New procedure for Assignment 6
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg;


-- ============================================================
-- PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN p_credits *
               reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(150);
    BEGIN
        v_student_name :=
            reg_util_pkg.student_name(p_student_id);

        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('====================================');

        FOR r IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade,
                   e.status
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(r.grade, 'N/A') ||
                ' | Status: ' || r.status
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('====================================');

    END student_transcript;


    PROCEDURE course_report
    IS
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   max_students
            FROM courses
            ORDER BY course_code;

        CURSOR c_enrollments(p_course_id NUMBER) IS
            SELECT COUNT(*) AS total_enrolled
            FROM enrollments
            WHERE course_id = p_course_id
              AND status =
                  reg_constants_pkg.c_enrollment_active;

        v_course c_courses%ROWTYPE;
        v_total_enrolled NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('COURSE ENROLLMENT REPORT');
        DBMS_OUTPUT.PUT_LINE('====================================');

        OPEN c_courses;

        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            OPEN c_enrollments(v_course.course_id);
            FETCH c_enrollments INTO v_total_enrolled;
            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' | ' ||
                v_course.course_name ||
                ' | Enrolled: ' || v_total_enrolled ||
                ' | Maximum: ' || v_course.max_students
            );

        END LOOP;

        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('====================================');

    END course_report;


    -- ========================================================
    -- NEW PROCEDURE: AUDIT REPORT
    -- Assignment 6 - Rule R7
    -- ========================================================

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS

        -- Outer cursor:
        -- Finds distinct enrollments with audit activity
        CURSOR c_enrollments IS
            SELECT DISTINCT
                   enrollment_id,
                   student_id,
                   course_id
            FROM enrollment_audit
            WHERE changed_at >= p_since
            ORDER BY enrollment_id;

        -- Inner cursor:
        -- Retrieves audit history for one enrollment
        CURSOR c_audit(p_enrollment_id NUMBER) IS
            SELECT audit_id,
                   action,
                   old_status,
                   new_status,
                   old_score,
                   new_score,
                   old_grade,
                   new_grade,
                   changed_by,
                   changed_at
            FROM enrollment_audit
            WHERE enrollment_id = p_enrollment_id
              AND changed_at >= p_since
            ORDER BY changed_at, audit_id;

        v_enrollment c_enrollments%ROWTYPE;
        v_audit      c_audit%ROWTYPE;

        -- Action counters
        v_insert_count NUMBER := 0;
        v_update_count NUMBER := 0;
        v_delete_count NUMBER := 0;

        v_total_count NUMBER := 0;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('==============================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE('==============================================');

        DBMS_OUTPUT.PUT_LINE(
            'Records since: ' ||
            TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE('==============================================');

        -- Open outer cursor
        OPEN c_enrollments;

        LOOP

            FETCH c_enrollments INTO v_enrollment;

            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ID: ' || v_enrollment.enrollment_id ||
                ' | Student ID: ' || v_enrollment.student_id ||
                ' | Course ID: ' || v_enrollment.course_id
            );

            -- Open inner cursor for this enrollment
            OPEN c_audit(v_enrollment.enrollment_id);

            LOOP

                FETCH c_audit INTO v_audit;

                EXIT WHEN c_audit%NOTFOUND;

                DBMS_OUTPUT.PUT_LINE(
                    '  Action: ' || v_audit.action ||
                    ' | Old Status: ' ||
                    NVL(v_audit.old_status, 'NULL') ||
                    ' | New Status: ' ||
                    NVL(v_audit.new_status, 'NULL') ||
                    ' | Old Score: ' ||
                    NVL(TO_CHAR(v_audit.old_score), 'NULL') ||
                    ' | New Score: ' ||
                    NVL(TO_CHAR(v_audit.new_score), 'NULL') ||
                    ' | Old Grade: ' ||
                    NVL(v_audit.old_grade, 'NULL') ||
                    ' | New Grade: ' ||
                    NVL(v_audit.new_grade, 'NULL') ||
                    ' | User: ' || v_audit.changed_by ||
                    ' | Time: ' ||
                    TO_CHAR(
                        v_audit.changed_at,
                        'YYYY-MM-DD HH24:MI:SS'
                    )
                );

                -- Count each action
                IF v_audit.action = 'I' THEN
                    v_insert_count := v_insert_count + 1;

                ELSIF v_audit.action = 'U' THEN
                    v_update_count := v_update_count + 1;

                ELSIF v_audit.action = 'D' THEN
                    v_delete_count := v_delete_count + 1;

                END IF;

                v_total_count := v_total_count + 1;

            END LOOP;

            -- Close inner cursor
            CLOSE c_audit;

            DBMS_OUTPUT.PUT_LINE('----------------------------------------------');

        END LOOP;

        -- Close outer cursor
        CLOSE c_enrollments;

        -- Display summary
        DBMS_OUTPUT.PUT_LINE('AUDIT SUMMARY');
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('INSERT actions: ' || v_insert_count);
        DBMS_OUTPUT.PUT_LINE('UPDATE actions: ' || v_update_count);
        DBMS_OUTPUT.PUT_LINE('DELETE actions: ' || v_delete_count);
        DBMS_OUTPUT.PUT_LINE('TOTAL actions:  ' || v_total_count);
        DBMS_OUTPUT.PUT_LINE('==============================================');

    END audit_report;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg;


-- ============================================================
-- VERIFY PACKAGE STATUS
-- ============================================================

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;


-- ============================================================
-- VERIFY PACKAGE ERRORS
-- ============================================================

SELECT name,
       type,
       line,
       position,
       text
FROM user_errors
WHERE name = 'REPORT_PKG'
ORDER BY sequence;
