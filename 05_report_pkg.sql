/*
PACKAGE : report_pkg
Purpose : Tuition calculations, student transcripts, and course reports (R6, R7, R10)
Public  : tuition_for_student, tuition_for_credits,
          student_transcript, course_report
Author  : Eric Kayihura  ID: 29719
*/
CREATE OR REPLACE PACKAGE report_pkg IS

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- Purpose: Calculate tuition in RWF from total credits (R10)
    -- Params : p_credits (IN)
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- Purpose: Calculate total tuition for a student's Active enrollments (R10)
    -- Params : p_student_id (IN)
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    -- Purpose: Print course-by-course transcript, GPA, credits, and tuition (R6, R10)
    -- Params : p_student_id (IN)
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa         students.gpa%TYPE;
        v_stu_name    VARCHAR2(120);
        v_act_credits NUMBER := 0;

        CURSOR c_enrollments IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.status
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code;
    BEGIN
        v_stu_name := reg_util_pkg.student_name(p_student_id);

        IF v_stu_name = 'Unknown student' THEN
            DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
            RETURN;
        END IF;

        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('============================================================');
        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT: ' || v_stu_name || ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('============================================================');

        FOR rec IN c_enrollments LOOP
            IF rec.status = reg_constants_pkg.c_status_active THEN
                v_act_credits := v_act_credits + NVL(rec.credits, 0);
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.course_code, 8) || ' | ' ||
                RPAD(rec.course_name, 30) || ' | ' ||
                rec.credits || ' cr | ' ||
                CASE
                    WHEN rec.score IS NULL THEN 'Not graded'
                    ELSE TO_CHAR(rec.score, 'FM990.0') || ' (' || reg_util_pkg.letter_grade(rec.score) || ')'
                END
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA            : ' || TO_CHAR(NVL(v_gpa, 0), 'FM0.00'));
        DBMS_OUTPUT.PUT_LINE('Active Credits : ' || v_act_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition Due    : ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
        DBMS_OUTPUT.PUT_LINE('============================================================');
    END student_transcript;

    -- Purpose: Print course seats left and grade distribution by department (R3, R6)
    -- Params : p_department (IN DEFAULT NULL)
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(TRIM(p_department))
            ORDER BY course_code;

        CURSOR c_course_enr(cp_course_id courses.course_id%TYPE) IS
            SELECT score
            FROM enrollments
            WHERE course_id = cp_course_id;

        v_course_rec c_courses%ROWTYPE;
        v_grade      VARCHAR2(2);
        v_cnt_a      NUMBER;
        v_cnt_b      NUMBER;
        v_cnt_c      NUMBER;
        v_cnt_d      NUMBER;
        v_cnt_f      NUMBER;
        v_ungraded   NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== COURSE REPORT (' || NVL(p_department, 'ALL DEPARTMENTS') || ') ===');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course_rec;
            EXIT WHEN c_courses%NOTFOUND;

            v_cnt_a    := 0;
            v_cnt_b    := 0;
            v_cnt_c    := 0;
            v_cnt_d    := 0;
            v_cnt_f    := 0;
            v_ungraded := 0;

            FOR enr_rec IN c_course_enr(v_course_rec.course_id) LOOP
                v_grade := reg_util_pkg.letter_grade(enr_rec.score);

                IF v_grade IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSIF v_grade = 'A' THEN
                    v_cnt_a := v_cnt_a + 1;
                ELSIF v_grade = 'B' THEN
                    v_cnt_b := v_cnt_b + 1;
                ELSIF v_grade = 'C' THEN
                    v_cnt_c := v_cnt_c + 1;
                ELSIF v_grade = 'D' THEN
                    v_cnt_d := v_cnt_d + 1;
                ELSE
                    v_cnt_f := v_cnt_f + 1;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course_rec.course_code, 8) || ' | ' ||
                RPAD(v_course_rec.course_name, 28) || ' | Seats left: ' ||
                LPAD(reg_util_pkg.seats_left(v_course_rec.course_id), 2) ||
                ' | A:' || v_cnt_a || ' B:' || v_cnt_b || ' C:' || v_cnt_c ||
                ' D:' || v_cnt_d || ' F:' || v_cnt_f || ' Ungraded:' || v_ungraded
            );
        END LOOP;
        CLOSE c_courses;
    END course_report;

END report_pkg;
/

-- Verification: Confirm package spec and body are VALID
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;

-- 4.1 Compare tuition_for_student with Phase 0 Tuition Baseline (Students 1001-1010)
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS full_name,
       report_pkg.tuition_for_student(s.student_id) AS tuition_rwf,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS formatted_tuition
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

-- 4.2 & 4.3 Test student_transcript and Computer Science course_report
SET SERVEROUTPUT ON;
BEGIN
    report_pkg.student_transcript(1001);
    DBMS_OUTPUT.PUT_LINE('');
    report_pkg.course_report('Computer Science');
END;
/