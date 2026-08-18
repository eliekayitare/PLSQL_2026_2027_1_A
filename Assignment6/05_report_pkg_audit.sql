NAMES:INEZA Hope
ID:20252SEN107

phase4:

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

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/




CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- 1. Calculate tuition using the student's active enrollments
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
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


    -- 2. Calculate tuition based on credits
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0) *
               reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- 3. Display a student's transcript
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(150);
        v_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;

    BEGIN
        v_student_name := reg_util_pkg.student_name(p_student_id);

        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('================================');

        FOR rec IN (
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                rec.course_code || ' - ' ||
                rec.course_name ||
                ' | Credits: ' || rec.credits ||
                ' | Score: ' ||
                NVL(TO_CHAR(rec.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(rec.grade, 'N/A')
            );
        END LOOP;

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Active Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );
        DBMS_OUTPUT.PUT_LINE('================================');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student not found.');

    END student_transcript;


    -- 4. Course report using explicit and parameterized cursors
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   instructor,
                   department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY course_code;

        CURSOR c_enrollments(cp_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = cp_course_id
              AND score IS NOT NULL;

        v_course c_courses%ROWTYPE;
        v_score NUMBER;
        v_grade VARCHAR2(2);

        v_seats_left NUMBER;
        v_graded NUMBER;
        v_total_score NUMBER;
        v_average NUMBER;

        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;

        v_found BOOLEAN := FALSE;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'ALL DEPARTMENTS')
        );
        DBMS_OUTPUT.PUT_LINE('================================');

        OPEN c_courses;

        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_found := TRUE;

            v_seats_left :=
                reg_util_pkg.seats_left(v_course.course_id);

            v_graded := 0;
            v_total_score := 0;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;

            DBMS_OUTPUT.PUT_LINE(' ');
            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' - ' ||
                v_course.course_name
            );
            DBMS_OUTPUT.PUT_LINE(
                'Instructor: ' || v_course.instructor
            );
            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' || v_seats_left
            );

            OPEN c_enrollments(v_course.course_id);

            LOOP
                FETCH c_enrollments INTO v_score;
                EXIT WHEN c_enrollments%NOTFOUND;

                v_graded := v_graded + 1;
                v_total_score := v_total_score + v_score;

                v_grade := reg_util_pkg.letter_grade(v_score);

                CASE v_grade
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;

            END LOOP;

            CLOSE c_enrollments;

            IF v_graded > 0 THEN
                v_average := v_total_score / v_graded;
            ELSE
                v_average := 0;
            END IF;

            DBMS_OUTPUT.PUT_LINE('Graded students: ' || v_graded);
            DBMS_OUTPUT.PUT_LINE('Average score: ' || ROUND(v_average, 2));
            DBMS_OUTPUT.PUT_LINE(
                'Grades: A=' || v_a ||
                ', B=' || v_b ||
                ', C=' || v_c ||
                ', D=' || v_d ||
                ', F=' || v_f
            );

        END LOOP;

        CLOSE c_courses;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No courses found.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('================================');
END course_report;


-- 5. Audit report
PROCEDURE audit_report(
    p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
)
IS
    CURSOR c_enrollments IS
        SELECT enrollment_id,
               MAX(student_id) AS student_id,
               MAX(course_id) AS course_id
        FROM enrollment_audit
        WHERE changed_at >= p_since
        GROUP BY enrollment_id
        ORDER BY enrollment_id;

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
    v_student_name VARCHAR2(150);
    v_course_code courses.course_code%TYPE;

    v_inserts NUMBER := 0;
    v_updates NUMBER := 0;
    v_deletes NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
    DBMS_OUTPUT.PUT_LINE('Since: ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('================================');

    OPEN c_enrollments;

    LOOP
        FETCH c_enrollments INTO v_enrollment;
        EXIT WHEN c_enrollments%NOTFOUND;

        v_student_name :=
            reg_util_pkg.student_name(v_enrollment.student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = v_enrollment.course_id;

        DBMS_OUTPUT.PUT_LINE(
            'Enrollment ' || v_enrollment.enrollment_id ||
            ' | ' || v_student_name ||
            ' | ' || v_course_code
        );

        FOR rec IN c_audit(v_enrollment.enrollment_id)
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                '  ' || rec.action ||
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

            CASE rec.action
                WHEN 'I' THEN
                    v_inserts := v_inserts + 1;
                WHEN 'U' THEN
                    v_updates := v_updates + 1;
                WHEN 'D' THEN
                    v_deletes := v_deletes + 1;
            END CASE;
        END LOOP;

    END LOOP;

    CLOSE c_enrollments;

    DBMS_OUTPUT.PUT_LINE('--------------------------------');
    DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts);
    DBMS_OUTPUT.PUT_LINE('Updates: ' || v_updates);
    DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_deletes);
    DBMS_OUTPUT.PUT_LINE('================================');

EXCEPTION
    WHEN OTHERS THEN
        IF c_enrollments%ISOPEN THEN
            CLOSE c_enrollments;
        END IF;
        RAISE;
END audit_report;


END report_pkg;
/





