-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : Storing the functions and procedures for report generation
-- Public : tuition_for_credits, tuition_for_students, student_transcript, course_report
-- Author : MUGISHA INTWALI Prince | ID: 20253sen036
-- ===========================================

CREATE OR REPLACE PACKAGE report_pkg IS

    -- Tuition functions
    FUNCTION tuition_for_credits(  p_credits IN NUMBER ) RETURN NUMBER;
    FUNCTION tuition_for_student(  p_student_id IN NUMBER ) RETURN NUMBER;
    -- Student transcript
    PROCEDURE student_transcript(  p_student_id IN NUMBER );
    -- Course report
    PROCEDURE course_report( p_department IN VARCHAR2 DEFAULT NULL );

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    ----------------------------------------------------------------
    -- 1. TUITION FOR CREDITS
    ----------------------------------------------------------------

    FUNCTION tuition_for_credits( p_credits IN NUMBER ) RETURN NUMBER IS

    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;

    END tuition_for_credits;


    -- 2. TUITION FOR STUDENT
    -- Only Active enrollments are included (Rule R10).
    ----------------------------------------------------------------

    FUNCTION tuition_for_student(  p_student_id IN NUMBER) RETURN NUMBER IS

        v_total_credits NUMBER;

    BEGIN

        SELECT NVL(SUM(c.CREDITS), 0)
        INTO v_total_credits
        FROM ENROLLMENTS e
        JOIN COURSES c
            ON e.COURSE_ID = c.COURSE_ID
        WHERE e.STUDENT_ID = p_student_id
          AND e.STATUS = reg_constants_pkg.c_enrollment_active;

        -- Call the other public function.
        RETURN tuition_for_credits(v_total_credits);

    END tuition_for_student;


    -- 3. STUDENT TRANSCRIPT
    -- Uses a cursor FOR loop.
    ----------------------------------------------------------------

    PROCEDURE student_transcript(  p_student_id IN NUMBER ) IS

        v_gpa           STUDENTS.GPA%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER;

    BEGIN

        -- Retrieve student's GPA.
        SELECT GPA
        INTO v_gpa
        FROM STUDENTS
        WHERE STUDENT_ID = p_student_id;

        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('             STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('==========================================');

        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('------------------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('COURSE CODE', 13) ||
            RPAD('COURSE NAME', 22) ||
            RPAD('CREDITS', 9) ||
            RPAD('SCORE', 12) ||
            'GRADE'
        );

        DBMS_OUTPUT.PUT_LINE('------------------------------------------');


        -- Cursor FOR loop over the student's enrollments.
        FOR rec IN (
            SELECT
                c.COURSE_CODE,
                c.COURSE_NAME,
                c.CREDITS,
                e.SCORE,
                e.GRADE
            FROM ENROLLMENTS e
            JOIN COURSES c
                ON e.COURSE_ID = c.COURSE_ID
            WHERE e.STUDENT_ID = p_student_id
            ORDER BY c.COURSE_CODE
        )
        LOOP

            DBMS_OUTPUT.PUT_LINE(
                RPAD(NVL(rec.COURSE_CODE, 'N/A'), 13) ||
                RPAD(rec.COURSE_NAME, 22) ||
                RPAD(TO_CHAR(NVL(rec.CREDITS, 0)), 9) ||
                RPAD(
                    NVL(TO_CHAR(rec.SCORE), 'Not graded'),
                    12
                ) ||
                NVL(rec.GRADE, 'Not graded')
            );

            -- Add credits from all transcript enrollments.
            v_total_credits := v_total_credits +
                               NVL(rec.CREDITS, 0);

        END LOOP;


        -- Calculate tuition using active enrollments only.
        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('------------------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total credits: ' || v_total_credits
        );

        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );

        DBMS_OUTPUT.PUT_LINE('==========================================');


    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );

    END student_transcript;


    -- 4. COURSE REPORT
    -- Explicit outer cursor and parameterized inner cursor.
    ----------------------------------------------------------------

    PROCEDURE course_report(  p_department IN VARCHAR2 DEFAULT NULL ) IS

        -- Grade counters.
        v_grade_a PLS_INTEGER;
        v_grade_b PLS_INTEGER;
        v_grade_c PLS_INTEGER;
        v_grade_d PLS_INTEGER;
        v_grade_f PLS_INTEGER;

        v_score ENROLLMENTS.SCORE%TYPE;

        -- Explicit outer cursor.
        CURSOR c_courses IS
            SELECT
                COURSE_ID,
                COURSE_CODE,
                COURSE_NAME,
                DEPARTMENT,
                CREDITS
            FROM COURSES
            WHERE p_department IS NULL
               OR UPPER(TRIM(DEPARTMENT)) =
                  UPPER(TRIM(p_department))
            ORDER BY DEPARTMENT, COURSE_CODE;


        -- Parameterized inner cursor.
        CURSOR c_enrollments(
            p_course_id NUMBER
        ) IS
            SELECT SCORE
            FROM ENROLLMENTS
            WHERE COURSE_ID = p_course_id
              AND SCORE IS NOT NULL;


        -- Variables for outer cursor.
        v_course_id   COURSES.COURSE_ID%TYPE;
        v_course_code COURSES.COURSE_CODE%TYPE;
        v_course_name COURSES.COURSE_NAME%TYPE;
        v_department  COURSES.DEPARTMENT%TYPE;
        v_credits     COURSES.CREDITS%TYPE;

        v_seats_left NUMBER;

        v_course_count PLS_INTEGER := 0;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('                COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE('==========================================');

        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'All Departments')
        );


        -- Open the outer cursor explicitly.
        OPEN c_courses;

        LOOP

            -- Fetch the next course.
            FETCH c_courses INTO
                v_course_id,
                v_course_code,
                v_course_name,
                v_department,
                v_credits;

            EXIT WHEN c_courses%NOTFOUND;

            v_course_count := v_course_count + 1;

            -- Reset grade counters for each course.
            v_grade_a := 0;
            v_grade_b := 0;
            v_grade_c := 0;
            v_grade_d := 0;
            v_grade_f := 0;


            DBMS_OUTPUT.PUT_LINE(CHR(10));
            DBMS_OUTPUT.PUT_LINE('------------------------------------------');

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || v_course_code ||
                ' - ' || v_course_name
            );

            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || NVL(v_department, 'Not specified')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Credits: ' || v_credits
            );


            -- Calculate seats remaining.
            v_seats_left := reg_util_pkg.seats_left(v_course_id);

            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' || NVL(TO_CHAR(v_seats_left), 'Unknown')
            );


            --------------------------------------------------------
            -- Open inner cursor for this particular course.
            --------------------------------------------------------

            OPEN c_enrollments(v_course_id);

            LOOP

                FETCH c_enrollments INTO v_score;

                EXIT WHEN c_enrollments%NOTFOUND;


                -- Calculate grade using the utility function.
                CASE reg_util_pkg.letter_grade(v_score)

                    WHEN 'A' THEN
                        v_grade_a := v_grade_a + 1;

                    WHEN 'B' THEN
                        v_grade_b := v_grade_b + 1;

                    WHEN 'C' THEN
                        v_grade_c := v_grade_c + 1;

                    WHEN 'D' THEN
                        v_grade_d := v_grade_d + 1;

                    WHEN 'F' THEN
                        v_grade_f := v_grade_f + 1;

                END CASE;

            END LOOP;

            -- Close inner cursor.
            CLOSE c_enrollments;


            --------------------------------------------------------
            -- Display grade distribution.
            --------------------------------------------------------

            DBMS_OUTPUT.PUT_LINE('Grade distribution:');

            DBMS_OUTPUT.PUT_LINE('A: ' || v_grade_a);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_grade_b);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_grade_c);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_grade_d);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_grade_f);

            DBMS_OUTPUT.PUT_LINE(
                'Total graded enrollments: ' ||
                (v_grade_a + v_grade_b + v_grade_c +
                 v_grade_d + v_grade_f)
            );

        END LOOP;


        -- Close outer cursor.
        CLOSE c_courses;


        IF v_course_count = 0 THEN

            DBMS_OUTPUT.PUT_LINE(
                'No courses found for the requested department.'
            );

        END IF;

        DBMS_OUTPUT.PUT_LINE(CHR(10));
        DBMS_OUTPUT.PUT_LINE('==========================================');
        DBMS_OUTPUT.PUT_LINE('Total courses reported: ' || v_course_count);
        DBMS_OUTPUT.PUT_LINE('==========================================');


    EXCEPTION
        WHEN OTHERS THEN

            -- Avoid leaving explicitly opened cursors open.
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;

            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;

            RAISE;

    END course_report;


END report_pkg;
/