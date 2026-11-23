-- 16_app_views_and_grants.sql
-- Step 8.1 (part 2): views for the website's own screens, and the rights for CHATBOT_APP.
-- Run in the FINAL_PROJECT connection with F5 (Run Script), AFTER 15_create_chatbot_user.sql.

------------------------------------------------------------------------------
-- 1. Users and their roles (for the sign-in dropdown and the user screen)
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_app_users AS
SELECT u.username,
       u.full_name,
       r.role_name,
       u.is_active,
       u.created_at
FROM   app_users u
JOIN   roles r ON r.role_id = u.role_id;

------------------------------------------------------------------------------
-- 2. Thresholds, who set them, and how many alerts each one created
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_alert_thresholds AS
SELECT t.threshold_id,
       u.username     AS set_by,
       u.full_name    AS set_by_name,
       t.growth_pct,
       t.start_year,
       t.end_year,
       t.created_at,
       (SELECT COUNT(*) FROM alerts a WHERE a.threshold_id = t.threshold_id) AS alert_count
FROM   alert_thresholds t
JOIN   app_users u ON u.user_id = t.user_id;

------------------------------------------------------------------------------
-- 3. Alerts in readable form, with product names and whether already a priority
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_alerts AS
SELECT a.alert_id,
       a.threshold_id,
       u.username      AS set_by,
       t.growth_pct    AS threshold_pct,
       t.start_year,
       t.end_year,
       a.hs_code,
       n.product_name,
       a.alert_type,
       a.start_value_usd,
       a.end_value_usd,
       a.growth_pct,
       CASE WHEN EXISTS (SELECT 1 FROM priority_products p WHERE p.hs_code = a.hs_code)
            THEN 'Y' ELSE 'N' END AS is_priority,
       a.created_at
FROM   alerts a
JOIN   alert_thresholds t ON t.threshold_id = a.threshold_id
JOIN   app_users u        ON u.user_id      = t.user_id
JOIN   v_product_names n  ON n.hs_code      = a.hs_code;

------------------------------------------------------------------------------
-- 4. Priority products with the decision note and who marked them
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_priority_products AS
SELECT p.hs_code,
       n.product_name,
       u.username   AS marked_by,
       u.full_name  AS marked_by_name,
       p.decision_note,
       p.marked_at
FROM   priority_products p
JOIN   app_users u       ON u.user_id = p.user_id
JOIN   v_product_names n ON n.hs_code = p.hs_code;

------------------------------------------------------------------------------
-- 5. Watchlists, with each product's 2025 imports and 2026 prediction and warning
--    (so a manufacturer sees the warnings for the products they follow)
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_watchlists AS
SELECT u.username,
       u.full_name,
       w.hs_code,
       n.product_name,
       w.added_at,
       p.last_actual_usd AS imports_2025_usd,
       p.predicted_usd   AS predicted_2026_usd,
       p.change_pct,
       p.warning,
       p.best_method
FROM   watchlist w
JOIN   app_users u            ON u.user_id = w.user_id
JOIN   v_product_names n      ON n.hs_code = w.hs_code
LEFT JOIN v_import_predictions p ON p.hs_code = w.hs_code;

------------------------------------------------------------------------------
-- 6. Change history: who did what, and when
------------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_change_history AS
SELECT h.history_id,
       NVL(u.username, '(direct SQL)') AS done_by,
       h.table_name,
       h.action,
       h.record_key,
       h.old_value,
       h.new_value,
       h.changed_at
FROM   change_history h
LEFT JOIN app_users u ON u.user_id = h.user_id;

------------------------------------------------------------------------------
-- 7. Rights for CHATBOT_APP: SELECT on views only, EXECUTE on ACTIONS_PKG only.
--    No rights on any table, and none on LOAD_PKG, PREDICT_PKG or ACCESS_PKG.
------------------------------------------------------------------------------
-- Views that answer the questions (13_views.sql and 14_predictions.sql)
GRANT SELECT ON v_product_names           TO chatbot_app;
GRANT SELECT ON v_trade_detail            TO chatbot_app;
GRANT SELECT ON v_yearly_trade            TO chatbot_app;
GRANT SELECT ON v_export_concentration    TO chatbot_app;
GRANT SELECT ON v_import_replacement      TO chatbot_app;
GRANT SELECT ON v_import_suppliers        TO chatbot_app;
GRANT SELECT ON v_product_imports_by_year TO chatbot_app;
GRANT SELECT ON v_trade_by_continent      TO chatbot_app;
GRANT SELECT ON v_import_predictions      TO chatbot_app;

-- Views for the website's screens (this script)
GRANT SELECT ON v_app_users               TO chatbot_app;
GRANT SELECT ON v_alert_thresholds        TO chatbot_app;
GRANT SELECT ON v_alerts                  TO chatbot_app;
GRANT SELECT ON v_priority_products       TO chatbot_app;
GRANT SELECT ON v_watchlists              TO chatbot_app;
GRANT SELECT ON v_change_history          TO chatbot_app;

-- Every change goes through the business rules and triggers
GRANT EXECUTE ON actions_pkg              TO chatbot_app;

------------------------------------------------------------------------------
-- Checks
------------------------------------------------------------------------------
-- A. Every right CHATBOT_APP has on FINAL_PROJECT objects (expect 15 SELECT on views + 1 EXECUTE)
SELECT p.table_name AS object_name, o.object_type, p.privilege
FROM   user_tab_privs_made p
JOIN   user_objects o ON o.object_name = p.table_name
                     AND o.object_type IN ('VIEW', 'TABLE', 'PACKAGE')
WHERE  p.grantee = 'CHATBOT_APP'
ORDER  BY o.object_type, p.table_name;

-- B. Proof there are no table rights at all (expect 0)
SELECT COUNT(*) AS table_rights
FROM   user_tab_privs_made p
JOIN   user_tables t ON t.table_name = p.table_name
WHERE  p.grantee = 'CHATBOT_APP';

-- C. The new views return rows
SELECT 'v_app_users'         AS view_name, COUNT(*) AS row_count FROM v_app_users
UNION ALL SELECT 'v_alert_thresholds',  COUNT(*) FROM v_alert_thresholds
UNION ALL SELECT 'v_alerts',            COUNT(*) FROM v_alerts
UNION ALL SELECT 'v_priority_products', COUNT(*) FROM v_priority_products
UNION ALL SELECT 'v_watchlists',        COUNT(*) FROM v_watchlists
UNION ALL SELECT 'v_change_history',    COUNT(*) FROM v_change_history;
