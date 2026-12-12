-- ============================================================
-- YOUTH EMPLOYMENT AND SKILLS GAP INTELLIGENCE SYSTEM
-- SKILL IMPROVEMENT PRIORITY / RECOMMENDATION LOGIC
-- ============================================================

-- IMPORTANT NOTES:
-- The supplied SQL implements rule-based HIGH/MEDIUM/LOW PRIORITY recommendations using fixed skill-gap thresholds. The uploaded code does not contain a statistical or machine-learning prediction model. The original filename in this project plan says prediction, but the actual implemented feature is a rule-based recommendation view.

CREATE OR REPLACE VIEW SKILL_IMPROVEMENT_RECOMMENDATIONS AS
SELECT
    u.user_id,
    o.occupation_title,
    s.skill_name,
    os.level_value AS required_level,
    NVL(us.proficiency_level, 0) AS current_level,
    GREATEST(
        os.level_value - NVL(us.proficiency_level, 0), 0
    ) AS skill_gap,
    CASE
        WHEN GREATEST(os.level_value - NVL(us.proficiency_level, 0), 0) >= 4
            THEN 'HIGH PRIORITY'
        WHEN GREATEST(os.level_value - NVL(us.proficiency_level, 0), 0) >= 2
            THEN 'MEDIUM PRIORITY'
        ELSE 'LOW PRIORITY'
    END AS recommendation
FROM OCCUPATIONS o
JOIN OCCUPATION_SKILLS os
    ON os.occupation_id = o.occupation_id
JOIN SKILLS s
    ON s.skill_id = os.skill_id
CROSS JOIN APP_USERS u
LEFT JOIN USER_SKILLS us
    ON us.user_id = u.user_id
   AND us.skill_id = s.skill_id;
   
   
   SELECT skill_name, skill_gap, recommendation
FROM SKILL_IMPROVEMENT_RECOMMENDATIONS
WHERE user_id = 1
  AND occupation_title = 'Chief Executives'
ORDER BY skill_gap DESC;
