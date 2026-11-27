-- ============================================================
-- File    : 04_packages.sql
-- Project : Legal Case Management and Analytics System
-- Part 4  : Packages
-- Student : Melissa | ID: 28478
-- ============================================================
-- Three packages grouping related procedures and functions:
--   1. pkg_case_management  - case lifecycle operations
--   2. pkg_reports          - all report procedures
--   3. pkg_ai_assistant     - keyword search and Q&A
-- ============================================================

SET SERVEROUTPUT ON


-- ============================================================
-- PACKAGE 1: pkg_case_management
-- Groups all case lifecycle operations
-- ============================================================

-- Package specification
CREATE OR REPLACE PACKAGE pkg_case_management AS

    -- Register a new case
    PROCEDURE register_case(
        p_case_number IN  tbl_cases.case_number%TYPE,
        p_case_type   IN  tbl_cases.case_type%TYPE,
        p_filing_date IN  tbl_cases.filing_date%TYPE,
        p_court_id    IN  tbl_cases.court_id%TYPE,
        p_act_name    IN  tbl_cases.act_name%TYPE,
        p_section     IN  tbl_cases.section_number%TYPE,
        p_description IN  tbl_cases.description%TYPE,
        p_created_by  IN  tbl_cases.created_by%TYPE,
        p_message     OUT VARCHAR2
    );

    -- Assign a judge to a case
    PROCEDURE assign_judge(
        p_case_id     IN  tbl_cases.case_id%TYPE,
        p_judge_id    IN  tbl_judges.judge_id%TYPE,
        p_assigned_by IN  tbl_users.user_id%TYPE,
        p_message     OUT VARCHAR2
    );

    -- Schedule a hearing
    PROCEDURE schedule_hearing(
        p_case_id      IN  tbl_cases.case_id%TYPE,
        p_hearing_date IN  tbl_hearings.hearing_date%TYPE,
        p_hearing_type IN  tbl_hearings.hearing_type%TYPE,
        p_judge_id     IN  tbl_judges.judge_id%TYPE,
        p_scheduled_by IN  tbl_users.user_id%TYPE,
        p_message      OUT VARCHAR2
    );

    -- Record the final decision
    PROCEDURE record_decision(
        p_case_id       IN  tbl_cases.case_id%TYPE,
        p_judge_id      IN  tbl_judges.judge_id%TYPE,
        p_decision_date IN  tbl_decisions.decision_date%TYPE,
        p_decision_type IN  tbl_decisions.decision_type%TYPE,
        p_summary       IN  tbl_decisions.summary%TYPE,
        p_recorded_by   IN  tbl_users.user_id%TYPE,
        p_message       OUT VARCHAR2
    );

    -- Update case status (enforces lifecycle order)
    PROCEDURE update_status(
        p_case_id    IN  tbl_cases.case_id%TYPE,
        p_new_status IN  tbl_cases.status%TYPE,
        p_updated_by IN  tbl_users.user_id%TYPE,
        p_message    OUT VARCHAR2
    );

    -- Get case summary
    PROCEDURE get_case_summary(
        p_case_id IN tbl_cases.case_id%TYPE
    );

    -- Functions
    FUNCTION days_pending(p_case_id IN tbl_cases.case_id%TYPE)
        RETURN NUMBER;

    FUNCTION judge_pending_count(p_judge_id IN tbl_judges.judge_id%TYPE)
        RETURN NUMBER;

END pkg_case_management;
/


-- Package body
CREATE OR REPLACE PACKAGE BODY pkg_case_management AS

    PROCEDURE register_case(
        p_case_number IN tbl_cases.case_number%TYPE,
        p_case_type   IN tbl_cases.case_type%TYPE,
        p_filing_date IN tbl_cases.filing_date%TYPE,
        p_court_id    IN tbl_cases.court_id%TYPE,
        p_act_name    IN tbl_cases.act_name%TYPE,
        p_section     IN tbl_cases.section_number%TYPE,
        p_description IN tbl_cases.description%TYPE,
        p_created_by  IN tbl_cases.created_by%TYPE,
        p_message     OUT VARCHAR2
    ) AS BEGIN
        pr_register_case(p_case_number, p_case_type, p_filing_date,
            p_court_id, p_act_name, p_section, p_description,
            p_created_by, p_message);
    END;

    PROCEDURE assign_judge(
        p_case_id     IN tbl_cases.case_id%TYPE,
        p_judge_id    IN tbl_judges.judge_id%TYPE,
        p_assigned_by IN tbl_users.user_id%TYPE,
        p_message     OUT VARCHAR2
    ) AS BEGIN
        pr_assign_judge(p_case_id, p_judge_id, p_assigned_by, p_message);
    END;

    PROCEDURE schedule_hearing(
        p_case_id      IN tbl_cases.case_id%TYPE,
        p_hearing_date IN tbl_hearings.hearing_date%TYPE,
        p_hearing_type IN tbl_hearings.hearing_type%TYPE,
        p_judge_id     IN tbl_judges.judge_id%TYPE,
        p_scheduled_by IN tbl_users.user_id%TYPE,
        p_message      OUT VARCHAR2
    ) AS BEGIN
        pr_schedule_hearing(p_case_id, p_hearing_date, p_hearing_type,
            p_judge_id, p_scheduled_by, p_message);
    END;

    PROCEDURE record_decision(
        p_case_id       IN tbl_cases.case_id%TYPE,
        p_judge_id      IN tbl_judges.judge_id%TYPE,
        p_decision_date IN tbl_decisions.decision_date%TYPE,
        p_decision_type IN tbl_decisions.decision_type%TYPE,
        p_summary       IN tbl_decisions.summary%TYPE,
        p_recorded_by   IN tbl_users.user_id%TYPE,
        p_message       OUT VARCHAR2
    ) AS BEGIN
        pr_record_decision(p_case_id, p_judge_id, p_decision_date,
            p_decision_type, p_summary, p_recorded_by, p_message);
    END;

    PROCEDURE update_status(
        p_case_id    IN tbl_cases.case_id%TYPE,
        p_new_status IN tbl_cases.status%TYPE,
        p_updated_by IN tbl_users.user_id%TYPE,
        p_message    OUT VARCHAR2
    ) AS BEGIN
        pr_update_case_status(p_case_id, p_new_status, p_updated_by, p_message);
    END;

    PROCEDURE get_case_summary(p_case_id IN tbl_cases.case_id%TYPE) AS
        v_case    tbl_cases%ROWTYPE;
        v_court   tbl_courts.court_name%TYPE;
        v_judge   tbl_judges.full_name%TYPE;
    BEGIN
        SELECT * INTO v_case FROM tbl_cases WHERE case_id = p_case_id;
        SELECT court_name INTO v_court FROM tbl_courts
         WHERE court_id = v_case.court_id;
        BEGIN
            SELECT full_name INTO v_judge FROM tbl_judges
             WHERE judge_id = v_case.judge_id;
        EXCEPTION WHEN OTHERS THEN v_judge := 'Not assigned';
        END;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('  CASE SUMMARY');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('Case ID     : ' || v_case.case_id);
        DBMS_OUTPUT.PUT_LINE('Case Number : ' || v_case.case_number);
        DBMS_OUTPUT.PUT_LINE('Type        : ' || v_case.case_type);
        DBMS_OUTPUT.PUT_LINE('Court       : ' || v_court);
        DBMS_OUTPUT.PUT_LINE('Judge       : ' || v_judge);
        DBMS_OUTPUT.PUT_LINE('Filed       : ' || TO_CHAR(v_case.filing_date,'DD-MON-YYYY'));
        DBMS_OUTPUT.PUT_LINE('Status      : ' || v_case.status);
        DBMS_OUTPUT.PUT_LINE('Days Pending: ' || NVL(TO_CHAR(days_pending(p_case_id)),'Resolved'));
        DBMS_OUTPUT.PUT_LINE('Act         : ' || NVL(v_case.act_name,'N/A'));
        DBMS_OUTPUT.PUT_LINE('Section     : ' || NVL(v_case.section_number,'N/A'));
        DBMS_OUTPUT.PUT_LINE('========================================');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Case not found: ' || p_case_id);
    END;

    FUNCTION days_pending(p_case_id IN tbl_cases.case_id%TYPE)
        RETURN NUMBER AS BEGIN
        RETURN fn_days_pending(p_case_id);
    END;

    FUNCTION judge_pending_count(p_judge_id IN tbl_judges.judge_id%TYPE)
        RETURN NUMBER AS BEGIN
        RETURN fn_judge_pending_count(p_judge_id);
    END;

END pkg_case_management;
/


-- ============================================================
-- PACKAGE 2: pkg_reports
-- Groups all report procedures
-- ============================================================

CREATE OR REPLACE PACKAGE pkg_reports AS

    -- Q1: Pending cases by court with days waiting
    PROCEDURE pending_cases_report(p_court_id IN NUMBER DEFAULT NULL);

    -- Q2: Resolution time analysis by case type
    PROCEDURE resolution_time_report;

    -- Q3: Judge workload report
    PROCEDURE judge_workload_report;

    -- Q4: Cases by act and section
    PROCEDURE cases_by_act_report(p_act_name IN VARCHAR2);

    -- Q5: Long pending cases alert report (>5 years)
    PROCEDURE long_pending_report(p_years IN NUMBER DEFAULT 5);

END pkg_reports;
/

CREATE OR REPLACE PACKAGE BODY pkg_reports AS

    PROCEDURE pending_cases_report(p_court_id IN NUMBER DEFAULT NULL) AS
        v_count NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('  PENDING CASES REPORT');
        IF p_court_id IS NOT NULL THEN
            DBMS_OUTPUT.PUT_LINE('  Court ID: ' || p_court_id);
        ELSE
            DBMS_OUTPUT.PUT_LINE('  All Courts');
        END IF;
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('Case No',12) || RPAD('Type',12)
            || RPAD('Court',25) || RPAD('Days',8) || 'Status');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',70,'-'));

        FOR r IN (
            SELECT c.case_number, c.case_type,
                   ct.court_name, c.status,
                   TRUNC(SYSDATE - c.filing_date) AS days_pending
              FROM tbl_cases c
              JOIN tbl_courts ct ON ct.court_id = c.court_id
             WHERE c.status NOT IN ('Disposed','Dismissed','Transferred')
               AND (p_court_id IS NULL OR c.court_id = p_court_id)
             ORDER BY days_pending DESC
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.case_number, 12) ||
                RPAD(r.case_type,   12) ||
                RPAD(r.court_name,  25) ||
                RPAD(r.days_pending, 8) ||
                r.status);
            v_count := v_count + 1;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD('-',70,'-'));
        DBMS_OUTPUT.PUT_LINE('Total pending cases: ' || v_count);
        DBMS_OUTPUT.PUT_LINE('========================================');
    END;

    PROCEDURE resolution_time_report AS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('  RESOLUTION TIME BY CASE TYPE');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('Case Type',15)
            || RPAD('Total',8) || RPAD('Resolved',10)
            || RPAD('Pending',9) || 'Avg Days');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',55,'-'));

        FOR r IN (SELECT * FROM vw_case_type_stats ORDER BY avg_days_to_resolve DESC NULLS LAST) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.case_type,       15) ||
                RPAD(r.total_cases,      8) ||
                RPAD(r.resolved,        10) ||
                RPAD(r.pending,          9) ||
                NVL(TO_CHAR(r.avg_days_to_resolve),'N/A'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('========================================');
    END;

    PROCEDURE judge_workload_report AS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('  JUDGE WORKLOAD REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('Judge',20) || RPAD('Court',25)
            || RPAD('Total',8) || RPAD('Pending',9) || 'Resolved');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',70,'-'));

        FOR r IN (SELECT * FROM vw_judge_workload ORDER BY pending_cases DESC) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.judge_name,   20) ||
                RPAD(r.court_name,   25) ||
                RPAD(r.total_cases,   8) ||
                RPAD(r.pending_cases, 9) ||
                r.resolved_cases);
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('========================================');
    END;

    PROCEDURE cases_by_act_report(p_act_name IN VARCHAR2) AS
        v_count NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('  CASES BY ACT: ' || p_act_name);
        DBMS_OUTPUT.PUT_LINE('========================================');

        FOR r IN (
            SELECT c.case_number, c.section_number,
                   c.status, ct.court_name,
                   TRUNC(SYSDATE - c.filing_date) AS days
              FROM tbl_cases c
              JOIN tbl_courts ct ON ct.court_id = c.court_id
             WHERE UPPER(c.act_name) LIKE '%' || UPPER(p_act_name) || '%'
             ORDER BY c.filing_date
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.case_number || ' | Sec: ' || NVL(r.section_number,'N/A') ||
                ' | ' || r.court_name || ' | ' || r.status ||
                ' | Days: ' || r.days);
            v_count := v_count + 1;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total: ' || v_count || ' case(s)');
        DBMS_OUTPUT.PUT_LINE('========================================');
    END;

    PROCEDURE long_pending_report(p_years IN NUMBER DEFAULT 5) AS
        v_count  NUMBER := 0;
        v_cutoff DATE   := SYSDATE - (p_years * 365);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('  CASES PENDING MORE THAN ' || p_years || ' YEARS');
        DBMS_OUTPUT.PUT_LINE('========================================');

        FOR r IN (
            SELECT c.case_id, c.case_number, c.case_type,
                   ct.court_name, c.filing_date,
                   TRUNC(SYSDATE - c.filing_date) AS days_pending,
                   j.full_name AS judge_name
              FROM tbl_cases c
              JOIN tbl_courts ct ON ct.court_id = c.court_id
              LEFT JOIN tbl_judges j ON j.judge_id = c.judge_id
             WHERE c.filing_date < v_cutoff
               AND c.status NOT IN ('Disposed','Dismissed','Transferred')
             ORDER BY c.filing_date
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.case_number || ' | ' || r.case_type ||
                ' | ' || r.court_name ||
                ' | Filed: ' || TO_CHAR(r.filing_date,'DD-MON-YYYY') ||
                ' | Days: ' || r.days_pending ||
                ' | Judge: ' || NVL(r.judge_name,'Unassigned'));

            -- Create alert if not already exists
            DECLARE v_exists NUMBER; BEGIN
                SELECT COUNT(*) INTO v_exists FROM tbl_alerts
                 WHERE case_id = r.case_id AND alert_type = 'LONG_PENDING'
                   AND status = 'Open';
                IF v_exists = 0 THEN
                    INSERT INTO tbl_alerts (
                        alert_id, case_id, alert_type, message, severity, status
                    ) VALUES (
                        seq_alert_id.NEXTVAL, r.case_id, 'LONG_PENDING',
                        'Case pending for ' || r.days_pending || ' days',
                        CASE WHEN r.days_pending > 3650 THEN 'Critical' ELSE 'High' END,
                        'Open'
                    );
                END IF;
            END;

            v_count := v_count + 1;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Total: ' || v_count || ' long-pending case(s)');
        DBMS_OUTPUT.PUT_LINE('========================================');
        COMMIT;
    END;

END pkg_reports;
/


-- ============================================================
-- PACKAGE 3: pkg_ai_assistant
-- Keyword-based search and Q&A over case data
-- ============================================================

CREATE OR REPLACE PACKAGE pkg_ai_assistant AS

    -- Search cases by keyword (act, type, court, status)
    PROCEDURE search_cases(p_keyword IN VARCHAR2);

    -- Answer a natural language style question
    PROCEDURE ask(p_question IN VARCHAR2);

END pkg_ai_assistant;
/

CREATE OR REPLACE PACKAGE BODY pkg_ai_assistant AS

    PROCEDURE search_cases(p_keyword IN VARCHAR2) AS
        v_count  NUMBER := 0;
        v_kw     VARCHAR2(100) := UPPER(TRIM(p_keyword));
    BEGIN
        DBMS_OUTPUT.PUT_LINE('Search results for: "' || p_keyword || '"');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));

        FOR r IN (
            SELECT c.case_number, c.case_type, c.status,
                   ct.court_name, c.act_name, c.section_number,
                   TRUNC(SYSDATE - c.filing_date) AS days
              FROM tbl_cases c
              JOIN tbl_courts ct ON ct.court_id = c.court_id
             WHERE UPPER(c.case_number)    LIKE '%'||v_kw||'%'
                OR UPPER(c.case_type)      LIKE '%'||v_kw||'%'
                OR UPPER(c.act_name)       LIKE '%'||v_kw||'%'
                OR UPPER(c.section_number) LIKE '%'||v_kw||'%'
                OR UPPER(ct.court_name)    LIKE '%'||v_kw||'%'
                OR UPPER(c.status)         LIKE '%'||v_kw||'%'
             ORDER BY c.filing_date DESC
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.case_number || ' | ' || r.case_type ||
                ' | ' || r.court_name || ' | ' || r.status ||
                ' | ' || NVL(r.act_name,'') ||
                CASE WHEN r.days IS NOT NULL
                     THEN ' | ' || r.days || ' days pending'
                     ELSE '' END);
            v_count := v_count + 1;
        END LOOP;

        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No cases found matching "' || p_keyword || '"');
        ELSE
            DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));
            DBMS_OUTPUT.PUT_LINE(v_count || ' result(s) found.');
        END IF;
    END;

    PROCEDURE ask(p_question IN VARCHAR2) AS
        v_q   VARCHAR2(500) := UPPER(TRIM(p_question));
        v_ans VARCHAR2(2000);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('Question: ' || p_question);
        DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));

        -- Pattern matching to route the question
        IF v_q LIKE '%PENDING%' AND v_q LIKE '%JUDGE%' THEN
            -- Which judge has most pending cases?
            DECLARE
                v_judge VARCHAR2(100);
                v_cnt   NUMBER;
            BEGIN
                SELECT full_name, pending_cases INTO v_judge, v_cnt
                  FROM vw_judge_workload
                 WHERE pending_cases = (SELECT MAX(pending_cases) FROM vw_judge_workload)
                   AND ROWNUM = 1;
                v_ans := 'The judge with the most pending cases is '
                       || v_judge || ' with ' || v_cnt || ' pending case(s).';
            END;

        ELSIF v_q LIKE '%LONGEST%' OR (v_q LIKE '%OLDEST%' AND v_q LIKE '%CASE%') THEN
            -- Which case has been pending the longest?
            DECLARE
                v_case VARCHAR2(50);
                v_days NUMBER;
            BEGIN
                SELECT case_number, TRUNC(SYSDATE - filing_date)
                  INTO v_case, v_days
                  FROM tbl_cases
                 WHERE status NOT IN ('Disposed','Dismissed','Transferred')
                   AND filing_date = (
                       SELECT MIN(filing_date) FROM tbl_cases
                        WHERE status NOT IN ('Disposed','Dismissed','Transferred'))
                   AND ROWNUM = 1;
                v_ans := 'The longest pending case is ' || v_case
                       || ' with ' || v_days || ' days pending.';
            END;

        ELSIF v_q LIKE '%HOW MANY%' AND v_q LIKE '%CRIMINAL%' THEN
            DECLARE v_cnt NUMBER; BEGIN
                SELECT COUNT(*) INTO v_cnt FROM tbl_cases
                 WHERE case_type = 'Criminal'
                   AND status NOT IN ('Disposed','Dismissed','Transferred');
                v_ans := 'There are currently ' || v_cnt || ' pending criminal cases.';
            END;

        ELSIF v_q LIKE '%TOTAL%' AND v_q LIKE '%CASE%' THEN
            DECLARE v_cnt NUMBER; BEGIN
                SELECT COUNT(*) INTO v_cnt FROM tbl_cases;
                v_ans := 'The system has a total of ' || v_cnt || ' case(s).';
            END;

        ELSIF v_q LIKE '%RESOLVED%' OR v_q LIKE '%DISPOSED%' THEN
            DECLARE v_cnt NUMBER; BEGIN
                SELECT COUNT(*) INTO v_cnt FROM tbl_cases
                 WHERE status IN ('Disposed','Dismissed','Transferred');
                v_ans := 'A total of ' || v_cnt || ' case(s) have been resolved (disposed/dismissed/transferred).';
            END;

        ELSE
            v_ans := 'I could not understand that question. Try asking about: '
                  || 'pending cases, judge workload, criminal cases, '
                  || 'total cases, or resolved cases.';
        END IF;

        DBMS_OUTPUT.PUT_LINE(v_ans);
        DBMS_OUTPUT.PUT_LINE(RPAD('-',60,'-'));
    END;

END pkg_ai_assistant;
/


-- ============================================================
-- Test packages
-- ============================================================
PROMPT === pkg_case_management: get_case_summary ===
BEGIN pkg_case_management.get_case_summary(1); END;
/

PROMPT === pkg_reports: judge_workload_report ===
BEGIN pkg_reports.judge_workload_report; END;
/

PROMPT === pkg_reports: resolution_time_report ===
BEGIN pkg_reports.resolution_time_report; END;
/

PROMPT === pkg_reports: long_pending_report ===
BEGIN pkg_reports.long_pending_report(1); END;
/

PROMPT === pkg_ai_assistant: search_cases ===
BEGIN pkg_ai_assistant.search_cases('Criminal'); END;
/

PROMPT === pkg_ai_assistant: ask ===
BEGIN pkg_ai_assistant.ask('How many criminal cases are pending?'); END;
/
BEGIN pkg_ai_assistant.ask('Which judge has the most pending cases?'); END;
/
BEGIN pkg_ai_assistant.ask('What is the total number of cases?'); END;
/
