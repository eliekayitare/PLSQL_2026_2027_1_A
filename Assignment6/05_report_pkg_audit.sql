File: 05_report_pkg_audit.sql
-- PACKAGE: report_pkg (updated with audit_report procedure)
-- Purpose: Tuition, transcripts, course reports, and audit trail reporting
-- Public : tuition_for_credits, tuition_for_student, student_transcript,
--          course_report, audit_report
-- Author : MUREKATETE Joyce
-- ============================================================================

CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_cred;
    END tuition_for_credits;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_credits
        FROM enrollments e
        JOIN courses c ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_stu_name    VARCHAR2(200);
        v_gpa         students.gpa%TYPE;
        v_tot_credits NUMBER := 0;
        v_grade       VARCHAR2(5);
        v_score_txt   VARCHAR2(20);
        v_has_rows    BOOLEAN := FALSE;
    BEGIN
        SELECT reg_util_pkg.student_name(p_student_id), NVL(gpa, 0)
        INTO v_stu_name, v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('=== Transcript: ' || v_stu_name || ' (ID ' || p_student_id || ') ===');

        FOR rec IN (
            SELECT c.course_code, c.course_name, c.credits, e.score, e.status
            FROM enrollments e
            JOIN courses c ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        ) LOOP
            v_has_rows := TRUE;
            IF rec.score IS NULL THEN
                v_score_txt := 'Not graded';
                v_grade     := '-';
            ELSE
                v_score_txt := TO_CHAR(rec.score, 'FM990.0');
                v_grade     := reg_util_pkg.letter_grade(rec.score);
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.course_code, 10) || ' | ' ||
                RPAD(NVL(rec.course_name, ''), 28) || ' | ' ||
                'Cr: ' || rec.credits || ' | ' ||
                'Score: ' || RPAD(v_score_txt, 10) || ' | ' ||
                'Grade: ' || v_grade
            );

            IF rec.status = reg_constants_pkg.c_status_active THEN
                v_tot_credits := v_tot_credits + NVL(rec.credits, 0);
            END IF;
        END LOOP;

        IF NOT v_has_rows THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments found.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('GPA          : ' || TO_CHAR(v_gpa, 'FM9.00'));
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_tot_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition      : ' || reg_util_pkg.format_rwf(tuition_for_credits(v_tot_credits)));
    END student_transcript;

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses (cp_dept VARCHAR2) IS
            SELECT c.course_id, c.course_code, c.course_name, d.dept_name
            FROM courses c
            LEFT JOIN departments d ON d.dept_id = c.dept_id
            WHERE cp_dept IS NULL
               OR UPPER(d.dept_name) = UPPER(cp_dept)
               OR UPPER(c.course_code) LIKE UPPER(cp_dept) || '%'
            ORDER BY c.course_code;

        CURSOR c_enr (cp_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = cp_course_id;

        v_course_row c_courses%ROWTYPE;
        v_score      enrollments.score%TYPE;
        v_grade      VARCHAR2(5);
        v_a PLS_INTEGER;
        v_b PLS_INTEGER;
        v_c PLS_INTEGER;
        v_d PLS_INTEGER;
        v_f PLS_INTEGER;
        v_u PLS_INTEGER;
    BEGIN
        OPEN c_courses(p_department);
        LOOP
            FETCH c_courses INTO v_course_row;
            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_u := 0;

            OPEN c_enr(v_course_row.course_id);
            LOOP
                FETCH c_enr INTO v_score;
                EXIT WHEN c_enr%NOTFOUND;

                IF v_score IS NULL THEN
                    v_u := v_u + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(v_score);
                    CASE v_grade
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        ELSE          v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;
            CLOSE c_enr;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course_row.course_code, 10) ||
                ' | Seats Left: ' || NVL(TO_CHAR(reg_util_pkg.seats_left(v_course_row.course_id)), 'N/A') ||
                ' | A:' || v_a ||
                ' B:' || v_b ||
                ' C:' || v_c ||
                ' D:' || v_d ||
                ' F:' || v_f ||
                ' Ungraded:' || v_u
            );
        END LOOP;
        CLOSE c_courses;
    END course_report;

    -- Purpose: Print enrollment audit activity since p_since with I/U/D totals
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        CURSOR c_enr_audit (cp_since TIMESTAMP) IS
            SELECT DISTINCT
                   a.enrollment_id,
                   a.student_id,
                   a.course_id,
                   c.course_code
            FROM enrollment_audit a
            LEFT JOIN courses c ON c.course_id = a.course_id
            WHERE a.changed_at >= cp_since
            ORDER BY a.enrollment_id;

        CURSOR c_changes (cp_enr_id NUMBER, cp_since TIMESTAMP) IS
            SELECT action,
                   old_status, new_status,
                   old_score, new_score,
                   old_grade, new_grade,
                   changed_by, changed_at
            FROM enrollment_audit
            WHERE enrollment_id = cp_enr_id
              AND changed_at >= cp_since
            ORDER BY changed_at, audit_id;

        v_enr_rec  c_enr_audit%ROWTYPE;
        v_stu_name VARCHAR2(200);
        v_ins_cnt  PLS_INTEGER := 0;
        v_upd_cnt  PLS_INTEGER := 0;
        v_del_cnt  PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== Enrollment Audit Report (since ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ') ===');

        OPEN c_enr_audit(p_since);
        LOOP
            FETCH c_enr_audit INTO v_enr_rec;
            EXIT WHEN c_enr_audit%NOTFOUND;

            v_stu_name := reg_util_pkg.student_name(v_enr_rec.student_id);
            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enr_rec.enrollment_id ||
                ' | ' || v_stu_name ||
                ' | ' || NVL(v_enr_rec.course_code, 'N/A')
            );

            FOR chg IN c_changes(v_enr_rec.enrollment_id, p_since) LOOP
                CASE chg.action
                    WHEN 'I' THEN v_ins_cnt := v_ins_cnt + 1;
                    WHEN 'U' THEN v_upd_cnt := v_upd_cnt + 1;
                    WHEN 'D' THEN v_del_cnt := v_del_cnt + 1;
                    ELSE NULL;
                END CASE;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || chg.action ||
                    ' status ' || NVL(chg.old_status, 'NULL') || ' -> ' || NVL(chg.new_status, 'NULL') ||
                    ' score '  || NVL(TO_CHAR(chg.old_score, 'FM990.0'), 'NULL') || ' -> ' || NVL(TO_CHAR(chg.new_score, 'FM990.0'), 'NULL') ||
                    ' grade '  || NVL(chg.old_grade, 'NULL') || ' -> ' || NVL(chg.new_grade, 'NULL') ||
                    ' | by ' || chg.changed_by ||
                    ' at ' || TO_CHAR(chg.changed_at, 'HH24:MI:SS')
                );
            END LOOP;
        END LOOP;
        CLOSE c_enr_audit;

        DBMS_OUTPUT.PUT_LINE(
            'Summary -> Inserts: ' || v_ins_cnt ||
            ', Updates: ' || v_upd_cnt ||
            ', Deletes: ' || v_del_cnt
        );
    END audit_report;

END report_pkg;
/
