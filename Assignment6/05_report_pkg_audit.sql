-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : Reports and tuition calculations (R10)
-- Public  : tuition_for_student,
--           tuition_for_credits,
--           student_transcript,
--           course_report,
--           audit_report
-- Author  : Alaa Balhusn | ID: 28530
-- Part    : 4
-- ===========================================

CREATE OR REPLACE PACKAGE report_pkg AS

    -- Calculate tuition for one student
    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER;

    -- Calculate tuition based on credits
    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER;

    -- Display a student's academic transcript
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    -- Display course information and grade distribution
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

    -- Display enrollment audit history
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/

-- ===========================================
-- PACKAGE BODY : report_pkg
-- Purpose      : Tuition calculations and academic reports
-- Author       : Alaa Balhusn | ID: 28530
-- ===========================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- ===========================================
    -- FUNCTION : tuition_for_credits
    -- Purpose  : Calculate tuition based on credits
    -- Parameter: p_credits
    -- Rule     : R10
    -- ===========================================
    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_rate;
    END tuition_for_credits;


    -- ===========================================
    -- FUNCTION : tuition_for_student
    -- Purpose  : Calculate tuition for a student's active enrollments
    -- Parameter: p_student_id
    -- Rule     : R10
    -- ===========================================
    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    -- ===========================================
    -- PROCEDURE : student_transcript
    -- Purpose    : Display a student's academic transcript
    -- Parameter  : p_student_id
    -- Uses       : Cursor FOR loop
    -- ===========================================
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER := 0;
    BEGIN
        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('--------------------------------');

        FOR rec IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
              AND e.status = reg_constants_pkg.c_enrollment_active
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                rec.course_code || ' - ' ||
                rec.course_name || ' | Credits: ' ||
                rec.credits || ' | Score: ' ||
                NVL(TO_CHAR(rec.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(rec.grade, 'Not graded')
            );

            v_total_credits := v_total_credits + rec.credits;
        END LOOP;

        v_tuition := tuition_for_credits(v_total_credits);

        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student not found: ' || p_student_id);
    END student_transcript;


    -- ===========================================
    -- PROCEDURE : course_report
    -- Purpose    : Display courses and grade distribution
    -- Parameter  : p_department (optional)
    -- Uses       : Explicit outer cursor and parameterized inner cursor
    -- ===========================================
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name
            FROM courses
            WHERE p_department IS NULL
               OR department = p_department
            ORDER BY course_code;

        CURSOR c_enrollments(p_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id
              AND status = reg_constants_pkg.c_enrollment_active
              AND score IS NOT NULL;

        v_course_id NUMBER;
        v_course_code courses.course_code%TYPE;
        v_course_name courses.course_name%TYPE;
        v_score NUMBER;

        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'All Departments')
        );

        OPEN c_courses;

        LOOP
            FETCH c_courses
            INTO v_course_id, v_course_code, v_course_name;

            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;

            DBMS_OUTPUT.PUT_LINE('--------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                v_course_code || ' - ' || v_course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' ||
                reg_util_pkg.seats_left(v_course_id)
            );

            OPEN c_enrollments(v_course_id);

            LOOP
                FETCH c_enrollments INTO v_score;
                EXIT WHEN c_enrollments%NOTFOUND;

                CASE reg_util_pkg.letter_grade(v_score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;
            END LOOP;

            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE(
                'Grades: A=' || v_a ||
                ', B=' || v_b ||
                ', C=' || v_c ||
                ', D=' || v_d ||
                ', F=' || v_f
            );
        END LOOP;

        CLOSE c_courses;

    END course_report;


    -- ===========================================
    -- PROCEDURE : report_pkg.audit_report
    -- Package   : REPORT_PKG
    -- Purpose   : Display enrollment audit history
    -- Parameter : p_since IN TIMESTAMP
    -- Cursors   : Explicit outer cursor (OPEN, FETCH, CLOSE)
    --             Parameterized inner cursor (cursor FOR loop)
    -- Events    : Reads ENROLLMENT_AUDIT records
    -- Rules     : R7
    -- Author    : Alaa Balhusn | ID: 28530
    -- Part      : 4.1
    -- ===========================================
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS

        -- Outer cursor: distinct enrollments with audit records
        CURSOR c_enrollments IS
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

        -- Inner cursor: audit records for one enrollment
        CURSOR c_audit(p_enrollment_id NUMBER) IS
            SELECT action,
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

        v_enrollment_id NUMBER;
        v_student_name VARCHAR2(101);
        v_course_code courses.course_code%TYPE;

        v_inserts NUMBER := 0;
        v_updates NUMBER := 0;
        v_deletes NUMBER := 0;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE('================================');

        -- Explicit outer cursor
        OPEN c_enrollments;

        LOOP
            FETCH c_enrollments
            INTO v_enrollment_id, v_student_name, v_course_code;

            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enrollment_id ||
                ' | ' || v_student_name ||
                ' | ' || v_course_code
            );

            -- Parameterized inner cursor FOR loop
            FOR rec IN c_audit(v_enrollment_id)
            LOOP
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
                    ' | by ' || rec.changed_by ||
                    ' at ' ||
                    TO_CHAR(rec.changed_at, 'HH24:MI:SS')
                );

                -- Count audit operations
                CASE rec.action
                    WHEN 'I' THEN
                        v_inserts := v_inserts + 1;

                    WHEN 'U' THEN
                        v_updates := v_updates + 1;

                    WHEN 'D' THEN
                        v_deletes := v_deletes + 1;
                END CASE;

            END LOOP;

            DBMS_OUTPUT.PUT_LINE('--------------------------------');

        END LOOP;

        CLOSE c_enrollments;

        -- Final summary
        DBMS_OUTPUT.PUT_LINE('AUDIT SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('Updates: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_deletes);

        DBMS_OUTPUT.PUT_LINE(
            'Total changes: ' ||
            (v_inserts + v_updates + v_deletes)
        );

    END audit_report;

END report_pkg;
/

-- ===========================================
-- TESTS
-- ===========================================

-- 4.1 Test tuition calculation
SELECT
    student_id,
    first_name || ' ' || last_name AS student_name,
    report_pkg.tuition_for_student(student_id) AS tuition
FROM students
WHERE student_id BETWEEN 1001 AND 1010
ORDER BY student_id;


-- 4.2 Test student transcript
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.student_transcript(1001);
END;
/


-- 4.3 Test course report
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.course_report('Computer Science');
END;
/


-- 4.4 Test enrollment audit report
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.audit_report;
END;
/

SET SERVEROUTPUT ON;

BEGIN
    REPORT_PKG.audit_report(TIMESTAMP '2026-12-01 00:00:00');
END;
/
-- Final test
SAVEPOINT phase4_audit_test;

UPDATE enrollments
SET status = status
WHERE enrollment_id = (
    SELECT MIN(enrollment_id)
    FROM enrollments
);
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.audit_report(
        TIMESTAMP '2026-12-01 00:00:00'
    );
END;
/
ROLLBACK TO phase4_audit_test;
--=======================================================
-- END OF PHASE 4
--=======================================================