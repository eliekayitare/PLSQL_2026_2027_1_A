 -- 09: VIEWS, ROLES, USERS and GRANTS


-- =====================================================================
-- PART A (as PROJECT): views. They only read, they never change data.
-- =====================================================================
CREATE OR REPLACE VIEW v_destination_totals AS
SELECT c.country_name, m.year_value, SUM(m.migrants) AS total_migrants
 ,max(m.year_value)as highest_year FROM migrant_stock m
  JOIN country c ON c.country_id = m.destination_id
  JOIN sex_ref s ON s.sex_id     = m.sex_id
 WHERE s.sex_name = 'Both sexes'
 GROUP BY c.country_name, m.year_value;

CREATE OR REPLACE VIEW v_origin_totals AS
SELECT c.country_name, m.year_value, SUM(m.migrants) AS total_migrants_abroad
  FROM migrant_stock m
  JOIN country c ON c.country_id = m.origin_id
  JOIN sex_ref s ON s.sex_id     = m.sex_id
 WHERE s.sex_name = 'Both sexes'
 GROUP BY c.country_name, m.year_value;

CREATE OR REPLACE VIEW v_sex_comparison AS
SELECT c.country_name, m.year_value,
       SUM(CASE WHEN s.sex_name = 'Male'       THEN m.migrants END) AS male_migrants,
       SUM(CASE WHEN s.sex_name = 'Female'     THEN m.migrants END) AS female_migrants,
       SUM(CASE WHEN s.sex_name = 'Both sexes' THEN m.migrants END) AS all_migrants,
       ROUND(100 * SUM(CASE WHEN s.sex_name = 'Female'     THEN m.migrants END)
                 / NULLIF(SUM(CASE WHEN s.sex_name = 'Both sexes' THEN m.migrants END), 0), 1) AS female_pct
  FROM migrant_stock m
  JOIN country c ON c.country_id = m.destination_id
  JOIN sex_ref s ON s.sex_id     = m.sex_id
 GROUP BY c.country_name, m.year_value;

CREATE OR REPLACE VIEW v_reject_summary AS
SELECT reject_code, reject_reason, COUNT(*) AS total_rows
  FROM rejected_records
 GROUP BY reject_code, reject_reason;

CREATE OR REPLACE VIEW v_arrival_alerts AS
SELECT d.country_name AS destination, o.country_name AS origin,
       a.year_from, a.year_to, a.old_value, a.new_value, a.increase_pct, a.status
  FROM arrival_alert a
  JOIN country d ON d.country_id = a.destination_id
  JOIN country o ON o.country_id = a.origin_id;

-- =====================================================================
-- PART B (as SYSTEM or another DBA user): roles and users
-- Use the SAME database (pluggable database) where PROJECT lives.
-- =====================================================================
 CREATE ROLE migration_admin;
 CREATE ROLE data_entry_user;
 CREATE ROLE analyst_user;
--
 GRANT CREATE SESSION TO migration_admin;
 GRANT CREATE SESSION TO data_entry_user;
 GRANT CREATE SESSION TO analyst_user;
--
 CREATE USER admin1   IDENTIFIED BY "2026";
 CREATE USER entry1   IDENTIFIED BY "2026";
 CREATE USER analyst1 IDENTIFIED BY "2026";
--
 GRANT migration_admin  TO admin1;
 GRANT data_entry_user  TO entry1;
 GRANT analyst_user     TO analyst1;

-- =====================================================================
-- PART C (as PROJECT): what each role may do
-- =====================================================================
-- ANALYST_USER: VIEW only. Reads the views and runs the reports.
GRANT SELECT ON v_destination_totals TO analyst_user;
GRANT SELECT ON v_origin_totals      TO analyst_user;
GRANT SELECT ON v_sex_comparison     TO analyst_user;
GRANT SELECT ON v_reject_summary     TO analyst_user;
GRANT SELECT ON v_arrival_alerts     TO analyst_user;
GRANT EXECUTE ON pkg_reports         TO analyst_user;
GRANT EXECUTE ON pkg_security        TO analyst_user;

-- DATA_ENTRY_USER: INSERT, UPDATE and VIEW. No DELETE.
GRANT SELECT, INSERT, UPDATE ON migrant_stock TO data_entry_user;
GRANT SELECT ON seq_migrant_stock             TO data_entry_user;   -- the id comes from this sequence
GRANT SELECT ON country                       TO data_entry_user;
GRANT SELECT ON year_ref                      TO data_entry_user;
GRANT SELECT ON sex_ref                       TO data_entry_user;
GRANT SELECT ON data_type_ref                 TO data_entry_user;
GRANT SELECT ON migrant_note                  TO data_entry_user;
GRANT SELECT ON v_destination_totals          TO data_entry_user;
GRANT SELECT ON v_origin_totals               TO data_entry_user;
GRANT SELECT ON v_sex_comparison              TO data_entry_user;
GRANT SELECT ON v_arrival_alerts              TO data_entry_user;
GRANT EXECUTE ON pkg_reports                  TO data_entry_user;
GRANT EXECUTE ON pkg_security                 TO data_entry_user;

-- MIGRATION_ADMIN: everything, including DELETE and the load
GRANT SELECT, INSERT, UPDATE, DELETE ON migrant_stock TO migration_admin;
GRANT SELECT ON seq_migrant_stock                     TO migration_admin;
GRANT SELECT ON country                               TO migration_admin;
GRANT SELECT ON year_ref                              TO migration_admin;
GRANT SELECT ON sex_ref                               TO migration_admin;
GRANT SELECT ON data_type_ref                         TO migration_admin;
GRANT SELECT ON migrant_note                          TO migration_admin;
GRANT SELECT ON rejected_records                      TO migration_admin;
GRANT SELECT ON audit_log                             TO migration_admin;
GRANT SELECT, UPDATE ON arrival_alert                 TO migration_admin;
GRANT SELECT, INSERT, UPDATE ON app_user              TO migration_admin;
GRANT SELECT ON v_destination_totals                  TO migration_admin;
GRANT SELECT ON v_origin_totals                       TO migration_admin;
GRANT SELECT ON v_sex_comparison                      TO migration_admin;
GRANT SELECT ON v_reject_summary                      TO migration_admin;
GRANT SELECT ON v_arrival_alerts                      TO migration_admin;
GRANT EXECUTE ON pkg_reports                          TO migration_admin;
GRANT EXECUTE ON pkg_security                         TO migration_admin;
GRANT EXECUTE ON pkg_data_load                        TO migration_admin;

-- Register the third user in APP_USER (admin1 and analyst1 are already there)
INSERT INTO app_user (username, full_name, role_name)
VALUES ('ENTRY1', 'Data Entry Clerk', 'DATA_ENTRY_USER');
COMMIT;
select * from app_user;

show user;

-- =====================================================================
-- PART D: tests (log in as each user; the tables belong to PROJECT, so write PROJECT. before the name)
-- =====================================================================
-- As analyst1 (VIEW only):
SELECT * FROM project.v_destination_totals WHERE year_value = 2024 ORDER BY total_migrants DESC FETCH FIRST 5 ROWS ONLY;
SET SERVEROUTPUT ON
BEGIN project.pkg_reports.top_destinations(2024, 5); END;
  /
   DELETE FROM project.migrant_stock;                
  BEGIN project.pkg_security.check_permission('DELETE'); 
  END;
/

--
-- As entry1 (INSERT, UPDATE, VIEW):
   UPDATE project.migrant_stock SET migrants = migrants WHERE stock_id = 1;   -- allowed
  DELETE FROM project.migrant_stock WHERE stock_id = 1;                      -- must fail: ORA-01031
--
-- As admin1 (everything):
SELECT * FROM project.audit_log ORDER BY log_id DESC FETCH FIRST 5 ROWS ONLY;
--project:

   SELECT changed_by, action, old_value, changed_at FROM audit_log WHERE action = 'DENIED';