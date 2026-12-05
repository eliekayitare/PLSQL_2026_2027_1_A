SET SERVEROUTPUT ON;

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), printed reports and the audit report of ENROLLMENT_AUDIT (R7)
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report, audit_report
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- tuition_for_credits is public on purpose: the Finance Office can quote the tuition of a
-- planned credit load without a student. The package has no private elements.
CREATE OR REPLACE PACKAGE report_pkg IS
    FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript (p_student_id IN NUMBER);

    PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);

    PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- -------------------------------------------
    -- tuition_for_credits
    -- Purpose : applies the tuition rate to a number of credits
    -- Params  : p_credits IN NUMBER
    -- Returns : tuition in RWF
    -- Rules   : R10
    -- -------------------------------------------
    FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- -------------------------------------------
    -- tuition_for_student
    -- Purpose : tuition of a student over the Active enrollments
    -- Params  : p_student_id IN NUMBER
    -- Returns : tuition in RWF (0 when the student has no Active enrollment)
    -- Rules   : R10
    -- -------------------------------------------
    -- Only the credits are summed here; the rate is applied by tuition_for_credits.
    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- -------------------------------------------
    -- student_transcript
    -- Purpose : prints every course of a student, then GPA, credits and tuition
    -- Params  : p_student_id IN NUMBER
    -- Rules   : R7 (GPA shown), R10
    -- -------------------------------------------
    -- A cursor FOR loop reads the enrollments (it opens, fetches and closes by itself).
    -- Credits are added up for Active enrollments only, like the tuition.
    PROCEDURE student_transcript (p_student_id IN NUMBER) IS
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_lines         NUMBER := 0;
    BEGIN
        BEGIN
            SELECT gpa
            INTO   v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('No student with ID ' || p_student_id);
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('===== TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (' || p_student_id || ') =====');

        FOR rec IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.grade, e.status
                    FROM   enrollments e
                    JOIN   courses c ON c.course_id = e.course_id
                    WHERE  e.student_id = p_student_id
                    ORDER BY c.course_code) LOOP
            v_lines := v_lines + 1;
            DBMS_OUTPUT.PUT_LINE(rec.course_code || ' | ' || rec.course_name || ' | ' || rec.credits
                                 || ' credits | ' || NVL(TO_CHAR(rec.score), 'Not graded')
                                 || ' | ' || NVL(rec.grade, '-'));

            IF rec.status = reg_constants_pkg.c_enrollment_active THEN
                v_total_credits := v_total_credits + rec.credits;
            END IF;
        END LOOP;

        IF v_lines = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments');
        END IF;

        DBMS_OUTPUT.PUT_LINE('GPA           : ' || TO_CHAR(v_gpa, 'FM0.00'));
        DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition       : ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    END student_transcript;

    -- -------------------------------------------
    -- course_report
    -- Purpose : prints seats, graded count, average and A-F distribution of each course
    -- Params  : p_department IN VARCHAR2 DEFAULT NULL (NULL = all departments)
    -- Rules   : R3 (seats left), R6 (distribution through letter_grade)
    -- -------------------------------------------
    -- Outer explicit cursor (OPEN/FETCH/CLOSE) over the courses; inner cursor with the
    -- parameter p_course_id over each course's enrollments. The outer cursor is also
    -- closed in the exception handler if an error happens while it is open.
    PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, instructor
            FROM   courses
            WHERE  p_department IS NULL
               OR  department = p_department
            ORDER BY course_code;

        CURSOR c_enr (p_course_id courses.course_id%TYPE) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = p_course_id;

        v_course     c_courses%ROWTYPE;

        v_enrolled   NUMBER;
        v_graded     NUMBER;
        v_sum        NUMBER;
        v_a          NUMBER;
        v_b          NUMBER;
        v_c          NUMBER;
        v_d          NUMBER;
        v_f          NUMBER;

        v_courses    NUMBER := 0;
        v_all_enr    NUMBER := 0;
        v_all_graded NUMBER := 0;
        v_all_sum    NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS') || ' =====');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_enrolled := 0;
            v_graded   := 0;
            v_sum      := 0;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

            FOR enr IN c_enr(v_course.course_id) LOOP
                v_enrolled := v_enrolled + 1;

                IF enr.score IS NOT NULL THEN
                    v_graded := v_graded + 1;
                    v_sum    := v_sum + enr.score;

                    CASE reg_util_pkg.letter_grade(enr.score)
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        WHEN 'F' THEN v_f := v_f + 1;
                        ELSE NULL;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('--- ' || v_course.course_code || ' - ' || v_course.course_name || ' ---');
            DBMS_OUTPUT.PUT_LINE('Instructor : ' || v_course.instructor);
            DBMS_OUTPUT.PUT_LINE('Enrolled   : ' || v_enrolled || ' | Seats left: '
                                 || reg_util_pkg.seats_left(v_course.course_id));
            IF v_graded = 0 THEN
                DBMS_OUTPUT.PUT_LINE('Graded     : 0 | Ungraded: ' || v_enrolled || ' | Average: no scores yet');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Graded     : ' || v_graded || ' | Ungraded: ' || (v_enrolled - v_graded)
                                     || ' | Average: ' || ROUND(v_sum / v_graded, 1));
            END IF;
            DBMS_OUTPUT.PUT_LINE('Grades     : A=' || v_a || ' B=' || v_b || ' C=' || v_c
                                 || ' D=' || v_d || ' F=' || v_f);

            v_courses    := v_courses + 1;
            v_all_enr    := v_all_enr + v_enrolled;
            v_all_graded := v_all_graded + v_graded;
            v_all_sum    := v_all_sum + v_sum;
        END LOOP;
        CLOSE c_courses;

        IF v_courses = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found');
        ELSE
            DBMS_OUTPUT.PUT_LINE('TOTAL ' || NVL(p_department, 'ALL') || ': ' || v_courses || ' courses | '
                                 || v_all_enr || ' enrollments | ' || v_all_graded || ' graded | average '
                                 || CASE WHEN v_all_graded = 0 THEN 'n/a'
                                         ELSE TO_CHAR(ROUND(v_all_sum / v_all_graded, 1)) END);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;
            DBMS_OUTPUT.PUT_LINE('Report error: ' || SQLERRM);
    END course_report;

    -- -------------------------------------------
    -- audit_report
    -- Purpose : prints, for every enrollment changed since p_since, the audit rows in the
    --           order they happened, then the number of inserts, updates and deletes
    -- Params  : p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP) (the start of today)
    -- Rules   : R7 (reads the trail written by trg_enrollments_audit)
    -- Explicit outer cursor (OPEN/FETCH/CLOSE) over the distinct enrollments with audit rows;
    -- inner cursor with the parameter p_enrollment_id, read with a cursor FOR loop. The
    -- student and course come from the audit row itself, so a deleted enrollment still shows.
    -- -------------------------------------------
    PROCEDURE audit_report (p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        CURSOR c_enr IS
            SELECT DISTINCT a.enrollment_id, a.student_id, a.course_id, c.course_code
            FROM   enrollment_audit a
            LEFT JOIN courses c ON c.course_id = a.course_id
            WHERE  a.changed_at >= p_since
            ORDER BY a.enrollment_id;

        CURSOR c_log (p_enrollment_id enrollment_audit.enrollment_id%TYPE) IS
            SELECT audit_id, action, old_status, new_status, old_score, new_score,
                   old_grade, new_grade, changed_by, changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = p_enrollment_id
            AND    changed_at >= p_since
            ORDER BY changed_at, audit_id;

        v_enr  c_enr%ROWTYPE;
        v_ins  NUMBER := 0;
        v_upd  NUMBER := 0;
        v_del  NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== AUDIT REPORT since ' || TO_CHAR(p_since, 'DD-MON-YYYY HH24:MI:SS') || ' =====');

        OPEN c_enr;
        LOOP
            FETCH c_enr INTO v_enr;
            EXIT WHEN c_enr%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | '
                                 || reg_util_pkg.student_name(v_enr.student_id) || ' | '
                                 || NVL(v_enr.course_code, '?'));

            FOR aud IN c_log(v_enr.enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE('  ' || aud.action
                    || ' | status ' || NVL(aud.old_status, '-') || ' -> ' || NVL(aud.new_status, '-')
                    || ' | score '  || NVL(TO_CHAR(aud.old_score), '-') || ' -> ' || NVL(TO_CHAR(aud.new_score), '-')
                    || ' | grade '  || NVL(aud.old_grade, '-') || ' -> ' || NVL(aud.new_grade, '-')
                    || ' | by ' || aud.changed_by || ' at ' || TO_CHAR(aud.changed_at, 'HH24:MI:SS'));

                CASE aud.action
                    WHEN 'I' THEN v_ins := v_ins + 1;
                    WHEN 'U' THEN v_upd := v_upd + 1;
                    WHEN 'D' THEN v_del := v_del + 1;
                    ELSE NULL;
                END CASE;
            END LOOP;
        END LOOP;
        CLOSE c_enr;

        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_ins || ' | Updates: ' || v_upd || ' | Deletes: ' || v_del);
    EXCEPTION
        WHEN OTHERS THEN
            IF c_enr%ISOPEN THEN
                CLOSE c_enr;
            END IF;
            DBMS_OUTPUT.PUT_LINE('Audit report error: ' || SQLERRM);
    END audit_report;

END report_pkg;
/

-- ===========================================
-- PHASE 4 TEST: audit_report (the triggers from scripts 03 and 04 must exist)
-- ===========================================
-- Two changes are made, the report is printed, and ROLLBACK undoes everything again.
-- Enrollment 16 shows the grade correction B -> C that trg_enrollments_score makes.
BEGIN
    UPDATE enrollments SET score = score WHERE enrollment_id = 16;
    UPDATE enrollments SET score = 87.3  WHERE enrollment_id = 1;
    report_pkg.audit_report;
    ROLLBACK;
END;
/

-- The same report with a named parameter: nothing happened in the last minute, so it is empty
BEGIN
    report_pkg.audit_report(p_since => SYSTIMESTAMP - INTERVAL '1' MINUTE);
END;
/
