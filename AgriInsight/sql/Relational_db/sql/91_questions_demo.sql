-- =====================================================================
-- 91_questions_demo.sql  –  the proposal's questions answered from SQL Developer
-- Run as AGRI with F5. Results appear in the Script Output panel.
-- 101 = Maize. Change the crop, season or district codes to explore
-- (SELECT * FROM CROP / AGRI_SEASON / DISTRICT).
-- =====================================================================
SET SERVEROUTPUT ON
VARIABLE rc REFCURSOR

PROMPT Q1  Which district recorded the highest maize yield in Season A 2024?
EXEC :rc := AGRI_REPORT_PKG.TOP_DISTRICTS_BY_YIELD(101, '2024A', 10);
PRINT rc

PROMPT Q2  How did crop production change between Season A and Season B?
EXEC :rc := AGRI_REPORT_PKG.PRODUCTION_CHANGE('2024A', '2024B');
PRINT rc

PROMPT Q3  What is the average recorded yield for maize?
EXEC :rc := AGRI_REPORT_PKG.AVERAGE_YIELD(101);
PRINT rc

PROMPT Q4  Cultivated area and harvest by district (maize, Season A)
EXEC :rc := AGRI_REPORT_PKG.AREA_VS_HARVEST(101, '2024A');
PRINT rc

PROMPT Q5  Do plots with fertilizer or irrigation record higher maize yields?
EXEC :rc := AGRI_REPORT_PKG.PRACTICE_EFFECT(101);
PRINT rc

PROMPT Q6  Production trend over the seasons (all crops)
EXEC :rc := AGRI_REPORT_PKG.PRODUCTION_TREND;
PRINT rc

PROMPT Q7  Context for a maize yield estimate in district 21 (district, province, national)
EXEC :rc := AGRI_REPORT_PKG.YIELD_CONTEXT(101, 21);
PRINT rc

PROMPT Q8  Who changed season 1 and when?
EXEC :rc := AGRI_REPORT_PKG.AUDIT_TRAIL('AGRI_SEASON', 1);
PRINT rc
