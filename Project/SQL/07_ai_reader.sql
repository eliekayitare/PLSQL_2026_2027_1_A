-- =====================================================================
-- Retail Sales and Inventory Control System
-- Script 07: the read-only Oracle account used by the AI chatbot
--
-- RUN AS  SYSTEM  ON  XEPDB1  (same connection as script 04: system_pdb).
-- AI_READER can log in and SELECT from a short list of VIEWS only.
-- It has NO access to any table and NO insert / update / delete / execute
-- right, so the AI can never change data or read anything outside the views.
-- Customer ids, the audit log and all base tables are NOT visible to it.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SELECT USER AS connected_as, SYS_CONTEXT('USERENV','CON_NAME') AS container FROM dual;

BEGIN
  FOR u IN (SELECT username FROM dba_users WHERE username = 'AI_READER') LOOP
    EXECUTE IMMEDIATE 'DROP USER ai_reader CASCADE';
  END LOOP;
END;
/

CREATE USER ai_reader IDENTIFIED BY "Reader2026";
GRANT CREATE SESSION TO ai_reader;

GRANT SELECT ON retail_app.v_product_stock      TO ai_reader;
GRANT SELECT ON retail_app.v_low_stock          TO ai_reader;
GRANT SELECT ON retail_app.v_sales_detail       TO ai_reader;
GRANT SELECT ON retail_app.v_sales_by_month     TO ai_reader;
GRANT SELECT ON retail_app.v_sales_by_weekday   TO ai_reader;
GRANT SELECT ON retail_app.v_top_products_month TO ai_reader;
GRANT SELECT ON retail_app.v_revenue_by_country TO ai_reader;
GRANT SELECT ON retail_app.v_return_rate        TO ai_reader;
GRANT SELECT ON retail_app.v_slow_moving        TO ai_reader;
GRANT SELECT ON retail_app.v_sales_forecast     TO ai_reader;
GRANT SELECT ON retail_app.v_stockout_forecast  TO ai_reader;

-- PROOF: everything AI_READER has been given
SELECT 'OBJECT' AS kind, table_name AS name, privilege
FROM   dba_tab_privs WHERE grantee = 'AI_READER'
UNION ALL
SELECT 'SYSTEM', privilege, NULL FROM dba_sys_privs WHERE grantee = 'AI_READER'
UNION ALL
SELECT 'ROLE', granted_role, NULL FROM dba_role_privs WHERE grantee = 'AI_READER'
ORDER  BY 1, 2;