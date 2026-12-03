CREATE OR REPLACE PACKAGE report_pkg AS
    -- Existing Assignment 5 public procedures/functions (preserve your A5 signatures)
    PROCEDURE course_roster(p_course_id IN courses.course_id%TYPE);
    PROCEDURE student_transcript(p_student_id IN students.student_id%TYPE);

    -- New Phase 4 procedure
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    PROCEDURE course_roster(p_course_id IN courses.course_id%TYPE) IS
    BEGIN
        -- Keep your Assignment 5 implementation here
        NULL;
    END course_roster;

    PROCEDURE student_transcript(p_student_id IN students.student_id%TYPE) IS
    BEGIN
        -- Keep your Assignment 5 implementation here
        NULL;
    END student_transcript;

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        -- Explicit outer cursor over distinct enrollments changed since p_since
        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   NVL(s.first_name || ' ' || s.last_name, 'Unknown Student (' || a.student_id || ')') AS student_name,
                   NVL(c.course_code, 'Unknown Course (' || a.course_id || ')') AS course_code
              FROM enrollment_audit a
              LEFT JOIN students s ON a.student_id = s.student_id
              LEFT JOIN courses  c ON a.course_id  = c.course_id
             WHERE a.changed_at >= p_since
             ORDER BY a.enrollment_id;

        -- Parameterized inner cursor over audit rows for a specific enrollment
        CURSOR c_changes(p_enrollment_id NUMBER) IS
            SELECT action,
                   old_status, new_status,
                   old_score,  new_score,
                   old_grade,  new_grade,
                   changed_by, changed_at
              FROM enrollment_audit
             WHERE enrollment_id = p_enrollment_id
               AND changed_at >= p_since
             ORDER BY audit_id;

        v_rec      c_enrollments%ROWTYPE;
        v_inserts  PLS_INTEGER := 0;
        v_updates  PLS_INTEGER := 0;
        v_deletes  PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('=== ENROLLMENT AUDIT REPORT (Since ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ') ===');

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_rec;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_rec.enrollment_id || ' | ' || v_rec.student_name || ' | ' || v_rec.course_code
            );

            FOR chg IN c_changes(v_rec.enrollment_id) LOOP
                CASE chg.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                END CASE;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || chg.action ||
                    ' status ' || NVL(chg.old_status, 'NULL') || ' -> ' || NVL(chg.new_status, 'NULL') ||
                    ' score '  || NVL(TO_CHAR(chg.old_score), 'NULL') || ' -> ' || NVL(TO_CHAR(chg.new_score), 'NULL') ||
                    ' grade '  || NVL(chg.old_grade, 'NULL') || ' -> ' || NVL(chg.new_grade, 'NULL') ||
                    ' | by '   || chg.changed_by || ' at ' || TO_CHAR(chg.changed_at, 'HH24:MI:SS')
                );
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Summary -> Inserts: ' || v_inserts || ' | Updates: ' || v_updates || ' | Deletes: ' || v_deletes);
    END audit_report;

END report_pkg;
/