-- PACKAGE : report_pkg
-- Purpose : Student transcripts, course reports and tuition calculations (R3,R6,R10).
-- Public  : tuition_for_student, tuition_for_credits, student_transcript, course_report.

CREATE OR REPLACE PACKAGE report_pkg IS
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
    PROCEDURE student_transcript(p_student_id IN NUMBER);
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS
    -- PURPOSE: Calculate charge from credits. PARAMS: credits IN. RULES: R10.
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- PURPOSE: Sum Active credits and delegate to tuition_for_credits. PARAMS: student ID IN. RULES: R10.
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0) INTO v_credits
        FROM enrollments e JOIN courses c ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;
        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- PURPOSE: Print enrollment lines and summary totals. PARAMS: student ID IN. RULES: R10.
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa students.gpa%TYPE;
        v_total_active_credits NUMBER := 0;
        CURSOR c_student_courses IS
            SELECT c.course_code, c.course_name, c.credits, e.score, e.grade, e.status
            FROM enrollments e JOIN courses c ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code;
    BEGIN
        SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
        DBMS_OUTPUT.PUT_LINE('Transcript: ' || reg_util_pkg.student_name(p_student_id));
        FOR r IN c_student_courses LOOP
            DBMS_OUTPUT.PUT_LINE(r.course_code || ' | ' || r.course_name || ' | Credits ' || r.credits
                || ' | Score ' || NVL(TO_CHAR(r.score), 'Not graded')
                || ' | Grade ' || NVL(r.grade, 'N/A') || ' | ' || r.status);
            IF r.status = reg_constants_pkg.c_enrollment_active THEN
                v_total_active_credits := v_total_active_credits + r.credits;
            END IF;
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa, 'FM990.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Active credits: ' || v_total_active_credits
            || ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_credits(v_total_active_credits)));
    EXCEPTION WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Unknown student: ' || p_student_id);
    END student_transcript;

    -- PURPOSE: Print seats and grade bins by department. PARAMS: optional department IN. RULES: R3,R6.
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, max_students, department
            FROM courses
            WHERE p_department IS NULL OR UPPER(department) = UPPER(p_department)
            ORDER BY department, course_code;
        CURSOR c_marks(p_course_id NUMBER) IS
            SELECT score FROM enrollments WHERE course_id = p_course_id ORDER BY enrollment_id;
        v_course c_courses%ROWTYPE;
        v_a PLS_INTEGER; v_b PLS_INTEGER; v_c PLS_INTEGER; v_d PLS_INTEGER; v_f PLS_INTEGER; v_ungraded PLS_INTEGER;
        v_letter VARCHAR2(1);
    BEGIN
        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;
            FOR m IN c_marks(v_course.course_id) LOOP
                v_letter := reg_util_pkg.letter_grade(m.score);
                CASE v_letter
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                    ELSE v_ungraded := v_ungraded + 1;
                END CASE;
            END LOOP;
            DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' | ' || v_course.course_name
                || ' | Seats left: ' || reg_util_pkg.seats_left(v_course.course_id));
            DBMS_OUTPUT.PUT_LINE('A=' || v_a || ', B=' || v_b || ', C=' || v_c
                || ', D=' || v_d || ', F=' || v_f || ', Ungraded=' || v_ungraded);
        END LOOP;
        CLOSE c_courses;
    EXCEPTION WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN CLOSE c_courses; END IF;
        RAISE;
    END course_report;
END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg
SHOW ERRORS PACKAGE BODY report_pkg

PROMPT === Tuition function versus baseline ===
SELECT s.student_id, s.first_name || ' ' || s.last_name AS student_name,
       report_pkg.tuition_for_student(s.student_id) AS package_tuition_rwf,
       NVL(SUM(CASE WHEN e.status = reg_constants_pkg.c_enrollment_active THEN c.credits END), 0)
           * reg_constants_pkg.c_tuition_per_credit AS sql_baseline_rwf,
       report_pkg.tuition_for_student(s.student_id)
           - NVL(SUM(CASE WHEN e.status = reg_constants_pkg.c_enrollment_active THEN c.credits END), 0)
             * reg_constants_pkg.c_tuition_per_credit AS difference_rwf
FROM students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
LEFT JOIN courses c ON c.course_id = e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name ORDER BY s.student_id;
