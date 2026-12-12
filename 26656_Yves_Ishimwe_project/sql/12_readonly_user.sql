-- MindCheck Rwanda - 12_readonly_user.sql
-- The "ask your system" AI connects with this account, so it can only READ
-- the views. The database itself blocks any change to the data.

-- PART A: run as SYS in XEPDB1
CREATE USER mindcheck_ro IDENTIFIED BY "ReadOnly_2026";
GRANT CREATE SESSION TO mindcheck_ro;

-- PART B: run as MINDCHECK (the project user)
GRANT SELECT ON v_scores_base          TO mindcheck_ro;
GRANT SELECT ON v_dep_by_age_group     TO mindcheck_ro;
GRANT SELECT ON v_scores_by_country    TO mindcheck_ro;
GRANT SELECT ON v_stress_by_education  TO mindcheck_ro;
GRANT SELECT ON v_scores_by_gender     TO mindcheck_ro;
GRANT SELECT ON v_severe_share         TO mindcheck_ro;
GRANT SELECT ON v_open_unassigned_cases TO mindcheck_ro;
