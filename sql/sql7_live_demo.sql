--------------------------------------------------------------------------------
-- Script: 97_live_demo.sql
-- System: Health Pulse Rwanda (Malaria & Vector-Borne Outbreak Early Warning)
-- Purpose: Live demonstration script for schema FIACRE on branch
--          27391_JeanFiacre_Atuheire_project (read-only analytics, forecast,
--          and Ask Your System Q&A walkthrough).
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

SET DEFINE OFF;
SET SERVEROUTPUT ON;
SET LINESIZE 200;
SET PAGESIZE 100;

PROMPT === 1. CURRENT SCHEMA & VALID OBJECT INVENTORY ===
SELECT USER AS current_schema FROM dual;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name LIKE 'V\_Q%' ESCAPE '\'
   OR object_name IN ('ANALYTICS_FORECAST_PKG', 'ASK_YOUR_SYSTEM_PKG')
ORDER BY object_type, object_name;

SELECT trigger_name, table_name, status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_ACT_STOCK_TXN_AFTER_INS',
    'TRG_WEEKLY_SURV_COMPOUND',
    'TRG_VECTOR_CTRL_AFTER_IUD',
    'TRG_OUTBREAK_ALERT_BEFORE_UPD'
)
ORDER BY trigger_name;

PROMPT === 2. SIX ANALYTICAL QUESTIONS & 4-WEEK FORECAST (NON-MUTATING) ===
BEGIN
    analytics_forecast_pkg.run_six_questions_summary(5);
    analytics_forecast_pkg.generate_four_week_forecast('N');
END;
/

PROMPT === 3. READ-ONLY "ASK YOUR SYSTEM" Q&A WALKTHROUGH ===
BEGIN
    ask_your_system_pkg.ask('Which districts have the highest malaria incidence per 1,000?', 5);
    ask_your_system_pkg.ask('How do climate and consecutive breeding streaks relate to cases?', 5);
    ask_your_system_pkg.ask('What is the 4-week malaria case and ACT stock forecast?', 5);
    ask_your_system_pkg.ask('Are there open outbreak warnings or low ACT stock risks?', 5);
END;
/

PROMPT === 4. READ-ONLY GUARD CHECK ===
BEGIN
    ask_your_system_pkg.ask('DELETE FROM weekly_surveillance WHERE 1=1', 5);
END;
/