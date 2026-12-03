-- =========================================================
-- ASSIGNMENT 6 - PHASE 4
-- File: 05_report_pkg_audit.sql
-- Package: report_pkg
-- Purpose: Extend Assignment 5 report_pkg with audit_report.
-- Author  : Gisele Dushimimana | ID: 26710
-- =========================================================


-- =========================================================
-- PART 1: PACKAGE SPECIFICATION
-- =========================================================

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

    -- Assignment 6: New audit report procedure
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

-- =========================================================
-- PART 2: PACKAGE BODY
-- =========================================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS


    -- =====================================================
    -- 1. TUITION FOR CREDITS
    -- =====================================================

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- =====================================================
    -- 2. TUITION FOR A STUDENT
    -- =====================================================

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
          AND e.status =
              reg_constants_pkg.c_enrollment_status_active;

        RETURN tuition_for_credits(v_total_credits);

    END tuition_for_student;


    -- =====================================================
    -- 3. STUDENT TRANSCRIPT
    -- =====================================================

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name  VARCHAR2(200);
        v_gpa           NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER;

    BEGIN

        v_student_name :=
            reg_util_pkg.student_name(p_student_id);

        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE(
            '=========================================='
        );

        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');

        DBMS_OUTPUT.PUT_LINE(
            '=========================================='
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ID   : ' || p_student_id
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student Name : ' || v_student_name
        );

        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------'
        );

        FOR r IN (
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.score
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
              AND e.status =
                  reg_constants_pkg.c_enrollment_status_active
            ORDER BY c.course_code
        )
        LOOP

            v_total_credits :=
                v_total_credits + r.credits;

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(
                    reg_util_pkg.letter_grade(r.score),
                    'Not graded'
                )
            );

        END LOOP;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------'
        );

        DBMS_OUTPUT.PUT_LINE(
            'GPA            : ' ||
            NVL(TO_CHAR(v_gpa), 'Not available')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total Credits  : ' || v_total_credits
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total Tuition  : ' ||
            reg_util_pkg.format_rwf(v_tuition)
        );

        DBMS_OUTPUT.PUT_LINE(
            '=========================================='
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN

            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );

    END student_transcript;


    -- =====================================================
    -- 4. COURSE REPORT
    -- =====================================================

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS

        -- Explicit outer cursor for courses
        CURSOR c_courses IS
            SELECT
                course_id,
                course_code,
                course_name,
                department,
                max_students
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY department, course_code;

------------------------------------------------------------------------------------------------------------------------------
        -- Parameterized inner cursor for enrollments
        CURSOR c_enrollments(
            p_course_id IN NUMBER
        )
        IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;


        v_score          enrollments.score%TYPE;

        v_a_count        NUMBER;
        v_b_count        NUMBER;
        v_c_count        NUMBER;
        v_d_count        NUMBER;
        v_f_count        NUMBER;
        v_ungraded_count NUMBER;
        v_total_count    NUMBER;
        v_seats_left     NUMBER;

        v_course_id      courses.course_id%TYPE;
        v_course_code    courses.course_code%TYPE;
        v_course_name    courses.course_name%TYPE;
        v_department     courses.department%TYPE;
        v_max_students   courses.max_students%TYPE;

    BEGIN

        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );

        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');

        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'ALL')
        );

        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );

        OPEN c_courses;

        LOOP

            FETCH c_courses
            INTO
                v_course_id,
                v_course_code,
                v_course_name,
                v_department,
                v_max_students;

            EXIT WHEN c_courses%NOTFOUND;

            -- Reset counters for each course
            v_a_count        := 0;
            v_b_count        := 0;
            v_c_count        := 0;
            v_d_count        := 0;
            v_f_count        := 0;
            v_ungraded_count := 0;
            v_total_count    := 0;

            OPEN c_enrollments(v_course_id);

            LOOP

                FETCH c_enrollments INTO v_score;

                EXIT WHEN c_enrollments%NOTFOUND;

                v_total_count := v_total_count + 1;

                IF v_score IS NULL THEN

                    v_ungraded_count :=
                        v_ungraded_count + 1;

                ELSE

                    CASE reg_util_pkg.letter_grade(v_score)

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

            -- Calculate available seats
            v_seats_left :=
                reg_util_pkg.seats_left(v_course_id);

            DBMS_OUTPUT.PUT_LINE(
                '------------------------------------------------------------'
            );

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || v_course_code ||
                ' - ' || v_course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_department
            );

            DBMS_OUTPUT.PUT_LINE(
                'Maximum Students: ' || v_max_students
            );

            DBMS_OUTPUT.PUT_LINE(
                'A: ' || v_a_count ||
                ' | B: ' || v_b_count ||
                ' | C: ' || v_c_count ||
                ' | D: ' || v_d_count ||
                ' | F: ' || v_f_count ||
                ' | Ungraded: ' || v_ungraded_count
            );

            DBMS_OUTPUT.PUT_LINE(
                'Total Enrollments: ' || v_total_count
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' || v_seats_left
            );

        END LOOP;

        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;

            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;

            RAISE;

    END course_report;


    -- =====================================================
    -- 5. AUDIT REPORT - ASSIGNMENT 6
    -- Procedure: audit_report
    -- Author  : Gisele Dushimimana | ID: 26710
    -- Requirements:
    -- 1. Explicit outer cursor (OPEN, FETCH, CLOSE).
    -- 2. Distinct enrollments with audit records since p_since.
    -- 3. Parameterized inner cursor using p_enrollment_id.
    -- 4. Inner cursor processed with cursor FOR loop.
    -- 5. Audit records displayed chronologically.
    -- 6. Count INSERT, UPDATE and DELETE using CASE.
    -- =====================================================

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS

        -- Outer cursor: find distinct enrollments
        -- that have audit records since p_since.
        CURSOR c_enrollments IS
            SELECT DISTINCT enrollment_id
            FROM enrollment_audit
            WHERE changed_at >= p_since
            ORDER BY enrollment_id;


        -- Inner parameterized cursor:
        -- retrieve audit history for one enrollment.
        CURSOR c_audit(
            p_enrollment_id IN NUMBER
        )
        IS
            SELECT
                a.audit_id,
                a.enrollment_id,
                a.action,
                a.student_id,
                a.course_id,
                s.first_name,
                s.last_name,
                c.course_code,
                a.old_score,
                a.new_score,
                a.old_grade,
                a.new_grade,
                a.changed_by,
                a.changed_at
            FROM enrollment_audit a
            JOIN students s
                ON a.student_id = s.student_id
            JOIN courses c
                ON a.course_id = c.course_id
            WHERE a.enrollment_id = p_enrollment_id
              AND a.changed_at >= p_since
            ORDER BY a.changed_at, a.audit_id;


        -- Outer cursor variable
        v_enrollment_id
            enrollment_audit.enrollment_id%TYPE;


        -- Audit operation counters
        v_insert_count NUMBER := 0;
        v_update_count NUMBER := 0;
        v_delete_count NUMBER := 0;

    BEGIN

        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );

        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');

        DBMS_OUTPUT.PUT_LINE(
            'Since: ' ||
            TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS')
        );

        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );


        -- OPEN the explicit outer cursor
        OPEN c_enrollments;

        LOOP

            -- FETCH the next enrollment
            FETCH c_enrollments
            INTO v_enrollment_id;

            EXIT WHEN c_enrollments%NOTFOUND;

            --========================================================================
            -- Process audit history for this enrollment.
            -- The cursor FOR loop automatically opens,
            -- fetches and closes the inner cursor
            --=======================================================================
            FOR r IN c_audit(v_enrollment_id)
            LOOP

                DBMS_OUTPUT.PUT_LINE(
                    'Enrollment ' || r.enrollment_id ||
                    ' | ' || r.first_name || ' ' ||
                    r.last_name ||
                    ' | ' || r.course_code ||
                    ' ' || r.action ||
                    ' | score ' ||
                    NVL(TO_CHAR(r.old_score), 'NULL') ||
                    ' -> ' ||
                    NVL(TO_CHAR(r.new_score), 'NULL') ||
                    ' | grade ' ||
                    NVL(r.old_grade, 'NULL') ||
                    ' -> ' ||
                    NVL(r.new_grade, 'NULL') ||
                    ' | by ' || r.changed_by ||
                    ' at ' ||
                    TO_CHAR(r.changed_at, 'HH24:MI:SS')
                );


                -- Count operations using CASE
                CASE r.action

                    WHEN 'I' THEN
                        v_insert_count :=
                            v_insert_count + 1;

                    WHEN 'U' THEN
                        v_update_count :=
                            v_update_count + 1;

                    WHEN 'D' THEN
                        v_delete_count :=
                            v_delete_count + 1;

                END CASE;

            END LOOP;

        END LOOP;


        -- CLOSE the explicit outer cursor
        CLOSE c_enrollments;


        -- Print final audit summary
        DBMS_OUTPUT.PUT_LINE(
            '------------------------------------------------------------'
        );

        DBMS_OUTPUT.PUT_LINE(
            'TOTAL INSERTS : ' || v_insert_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'TOTAL UPDATES : ' || v_update_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'TOTAL DELETES : ' || v_delete_count
        );

        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );


    EXCEPTION
        WHEN OTHERS THEN

            -- Close outer cursor if an error occurs
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;

            RAISE;

    END audit_report;


END report_pkg;
/

-- =========================================================
-- PART 3: VERIFY PACKAGE STATUS
-- =========================================================

SELECT
    object_name,
    object_type,
    status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;


-- =========================================================
-- PART 4: CHECK COMPILATION ERRORS
-- =========================================================

SHOW ERRORS PACKAGE report_pkg;

SHOW ERRORS PACKAGE BODY report_pkg;


-- =========================================================
-- PART 5: TEST AUDIT REPORT
-- =========================================================

SET SERVEROUTPUT ON;

BEGIN
    report_pkg.audit_report(
        TIMESTAMP '2026-12-01 00:00:00'
    );
END;
/

-- =========================================================
-- PART 6: TEST AUDIT REPORT USING DEFAULT TIMESTAMP
-- =========================================================

BEGIN
    report_pkg.audit_report();
END;
/

-- =========================================================
-- END OF ASSIGNMENT 6 - PHASE 4
-- ============================================