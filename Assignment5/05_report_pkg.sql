--------------------------------------------------------------------------------
-- PACKAGE: report_pkg
-- Purpose: Tuition functions, student transcripts, and course reports (R10)
-- Public   : tuition_for_student, tuition_for_credits, student_transcript,course_report
-- Author   : Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- Purpose: Compute tuition for a credit count using reg_constants_pkg
    -- Params : p_credits IN NUMBER
    -- Rules  : R10
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- Purpose: Compute tuition for a student's Active enrollments via tuition_for_credits
    -- Params : p_student_id IN NUMBER
    -- Rules  : R10
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    -- Purpose: Print enrolled courses, GPA, total credits, and formatted tuition
    -- Params : p_student_id IN NUMBER
    -- Rules  : R6, R7, R10
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER;
    BEGIN
        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('=== STUDENT TRANSCRIPT: '
                             || reg_util_pkg.student_name(p_student_id)
                             || ' (ID: ' || p_student_id || ') ===');

        FOR r_enr IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        ) LOOP
            v_total_credits := v_total_credits + NVL(r_enr.credits, 0);
            DBMS_OUTPUT.PUT_LINE(
                r_enr.course_code || ' | ' || r_enr.course_name
                || ' | Credits: ' || r_enr.credits
                || ' | Score: ' || NVL(TO_CHAR(r_enr.score), 'Not graded')
                || ' | Grade: ' || NVL(r_enr.grade, '-')
            );
        END LOOP;

        v_tuition := tuition_for_student(p_student_id);
        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || TO_CHAR(NVL(v_gpa, 0), '0.00')
            || ' | Total Credits: ' || v_total_credits
            || ' | Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
    END student_transcript;

    -- Purpose: Print course summary, seats left, average score, and grade counts
    -- Params : p_department IN VARCHAR2 DEFAULT NULL
    -- Rules  : R3, R6
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses (cp_dept VARCHAR2) IS
            SELECT course_id, course_code, course_name, instructor, department
            FROM courses
            WHERE cp_dept IS NULL OR department = cp_dept
            ORDER BY course_code;

        CURSOR c_enrollments (cp_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = cp_course_id;

        v_course       c_courses%ROWTYPE;
        v_graded_cnt   NUMBER;
        v_sum_scores   NUMBER;
        v_cnt_a        NUMBER;
        v_cnt_b        NUMBER;
        v_cnt_c        NUMBER;
        v_cnt_d        NUMBER;
        v_cnt_f        NUMBER;
        v_letter       VARCHAR2(2);
        v_course_total NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS') || ' ===');

        OPEN c_courses(p_department);
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_course_total := v_course_total + 1;
            v_graded_cnt   := 0;
            v_sum_scores   := 0;
            v_cnt_a        := 0;
            v_cnt_b        := 0;
            v_cnt_c        := 0;
            v_cnt_d        := 0;
            v_cnt_f        := 0;

            FOR r_enr IN c_enrollments(v_course.course_id) LOOP
                IF r_enr.score IS NOT NULL THEN
                    v_graded_cnt := v_graded_cnt + 1;
                    v_sum_scores := v_sum_scores + r_enr.score;
                    v_letter     := reg_util_pkg.letter_grade(r_enr.score);

                    IF v_letter = 'A' THEN v_cnt_a := v_cnt_a + 1;
                    ELSIF v_letter = 'B' THEN v_cnt_b := v_cnt_b + 1;
                    ELSIF v_letter = 'C' THEN v_cnt_c := v_cnt_c + 1;
                    ELSIF v_letter = 'D' THEN v_cnt_d := v_cnt_d + 1;
                    ELSE v_cnt_f := v_cnt_f + 1;
                    END IF;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' | ' || v_course.course_name
                || ' | Instructor: ' || NVL(v_course.instructor, 'TBA')
                || ' | Seats Left: ' || NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), 'N/A')
                || ' | Graded: ' || v_graded_cnt
                || ' | Avg Score: ' || CASE WHEN v_graded_cnt > 0
                                            THEN TO_CHAR(ROUND(v_sum_scores / v_graded_cnt, 2), 'FM990.00')
                                            ELSE 'N/A' END
                || ' | A:' || v_cnt_a || ' B:' || v_cnt_b || ' C:' || v_cnt_c
                || ' D:' || v_cnt_d || ' F:' || v_cnt_f
            );
        END LOOP;
        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('Department Total Courses: ' || v_course_total);
    END course_report;

END report_pkg;
/

-- Compare tuition_for_student against Phase 0 baseline for students 1001..1010
SELECT
    student_id,
    reg_util_pkg.student_name(student_id) AS full_name,
    report_pkg.tuition_for_student(student_id) AS pkg_tuition_rwf,
    reg_util_pkg.format_rwf(report_pkg.tuition_for_student(student_id)) AS formatted_tuition
FROM students
WHERE student_id BETWEEN 1001 AND 1010
ORDER BY student_id;