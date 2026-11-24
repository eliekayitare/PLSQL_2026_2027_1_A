CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(p_student_id NUMBER)
        RETURN NUMBER;

    FUNCTION tuition_for_credits(p_credits NUMBER)
        RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

    -- Assignment 6: Enrollment audit report
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    FUNCTION tuition_for_credits(p_credits NUMBER)
        RETURN NUMBER
    IS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    FUNCTION tuition_for_student(p_student_id NUMBER)
        RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    PROCEDURE student_transcript(p_student_id IN NUMBER)
    IS
        v_student_name VARCHAR2(200);
        v_gpa NUMBER;
    BEGIN
        SELECT reg_util_pkg.student_name(p_student_id), gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('GPA: ' || v_gpa);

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
                rec.course_code || ' | ' ||
                rec.course_name || ' | Credits: ' ||
                rec.credits || ' | Score: ' ||
                NVL(TO_CHAR(rec.score), 'Not graded') ||
                ' | Grade: ' || NVL(rec.grade, 'N/A')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(
            'Total Tuition: ' ||
            reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );
    END student_transcript;


    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department
            FROM courses
            WHERE p_department IS NULL
               OR department = p_department
            ORDER BY course_id;

        v_course c_courses%ROWTYPE;

        CURSOR c_enrollments(cp_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = cp_course_id;

        v_grade VARCHAR2(2);
        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
        v_ungraded NUMBER;

    BEGIN
        OPEN c_courses;

        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            DBMS_OUTPUT.PUT_LINE('--------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || v_course.course_code ||
                ' - ' || v_course.course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Seats Left: ' ||
                reg_util_pkg.seats_left(v_course.course_id)
            );

            FOR rec IN c_enrollments(v_course.course_id)
            LOOP
                IF rec.score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(rec.score);

                    CASE v_grade
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        ELSE v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('A: ' || v_a);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_b);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_c);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_d);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_f);
            DBMS_OUTPUT.PUT_LINE('Ungraded: ' || v_ungraded);

        END LOOP;

        CLOSE c_courses;
    END course_report;


    /*====================================================
      Procedure: audit_report
      Purpose: Display enrollment audit history
      Assignment: 6
      Author: MUTWARE Shammah
      Student ID: 20253SEN015
    ====================================================*/

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS
        -- Outer cursor: distinct enrollments with recent audit records
        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   a.student_id,
                   a.course_id,
                   NVL(s.first_name || ' ' || s.last_name,
                       'Unknown student') AS student_name,
                   NVL(c.course_code, 'Unknown course') AS course_code
            FROM enrollment_audit a
            LEFT JOIN students s
                ON a.student_id = s.student_id
            LEFT JOIN courses c
                ON a.course_id = c.course_id
            WHERE a.changed_at >= p_since
            ORDER BY a.enrollment_id;

        -- Inner parameterized cursor: audit records for one enrollment
        CURSOR c_audit(cp_enrollment_id NUMBER) IS
            SELECT action,
                   old_status,
                   new_status,
                   old_score,
                   new_score,
                   old_grade,
                   new_grade,
                   changed_by,
                   changed_at
            FROM enrollment_audit
            WHERE enrollment_id = cp_enrollment_id
              AND changed_at >= p_since
            ORDER BY changed_at, audit_id;

        v_enrollment c_enrollments%ROWTYPE;

        v_insert_count NUMBER := 0;
        v_update_count NUMBER := 0;
        v_delete_count NUMBER := 0;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('========== ENROLLMENT AUDIT REPORT ==========');
        DBMS_OUTPUT.PUT_LINE('Records since: ' ||
                             TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));

        OPEN c_enrollments;

        LOOP
            FETCH c_enrollments INTO v_enrollment;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE('--------------------------------------------');
            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ID: ' || v_enrollment.enrollment_id
            );
            DBMS_OUTPUT.PUT_LINE(
                'Student: ' || v_enrollment.student_name
            );
            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || v_enrollment.course_code
            );

            FOR rec IN c_audit(v_enrollment.enrollment_id)
            LOOP
                DBMS_OUTPUT.PUT_LINE(
                    'Action: ' || rec.action ||
                    ' | User: ' || rec.changed_by ||
                    ' | Time: ' ||
                    TO_CHAR(rec.changed_at, 'YYYY-MM-DD HH24:MI:SS')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Status: ' ||
                    NVL(rec.old_status, 'NULL') || ' -> ' ||
                    NVL(rec.new_status, 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Score: ' ||
                    NVL(TO_CHAR(rec.old_score), 'NULL') || ' -> ' ||
                    NVL(TO_CHAR(rec.new_score), 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Grade: ' ||
                    NVL(rec.old_grade, 'NULL') || ' -> ' ||
                    NVL(rec.new_grade, 'NULL')
                );

                CASE rec.action
                    WHEN 'I' THEN
                        v_insert_count := v_insert_count + 1;
                    WHEN 'U' THEN
                        v_update_count := v_update_count + 1;
                    WHEN 'D' THEN
                        v_delete_count := v_delete_count + 1;
                END CASE;
            END LOOP;
        END LOOP;

        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('AUDIT TOTALS');
        DBMS_OUTPUT.PUT_LINE('INSERTS: ' || v_insert_count);
        DBMS_OUTPUT.PUT_LINE('UPDATES: ' || v_update_count);
        DBMS_OUTPUT.PUT_LINE('DELETES: ' || v_delete_count);
        DBMS_OUTPUT.PUT_LINE('============================================');

    END audit_report;

END report_pkg;
/
-- TESTING THE PROCEDURE 
BEGIN
    report_pkg.audit_report;
END;
/
