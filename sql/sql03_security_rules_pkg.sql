--------------------------------------------------------------------------------
-- Script: 03_security_rules_pkg.sql
-- System: Health Pulse Rwanda (Malaria & Vector-Borne Outbreak Early Warning)
-- Purpose: Active user & role enforcement, DHO district scoping, custom
--          exceptions, and operational business rule procedures/functions.
-- Author: Atuheire Jean Fiacre | ID: 27391
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE security_rules_pkg AS
    -- Custom business & security exceptions
    e_inactive_user       EXCEPTION;
    e_invalid_user        EXCEPTION;
    e_unauthorized_role   EXCEPTION;
    e_district_mismatch   EXCEPTION;
    e_invalid_cases       EXCEPTION;
    e_future_date         EXCEPTION;
    e_insufficient_stock  EXCEPTION;
    e_invalid_coverage    EXCEPTION;
    e_missing_response    EXCEPTION;

    PRAGMA EXCEPTION_INIT(e_inactive_user,      -20101);
    PRAGMA EXCEPTION_INIT(e_invalid_user,       -20102);
    PRAGMA EXCEPTION_INIT(e_unauthorized_role,  -20103);
    PRAGMA EXCEPTION_INIT(e_district_mismatch,  -20104);
    PRAGMA EXCEPTION_INIT(e_invalid_cases,      -20105);
    PRAGMA EXCEPTION_INIT(e_future_date,        -20106);
    PRAGMA EXCEPTION_INIT(e_insufficient_stock, -20107);
    PRAGMA EXCEPTION_INIT(e_invalid_coverage,   -20108);
    PRAGMA EXCEPTION_INIT(e_missing_response,   -20109);

    -- Active user & role/district guard
    PROCEDURE assert_active_user (
        p_user_id          IN  NUMBER,
        p_allowed_roles    IN  VARCHAR2 DEFAULT NULL,
        p_target_district  IN  NUMBER   DEFAULT NULL,
        o_role_code        OUT VARCHAR2,
        o_assigned_dist_id OUT NUMBER
    );

    -- Surveillance submission with case validity, no future date & threshold check
    PROCEDURE record_weekly_surveillance (
        p_actor_user_id   IN NUMBER,
        p_facility_id     IN NUMBER,
        p_epi_year        IN NUMBER,
        p_epi_week        IN NUMBER,
        p_report_date     IN DATE,
        p_suspected_cases IN NUMBER,
        p_confirmed_cases IN NUMBER,
        p_positivity_rate IN NUMBER DEFAULT NULL
    );

    -- ACT medicine stock movement with over-disbursement guard
    PROCEDURE record_act_transaction (
        p_actor_user_id IN NUMBER,
        p_facility_id   IN NUMBER,
        p_txn_type      IN VARCHAR2,
        p_quantity      IN NUMBER,
        p_txn_date      IN DATE DEFAULT TRUNC(SYSDATE),
        p_notes         IN VARCHAR2 DEFAULT NULL
    );

    -- Vector control coverage update (0..100% and non-decreasing in same cycle)
    PROCEDURE upsert_vector_control (
        p_actor_user_id  IN NUMBER,
        p_district_id    IN NUMBER,
        p_campaign_cycle IN VARCHAR2,
        p_net_pct        IN NUMBER,
        p_irs_pct        IN NUMBER
    );

    -- Alert acknowledgment & closure requiring field response action
    PROCEDURE acknowledge_alert (
        p_actor_user_id IN NUMBER,
        p_alert_id      IN NUMBER
    );

    PROCEDURE close_alert (
        p_actor_user_id       IN NUMBER,
        p_alert_id            IN NUMBER,
        p_field_response_note IN VARCHAR2
    );

    -- Compound climate window helper (20..30 C & humidity >= 60% for N consecutive days)
    FUNCTION count_favorable_climate_streak (
        p_district_id IN NUMBER,
        p_as_of_date  IN DATE DEFAULT TRUNC(SYSDATE)
    ) RETURN NUMBER;
END security_rules_pkg;
/

CREATE OR REPLACE PACKAGE BODY security_rules_pkg AS

    PROCEDURE assert_active_user (
        p_user_id          IN  NUMBER,
        p_allowed_roles    IN  VARCHAR2 DEFAULT NULL,
        p_target_district  IN  NUMBER   DEFAULT NULL,
        o_role_code        OUT VARCHAR2,
        o_assigned_dist_id OUT NUMBER
    ) IS
        v_active CHAR(1);
        v_roles  VARCHAR2(300);
    BEGIN
        IF p_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(-20102, 'User ID is required.');
        END IF;

        BEGIN
            SELECT role_code, assigned_district_id, is_active
            INTO o_role_code, o_assigned_dist_id, v_active
            FROM app_users
            WHERE user_id = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20102, 'User ID ' || p_user_id || ' does not exist.');
        END;

        IF NVL(v_active, 'N') <> 'Y' THEN
            RAISE_APPLICATION_ERROR(-20101, 'Account for user ID ' || p_user_id || ' is inactive.');
        END IF;

        IF p_allowed_roles IS NOT NULL THEN
            v_roles := ',' || UPPER(REPLACE(p_allowed_roles, ' ', '')) || ',';
            IF INSTR(v_roles, ',' || UPPER(o_role_code) || ',') = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20103,
                    'Role ' || o_role_code || ' is not authorized for this action.'
                );
            END IF;
        END IF;

        IF o_role_code = 'DHO' AND p_target_district IS NOT NULL THEN
            IF o_assigned_dist_id IS NULL OR o_assigned_dist_id <> p_target_district THEN
                RAISE_APPLICATION_ERROR(
                    -20104,
                    'DHO is restricted to assigned district ID ' || NVL(TO_CHAR(o_assigned_dist_id), 'NONE') || '.'
                );
            END IF;
        END IF;
    END assert_active_user;

    PROCEDURE record_weekly_surveillance (
        p_actor_user_id   IN NUMBER,
        p_facility_id     IN NUMBER,
        p_epi_year        IN NUMBER,
        p_epi_week        IN NUMBER,
        p_report_date     IN DATE,
        p_suspected_cases IN NUMBER,
        p_confirmed_cases IN NUMBER,
        p_positivity_rate IN NUMBER DEFAULT NULL
    ) IS
        v_role        VARCHAR2(20);
        v_assigned_d  NUMBER;
        v_district_id NUMBER;
        v_pos_rate    NUMBER(6,2);
        v_streak      NUMBER;
        v_prev_conf   NUMBER;
    BEGIN
        SELECT district_id INTO v_district_id
        FROM health_facilities
        WHERE facility_id = p_facility_id;

        assert_active_user(
            p_user_id         => p_actor_user_id,
            p_allowed_roles   => 'DHO,EPIDEMIOLOGIST,ADMIN',
            p_target_district => v_district_id,
            o_role_code       => v_role,
            o_assigned_dist_id=> v_assigned_d
        );

        IF TRUNC(p_report_date) > TRUNC(SYSDATE) THEN
            RAISE_APPLICATION_ERROR(-20106, 'Surveillance report date cannot be in the future.');
        END IF;

        IF NVL(p_suspected_cases, -1) < 0 OR NVL(p_confirmed_cases, -1) < 0
           OR p_confirmed_cases > p_suspected_cases THEN
            RAISE_APPLICATION_ERROR(
                -20105,
                'Confirmed cases must be >= 0 and cannot exceed suspected cases.'
            );
        END IF;

        IF p_positivity_rate IS NOT NULL THEN
            v_pos_rate := p_positivity_rate;
        ELSIF p_suspected_cases > 0 THEN
            v_pos_rate := ROUND((p_confirmed_cases / p_suspected_cases) * 100, 2);
        ELSE
            v_pos_rate := 0;
        END IF;

        INSERT INTO weekly_surveillance (
            facility_id, district_id, epi_year, epi_week, report_date,
            suspected_cases, confirmed_cases, positivity_rate, submitted_by
        ) VALUES (
            p_facility_id, v_district_id, p_epi_year, p_epi_week, TRUNC(p_report_date),
            p_suspected_cases, p_confirmed_cases, v_pos_rate, p_actor_user_id
        );

        -- Check compound climate + rising case risk over 14 consecutive days
        v_streak := count_favorable_climate_streak(v_district_id, TRUNC(p_report_date));
        BEGIN
            SELECT confirmed_cases
            INTO v_prev_conf
            FROM (
                SELECT confirmed_cases
                FROM weekly_surveillance
                WHERE district_id = v_district_id
                  AND facility_id = p_facility_id
                  AND report_date < TRUNC(p_report_date)
                ORDER BY report_date DESC
            )
            WHERE ROWNUM = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_prev_conf := NULL;
        END;

        IF v_streak >= 14 AND v_prev_conf IS NOT NULL AND p_confirmed_cases > v_prev_conf THEN
            INSERT INTO outbreak_alerts (
                district_id, facility_id, alert_type, alert_status, alert_details
            ) VALUES (
                v_district_id,
                p_facility_id,
                'HIGH_TRANSMISSION_RISK',
                'OPEN',
                '14+ consecutive days of 20-30C & >=60% humidity (' || v_streak ||
                ' days) with rising confirmed cases (' || v_prev_conf || ' -> ' || p_confirmed_cases || ').'
            );
        END IF;
    END record_weekly_surveillance;

    PROCEDURE record_act_transaction (
        p_actor_user_id IN NUMBER,
        p_facility_id   IN NUMBER,
        p_txn_type      IN VARCHAR2,
        p_quantity      IN NUMBER,
        p_txn_date      IN DATE DEFAULT TRUNC(SYSDATE),
        p_notes         IN VARCHAR2 DEFAULT NULL
    ) IS
        v_role        VARCHAR2(20);
        v_assigned_d  NUMBER;
        v_district_id NUMBER;
        v_stock_now   NUMBER;
        v_type        VARCHAR2(15) := UPPER(TRIM(p_txn_type));
    BEGIN
        SELECT district_id, act_stock_on_hand
        INTO v_district_id, v_stock_now
        FROM health_facilities
        WHERE facility_id = p_facility_id;

        assert_active_user(
            p_user_id         => p_actor_user_id,
            p_allowed_roles   => 'DHO,EPIDEMIOLOGIST,ADMIN',
            p_target_district => v_district_id,
            o_role_code       => v_role,
            o_assigned_dist_id=> v_assigned_d
        );

        IF TRUNC(p_txn_date) > TRUNC(SYSDATE) THEN
            RAISE_APPLICATION_ERROR(-20106, 'Transaction date cannot be in the future.');
        END IF;

        IF v_type NOT IN ('RECEIPT', 'DISBURSEMENT') OR NVL(p_quantity, 0) <= 0 THEN
            RAISE_APPLICATION_ERROR(-20107, 'Transaction type must be RECEIPT or DISBURSEMENT with positive quantity.');
        END IF;

        IF v_type = 'DISBURSEMENT' AND p_quantity > v_stock_now THEN
            RAISE_APPLICATION_ERROR(
                -20107,
                'Insufficient ACT stock (' || v_stock_now || ' available) for disbursement of ' || p_quantity || '.'
            );
        END IF;

        INSERT INTO act_stock_transactions (
            facility_id, district_id, txn_type, quantity, txn_date, recorded_by, notes
        ) VALUES (
            p_facility_id, v_district_id, v_type, p_quantity, TRUNC(p_txn_date), p_actor_user_id, p_notes
        );
    END record_act_transaction;

    PROCEDURE upsert_vector_control (
        p_actor_user_id  IN NUMBER,
        p_district_id    IN NUMBER,
        p_campaign_cycle IN VARCHAR2,
        p_net_pct        IN NUMBER,
        p_irs_pct        IN NUMBER
    ) IS
        v_role       VARCHAR2(20);
        v_assigned_d NUMBER;
        v_old_net    NUMBER;
        v_old_irs    NUMBER;
    BEGIN
        assert_active_user(
            p_user_id         => p_actor_user_id,
            p_allowed_roles   => 'DHO,EPIDEMIOLOGIST,ADMIN',
            p_target_district => p_district_id,
            o_role_code       => v_role,
            o_assigned_dist_id=> v_assigned_d
        );

        IF p_net_pct NOT BETWEEN 0 AND 100 OR p_irs_pct NOT BETWEEN 0 AND 100 THEN
            RAISE_APPLICATION_ERROR(-20108, 'Coverage percentages must be between 0 and 100.');
        END IF;

        BEGIN
            SELECT net_coverage_pct, irs_coverage_pct
            INTO v_old_net, v_old_irs
            FROM vector_control_coverage
            WHERE district_id = p_district_id
              AND campaign_cycle = p_campaign_cycle;

            IF p_net_pct < v_old_net OR p_irs_pct < v_old_irs THEN
                RAISE_APPLICATION_ERROR(
                    -20108,
                    'Coverage cannot decrease within the same campaign cycle (' || p_campaign_cycle || ').'
                );
            END IF;

            UPDATE vector_control_coverage
            SET net_coverage_pct = p_net_pct,
                irs_coverage_pct = p_irs_pct,
                updated_by       = p_actor_user_id,
                updated_at       = SYSDATE
            WHERE district_id = p_district_id
              AND campaign_cycle = p_campaign_cycle;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                INSERT INTO vector_control_coverage (
                    district_id, campaign_cycle, net_coverage_pct, irs_coverage_pct, updated_by
                ) VALUES (
                    p_district_id, p_campaign_cycle, p_net_pct, p_irs_pct, p_actor_user_id
                );
        END;
    END upsert_vector_control;

    PROCEDURE acknowledge_alert (
        p_actor_user_id IN NUMBER,
        p_alert_id      IN NUMBER
    ) IS
        v_role        VARCHAR2(20);
        v_assigned_d  NUMBER;
        v_district_id NUMBER;
    BEGIN
        SELECT district_id INTO v_district_id
        FROM outbreak_alerts
        WHERE alert_id = p_alert_id;

        assert_active_user(
            p_user_id         => p_actor_user_id,
            p_allowed_roles   => 'DHO,EPIDEMIOLOGIST,ADMIN',
            p_target_district => v_district_id,
            o_role_code       => v_role,
            o_assigned_dist_id=> v_assigned_d
        );

        UPDATE outbreak_alerts
        SET alert_status    = CASE WHEN alert_status = 'OPEN' THEN 'ACKNOWLEDGED' ELSE alert_status END,
            acknowledged_by = NVL(acknowledged_by, p_actor_user_id),
            acknowledged_at = NVL(acknowledged_at, SYSDATE)
        WHERE alert_id = p_alert_id;
    END acknowledge_alert;

    PROCEDURE close_alert (
        p_actor_user_id       IN NUMBER,
        p_alert_id            IN NUMBER,
        p_field_response_note IN VARCHAR2
    ) IS
        v_role        VARCHAR2(20);
        v_assigned_d  NUMBER;
        v_district_id NUMBER;
        v_ack_by      NUMBER;
    BEGIN
        SELECT district_id, acknowledged_by
        INTO v_district_id, v_ack_by
        FROM outbreak_alerts
        WHERE alert_id = p_alert_id;

        assert_active_user(
            p_user_id         => p_actor_user_id,
            p_allowed_roles   => 'DHO,EPIDEMIOLOGIST,ADMIN',
            p_target_district => v_district_id,
            o_role_code       => v_role,
            o_assigned_dist_id=> v_assigned_d
        );

        IF TRIM(p_field_response_note) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20109, 'A documented field response action is required to close an alert.');
        END IF;

        IF v_ack_by IS NULL THEN
            RAISE_APPLICATION_ERROR(-20109, 'Alert must be acknowledged before it can be closed.');
        END IF;

        UPDATE outbreak_alerts
        SET alert_status          = 'CLOSED',
            field_response_action = TRIM(p_field_response_note),
            closed_at             = SYSDATE
        WHERE alert_id = p_alert_id;
    END close_alert;

    FUNCTION count_favorable_climate_streak (
        p_district_id IN NUMBER,
        p_as_of_date  IN DATE DEFAULT TRUNC(SYSDATE)
    ) RETURN NUMBER IS
        v_streak NUMBER := 0;
        v_prev_dt DATE := NULL;
        v_ok      BOOLEAN;
    BEGIN
        FOR r IN (
            SELECT obs_date, temp_mean_c, humidity_pct
            FROM daily_climate
            WHERE district_id = p_district_id
              AND obs_date <= TRUNC(p_as_of_date)
            ORDER BY obs_date DESC
        ) LOOP
            v_ok := (r.temp_mean_c BETWEEN 20 AND 30) AND (r.humidity_pct >= 60);

            IF v_prev_dt IS NULL THEN
                IF v_ok THEN
                    v_streak := 1;
                    v_prev_dt := r.obs_date;
                ELSE
                    EXIT;
                END IF;
            ELSE
                IF v_ok AND (v_prev_dt - r.obs_date = 1) THEN
                    v_streak := v_streak + 1;
                    v_prev_dt := r.obs_date;
                ELSE
                    EXIT;
                END IF;
            END IF;
        END LOOP;

        RETURN v_streak;
    END count_favorable_climate_streak;

END security_rules_pkg;
/