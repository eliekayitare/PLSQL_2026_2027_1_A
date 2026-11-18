
-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition and registrar reports
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report,
--           audit_report
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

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

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

-- ===========================================
-- PACKAGE BODY : report_pkg
-- Purpose : implements tuition and reports
-- Author  : [ MUTANGANA Joseph] | ID: [ 29061 ]
-- ===========================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- ===========================================
    -- FUNCTION: tuition_for_credits
    -- Purpose : Calculates tuition from credits
    -- Params  : Number of credits
    -- Returns : Tuition amount in RWF
    -- Rules   : R10
    -- ===========================================

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER AS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- ===========================================
    -- FUNCTION: tuition_for_student
    -- Purpose : Calculates a student's tuition
    -- Params  : Student ID
    -- Returns : Tuition for active enrollments
    -- Rules   : R10
    -- ===========================================

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER AS

        v_total_credits NUMBER;

    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_status_active;

        RETURN tuition_for_credits(v_total_credits);

    END tuition_for_student;


    -- ===========================================
    -- PROCEDURE: student_transcript
    -- Purpose : Displays a student's academic record
    -- Params  : Student ID
    -- Rules   : Displays courses, grades, GPA and tuition
    -- ===========================================

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    ) AS

        v_student_name VARCHAR2(150);
        v_gpa STUDENTS.GPA%TYPE;
        v_total_credits NUMBER := 0;

    BEGIN

        SELECT first_name || ' ' || last_name, gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('================================');

        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------');

        FOR rec IN (
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.score,
                e.grade
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
              AND e.status = reg_constants_pkg.c_enrollment_status_active
            ORDER BY c.course_code
        ) LOOP

            DBMS_OUTPUT.PUT_LINE(
                rec.course_code || ' | '
                || rec.course_name || ' | '
                || rec.credits || ' credits | '
                || NVL(TO_CHAR(rec.score), 'Not graded')
                || ' | '
                || NVL(rec.grade, 'Not graded')
            );

            v_total_credits := v_total_credits + rec.credits;

        END LOOP;

        DBMS_OUTPUT.PUT_LINE('--------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total Credits: ' || v_total_credits
        );

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: '
            || reg_util_pkg.format_rwf(
                tuition_for_student(p_student_id)
            )
        );

        DBMS_OUTPUT.PUT_LINE('================================');

    END student_transcript;


    -- ===========================================
    -- PROCEDURE: course_report
    -- Purpose : Displays course enrolment and grade reports
    -- Params  : Department (optional)
    -- Rules   : Shows all departments when NULL
    -- ===========================================

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    ) AS

        CURSOR course_cursor IS
            SELECT
                course_id,
                course_code,
                course_name,
                department
            FROM courses
            WHERE p_department IS NULL
               OR department = p_department
            ORDER BY course_code;

        CURSOR enrollment_cursor(p_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id
              AND status = reg_constants_pkg.c_enrollment_status_active;

        v_course courses.course_code%TYPE;
        v_course_name courses.course_name%TYPE;
        v_course_id courses.course_id%TYPE;
        v_department courses.department%TYPE;

        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;

        v_grade VARCHAR2(2);
        v_score enrollments.score%TYPE;
        v_seats NUMBER;

    BEGIN

        OPEN course_cursor;

        LOOP

            FETCH course_cursor
            INTO v_course_id, v_course, v_course_name, v_department;

            EXIT WHEN course_cursor%NOTFOUND;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;

            DBMS_OUTPUT.PUT_LINE('--------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                v_course || ' - ' || v_course_name
            );

            v_seats := reg_util_pkg.seats_left(v_course_id);

            DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats);

            OPEN enrollment_cursor(v_course_id);

            LOOP

                FETCH enrollment_cursor INTO v_score;

                EXIT WHEN enrollment_cursor%NOTFOUND;

                IF v_score IS NOT NULL THEN

                    v_grade := reg_util_pkg.letter_grade(v_score);

                    CASE v_grade
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        WHEN 'F' THEN v_f := v_f + 1;
                    END CASE;

                END IF;

            END LOOP;

            CLOSE enrollment_cursor;

            DBMS_OUTPUT.PUT_LINE(
                'A: ' || v_a ||
                ' | B: ' || v_b ||
                ' | C: ' || v_c ||
                ' | D: ' || v_d ||
                ' | F: ' || v_f
            );

        END LOOP;

        CLOSE course_cursor;

        DBMS_OUTPUT.PUT_LINE('--------------------------------');

    END course_report;


    -- ===========================================
    -- PROCEDURE: audit_report
    -- Purpose : Displays enrollment audit history
    -- Params  : Start timestamp
    -- Rules   : R7
    -- ===========================================

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) AS

        -- Outer cursor: distinct audited enrollments
        CURSOR enrollment_cursor IS
            SELECT DISTINCT
                a.enrollment_id,
                s.first_name || ' ' || s.last_name AS student_name,
                c.course_code
            FROM enrollment_audit a
            JOIN students s
                ON a.student_id = s.student_id
            JOIN courses c
                ON a.course_id = c.course_id
            WHERE a.changed_at >= p_since
            ORDER BY a.enrollment_id;

        -- Inner cursor: audit changes for one enrollment
        CURSOR change_cursor(
            p_enrollment_id NUMBER
        ) IS
            SELECT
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

        v_enrollment_id enrollment_audit.enrollment_id%TYPE;
        v_student_name VARCHAR2(150);
        v_course_code courses.course_code%TYPE;

        v_inserts NUMBER := 0;
        v_updates NUMBER := 0;
        v_deletes NUMBER := 0;

    BEGIN

        OPEN enrollment_cursor;

        LOOP

            FETCH enrollment_cursor
            INTO v_enrollment_id, v_student_name, v_course_code;

            EXIT WHEN enrollment_cursor%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enrollment_id ||
                ' | ' || v_student_name ||
                ' | ' || v_course_code
            );

            -- Process changes for this enrollment
            FOR rec IN change_cursor(v_enrollment_id) LOOP

                DBMS_OUTPUT.PUT_LINE(
                    ' ' || rec.action ||
                    ' | status ' ||
                    NVL(rec.old_status, 'NULL') ||
                    ' -> ' ||
                    NVL(rec.new_status, 'NULL') ||
                    ' | score ' ||
                    NVL(TO_CHAR(rec.old_score), 'NULL') ||
                    ' -> ' ||
                    NVL(TO_CHAR(rec.new_score), 'NULL') ||
                    ' | grade ' ||
                    NVL(rec.old_grade, 'NULL') ||
                    ' -> ' ||
                    NVL(rec.new_grade, 'NULL') ||
                    ' | by ' || rec.changed_by ||
                    ' at ' ||
                    TO_CHAR(rec.changed_at, 'HH24:MI:SS')
                );

                -- Count each audit action
                CASE rec.action
                    WHEN 'I' THEN
                        v_inserts := v_inserts + 1;

                    WHEN 'U' THEN
                        v_updates := v_updates + 1;

                    WHEN 'D' THEN
                        v_deletes := v_deletes + 1;
                END CASE;

            END LOOP;

        END LOOP;

        CLOSE enrollment_cursor;

        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE('AUDIT SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('Updates: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_deletes);
        DBMS_OUTPUT.PUT_LINE('--------------------------------');

    END audit_report;

END report_pkg;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;


--Test the audit report
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.audit_report;
END;
/
