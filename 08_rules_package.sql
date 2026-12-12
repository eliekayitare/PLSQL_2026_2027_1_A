CREATE OR REPLACE PACKAGE rain_watch_rules AS
    -- Procedures
    PROCEDURE check_active_user(p_user_id IN NUMBER);
    
    PROCEDURE record_flood_incident(
        p_user_id       IN NUMBER, 
        p_district_id   IN NUMBER, 
        p_incident_date IN DATE, 
        p_location      IN VARCHAR2, 
        p_severity      IN NUMBER, 
        p_households    IN NUMBER
    );
    
    PROCEDURE acknowledge_alert(
        p_user_id  IN NUMBER, 
        p_alert_id IN NUMBER
    );
    
    PROCEDURE update_restoration(
        p_user_id     IN NUMBER,
        p_district_id IN NUMBER,
        p_area_name   IN VARCHAR2,
        p_progress    IN NUMBER
    );
END rain_watch_rules;
/

CREATE OR REPLACE PACKAGE BODY rain_watch_rules AS

    -- 1. Check if user is active (Rule 8)
    PROCEDURE check_active_user(p_user_id IN NUMBER) IS
        v_status CHAR(1);
    BEGIN
        SELECT is_active INTO v_status FROM users WHERE user_id = p_user_id;
        IF v_status = 'N' THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access Denied: User account is inactive.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20001, 'User ID does not exist.');
    END check_active_user;

    -- 2. Record Flood Incident (Rule 5)
    PROCEDURE record_flood_incident(
        p_user_id       IN NUMBER, 
        p_district_id   IN NUMBER, 
        p_incident_date IN DATE, 
        p_location      IN VARCHAR2, 
        p_severity      IN NUMBER, 
        p_households    IN NUMBER
    ) IS
        v_role_id NUMBER;
        v_user_district NUMBER;
    BEGIN
        check_active_user(p_user_id);

        SELECT role_id, district_id INTO v_role_id, v_user_district 
        FROM users WHERE user_id = p_user_id;

        IF v_role_id != 3 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Access Denied: Only Active Officers can record incidents.');
        END IF;

        IF v_user_district != p_district_id THEN
            RAISE_APPLICATION_ERROR(-20002, 'Officer can only record incidents for their assigned district.');
        END IF;

        IF p_incident_date > TRUNC(SYSDATE) THEN
            RAISE_APPLICATION_ERROR(-20004, 'Incident date cannot be in the future.');
        END IF;

        IF p_severity < 1 OR p_severity > 5 THEN
            RAISE_APPLICATION_ERROR(-20005, 'Severity must be between 1 and 5.');
        END IF;

        INSERT INTO flood_incidents (
            district_id, incident_date, location_desc, severity, households_affected, recorded_by
        ) VALUES (
            p_district_id, p_incident_date, p_location, p_severity, p_households, p_user_id
        );

        DBMS_OUTPUT.PUT_LINE('Success: Flood incident recorded for district ' || p_district_id);
    END record_flood_incident;

    -- 3. Acknowledge Alert (Rule 6)
    PROCEDURE acknowledge_alert(
        p_user_id  IN NUMBER, 
        p_alert_id IN NUMBER
    ) IS
        v_role_id NUMBER;
    BEGIN
        check_active_user(p_user_id);

        SELECT role_id INTO v_role_id FROM users WHERE user_id = p_user_id;
        
        IF v_role_id != 3 THEN
            RAISE_APPLICATION_ERROR(-20006, 'Access Denied: Only Officers can acknowledge alerts.');
        END IF;

        UPDATE alerts 
        SET is_acknowledged = 'Y', acknowledged_by = p_user_id, acknowledged_at = SYSTIMESTAMP
        WHERE alert_id = p_alert_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20007, 'Alert ID not found.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Success: Alert ' || p_alert_id || ' acknowledged.');
    END acknowledge_alert;

    -- 4. Update Restoration Progress (Rule 7)
    PROCEDURE update_restoration(
        p_user_id     IN NUMBER,
        p_district_id IN NUMBER,
        p_area_name   IN VARCHAR2,
        p_progress    IN NUMBER
    ) IS
        v_role_id NUMBER;
        v_current_progress NUMBER;
    BEGIN
        check_active_user(p_user_id);

        SELECT role_id INTO v_role_id FROM users WHERE user_id = p_user_id;
        
        IF v_role_id != 2 THEN
            RAISE_APPLICATION_ERROR(-20008, 'Access Denied: Only Analysts can update restoration progress.');
        END IF;

        IF p_progress < 0 OR p_progress > 100 THEN
            RAISE_APPLICATION_ERROR(-20009, 'Progress must be between 0 and 100.');
        END IF;

        BEGIN
            SELECT progress_pct INTO v_current_progress 
            FROM wetland_restoration 
            WHERE district_id = p_district_id AND area_name = p_area_name;
            
            IF p_progress < v_current_progress THEN
                RAISE_APPLICATION_ERROR(-20010, 'Restoration progress cannot decrease.');
            END IF;
            
            UPDATE wetland_restoration 
            SET progress_pct = p_progress, updated_by = p_user_id, updated_at = SYSTIMESTAMP
            WHERE district_id = p_district_id AND area_name = p_area_name;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                INSERT INTO wetland_restoration (district_id, area_name, progress_pct, updated_by)
                VALUES (p_district_id, p_area_name, p_progress, p_user_id);
        END;
        
        DBMS_OUTPUT.PUT_LINE('Success: Restoration progress updated to ' || p_progress || '%');
    END update_restoration;

END rain_watch_rules;
/