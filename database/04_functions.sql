-- ============================================================
-- YOUTH EMPLOYMENT AND SKILLS GAP INTELLIGENCE SYSTEM
-- ANALYTICAL FUNCTIONS
-- ============================================================

-- IMPORTANT NOTES:
-- Create this function before 03_packages_and_procedures.sql because the package body calls it.

CREATE OR REPLACE FUNCTION GET_AVERAGE_SKILL_GAP (
    p_user_id NUMBER,
    p_occupation_id NUMBER
)
RETURN NUMBER
AS
    v_average_gap NUMBER;
BEGIN
    SELECT NVL(AVG(
        GREATEST(os.level_value - NVL(us.proficiency_level, 0), 0)
    ), 0)
    INTO v_average_gap
    FROM OCCUPATION_SKILLS os
    LEFT JOIN USER_SKILLS us
        ON us.skill_id = os.skill_id
       AND us.user_id = p_user_id
    WHERE os.occupation_id = p_occupation_id;

    RETURN ROUND(v_average_gap, 2);
END;
/
