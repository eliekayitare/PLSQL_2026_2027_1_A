create or replace PACKAGE BODY report_pkg AS

    --------------------------------------------------
    -- 4.1 FUNCTION: Tuition based on number of credits
    --------------------------------------------------
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    --------------------------------------------------
    -- 4.1 FUNCTION: Tuition for one student
    --------------------------------------------------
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
          AND UPPER(e.status) = 'ACTIVE';

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    --------------------------------------------------
    -- 4.2 PROCEDURE: Student transcript
    --------------------------------------------------
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(120);
        v_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_found NUMBER := 0;

    BEGIN
        SELECT first_name || ' ' || last_name, gpa
        INTO v_student_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('             STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('COURSE CODE', 15) ||
            RPAD('COURSE NAME', 25) ||
            RPAD('CREDITS', 10) ||
            RPAD('SCORE', 12) ||
            'GRADE'
        );

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        FOR r IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade,
                   e.status
            FROM enrollments e
            JOIN courses c
              ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP
            v_found := v_found + 1;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(NVL(r.course_code, 'N/A'), 15) ||
                RPAD(r.course_name, 25) ||
                RPAD(TO_CHAR(r.credits), 10) ||
                RPAD(NVL(TO_CHAR(r.score), 'Not graded'), 12) ||
                NVL(r.grade, 'Not graded')
            );

            IF UPPER(r.status) = 'ACTIVE' THEN
                v_total_credits := v_total_credits + NVL(r.credits, 0);
            END IF;
        END LOOP;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments found.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa, '0.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Active Credits: ' || v_total_credits);

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' ||
            reg_util_pkg.format_rwf(
                tuition_for_credits(v_total_credits)
            )
        );

        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student ' || p_student_id || ' was not found.'
            );
    END student_transcript;


    --------------------------------------------------
    -- 4.3 PROCEDURE: Course report
    --------------------------------------------------
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        v_course_id NUMBER;
        v_course_code VARCHAR2(10);
        v_course_name VARCHAR2(100);
        v_department VARCHAR2(50);
        v_seats_left NUMBER;

        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
        v_ungraded NUMBER;

        -- Outer cursor
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY course_code;

        -- Inner cursor with a parameter
        CURSOR c_enrollments(p_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_id;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('               COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        IF p_department IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('Department: ALL');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
        END IF;

        DBMS_OUTPUT.PUT_LINE('========================================');

        OPEN c_courses;

        LOOP
            FETCH c_courses
            INTO v_course_id,
                 v_course_code,
                 v_course_name,
                 v_department;

            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            v_seats_left :=
                reg_util_pkg.seats_left(v_course_id);

            DBMS_OUTPUT.PUT_LINE('');
            DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code);
            DBMS_OUTPUT.PUT_LINE('Name: ' || v_course_name);
            DBMS_OUTPUT.PUT_LINE('Department: ' || v_department);
            DBMS_OUTPUT.PUT_LINE('Seats Left: ' || v_seats_left);

            -- Process enrollments for the current course
            FOR r IN c_enrollments(v_course_id)
            LOOP
                IF r.score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    CASE reg_util_pkg.letter_grade(r.score)
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        WHEN 'F' THEN v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('Grade Distribution:');
            DBMS_OUTPUT.PUT_LINE('A: ' || v_a);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_b);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_c);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_d);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_f);
            DBMS_OUTPUT.PUT_LINE('Ungraded: ' || v_ungraded);

            DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        END LOOP;

        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('             END OF REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;

            RAISE;
    END course_report;
    
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS
        v_insert_count NUMBER := 0;
        v_update_count NUMBER := 0;
        v_delete_count NUMBER := 0;
        v_enrollment_id NUMBER;

        CURSOR c_enrollments IS
            SELECT DISTINCT enrollment_id
            FROM enrollment_audit
            WHERE changed_at >= p_since
            ORDER BY enrollment_id;

        CURSOR c_audit(p_id NUMBER) IS
            SELECT a.*,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code,
                   c.course_name
            FROM enrollment_audit a
            LEFT JOIN students s ON a.student_id = s.student_id
            LEFT JOIN courses c ON a.course_id = c.course_id
            WHERE a.enrollment_id = p_id
              AND a.changed_at >= p_since
            ORDER BY a.changed_at;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE('Since: ' || TO_CHAR(p_since, 'DD-MON-YYYY HH24:MI:SS'));

        OPEN c_enrollments;

        LOOP
            FETCH c_enrollments INTO v_enrollment_id;
            EXIT WHEN c_enrollments%NOTFOUND;

            FOR r IN c_audit(v_enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE('Enrollment: ' || v_enrollment_id);
                DBMS_OUTPUT.PUT_LINE('Student: ' || NVL(r.student_name, 'Unknown'));
                DBMS_OUTPUT.PUT_LINE('Course: ' || NVL(r.course_name, 'Unknown'));
                DBMS_OUTPUT.PUT_LINE('Action: ' || r.action);

                DBMS_OUTPUT.PUT_LINE(
                    'Status: ' || NVL(r.old_status, 'NULL') ||
                    ' -> ' || NVL(r.new_status, 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Score: ' || NVL(TO_CHAR(r.old_score), 'NULL') ||
                    ' -> ' || NVL(TO_CHAR(r.new_score), 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Grade: ' || NVL(r.old_grade, 'NULL') ||
                    ' -> ' || NVL(r.new_grade, 'NULL')
                );

                CASE r.action
                    WHEN 'I' THEN v_insert_count := v_insert_count + 1;
                    WHEN 'U' THEN v_update_count := v_update_count + 1;
                    WHEN 'D' THEN v_delete_count := v_delete_count + 1;
                END CASE;
            END LOOP;
        END LOOP;

        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('TOTAL INSERTS: ' || v_insert_count);
        DBMS_OUTPUT.PUT_LINE('TOTAL UPDATES: ' || v_update_count);
        DBMS_OUTPUT.PUT_LINE('TOTAL DELETES: ' || v_delete_count);

    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;
            RAISE;
    END audit_report;

END report_pkg;
