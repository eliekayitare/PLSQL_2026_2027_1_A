-- =====================================================================
-- Assignment 5 - Script 05 : report_pkg (Phase 4)
-- Author : Semigabo Irakoze Klevis | ID: 27974
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 250
SET PAGESIZE 100

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition calculations (R10), student transcripts and
--           course reports with grade distribution (R6)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : Semigabo Irakoze Klevis | ID: 27974
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS

    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript (p_student_id IN NUMBER);

    PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- ===========================================
    -- FUNCTION: tuition_for_credits
    -- Purpose : applies the tuition rate to a number of credits
    -- Params  : p_credits IN NUMBER
    -- Returns : credits * rate (a NULL count of credits counts as 0)
    -- Rules   : R10 (reg_constants_pkg.c_tuition_per_credit)
    -- ===========================================
    FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ===========================================
    -- FUNCTION: tuition_for_student
    -- Purpose : tuition owed by one student
    -- Params  : p_student_id IN NUMBER
    -- Returns : tuition over the student's Active enrollments
    --           (0 for no enrollments or an unknown student)
    -- Rules   : R10 (through tuition_for_credits)
    -- ===========================================
    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        -- SUM over no rows returns NULL, never NO_DATA_FOUND
        SELECT SUM(c.credits)
        INTO   v_credits
        FROM   enrollments e
               JOIN courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enrollment_active;

        -- the rate is applied in one place only
        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- ===========================================
    -- PROCEDURE: student_transcript
    -- Purpose : prints one line per enrollment, then GPA, total credits
    --           and tuition for one student
    -- Params  : p_student_id IN NUMBER
    -- Rules   : R6 (reg_util_pkg.letter_grade), R10 (Active credits,
    --           formatted with reg_util_pkg.format_rwf)
    -- ===========================================
    PROCEDURE student_transcript (p_student_id IN NUMBER) IS
        CURSOR c_enrollments IS
            SELECT c.course_code, c.course_name, c.credits, e.score, e.status
            FROM   enrollments e
                   JOIN courses c ON c.course_id = e.course_id
            WHERE  e.student_id = p_student_id
            ORDER  BY c.course_code;

        v_gpa      students.gpa%TYPE;
        v_credits  NUMBER      := 0;
        v_lines    PLS_INTEGER := 0;
    BEGIN
        BEGIN
            SELECT gpa INTO v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('===== TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (' || p_student_id || ') =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 32) || RPAD('Credits', 9)
                             || RPAD('Score', 12) || RPAD('Grade', 7) || 'Status');

        FOR r IN c_enrollments LOOP
            v_lines := v_lines + 1;

            DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9)
                || RPAD(r.course_name, 32)
                || RPAD(r.credits, 9)
                || RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12)
                || RPAD(NVL(reg_util_pkg.letter_grade(r.score), '-'), 7)
                || r.status);

            -- tuition is counted over Active enrollments only (R10)
            IF r.status = reg_constants_pkg.c_enrollment_active THEN
                v_credits := v_credits + r.credits;
            END IF;
        END LOOP;

        IF v_lines = 0 THEN
            DBMS_OUTPUT.PUT_LINE('(no enrollments)');
        END IF;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 75, '-'));
        DBMS_OUTPUT.PUT_LINE('GPA                    : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), '-'));
        DBMS_OUTPUT.PUT_LINE('Total credits (Active) : ' || v_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition                : '
                             || reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
        DBMS_OUTPUT.PUT_LINE('');
    END student_transcript;

    -- ===========================================
    -- PROCEDURE: course_report
    -- Purpose : per course, seats left and the A-F grade distribution
    --           plus the number of ungraded enrollments
    -- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all)
    -- Rules   : R3 (reg_util_pkg.seats_left), R6 (reg_util_pkg.letter_grade)
    -- ===========================================
    PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
        -- outer cursor: opened, fetched and closed explicitly
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department
            FROM   courses
            WHERE  p_department IS NULL
               OR  department = p_department
            ORDER  BY department, course_code;

        -- inner cursor with a parameter: one course's enrollments
        CURSOR c_enrollments (p_course_id IN NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = p_course_id;

        v_course    c_courses%ROWTYPE;
        v_found     PLS_INTEGER := 0;
        v_a PLS_INTEGER; v_b PLS_INTEGER; v_c PLS_INTEGER;
        v_d PLS_INTEGER; v_f PLS_INTEGER; v_ungraded PLS_INTEGER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: '
                             || NVL(p_department, 'ALL DEPARTMENTS') || ' =====');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_found := v_found + 1;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

            FOR r IN c_enrollments(v_course.course_id) LOOP
                -- grade calculated from the score (R6), not the stored grade;
                -- a NULL score gives a NULL letter and falls into ELSE
                CASE reg_util_pkg.letter_grade(r.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                    ELSE v_ungraded := v_ungraded + 1;
                END CASE;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 9)
                || RPAD(v_course.course_name, 32)
                || RPAD(v_course.department, 20)
                || 'seats left ' || LPAD(reg_util_pkg.seats_left(v_course.course_id), 3)
                || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c
                || ' D:' || v_d || ' F:' || v_f
                || ' | ungraded:' || v_ungraded);
        END LOOP;
        CLOSE c_courses;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found for this department.');
        END IF;
        DBMS_OUTPUT.PUT_LINE('');
    END course_report;

END report_pkg;
/

-- ---------------------------------------------------------------------
-- Compilation check
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER  BY object_type;

-- ---------------------------------------------------------------------
-- 4.1 tuition_for_student in a SELECT, next to the Phase 0 baseline
--     calculation; the difference column must be 0 on every row
-- ---------------------------------------------------------------------
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)                 AS full_name,
       b.baseline_tuition,
       report_pkg.tuition_for_student(s.student_id)            AS package_tuition,
       report_pkg.tuition_for_student(s.student_id)
           - b.baseline_tuition                                AS difference,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS formatted
FROM   students s
       JOIN (SELECT s2.student_id,
                    NVL(SUM(c.credits), 0) * 150000 AS baseline_tuition
             FROM   students s2
                    LEFT JOIN enrollments e
                           ON  e.student_id = s2.student_id
                           AND e.status     = 'Active'
                    LEFT JOIN courses c
                           ON  c.course_id  = e.course_id
             GROUP  BY s2.student_id) b
         ON b.student_id = s.student_id
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER  BY s.student_id;

-- ---------------------------------------------------------------------
-- 4.2 transcripts (a student with grades, the P1 student, unknown ID)
-- ---------------------------------------------------------------------
EXEC report_pkg.student_transcript(1001)
EXEC report_pkg.student_transcript(1010)
EXEC report_pkg.student_transcript(9999)

-- ---------------------------------------------------------------------
-- 4.3 course report: Computer Science must agree with the Phase 0
--     grade distribution query; then every department (default)
-- ---------------------------------------------------------------------
EXEC report_pkg.course_report('Computer Science')
EXEC report_pkg.course_report
