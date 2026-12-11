-- =============================================================================
-- PACKAGE: report_pkg
-- Purpose: Assignment 5 report routines plus Phase 4 audit_report procedure
-- Rules  : R7
-- Author : Cadeau Fabrice Kelly | ID: 20252SEN042
-- =============================================================================
CREATE OR REPLACE PACKAGE report_pkg IS
    FUNCTION  tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
    FUNCTION  tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
    PROCEDURE student_transcript(p_student_id IN NUMBER);
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
          INTO v_credits
          FROM enrollments e
          JOIN courses c ON c.course_id = e.course_id
         WHERE e.student_id = p_student_id
           AND e.status = 'Active';

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa     students.gpa%TYPE;
        v_credits NUMBER := 0;
    BEGIN
        SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
        DBMS_OUTPUT.PUT_LINE('Transcript: ' || reg_util_pkg.student_name(p_student_id));

        FOR r IN (
            SELECT c.course_code, c.course_name, c.credits, e.score, e.grade, e.status
              FROM enrollments e
              JOIN courses c ON c.course_id = e.course_id
             WHERE e.student_id = p_student_id
             ORDER BY c.course_code
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' || r.course_name
                || ' | Credits ' || r.credits
                || ' | Score ' || NVL(TO_CHAR(r.score), 'Not graded')
                || ' | Grade ' || NVL(r.grade, 'N/A')
            );
            IF r.status = 'Active' THEN
                v_credits := v_credits + r.credits;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa, 'FM990.00'), 'N/A')
            || ' | Active credits: ' || v_credits
            || ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_credits(v_credits))
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Unknown student: ' || p_student_id);
    END student_transcript;

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name
              FROM courses
             WHERE p_department IS NULL OR UPPER(department) = UPPER(p_department)
             ORDER BY department, course_code;

        CURSOR c_marks(p_course_id NUMBER) IS
            SELECT score
              FROM enrollments
             WHERE course_id = p_course_id
             ORDER BY enrollment_id;

        v_course   c_courses%ROWTYPE;
        v_a        PLS_INTEGER;
        v_b        PLS_INTEGER;
        v_c        PLS_INTEGER;
        v_d        PLS_INTEGER;
        v_f        PLS_INTEGER;
        v_ungraded PLS_INTEGER;
        v_letter   VARCHAR2(1);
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

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' | ' || v_course.course_name
                || ' | Seats left: ' || reg_util_pkg.seats_left(v_course.course_id)
                || ' | A=' || v_a || ', B=' || v_b || ', C=' || v_c
                || ', D=' || v_d || ', F=' || v_f || ', Ungraded=' || v_ungraded
            );
        END LOOP;
        CLOSE c_courses;
    EXCEPTION
        WHEN OTHERS THEN
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;
            RAISE;
    END course_report;

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        CURSOR c_enrollments IS
            SELECT DISTINCT enrollment_id, student_id, course_id
              FROM enrollment_audit
             WHERE changed_at >= p_since
             ORDER BY enrollment_id;

        CURSOR c_changes(p_enrollment_id NUMBER) IS
            SELECT action, old_status, new_status, old_score, new_score,
                   old_grade, new_grade, changed_by, changed_at
              FROM enrollment_audit
             WHERE enrollment_id = p_enrollment_id
               AND changed_at >= p_since
             ORDER BY changed_at, audit_id;

        v_enrollment  c_enrollments%ROWTYPE;
        v_course_code courses.course_code%TYPE;
        v_inserts     PLS_INTEGER := 0;
        v_updates     PLS_INTEGER := 0;
        v_deletes     PLS_INTEGER := 0;
    BEGIN
        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enrollment;
            EXIT WHEN c_enrollments%NOTFOUND;

            BEGIN
                SELECT course_code
                  INTO v_course_code
                  FROM courses
                 WHERE course_id = v_enrollment.course_id;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_course_code := 'Unknown course';
            END;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enrollment.enrollment_id
                || ' | ' || reg_util_pkg.student_name(v_enrollment.student_id)
                || ' | ' || v_course_code
            );

            FOR a IN c_changes(v_enrollment.enrollment_id) LOOP
                CASE a.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                END CASE;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || a.action
                    || ' status ' || NVL(a.old_status, 'NULL') || ' -> ' || NVL(a.new_status, 'NULL')
                    || ' score ' || NVL(TO_CHAR(a.old_score), 'NULL') || ' -> ' || NVL(TO_CHAR(a.new_score), 'NULL')
                    || ' grade ' || NVL(a.old_grade, 'NULL') || ' -> ' || NVL(a.new_grade, 'NULL')
                    || '  by ' || a.changed_by || ' at ' || TO_CHAR(a.changed_at, 'HH24:MI:SS')
                );
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE(
            'Audit totals -> Inserts: ' || v_inserts
            || ', Updates: ' || v_updates
            || ', Deletes: ' || v_deletes
        );
    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;
            RAISE;
    END audit_report;
END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg
SHOW ERRORS PACKAGE BODY report_pkg