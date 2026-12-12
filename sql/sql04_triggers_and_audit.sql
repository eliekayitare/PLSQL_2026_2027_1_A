--------------------------------------------------------------------------------
-- Script: 04_triggers_and_audit.sql
-- System: Health Pulse Rwanda (Malaria & Vector-Borne Outbreak Early Warning)
-- Purpose: Automatic triggers for ACT stock updates & low-stock reorder alerts,
--          surveillance threshold watch/warning alerts, alert closure &
--          response enforcement, and SYSTEM_AUDIT_LOG history tracking.
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

-- 1. ACT STOCK TRANSACTION TRIGGER: Update facility stock & raise reorder alert
CREATE OR REPLACE TRIGGER trg_act_stock_txn_after_ins
AFTER INSERT ON act_stock_transactions
FOR EACH ROW
DECLARE
    v_new_stock NUMBER;
    v_min_stock NUMBER;
    v_open_cnt  NUMBER;
BEGIN
    IF :NEW.txn_type = 'RECEIPT' THEN
        UPDATE health_facilities
        SET act_stock_on_hand = act_stock_on_hand + :NEW.quantity
        WHERE facility_id = :NEW.facility_id
        RETURNING act_stock_on_hand, act_min_safety_stock INTO v_new_stock, v_min_stock;
    ELSIF :NEW.txn_type = 'DISBURSEMENT' THEN
        UPDATE health_facilities
        SET act_stock_on_hand = act_stock_on_hand - :NEW.quantity
        WHERE facility_id = :NEW.facility_id
        RETURNING act_stock_on_hand, act_min_safety_stock INTO v_new_stock, v_min_stock;

        IF v_new_stock <= v_min_stock THEN
            SELECT COUNT(*)
            INTO v_open_cnt
            FROM outbreak_alerts
            WHERE facility_id = :NEW.facility_id
              AND alert_type = 'LOW_STOCK_REORDER'
              AND alert_status IN ('OPEN', 'ACKNOWLEDGED');

            IF v_open_cnt = 0 THEN
                INSERT INTO outbreak_alerts (
                    district_id, facility_id, alert_type, alert_status, alert_details
                ) VALUES (
                    :NEW.district_id,
                    :NEW.facility_id,
                    'LOW_STOCK_REORDER',
                    'OPEN',
                    'ACT stock fell to ' || v_new_stock || ' (safety threshold: ' || v_min_stock || ').'
                );
            END IF;
        END IF;
    END IF;

    INSERT INTO system_audit_log (
        actor_user_id, actor_role, action_code, table_name, record_key, old_value, new_value
    ) VALUES (
        :NEW.recorded_by,
        NULL,
        'ACT_' || :NEW.txn_type,
        'ACT_STOCK_TRANSACTIONS',
        'TXN_ID=' || :NEW.txn_id || ',FAC_ID=' || :NEW.facility_id,
        NULL,
        'TYPE=' || :NEW.txn_type || ',QTY=' || :NEW.quantity || ',NEW_STOCK=' || v_new_stock
    );
END;
/

-- 2. WEEKLY SURVEILLANCE COMPOUND TRIGGER: Evaluate baseline percentiles & audit
--    (Uses COMPOUND TRIGGER so querying WEEKLY_SURVEILLANCE never triggers ORA-04091)
CREATE OR REPLACE TRIGGER trg_weekly_surv_compound
FOR INSERT ON weekly_surveillance
COMPOUND TRIGGER

    TYPE t_surv_rec IS RECORD (
        report_id       weekly_surveillance.report_id%TYPE,
        facility_id     weekly_surveillance.facility_id%TYPE,
        district_id     weekly_surveillance.district_id%TYPE,
        epi_year        weekly_surveillance.epi_year%TYPE,
        epi_week        weekly_surveillance.epi_week%TYPE,
        suspected_cases weekly_surveillance.suspected_cases%TYPE,
        confirmed_cases weekly_surveillance.confirmed_cases%TYPE,
        submitted_by    weekly_surveillance.submitted_by%TYPE
    );
    TYPE t_surv_tab IS TABLE OF t_surv_rec INDEX BY PLS_INTEGER;
    g_rows t_surv_tab;

    AFTER EACH ROW IS
        v_idx PLS_INTEGER := g_rows.COUNT + 1;
    BEGIN
        g_rows(v_idx).report_id       := :NEW.report_id;
        g_rows(v_idx).facility_id     := :NEW.facility_id;
        g_rows(v_idx).district_id     := :NEW.district_id;
        g_rows(v_idx).epi_year        := :NEW.epi_year;
        g_rows(v_idx).epi_week        := :NEW.epi_week;
        g_rows(v_idx).suspected_cases := :NEW.suspected_cases;
        g_rows(v_idx).confirmed_cases := :NEW.confirmed_cases;
        g_rows(v_idx).submitted_by    := :NEW.submitted_by;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_watch_pct NUMBER(5,2);
        v_warn_pct  NUMBER(5,2);
        v_p85       NUMBER;
        v_p95       NUMBER;
        v_alert_tp  VARCHAR2(30);
    BEGIN
        FOR i IN 1 .. g_rows.COUNT LOOP
            v_watch_pct := 85;
            v_warn_pct  := 95;
            v_alert_tp  := NULL;

            BEGIN
                SELECT watch_percentile, warning_percentile
                INTO v_watch_pct, v_warn_pct
                FROM alert_thresholds
                WHERE district_id = g_rows(i).district_id;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    NULL;
            END;

            SELECT PERCENTILE_CONT(v_watch_pct / 100) WITHIN GROUP (ORDER BY confirmed_cases),
                   PERCENTILE_CONT(v_warn_pct  / 100) WITHIN GROUP (ORDER BY confirmed_cases)
            INTO v_p85, v_p95
            FROM weekly_surveillance
            WHERE district_id = g_rows(i).district_id;

            IF v_p95 IS NOT NULL AND g_rows(i).confirmed_cases >= v_p95 AND g_rows(i).confirmed_cases > 0 THEN
                v_alert_tp := 'OUTBREAK_WARNING';
            ELSIF v_p85 IS NOT NULL AND g_rows(i).confirmed_cases >= v_p85 AND g_rows(i).confirmed_cases > 0 THEN
                v_alert_tp := 'WATCH';
            END IF;

            IF v_alert_tp IS NOT NULL THEN
                INSERT INTO outbreak_alerts (
                    district_id, facility_id, alert_type, alert_status, alert_details
                ) VALUES (
                    g_rows(i).district_id,
                    g_rows(i).facility_id,
                    v_alert_tp,
                    'OPEN',
                    'Confirmed cases=' || g_rows(i).confirmed_cases ||
                    ' (P' || v_watch_pct || '=' || ROUND(NVL(v_p85, 0), 1) ||
                    ', P' || v_warn_pct  || '=' || ROUND(NVL(v_p95, 0), 1) ||
                    ') for ' || g_rows(i).epi_year || '-W' || g_rows(i).epi_week
                );
            END IF;

            INSERT INTO system_audit_log (
                actor_user_id, actor_role, action_code, table_name, record_key, old_value, new_value
            ) VALUES (
                g_rows(i).submitted_by,
                NULL,
                'SURVEILLANCE_INSERT',
                'WEEKLY_SURVEILLANCE',
                'REPORT_ID=' || g_rows(i).report_id || ',FAC_ID=' || g_rows(i).facility_id,
                NULL,
                'YEAR=' || g_rows(i).epi_year || ',WEEK=' || g_rows(i).epi_week ||
                ',SUSP=' || g_rows(i).suspected_cases || ',CONF=' || g_rows(i).confirmed_cases ||
                ',ALERT=' || NVL(v_alert_tp, 'NONE')
            );
        END LOOP;
    END AFTER STATEMENT;

END trg_weekly_surv_compound;
/

-- 3. VECTOR CONTROL TRIGGER: Audit coverage updates using PL/SQL variables (no UPDATING inside SQL)
CREATE OR REPLACE TRIGGER trg_vector_ctrl_after_iud
AFTER INSERT OR UPDATE ON vector_control_coverage
FOR EACH ROW
DECLARE
    v_action  VARCHAR2(50);
    v_old_val VARCHAR2(500);
    v_new_val VARCHAR2(500);
BEGIN
    IF INSERTING THEN
        v_action  := 'VECTOR_CTRL_INSERT';
        v_old_val := NULL;
    ELSE
        v_action  := 'VECTOR_CTRL_UPDATE';
        v_old_val := 'CYCLE=' || :OLD.campaign_cycle ||
                     ',NET=' || :OLD.net_coverage_pct ||
                     ',IRS=' || :OLD.irs_coverage_pct;
    END IF;

    v_new_val := 'CYCLE=' || :NEW.campaign_cycle ||
                 ',NET=' || :NEW.net_coverage_pct ||
                 ',IRS=' || :NEW.irs_coverage_pct;

    INSERT INTO system_audit_log (
        actor_user_id, actor_role, action_code, table_name, record_key, old_value, new_value
    ) VALUES (
        :NEW.updated_by,
        NULL,
        v_action,
        'VECTOR_CONTROL_COVERAGE',
        'VC_ID=' || :NEW.vc_id || ',DIST_ID=' || :NEW.district_id,
        v_old_val,
        v_new_val
    );
END;
/

-- 4. OUTBREAK ALERT TRIGGER: Enforce acknowledgment + response before closing & audit state changes
CREATE OR REPLACE TRIGGER trg_outbreak_alert_before_upd
BEFORE UPDATE ON outbreak_alerts
FOR EACH ROW
BEGIN
    IF :NEW.alert_status = 'CLOSED' AND :OLD.alert_status <> 'CLOSED' THEN
        IF :NEW.acknowledged_by IS NULL AND :OLD.acknowledged_by IS NULL THEN
            RAISE_APPLICATION_ERROR(-20109, 'Trigger guard: Alert must be acknowledged before closing.');
        END IF;
        IF TRIM(:NEW.field_response_action) IS NULL AND TRIM(:OLD.field_response_action) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20109, 'Trigger guard: Field response action is required to close an alert.');
        END IF;
        IF :NEW.closed_at IS NULL THEN
            :NEW.closed_at := SYSDATE;
        END IF;
    END IF;

    INSERT INTO system_audit_log (
        actor_user_id, actor_role, action_code, table_name, record_key, old_value, new_value
    ) VALUES (
        NVL(:NEW.acknowledged_by, :OLD.acknowledged_by),
        NULL,
        'ALERT_STATUS_CHANGE',
        'OUTBREAK_ALERTS',
        'ALERT_ID=' || :NEW.alert_id || ',DIST_ID=' || :NEW.district_id,
        'STATUS=' || :OLD.alert_status || ',RESP=' || NVL(:OLD.field_response_action, 'NONE'),
        'STATUS=' || :NEW.alert_status || ',RESP=' || NVL(:NEW.field_response_action, 'NONE')
    );
END;
/