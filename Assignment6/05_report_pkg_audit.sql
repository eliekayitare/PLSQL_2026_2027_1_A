
-- ============================================================
-- ASSIGNMENT 6: AUDIT REPORT PACKAGE
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- Schema: DESIREE
-- Purpose: Preserve existing REPORT_PKG functionality
--          and add the enrollment audit report.
-- ============================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    ------------------------------------------------
    -- Tuition for a given number of credits
    ------------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) *
               reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    ------------------------------------------------
    -- Tuition for one student
    ------------------------------------------------
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER IS

        v_total_credits NUMBER;

    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
          ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status =
              reg_constants_pkg.c_enrollment_active_status;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    ------------------------------------------------
    -- Print an individual student's transcript
    ------------------------------------------------
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    ) IS

        v_student_name  VARCHAR2(200);
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER;

    BEGIN
        SELECT INITCAP(TRIM(first_name || ' ' || last_name)),
               gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('======================================');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('COURSE', 12) ||
            RPAD('COURSE NAME', 30) ||
            RPAD('CREDITS', 10) ||
            RPAD('SCORE', 12) ||
            'GRADE'
        );

        FOR r IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c
              ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
              AND e.status =
                  reg_constants_pkg.c_enrollment_active_status
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.course_code, 12) ||
                RPAD(r.course_name, 30) ||
                RPAD(TO_CHAR(r.credits), 10) ||
                RPAD(
                    NVL(TO_CHAR(r.score), 'Not graded'),
                    12
                ) ||
                CASE
                    WHEN r.score IS NULL THEN '-'
                    ELSE NVL(r.grade, '-')
                END
            );
        END LOOP;

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
          ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status =
              reg_constants_pkg.c_enrollment_active_status;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || TO_CHAR(v_gpa, '0.00'));
        DBMS_OUTPUT.PUT_LINE('Total credits: ' || v_total_credits);

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' ||
            reg_util_pkg.format_rwf(
                tuition_for_student(p_student_id)
            )
        );

        DBMS_OUTPUT.PUT_LINE('======================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );

    END student_transcript;


    ------------------------------------------------
    -- Course report with explicit outer cursor
    -- and parameterized explicit inner cursor
    ------------------------------------------------
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    ) IS

        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   max_students,
                   department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY course_code;

        CURSOR c_enrollments(
            cp_course_id NUMBER
        ) IS
            SELECT e.score,
                   e.grade
            FROM enrollments e
            WHERE e.course_id = cp_course_id
              AND e.status =
                  reg_constants_pkg.c_enrollment_active_status;

        v_course_id      courses.course_id%TYPE;
        v_course_code    courses.course_code%TYPE;
        v_course_name    courses.course_name%TYPE;
        v_max_students   courses.max_students%TYPE;
        v_department     courses.department%TYPE;

        v_score          enrollments.score%TYPE;
        v_grade          VARCHAR2(2);

        v_active_count   NUMBER;
        v_a_count        NUMBER;
        v_b_count        NUMBER;
        v_c_count        NUMBER;
        v_d_count        NUMBER;
        v_f_count        NUMBER;
        v_ungraded_count NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'ALL')
        );
        DBMS_OUTPUT.PUT_LINE('======================================');

        OPEN c_courses;

        LOOP
            FETCH c_courses
            INTO v_course_id,
                 v_course_code,
                 v_course_name,
                 v_max_students,
                 v_department;

            EXIT WHEN c_courses%NOTFOUND;

            v_active_count := 0;
            v_a_count := 0;
            v_b_count := 0;
            v_c_count := 0;
            v_d_count := 0;
            v_f_count := 0;
            v_ungraded_count := 0;

            OPEN c_enrollments(v_course_id);

            LOOP
                FETCH c_enrollments
                INTO v_score, v_grade;

                EXIT WHEN c_enrollments%NOTFOUND;

                v_active_count := v_active_count + 1;

                IF v_score IS NULL THEN
                    v_ungraded_count := v_ungraded_count + 1;
                ELSE
                    v_grade :=
                        reg_util_pkg.letter_grade(v_score);

                    CASE v_grade
                        WHEN 'A' THEN
                            v_a_count := v_a_count + 1;
                        WHEN 'B' THEN
                            v_b_count := v_b_count + 1;
                        WHEN 'C' THEN
                            v_c_count := v_c_count + 1;
                        WHEN 'D' THEN
                            v_d_count := v_d_count + 1;
                        WHEN 'F' THEN
                            v_f_count := v_f_count + 1;
                    END CASE;
                END IF;
            END LOOP;

            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE('--------------------------------------');

            DBMS_OUTPUT.PUT_LINE(
                v_course_code || ' - ' || v_course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' ||
                reg_util_pkg.seats_left(v_course_id)
            );

            DBMS_OUTPUT.PUT_LINE(
                'Active enrollments: ' || v_active_count
            );

            DBMS_OUTPUT.PUT_LINE(
                'Grades: A=' || v_a_count ||
                ', B=' || v_b_count ||
                ', C=' || v_c_count ||
                ', D=' || v_d_count ||
                ', F=' || v_f_count ||
                ', Ungraded=' || v_ungraded_count
            );

        END LOOP;

        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('======================================');

    END course_report;


    ------------------------------------------------
    -- Enrollment audit report (Assignment 6)
    -- Explicit outer cursor and parameterized inner
    -- cursor FOR loop.
    ------------------------------------------------
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS

        -- Outer cursor: distinct enrollment IDs
        -- that have audit records since p_since.
        CURSOR c_enrollment_ids IS
            SELECT DISTINCT enrollment_id
            FROM enrollment_audit
            WHERE changed_at >= p_since
            ORDER BY enrollment_id;

        -- Inner parameterized cursor:
        -- retrieve all changes for one enrollment.
        CURSOR c_audit_rows(
            p_enrollment_id NUMBER
        ) IS
            SELECT a.audit_id,
                   a.action,
                   a.old_status,
                   a.new_status,
                   a.old_score,
                   a.new_score,
                   a.old_grade,
                   a.new_grade,
                   a.changed_by,
                   a.changed_at,
                   INITCAP(
                       TRIM(s.first_name || ' ' || s.last_name)
                   ) AS student_name,
                   c.course_code
            FROM enrollment_audit a
            LEFT JOIN students s
              ON s.student_id = a.student_id
            LEFT JOIN courses c
              ON c.course_id = a.course_id
            WHERE a.enrollment_id = p_enrollment_id
              AND a.changed_at >= p_since
            ORDER BY a.changed_at, a.audit_id;

        v_enrollment_id enrollment_audit.enrollment_id%TYPE;

        v_insert_count NUMBER := 0;
        v_update_count NUMBER := 0;
        v_delete_count NUMBER := 0;
        v_total_count  NUMBER := 0;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Changes since: ' ||
            TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('======================================');

        -- Explicit OPEN of outer cursor.
        OPEN c_enrollment_ids;

        LOOP
            -- Explicit FETCH of outer cursor.
            FETCH c_enrollment_ids
            INTO v_enrollment_id;

            EXIT WHEN c_enrollment_ids%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE('--------------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ID: ' || v_enrollment_id
            );

            -- Parameterized inner cursor FOR loop.
            FOR r IN c_audit_rows(v_enrollment_id)
            LOOP
                DBMS_OUTPUT.PUT_LINE(
                    'Student: ' || NVL(r.student_name, 'Unknown')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Course: ' || NVL(r.course_code, 'Unknown')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Action: ' || r.action ||
                    ' | User: ' || r.changed_by
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Old status: ' || NVL(r.old_status, 'NULL') ||
                    ' | New status: ' || NVL(r.new_status, 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Old score: ' || NVL(TO_CHAR(r.old_score), 'NULL') ||
                    ' | New score: ' || NVL(TO_CHAR(r.new_score), 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Old grade: ' || NVL(r.old_grade, 'NULL') ||
                    ' | New grade: ' || NVL(r.new_grade, 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Changed at: ' ||
                    TO_CHAR(r.changed_at, 'YYYY-MM-DD HH24:MI:SS')
                );

                -- Count each audit action using CASE.
                CASE r.action
                    WHEN 'I' THEN
                        v_insert_count := v_insert_count + 1;
                    WHEN 'U' THEN
                        v_update_count := v_update_count + 1;
                    WHEN 'D' THEN
                        v_delete_count := v_delete_count + 1;
                END CASE;

                v_total_count := v_total_count + 1;

            END LOOP;

        END LOOP;

        -- Explicit CLOSE of outer cursor.
        CLOSE c_enrollment_ids;

        DBMS_OUTPUT.PUT_LINE('======================================');
        DBMS_OUTPUT.PUT_LINE('AUDIT SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_insert_count);
        DBMS_OUTPUT.PUT_LINE('Updates: ' || v_update_count);
        DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_delete_count);
        DBMS_OUTPUT.PUT_LINE('Total changes: ' || v_total_count);
        DBMS_OUTPUT.PUT_LINE('======================================');

    END audit_report;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg;
