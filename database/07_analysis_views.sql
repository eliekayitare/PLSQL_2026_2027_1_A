-- ============================================================
-- YOUTH EMPLOYMENT AND SKILLS GAP INTELLIGENCE SYSTEM
-- ANALYSIS VIEWS AND REPORTING QUERIES
-- ============================================================

-- IMPORTANT NOTES:
-- Create this file before 03_packages_and_procedures.sql because ASK_PROJECT_QUESTION depends on AI_OCCUPATION_KNOWLEDGE. The source's SKILL_GAP_ANALYSIS view uses an inner join to USER_SKILLS, so it displays skills already recorded for a user.

-- Main skill-gap analysis view

CREATE OR REPLACE VIEW SKILL_GAP_ANALYSIS AS
SELECT
    u.user_id,
    u.username,
    o.occupation_title,
    s.skill_name,
    us.proficiency_level AS current_level,
    os.level_value AS required_level,
    GREATEST(os.level_value - us.proficiency_level, 0) AS skill_gap
FROM USER_SKILLS us
JOIN APP_USERS u ON u.user_id = us.user_id
JOIN SKILLS s ON s.skill_id = us.skill_id
JOIN OCCUPATION_SKILLS os ON os.skill_id = s.skill_id
JOIN OCCUPATIONS o ON o.occupation_id = os.occupation_id;

-- Occupational knowledge view used by ASK_PROJECT_QUESTION

CREATE OR REPLACE VIEW AI_OCCUPATION_KNOWLEDGE AS
SELECT
    o.occupation_title,
    s.skill_name,
    os.importance_value,
    os.level_value
FROM OCCUPATIONS o
JOIN OCCUPATION_SKILLS os
    ON o.occupation_id = os.occupation_id
JOIN SKILLS s
    ON os.skill_id = s.skill_id;

-- Occupational and skill analytics

SELECT
    o.occupation_title,
    COUNT(os.skill_id) AS total_skills,
    ROUND(AVG(os.level_value), 2) AS average_required_level,
    ROUND(AVG(os.importance_value), 2) AS average_importance
FROM OCCUPATIONS o
JOIN OCCUPATION_SKILLS os
    ON o.occupation_id = os.occupation_id
GROUP BY o.occupation_title
ORDER BY average_importance DESC
FETCH FIRST 10 ROWS ONLY;

SELECT
    s.skill_name,
    ROUND(AVG(os.importance_value), 2) AS average_importance,
    ROUND(AVG(os.level_value), 2) AS average_level
FROM SKILLS s
JOIN OCCUPATION_SKILLS os
    ON s.skill_id = os.skill_id
GROUP BY s.skill_name
ORDER BY average_importance DESC;

SELECT action_type, table_name, COUNT(*) AS total_actions
FROM AUDIT_LOGS
GROUP BY action_type, table_name
ORDER BY table_name, action_type;

-- Detailed skill-gap analysis query

SELECT
    o.occupation_title,
    s.skill_name,
    os.level_value AS required_level,
    NVL(us.proficiency_level, 0) AS current_level,
    GREATEST(
        os.level_value - NVL(us.proficiency_level, 0), 0
    ) AS skill_gap
FROM OCCUPATION_SKILLS os
JOIN OCCUPATIONS o
    ON o.occupation_id = os.occupation_id
JOIN SKILLS s
    ON s.skill_id = os.skill_id
LEFT JOIN USER_SKILLS us
    ON us.skill_id = s.skill_id
   AND us.user_id = 1
WHERE os.occupation_id = 1
ORDER BY skill_gap DESC;

SELECT
    s.skill_name,
    GREATEST(
        os.level_value - NVL(us.proficiency_level, 0), 0
    ) AS skill_gap
FROM OCCUPATION_SKILLS os
JOIN SKILLS s ON s.skill_id = os.skill_id
LEFT JOIN USER_SKILLS us
    ON us.skill_id = s.skill_id
   AND us.user_id = 1
WHERE os.occupation_id = 1
ORDER BY skill_gap DESC;
