-- 10_app_interface.sql
CREATE OR REPLACE PACKAGE rain_watch_app AS
    PROCEDURE login(p_user_id IN NUMBER);
    PROCEDURE submit_incident(p_district_id IN NUMBER, p_severity IN NUMBER, p_households IN NUMBER);
    PROCEDURE view_my_alerts;
    PROCEDURE approve_alert(p_alert_id IN NUMBER);
END rain_watch_app;
/

CREATE OR REPLACE PACKAGE BODY rain_watch_app AS
    -- Session variable to hold the logged-in user
    g_current_user_id NUMBER := NULL;

    PROCEDURE login(p_user_id IN NUMBER) IS
        v_username VARCHAR2(50);
        v_role VARCHAR2(50);
    BEGIN
        SELECT u.username, r.role_name INTO v_username, v_role
        FROM users u JOIN roles r ON u.role_id = r.role_id
        WHERE u.user_id = p_user_id;
        
        g_current_user_id := p_user_id;
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('LOGIN SUCCESSFUL');
        DBMS_OUTPUT.PUT_LINE('User: ' || v_username || ' | Role: ' || v_role);
        DBMS_OUTPUT.PUT_LINE('========================================');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('ERROR: User ID ' || p_user_id || ' not found.');
    END login;

    PROCEDURE submit_incident(p_district_id IN NUMBER, p_severity IN NUMBER, p_households IN NUMBER) IS
    BEGIN
        IF g_current_user_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('ERROR: You must login first.');
            RETURN;
        END IF;
        
        -- Call the rules package we built earlier
        rain_watch_rules.record_flood_incident(
            p_user_id => g_current_user_id,
            p_district_id => p_district_id,
            p_incident_date => TRUNC(SYSDATE),
            p_location => 'Reported via App Interface',
            p_severity => p_severity,
            p_households => p_households
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('APP ERROR: ' || SQLERRM);
    END submit_incident;

    PROCEDURE view_my_alerts IS
    BEGIN
        IF g_current_user_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('ERROR: You must login first.');
            RETURN;
        END IF;
        
        DBMS_OUTPUT.PUT_LINE('--- Your Alerts ---');
        FOR r IN (SELECT alert_level, reason, alert_date FROM alerts WHERE is_acknowledged = 'N') LOOP
            DBMS_OUTPUT.PUT_LINE(r.alert_date || ' | ' || r.alert_level || ' | ' || r.reason);
        END LOOP;
    END view_my_alerts;

    PROCEDURE approve_alert(p_alert_id IN NUMBER) IS
    BEGIN
        IF g_current_user_id IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('ERROR: You must login first.');
            RETURN;
        END IF;
        
        rain_watch_rules.acknowledge_alert(
            p_user_id => g_current_user_id,
            p_alert_id => p_alert_id
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('APP ERROR: ' || SQLERRM);
    END approve_alert;

END rain_watch_app;
/