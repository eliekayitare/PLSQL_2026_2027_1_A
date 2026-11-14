SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student that has enough graded courses
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER
--           p_unchanged  OUT NUMBER
-- Returns : nothing; the OUT parameters count changed and unchanged GPAs
-- Rules   : R7, R9 (no COMMIT or ROLLBACK; pr_recalculate_gpa logs under R8)
-- Author  : Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================
-- A cursor FOR loop walks the Active students; a scalar subquery in the cursor gives each
-- student's graded count, so no extra query runs per student. pr_recalculate_gpa does the
-- real work and its old/new OUT values decide which counter goes up.
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN  NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old students.gpa%TYPE;
    v_new students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;

    FOR stu IN (SELECT s.student_id,
                       (SELECT COUNT(*)
                        FROM   enrollments e
                        WHERE  e.student_id = s.student_id
                        AND    e.score IS NOT NULL) AS graded_count
                FROM   students s
                WHERE  s.status = 'Active'
                ORDER BY s.student_id) LOOP

        IF stu.graded_count >= p_min_graded THEN
            pr_recalculate_gpa(stu.student_id, v_old, v_new);

            IF v_new <> v_old THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

-- Test 1: default value of p_min_graded (OUT parameters passed by name to skip it).
-- ROLLBACK undoes the GPA changes and the log rows, so the data stays as in the lab.
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default (min 1 graded): changed = ' || v_changed || ', unchanged = ' || v_unchanged);
    ROLLBACK;
END;
/

-- Test 2: named notation with p_min_graded => 3, again followed by ROLLBACK.
DECLARE
    v_changed   NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named (min 3 graded)  : changed = ' || v_changed || ', unchanged = ' || v_unchanged);
    ROLLBACK;
END;
/
