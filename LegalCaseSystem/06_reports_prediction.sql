
SET SERVEROUTPUT ON

CREATE OR REPLACE PROCEDURE pr_bulk_update_priority(
    p_days_threshold IN  NUMBER,
    p_new_priority   IN  VARCHAR2,
    p_updated_count  OUT NUMBER
) AS
    TYPE t_case_ids IS TABLE OF tbl_cases.case_id%TYPE;
    v_case_ids t_case_ids;
BEGIN
    SELECT case_id
      BULK COLLECT INTO v_case_ids
      FROM tbl_cases
     WHERE status NOT IN ('Disposed','Dismissed','Transferred')
       AND TRUNC(SYSDATE - filing_date) > p_days_threshold
       AND priority <> p_new_priority;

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

CREATE OR REPLACE PROCEDURE pr_answer_questions AS
    v_judge_name  VARCHAR2(100);
    v_max_pending NUMBER;
    v_oldest_days NUMBER;

    v_fast_pct    NUMBER;
    v_mid_pct     NUMBER;
    v_slow_pct    NUMBER;
    v_total_res   NUMBER;

    v_act_name    VARCHAR2(200);
    v_act_pending NUMBER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  SYSTEM QUESTIONS AND ANSWERS');
    DBMS_OUTPUT.PUT_LINE('========================================');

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

CREATE OR REPLACE PROCEDURE pr_predict_backlog AS
    v_avg_monthly_filings  NUMBER;
    v_avg_monthly_resolved NUMBER;
    v_net_monthly          NUMBER;
    v_current_pending      NUMBER;

    v_linear_6m            NUMBER;
    v_linear_12m           NUMBER;

    v_ma_net               NUMBER;
    v_ma_6m                NUMBER;
    v_ma_12m               NUMBER;
    v_recent_filings       NUMBER;
    v_recent_resolved      NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_current_pending
      FROM tbl_cases
     WHERE status NOT IN ('Disposed','Dismissed','Transferred');

    SELECT ROUND(
               COUNT(*) / GREATEST(
                   MONTHS_BETWEEN(MAX(filing_date), MIN(filing_date)), 1
               ), 1)
      INTO v_avg_monthly_filings
      FROM tbl_cases WHERE filing_date IS NOT NULL;

    SELECT ROUND(
               COUNT(*) / GREATEST(
                   MONTHS_BETWEEN(MAX(decision_date), MIN(decision_date)), 1
               ), 1)
      INTO v_avg_monthly_resolved
      FROM tbl_cases WHERE decision_date IS NOT NULL;

    v_net_monthly := v_avg_monthly_filings - v_avg_monthly_resolved;
    v_linear_6m   := v_current_pending + (v_net_monthly * 6);
    v_linear_12m  := v_current_pending + (v_net_monthly * 12);

    SELECT ROUND(COUNT(*) / 3, 1) INTO v_recent_filings
      FROM tbl_cases
     WHERE filing_date >= ADD_MONTHS(
               (SELECT MAX(filing_date) FROM tbl_cases), -3);

    SELECT ROUND(COUNT(*) / 3, 1) INTO v_recent_resolved
      FROM tbl_cases
     WHERE decision_date >= ADD_MONTHS(
               (SELECT MAX(decision_date) FROM tbl_cases), -3);

    v_ma_net  := v_recent_filings - v_recent_resolved;
    v_ma_6m   := v_current_pending + (v_ma_net * 6);
    v_ma_12m  := v_current_pending + (v_ma_net * 12);

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('  BACKLOG PREDICTION REPORT');
    DBMS_OUTPUT.PUT_LINE('  Comparing Two Methods');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Current pending cases     : ' || v_current_pending);
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Method 1: Linear Extrapolation ---');
    DBMS_OUTPUT.PUT_LINE('Uses overall average monthly rate');
    DBMS_OUTPUT.PUT_LINE('Avg filings/month         : ' || v_avg_monthly_filings);
    DBMS_OUTPUT.PUT_LINE('Avg resolutions/month     : ' || v_avg_monthly_resolved);
    DBMS_OUTPUT.PUT_LINE('Net monthly change        : ' || v_net_monthly);
    DBMS_OUTPUT.PUT_LINE('Predicted in 6 months     : ' || ROUND(v_linear_6m));
    DBMS_OUTPUT.PUT_LINE('Predicted in 12 months    : ' || ROUND(v_linear_12m));
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Method 2: 3-Month Moving Average ---');
    DBMS_OUTPUT.PUT_LINE('Uses only the most recent 3 months');
    DBMS_OUTPUT.PUT_LINE('Recent filings/month      : ' || v_recent_filings);
    DBMS_OUTPUT.PUT_LINE('Recent resolutions/month  : ' || v_recent_resolved);
    DBMS_OUTPUT.PUT_LINE('Net monthly change        : ' || v_ma_net);
    DBMS_OUTPUT.PUT_LINE('Predicted in 6 months     : ' || ROUND(v_ma_6m));
    DBMS_OUTPUT.PUT_LINE('Predicted in 12 months    : ' || ROUND(v_ma_12m));
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('--- Comparison Summary ---');
    DBMS_OUTPUT.PUT_LINE('Linear 12-month forecast  : ' || ROUND(v_linear_12m) || ' cases');
    DBMS_OUTPUT.PUT_LINE('Moving avg 12-month       : ' || ROUND(v_ma_12m) || ' cases');

    IF ABS(v_linear_12m - v_ma_12m) < 2 THEN
        DBMS_OUTPUT.PUT_LINE('Both methods agree: backlog is stable.');
    ELSIF v_linear_12m > v_ma_12m THEN
        DBMS_OUTPUT.PUT_LINE('Linear method predicts higher backlog.');
        DBMS_OUTPUT.PUT_LINE('Moving average suggests recent improvement.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Moving average predicts higher backlog.');
        DBMS_OUTPUT.PUT_LINE('Linear method suggests recent improvement.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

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
