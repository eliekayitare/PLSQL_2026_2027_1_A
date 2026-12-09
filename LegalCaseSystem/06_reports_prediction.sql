-- ============================================================
-- File    : 06_reports_prediction.sql
-- Project : Legal Case Management and Analytics System
-- Part 6  : Reports, BULK COLLECT with FORALL, Prediction
-- Student : Melissa | ID: 28478
-- ============================================================
-- Run AFTER 05_triggers.sql
-- ============================================================

SET SERVEROUTPUT ON


-- ============================================================
-- PROCEDURE: pr_bulk_update_priority
-- Purpose : Uses BULK COLLECT + FORALL to update priority for
--           all cases pending more than a given number of days
-- Params  : p_days_threshold IN NUMBER
--           p_new_priority   IN VARCHAR2
--           p_updated_count  OUT NUMBER
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_bulk_update_priority(
    p_days_threshold IN  NUMBER,
    p_new_priority   IN  VARCHAR2,
    p_updated_count  OUT NUMBER
) AS
    -- Collection types for BULK COLLECT
    TYPE t_case_ids IS TABLE OF tbl_cases.case_id%TYPE;
    v_case_ids t_case_ids;
BEGIN
    -- BULK COLLECT: load all matching case IDs into memory
    SELECT case_id
      BULK COLLECT INTO v_case_ids
      FROM tbl_cases
     WHERE status NOT IN ('Disposed','Dismissed','Transferred')
       AND TRUNC(SYSDATE - filing_date) > p_days_threshold
       AND priority <> p_new_priority;

    -- FORALL: update all collected IDs in one DML call
    FORALL i IN 1..v_case_ids.COUNT
        UPDATE tbl_cases
           SET priority = p_new_priority
         WHERE case_id  = v_case_ids(i);

    p_updated_count := v_case_ids.COUNT;

    DBMS_OUTPUT.PUT_LINE('BULK UPDATE: ' || p_updated_count
        || ' case(s) updated to priority = ' || p_new_priority
        || ' (pending > ' || p_days_threshold || ' days)');
END;
/


-- ============================================================
-- PROCEDURE: pr_bulk_generate_alerts
-- Purpose : Uses BULK COLLECT + FORALL to insert LONG_PENDING
--           alerts for all cases with no open alert yet
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_bulk_generate_alerts(
    p_days_threshold IN  NUMBER DEFAULT 1825,
    p_alert_count    OUT NUMBER
) AS
    TYPE t_case_ids IS TABLE OF tbl_cases.case_id%TYPE;
    TYPE t_messages IS TABLE OF VARCHAR2(400);
    TYPE t_severities IS TABLE OF VARCHAR2(10);
    TYPE t_alert_ids IS TABLE OF NUMBER;

    v_case_ids   t_case_ids;
    v_messages   t_messages;
    v_severities t_severities;
    v_alert_ids  t_alert_ids;
    v_days       NUMBER;
BEGIN
    -- BULK COLLECT: cases with no open LONG_PENDING alert
    SELECT c.case_id
      BULK COLLECT INTO v_case_ids
      FROM tbl_cases c
     WHERE TRUNC(SYSDATE - c.filing_date) > p_days_threshold
       AND c.status NOT IN ('Disposed','Dismissed','Transferred')
       AND NOT EXISTS (
               SELECT 1 FROM tbl_alerts a
                WHERE a.case_id    = c.case_id
                  AND a.alert_type = 'LONG_PENDING'
                  AND a.status     = 'Open');

    -- Prepare message and severity collections
    v_messages   := t_messages();
    v_severities := t_severities();
    v_alert_ids  := t_alert_ids();

    v_messages.EXTEND(v_case_ids.COUNT);
    v_severities.EXTEND(v_case_ids.COUNT);
    v_alert_ids.EXTEND(v_case_ids.COUNT);

    FOR i IN 1..v_case_ids.COUNT LOOP
        SELECT TRUNC(SYSDATE - filing_date) INTO v_days
          FROM tbl_cases WHERE case_id = v_case_ids(i);
        v_messages(i)   := 'Case pending for ' || v_days || ' days';
        v_severities(i) := CASE WHEN v_days > 3650 THEN 'Critical' ELSE 'High' END;
        v_alert_ids(i)  := seq_alert_id.NEXTVAL;
    END LOOP;

    -- FORALL: insert all alerts in one DML call
    FORALL i IN 1..v_case_ids.COUNT
        INSERT INTO tbl_alerts (
            alert_id, case_id, alert_type,
            message, severity, status, created_at
        ) VALUES (
            v_alert_ids(i), v_case_ids(i), 'LONG_PENDING',
            v_messages(i), v_severities(i), 'Open', SYSDATE
        );

    p_alert_count := v_case_ids.COUNT;

    DBMS_OUTPUT.PUT_LINE('BULK INSERT: ' || p_alert_count
        || ' LONG_PENDING alert(s) generated');
END;
/


-- ============================================================
-- PROCEDURE: pr_answer_questions
-- Purpose : Answers the 5 questions from the proposal
--           using real data from the database
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_answer_questions AS
    -- Variables for Q1
    v_judge_name  VARCHAR2(100);
    v_max_pending NUMBER;
    v_oldest_days NUMBER;

    -- Variables for Q2
    v_fast_pct    NUMBER;
    v_mid_pct     NUMBER;
    v_slow_pct    NUMBER;
    v_total_res   NUMBER;

    -- Variables for Q4
    v_act_name    VARCHAR2(200);
    v_act_pending NUMBER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  SYSTEM QUESTIONS AND ANSWERS');
    DBMS_OUTPUT.PUT_LINE('========================================');

    -- Q1: Which judge has the highest pending cases and oldest case?
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('Q1: Which judge has the highest pending cases');
    DBMS_OUTPUT.PUT_LINE('    and how long has their oldest case been waiting?');
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    BEGIN
        SELECT j.full_name, COUNT(c.case_id),
               MAX(TRUNC(SYSDATE - c.filing_date))
          INTO v_judge_name, v_max_pending, v_oldest_days
          FROM tbl_judges j
          JOIN tbl_cases c ON c.judge_id = j.judge_id
         WHERE c.status NOT IN ('Disposed','Dismissed','Transferred')
         GROUP BY j.full_name
         ORDER BY COUNT(c.case_id) DESC
         FETCH FIRST 1 ROWS ONLY;

        DBMS_OUTPUT.PUT_LINE('Answer: ' || v_judge_name
            || ' has ' || v_max_pending || ' pending case(s).'
            || ' Oldest case: ' || v_oldest_days || ' days pending.');
    EXCEPTION WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Answer: No cases assigned to judges yet.');
    END;

    -- Q2: Resolution time breakdown
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('Q2: What percentage of cases were resolved');
    DBMS_OUTPUT.PUT_LINE('    within 1 year, 2 years, or more than 2 years?');
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    SELECT COUNT(*) INTO v_total_res FROM tbl_cases
     WHERE decision_date IS NOT NULL;

    IF v_total_res > 0 THEN
        SELECT ROUND(SUM(CASE WHEN (decision_date-filing_date) <= 365  THEN 1 ELSE 0 END)*100/v_total_res, 1),
               ROUND(SUM(CASE WHEN (decision_date-filing_date) BETWEEN 366 AND 730 THEN 1 ELSE 0 END)*100/v_total_res, 1),
               ROUND(SUM(CASE WHEN (decision_date-filing_date) > 730  THEN 1 ELSE 0 END)*100/v_total_res, 1)
          INTO v_fast_pct, v_mid_pct, v_slow_pct
          FROM tbl_cases WHERE decision_date IS NOT NULL;

        DBMS_OUTPUT.PUT_LINE('Answer: Within 1 year: ' || v_fast_pct || '%'
            || ' | 1-2 years: ' || v_mid_pct || '%'
            || ' | Over 2 years: ' || v_slow_pct || '%');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Answer: No resolved cases yet.');
    END IF;

    -- Q3: Case type with longest average resolution time
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('Q3: Which case type takes the longest to resolve?');
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    FOR r IN (
        SELECT case_type,
               ROUND(AVG(decision_date - filing_date),1) AS avg_days
          FROM tbl_cases
         WHERE decision_date IS NOT NULL
         GROUP BY case_type
         ORDER BY avg_days DESC
         FETCH FIRST 3 ROWS ONLY
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.case_type,15)
            || ': avg ' || r.avg_days || ' days to resolve');
    END LOOP;

    -- Q4: Which act has the most pending cases
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('Q4: Which act has the most pending cases?');
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    BEGIN
        SELECT act_name, COUNT(*)
          INTO v_act_name, v_act_pending
          FROM tbl_cases
         WHERE status NOT IN ('Disposed','Dismissed','Transferred')
           AND act_name IS NOT NULL
         GROUP BY act_name
         ORDER BY COUNT(*) DESC
         FETCH FIRST 1 ROWS ONLY;

        DBMS_OUTPUT.PUT_LINE('Answer: ' || v_act_name
            || ' with ' || v_act_pending || ' pending case(s).');
    EXCEPTION WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Answer: No data available.');
    END;

    -- Q5: Province/state with highest case filing rate
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('Q5: Which state has the highest number of pending cases?');
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    FOR r IN (
        SELECT ct.state, COUNT(c.case_id) AS pending_count
          FROM tbl_cases c
          JOIN tbl_courts ct ON ct.court_id = c.court_id
         WHERE c.status NOT IN ('Disposed','Dismissed','Transferred')
         GROUP BY ct.state
         ORDER BY pending_count DESC
         FETCH FIRST 3 ROWS ONLY
    ) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.state,20)
            || ': ' || r.pending_count || ' pending case(s)');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- ============================================================
-- PROCEDURE: pr_predict_backlog
-- Purpose : Predicts how many new cases will be pending in
--           the next 12 months using linear extrapolation
--           based on the last 2 years of filing data.
-- ============================================================
CREATE OR REPLACE PROCEDURE pr_predict_backlog AS
    v_avg_monthly_filings  NUMBER;
    v_avg_monthly_resolved NUMBER;
    v_net_monthly          NUMBER;
    v_current_pending      NUMBER;
    v_predicted_12m        NUMBER;
    v_predicted_6m         NUMBER;
BEGIN
    -- Average monthly filings over all data (using full date range)
    SELECT ROUND(
               COUNT(*) / GREATEST(
                   MONTHS_BETWEEN(MAX(filing_date), MIN(filing_date)), 1
               ), 1)
      INTO v_avg_monthly_filings
      FROM tbl_cases
     WHERE filing_date IS NOT NULL;

    -- Average monthly resolutions over all data
    SELECT ROUND(
               COUNT(*) / GREATEST(
                   MONTHS_BETWEEN(MAX(decision_date), MIN(decision_date)), 1
               ), 1)
      INTO v_avg_monthly_resolved
      FROM tbl_cases
     WHERE decision_date IS NOT NULL;

    -- Current pending count
    SELECT COUNT(*) INTO v_current_pending
      FROM tbl_cases
     WHERE status NOT IN ('Disposed','Dismissed','Transferred');

    -- Net monthly change
    v_net_monthly   := v_avg_monthly_filings - v_avg_monthly_resolved;
    v_predicted_6m  := v_current_pending + (v_net_monthly * 6);
    v_predicted_12m := v_current_pending + (v_net_monthly * 12);

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  BACKLOG PREDICTION REPORT');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Current pending cases  : ' || v_current_pending);
    DBMS_OUTPUT.PUT_LINE('Avg monthly filings    : ' || v_avg_monthly_filings);
    DBMS_OUTPUT.PUT_LINE('Avg monthly resolutions: ' || v_avg_monthly_resolved);
    DBMS_OUTPUT.PUT_LINE('Net monthly change     : ' || v_net_monthly);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Predicted pending in 6 months : ' || ROUND(v_predicted_6m));
    DBMS_OUTPUT.PUT_LINE('Predicted pending in 12 months: ' || ROUND(v_predicted_12m));

    IF v_net_monthly > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Trend: GROWING backlog - '
            || v_net_monthly || ' new cases added per month on average.');
    ELSIF v_net_monthly < 0 THEN
        DBMS_OUTPUT.PUT_LINE('Trend: SHRINKING backlog - '
            || ABS(v_net_monthly) || ' more cases resolved than filed per month.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Trend: STABLE backlog.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- ============================================================
-- Run all reports and prediction
-- ============================================================
PROMPT === BULK UPDATE: Set High priority for cases > 365 days ===
DECLARE v_cnt NUMBER; BEGIN
    pr_bulk_update_priority(365, 'High', v_cnt);
END;
/

PROMPT === BULK GENERATE ALERTS for cases > 1 year ===
DECLARE v_cnt NUMBER; BEGIN
    pr_bulk_generate_alerts(365, v_cnt);
END;
/

PROMPT === Answer all 5 proposal questions ===
EXEC pr_answer_questions;

PROMPT === Backlog prediction ===
EXEC pr_predict_backlog;

PROMPT === Full pending cases report ===
BEGIN pkg_reports.pending_cases_report; END;
/

PROMPT === Resolution time report ===
BEGIN pkg_reports.resolution_time_report; END;
/
