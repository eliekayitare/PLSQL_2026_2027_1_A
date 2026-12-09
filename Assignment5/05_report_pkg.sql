-- ===========================================
-- package : report_pkg
-- purpose : course report and GPA summary using package-level cursors
-- rules   : r3, r6, r7
-- public  : course_report, gpa_summary, department_summary
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- Package specification
CREATE OR REPLACE PACKAGE report_pkg AS
    -- Print enrollment, grade and average for each course;
    -- pass NULL to report all departments
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

    -- Print each active student's stored GPA vs calculated GPA
    PROCEDURE gpa_summary;

    -- Print department-level enrollment and average score
    PROCEDURE department_summary;
END report_pkg;
/

-- Package body
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, instructor, department
              FROM courses
             WHERE p_department IS NULL OR department = p_department
             ORDER BY department, course_code;

        CURSOR c_enr(p_cid NUMBER) IS
            SELECT score, grade FROM enrollments
             WHERE course_id = p_cid AND status = reg_constants_pkg.c_enrollment_active;

        v_total     NUMBER; v_graded NUMBER; v_sum NUMBER; v_avg NUMBER;
        v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
        d_courses NUMBER := 0; d_graded NUMBER := 0; d_sum NUMBER := 0;
        d_a NUMBER := 0; d_b NUMBER := 0; d_c NUMBER := 0; d_d NUMBER := 0; d_f NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));

        FOR rc IN c_courses LOOP
            v_total := 0; v_graded := 0; v_sum := 0;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

            FOR re IN c_enr(rc.course_id) LOOP
                v_total := v_total + 1;
                IF re.score IS NOT NULL THEN
                    v_graded := v_graded + 1; v_sum := v_sum + re.score;
                END IF;
                CASE re.grade
                    WHEN 'A' THEN v_a := v_a + 1; WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1; WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1; ELSE NULL;
                END CASE;
            END LOOP;

            v_avg := CASE WHEN v_graded > 0 THEN ROUND(v_sum / v_graded, 2) ELSE NULL END;

            DBMS_OUTPUT.PUT_LINE(
                rc.course_code || ' ' || RPAD(rc.course_name, 30) ||
                ' Seats:' || NVL(TO_CHAR(reg_util_pkg.seats_left(rc.course_id)), '?') ||
                ' Graded:' || v_graded || '/' || v_total ||
                ' Avg:' || NVL(TO_CHAR(v_avg), 'N/A') ||
                ' A:' || v_a || ' B:' || v_b || ' C:' || v_c || ' D:' || v_d || ' F:' || v_f
            );

            d_courses := d_courses + 1; d_graded := d_graded + v_graded; d_sum := d_sum + NVL(v_sum, 0);
            d_a := d_a + v_a; d_b := d_b + v_b; d_c := d_c + v_c; d_d := d_d + v_d; d_f := d_f + v_f;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));
        DBMS_OUTPUT.PUT_LINE(
            'Total courses: ' || d_courses || '  Graded: ' || d_graded ||
            '  Avg: ' || CASE WHEN d_graded > 0 THEN TO_CHAR(ROUND(d_sum/d_graded,2)) ELSE 'N/A' END ||
            '  A:' || d_a || ' B:' || d_b || ' C:' || d_c || ' D:' || d_d || ' F:' || d_f
        );
    END course_report;

    PROCEDURE gpa_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('GPA SUMMARY');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));
        FOR r IN (
            SELECT s.student_id,
                   s.first_name || ' ' || s.last_name AS name,
                   s.gpa AS stored_gpa,
                   LEAST(reg_constants_pkg.c_gpa_max,
                         ROUND(AVG(e.score) / reg_constants_pkg.c_gpa_divisor, 2))
                     AS calc_gpa
              FROM students s
              JOIN enrollments e ON e.student_id = s.student_id
             WHERE e.score IS NOT NULL
               AND s.status = reg_constants_pkg.c_student_active
             GROUP BY s.student_id, s.first_name, s.last_name, s.gpa
             ORDER BY s.student_id
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.student_id || ' ' || RPAD(r.name, 25) ||
                ' Stored: ' || NVL(TO_CHAR(r.stored_gpa), 'null') ||
                '  Calc: ' || TO_CHAR(r.calc_gpa)
            );
        END LOOP;
    END gpa_summary;

    PROCEDURE department_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('DEPARTMENT SUMMARY');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));
        FOR r IN (
            SELECT c.department,
                   COUNT(DISTINCT c.course_id) AS courses,
                   COUNT(CASE WHEN e.status = 'Active' THEN e.enrollment_id END) AS active_enr,
                   ROUND(AVG(CASE WHEN e.score IS NOT NULL THEN e.score END), 2) AS avg_score
              FROM courses c
              LEFT JOIN enrollments e ON e.course_id = c.course_id
             GROUP BY c.department
             ORDER BY c.department
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.department, 25) ||
                ' Courses: ' || r.courses ||
                '  Active Enr: ' || r.active_enr ||
                '  Avg Score: ' || NVL(TO_CHAR(r.avg_score), 'N/A')
            );
        END LOOP;
    END department_summary;

END report_pkg;
/
