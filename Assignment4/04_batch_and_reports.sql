-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPAs for Active students with enough graded courses
-- Params  : p_min_graded IN NUMBER DEFAULT 1
--           p_changed OUT NUMBER
--           p_unchanged OUT NUMBER
-- Returns : None
-- Rules   : R7, R8
-- Author  : Cyomoro Ruzigana Kenny | ID: 29323
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
) IS
    v_graded_count NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR stu IN (SELECT student_id FROM students WHERE status = 'Active') LOOP
        SELECT COUNT(*) INTO v_graded_count
        FROM enrollments
        WHERE student_id = stu.student_id AND score IS NOT NULL;

        IF v_graded_count >= p_min_graded THEN
            pr_recalculate_gpa(stu.student_id, v_old_gpa, v_new_gpa);

            IF v_new_gpa != v_old_gpa THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;
        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/

SET SERVEROUTPUT ON;
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(1, v_changed, v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Default test -> Changed: ' || v_changed || ' | Unchanged: ' || v_unchanged);

    pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
    DBMS_OUTPUT.PUT_LINE('Named test (min 3) -> Changed: ' || v_changed || ' | Unchanged: ' || v_unchanged);
    ROLLBACK;
END;
/

