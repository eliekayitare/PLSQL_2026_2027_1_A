-- ===========================================
-- package : report_pkg_audit
-- purpose : extended reporting that includes the enrollment audit trail
-- rules   : r10
-- public  : audit_trail, score_changes, enrollment_summary
-- author  : David Iyera
-- id      : 28055
-- ===========================================

-- Package specification
CREATE OR REPLACE PACKAGE report_pkg_audit AS
    -- Print the full audit trail for a student; NULL shows all students
    PROCEDURE audit_trail(p_student_id IN NUMBER DEFAULT NULL);

    -- Print only score-change audit rows (action = 'U' with a score change)
    PROCEDURE score_changes;

    -- Print enrollment status totals per course
    PROCEDURE enrollment_summary;
END report_pkg_audit;
/

-- Package body
CREATE OR REPLACE PACKAGE BODY report_pkg_audit AS

    PROCEDURE audit_trail(p_student_id IN NUMBER DEFAULT NULL) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT TRAIL' ||
                             CASE WHEN p_student_id IS NOT NULL
                                  THEN ' — Student ' || p_student_id ELSE '' END);
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 80, '-'));

        FOR r IN (
            SELECT a.audit_id,
                   a.enrollment_id,
                   a.student_id,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code,
                   a.action,
                   a.old_status, a.new_status,
                   a.old_score,  a.new_score,
                   a.old_grade,  a.new_grade,
                   a.changed_by,
                   TO_CHAR(a.changed_at, 'YYYY-MM-DD HH24:MI:SS') AS changed_at
              FROM enrollment_audit a
              JOIN students s ON s.student_id = a.student_id
              JOIN courses  c ON c.course_id  = a.course_id
             WHERE p_student_id IS NULL OR a.student_id = p_student_id
             ORDER BY a.audit_id
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.audit_id || ' | ' || r.action || ' | ' ||
                r.student_id || ' ' || r.student_name ||
                ' | ' || r.course_code ||
                CASE r.action
                    WHEN 'I' THEN ' | status: ' || r.new_status
                    WHEN 'U' THEN ' | status: ' || r.old_status || '->' || r.new_status ||
                                  ' score: '  || NVL(TO_CHAR(r.old_score), 'null') ||
                                  '->' || NVL(TO_CHAR(r.new_score), 'null')
                    WHEN 'D' THEN ' | DELETED'
                END ||
                ' | ' || r.changed_by || ' @ ' || r.changed_at
            );
        END LOOP;
    END audit_trail;

    PROCEDURE score_changes IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('SCORE CHANGES (audit)');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 70, '-'));

        FOR r IN (
            SELECT a.student_id,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code,
                   a.old_score, a.new_score, a.old_grade, a.new_grade,
                   TO_CHAR(a.changed_at, 'YYYY-MM-DD HH24:MI') AS changed_at
              FROM enrollment_audit a
              JOIN students s ON s.student_id = a.student_id
              JOIN courses  c ON c.course_id  = a.course_id
             WHERE a.action = 'U'
               AND (a.old_score <> a.new_score
                    OR (a.old_score IS NULL AND a.new_score IS NOT NULL))
             ORDER BY a.changed_at
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.student_id || ' ' || RPAD(r.student_name, 25) ||
                ' ' || r.course_code ||
                ' | ' || NVL(TO_CHAR(r.old_score), 'null') ||
                ' -> ' || NVL(TO_CHAR(r.new_score), 'null') ||
                ' (' || NVL(r.old_grade, '-') || '->' || NVL(r.new_grade, '-') || ')' ||
                ' @ ' || r.changed_at
            );
        END LOOP;
    END score_changes;

    PROCEDURE enrollment_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT STATUS SUMMARY');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));

        FOR r IN (
            SELECT c.course_code, c.course_name,
                   COUNT(CASE WHEN e.status = 'Active'  THEN 1 END) AS active,
                   COUNT(CASE WHEN e.status = 'Dropped' THEN 1 END) AS dropped,
                   COUNT(*) AS total
              FROM courses c
              LEFT JOIN enrollments e ON e.course_id = c.course_id
             GROUP BY c.course_id, c.course_code, c.course_name
             ORDER BY c.course_code
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' ' || RPAD(r.course_name, 30) ||
                ' Active:' || r.active ||
                ' Dropped:' || r.dropped ||
                ' Total:' || r.total
            );
        END LOOP;
    END enrollment_summary;

END report_pkg_audit;
/
