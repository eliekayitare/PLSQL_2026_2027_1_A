-- ===========================================
-- Package : report_pkg
-- Purpose : Adding the audit procedure
-- Author : MUGISHA INTWALI Prince | ID: 20253SEN036
-- ===========================================

CREATE OR REPLACE PACKAGE report_pkg IS

    -- Tuition functions
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;


    -- Student reports
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );


    -- Audit report
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

--This will be added to the report_pkg body
PROCEDURE audit_report(
    p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
)
IS

    -- Outer cursor: one record per distinct enrollment
    CURSOR c_enrollments IS
        SELECT DISTINCT
            a.enrollment_id,
            s.first_name,
            s.last_name,
            c.course_code
        FROM enrollment_audit a
        JOIN students s
            ON a.student_id = s.student_id
        JOIN courses c
            ON a.course_id = c.course_id
        WHERE a.changed_at >= p_since
        ORDER BY a.enrollment_id;


    -- Inner cursor: all audit records for one enrollment
    CURSOR c_audit_rows(
        p_enrollment_id NUMBER
    )
    IS
        SELECT
            action,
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


    -- Variables for explicit outer cursor
    v_enrollment_id enrollment_audit.enrollment_id%TYPE;
    v_first_name    students.first_name%TYPE;
    v_last_name     students.last_name%TYPE;
    v_course_code   courses.course_code%TYPE;


    -- Summary counters
    v_inserts NUMBER := 0;
    v_updates NUMBER := 0;
    v_deletes NUMBER := 0;

BEGIN

    -- Open the outer cursor
    OPEN c_enrollments;

    LOOP

        -- Fetch the next enrollment
        FETCH c_enrollments
        INTO
            v_enrollment_id,
            v_first_name,
            v_last_name,
            v_course_code;

        -- Stop when no more records exist
        EXIT WHEN c_enrollments%NOTFOUND;


        -- Print enrollment information
        DBMS_OUTPUT.PUT_LINE(
            'Enrollment ' || v_enrollment_id ||
            ' | ' || v_first_name || ' ' || v_last_name ||
            ' | ' || v_course_code
        );


        -- Inner cursor FOR loop
        FOR rec IN c_audit_rows(v_enrollment_id)
        LOOP

            -- Print each audit change
            DBMS_OUTPUT.PUT_LINE(
                rec.action ||
                ' | score ' ||
                NVL(TO_CHAR(rec.old_score), 'NULL') ||
                ' -> ' ||
                NVL(TO_CHAR(rec.new_score), 'NULL') ||
                ' | grade ' ||
                NVL(rec.old_grade, 'NULL') ||
                ' -> ' ||
                NVL(rec.new_grade, 'NULL') ||
                ' | by ' ||
                rec.changed_by ||
                ' at ' ||
                TO_CHAR(rec.changed_at, 'HH24:MI:SS')
            );


            -- Count operations using CASE
            CASE rec.action

                WHEN 'I' THEN
                    v_inserts := v_inserts + 1;

                WHEN 'U' THEN
                    v_updates := v_updates + 1;

                WHEN 'D' THEN
                    v_deletes := v_deletes + 1;

            END CASE;

        END LOOP;

        DBMS_OUTPUT.PUT_LINE('');

    END LOOP;


    -- Close the outer cursor
    CLOSE c_enrollments;


    -- Print summary
    DBMS_OUTPUT.PUT_LINE('========== AUDIT SUMMARY ==========');
    DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts);
    DBMS_OUTPUT.PUT_LINE('Updates: ' || v_updates);
    DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_deletes);
    DBMS_OUTPUT.PUT_LINE(
        'Total changes: ' ||
        (v_inserts + v_updates + v_deletes)
    );

    DBMS_OUTPUT.PUT_LINE('===================================');

END audit_report;