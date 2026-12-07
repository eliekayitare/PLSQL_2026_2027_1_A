CREATE OR REPLACE PROCEDURE prc_admin_create_forecast_rule (
    p_rule_name           IN VARCHAR2,
    p_comparison_operator IN VARCHAR2,
    p_threshold_value     IN NUMBER,
    p_rule_id             OUT NUMBER,
    p_location_id         IN NUMBER DEFAULT NULL
)
AUTHID DEFINER
IS
    v_user_id  user_accounts.user_id%TYPE;
    v_name     alert_rules.rule_name%TYPE;
    v_operator alert_rules.comparison_operator%TYPE;
    v_count    NUMBER;
BEGIN
    SAVEPOINT create_forecast_rule_start;

    -- Confirm the caller is an active Administrator.
    prc_require_session_role('ADMINISTRATOR');

    SELECT user_id
    INTO v_user_id
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    IF TRIM(p_rule_name) IS NULL OR LENGTH(TRIM(p_rule_name)) > 100 THEN
        RAISE_APPLICATION_ERROR(
            -20120,
            'Enter a rule name of at most 100 characters.'
        );
    END IF;

    IF TRIM(p_comparison_operator) IS NULL
       OR TRIM(p_comparison_operator) NOT IN ('>', '>=', '<', '<=', '=') THEN
        RAISE_APPLICATION_ERROR(
            -20121,
            'Enter a valid comparison operator.'
        );
    END IF;

    IF p_threshold_value IS NULL
       OR p_threshold_value < 0
       OR p_threshold_value > 9999999999.99
       OR p_threshold_value <> ROUND(p_threshold_value, 2) THEN
        RAISE_APPLICATION_ERROR(
            -20122,
            'Enter a nonnegative threshold with at most two decimal places.'
        );
    END IF;

    v_name := TRIM(p_rule_name);
    v_operator := TRIM(p_comparison_operator);

    -- A NULL location means the rule applies to every zone.
    IF p_location_id IS NOT NULL THEN
        SELECT COUNT(*)
        INTO v_count
        FROM taxi_zones
        WHERE location_id = p_location_id;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20123,
                'The requested taxi zone does not exist.'
            );
        END IF;
    END IF;

    p_rule_id := seq_alert_rules.NEXTVAL;

    INSERT INTO alert_rules (
        rule_id,
        rule_name,
        metric_name,
        comparison_operator,
        threshold_value,
        window_minutes,
        location_id,
        is_active
    )
    VALUES (
        p_rule_id,
        v_name,
        'FORECAST_DAILY_PICKUPS',
        v_operator,
        p_threshold_value,
        1440,
        p_location_id,
        'Y'
    );

    INSERT INTO audit_log (
        audit_id,
        user_id,
        db_username,
        action_type,
        table_name,
        record_id,
        new_values
    )
    VALUES (
        seq_audit_log.NEXTVAL,
        v_user_id,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        'ALERT_RULE_CREATED',
        'ALERT_RULES',
        TO_CHAR(p_rule_id),
        TO_CLOB(
            'RULE_NAME=' || v_name ||
            '; METRIC=FORECAST_DAILY_PICKUPS' ||
            '; OPERATOR=' || v_operator ||
            '; THRESHOLD=' || TO_CHAR(p_threshold_value) ||
            '; WINDOW_MINUTES=1440' ||
            '; LOCATION_ID=' || NVL(TO_CHAR(p_location_id), 'ALL')
        )
    );
EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        ROLLBACK TO create_forecast_rule_start;
        RAISE_APPLICATION_ERROR(
            -20124,
            'An alert rule with this name already exists.'
        );
    WHEN OTHERS THEN
        ROLLBACK TO create_forecast_rule_start;
        RAISE;
END prc_admin_create_forecast_rule;
/

SHOW ERRORS PROCEDURE prc_admin_create_forecast_rule