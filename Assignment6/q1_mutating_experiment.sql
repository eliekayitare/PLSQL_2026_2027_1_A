-- ============================================================
-- Q1: MUTATING-TABLE EXPERIMENT
-- Student: Desiree Monconjay Jacobs
-- Student ID: 25902
-- Purpose: Demonstrate why a row-level capacity check
--          cannot query the ENROLLMENTS table.
-- ============================================================

-- Temporary row-level trigger for the experiment.
CREATE OR REPLACE TRIGGER trg_tmp_capacity_experiment
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_active_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_active_count
    FROM enrollments
    WHERE course_id = :NEW.course_id
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Current active enrollments: ' || v_active_count
    );
END;
/