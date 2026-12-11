-- =============================================================================
-- Name         : Cyomoro Ruzigana Kenny
-- ID           : 29323
-- Document     : 05_triggers.sql  —  PL/SQL Triggers
-- Description  : Creates all triggers for the Bus Delay Management System.
--                Six triggers are defined:
--                  TRG_HIGH_DELAY_ALERT    – auto-generate a service alert
--                                           when delay > 30 min (Rule 7)
--                  TRG_FLEET_INSPECTION    – flag bus NEEDS_INSPECTION after
--                                           3+ mechanical delays in 30 days
--                                           (Rule 8)
--                  TRG_AUDIT_DELAY_LOGS    – full audit trail for DELAY_LOGS
--                  TRG_AUDIT_SYSTEM_USERS  – audit trail for user accounts
--                  TRG_VALIDATE_DELAY_LOG  – enforce non-negative delays and
--                                           incident requirement before INSERT
--                  TRG_AUDIT_BUS_STATUS    – audit trail for fleet status changes
--                Run AFTER 04_packages.sql.
-- =============================================================================

SET SERVEROUTPUT ON;

-- =============================================================================
-- TRIGGER 1: TRG_HIGH_DELAY_ALERT
-- Business Rule 7 – delays exceeding 30 minutes automatically generate a
-- commuter warning in SERVICE_ALERTS.
-- Type: AFTER INSERT, row-level
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_HIGH_DELAY_ALERT
AFTER INSERT ON DELAY_LOGS
FOR EACH ROW
WHEN (NEW.min_delay > 30)
DECLARE
    v_route_id  NUMBER;
    v_msg       VARCHAR2(500);
BEGIN
    -- Retrieve the route_id via the trip
    BEGIN
        SELECT t.route_id INTO v_route_id
        FROM   TRIPS t
        WHERE  t.trip_id = :NEW.trip_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN v_route_id := NULL;
    END;

    v_msg := 'HIGH DELAY ALERT: Bus ' || NVL(:NEW.vehicle_no,'unknown') ||
             ' on route is delayed ' || :NEW.min_delay ||
             ' minutes at ' || NVL(:NEW.location,'unknown location') ||
             ' on ' || TO_CHAR(:NEW.delay_date,'YYYY-MM-DD') ||
             ' (' || :NEW.delay_time || ').  ' ||
             'Expected service gap: ' || :NEW.min_gap || ' min.';

    INSERT INTO SERVICE_ALERTS (
        alert_id, delay_id, route_id, alert_type,
        alert_message, alert_date, is_resolved, created_by
    ) VALUES (
        SEQ_SERVICE_ALERTS.NEXTVAL,
        :NEW.delay_id,
        v_route_id,
        'HIGH_DELAY',
        v_msg,
        SYSDATE,
        'NO',
        USER
    );
END TRG_HIGH_DELAY_ALERT;
/

-- =============================================================================
-- TRIGGER 2: TRG_FLEET_INSPECTION
-- Business Rule 8 – buses with 3 or more mechanical delays within 30 days
-- are automatically flagged as NEEDS_INSPECTION.
-- Type: AFTER INSERT, row-level on DELAY_LOGS
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_FLEET_INSPECTION
AFTER INSERT ON DELAY_LOGS
FOR EACH ROW
DECLARE
    v_mech_count NUMBER := 0;
    v_is_mech    VARCHAR2(3);
BEGIN
    -- Check if this incident is mechanical
    BEGIN
        SELECT it.is_mechanical INTO v_is_mech
        FROM   INCIDENT_TYPES it
        WHERE  it.incident_type_id = :NEW.incident_type_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN v_is_mech := 'NO';
    END;

    IF v_is_mech = 'YES' AND :NEW.vehicle_no IS NOT NULL THEN
        -- Count mechanical delays for this vehicle in the last 30 days
        SELECT COUNT(*)
        INTO   v_mech_count
        FROM   DELAY_LOGS dl
        JOIN   INCIDENT_TYPES it ON dl.incident_type_id = it.incident_type_id
        WHERE  dl.vehicle_no = :NEW.vehicle_no
          AND  it.is_mechanical = 'YES'
          AND  dl.delay_date  >= SYSDATE - 30;

        -- Include the row being inserted
        v_mech_count := v_mech_count + 1;

        IF v_mech_count >= 3 THEN
            UPDATE BUSES
            SET    fleet_status    = 'NEEDS_INSPECTION',
                   last_service_dt = SYSDATE
            WHERE  vehicle_no = :NEW.vehicle_no
              AND  fleet_status NOT IN ('UNDER_MAINTENANCE','RETIRED');

            IF SQL%ROWCOUNT > 0 THEN
                -- Log the status change as an audit entry
                INSERT INTO AUDIT_LOG (
                    audit_id, table_name, operation,
                    changed_by, change_date, old_values, new_values
                ) VALUES (
                    SEQ_AUDIT_LOG.NEXTVAL,
                    'BUSES', 'UPDATE',
                    USER, SYSDATE,
                    'fleet_status=ACTIVE',
                    'fleet_status=NEEDS_INSPECTION (3+ mech delays in 30 days) for vehicle '
                     || :NEW.vehicle_no
                );
            END IF;
        END IF;
    END IF;
END TRG_FLEET_INSPECTION;
/

-- =============================================================================
-- TRIGGER 3: TRG_AUDIT_DELAY_LOGS
-- Records who inserted, updated, or deleted a delay record, what changed,
-- and when.  Implements the History requirement.
-- Type: AFTER INSERT OR UPDATE OR DELETE, row-level
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_AUDIT_DELAY_LOGS
AFTER INSERT OR UPDATE OR DELETE ON DELAY_LOGS
FOR EACH ROW
DECLARE
    v_operation  VARCHAR2(10);
    v_old_values VARCHAR2(2000);
    v_new_values VARCHAR2(2000);
    v_record_id  NUMBER;
BEGIN
    IF INSERTING THEN
        v_operation  := 'INSERT';
        v_record_id  := :NEW.delay_id;
        v_old_values := NULL;
        v_new_values := 'delay_id='       || :NEW.delay_id      ||
                        ', trip_id='      || :NEW.trip_id        ||
                        ', delay_date='   || TO_CHAR(:NEW.delay_date,'YYYY-MM-DD') ||
                        ', location='     || NVL(:NEW.location,'NULL') ||
                        ', min_delay='    || :NEW.min_delay      ||
                        ', min_gap='      || :NEW.min_gap        ||
                        ', vehicle_no='   || NVL(:NEW.vehicle_no,'NULL');

    ELSIF UPDATING THEN
        v_operation  := 'UPDATE';
        v_record_id  := :NEW.delay_id;
        v_old_values := 'min_delay='   || :OLD.min_delay  ||
                        ', min_gap='   || :OLD.min_gap    ||
                        ', location='  || NVL(:OLD.location,'NULL');
        v_new_values := 'min_delay='   || :NEW.min_delay  ||
                        ', min_gap='   || :NEW.min_gap    ||
                        ', location='  || NVL(:NEW.location,'NULL');

    ELSIF DELETING THEN
        v_operation  := 'DELETE';
        v_record_id  := :OLD.delay_id;
        v_old_values := 'delay_id='    || :OLD.delay_id  ||
                        ', min_delay=' || :OLD.min_delay  ||
                        ', vehicle_no='|| NVL(:OLD.vehicle_no,'NULL');
        v_new_values := NULL;
    END IF;

    INSERT INTO AUDIT_LOG (
        audit_id, table_name, operation, record_id,
        changed_by, change_date, old_values, new_values
    ) VALUES (
        SEQ_AUDIT_LOG.NEXTVAL,
        'DELAY_LOGS', v_operation, v_record_id,
        USER, SYSDATE, v_old_values, v_new_values
    );
END TRG_AUDIT_DELAY_LOGS;
/

-- =============================================================================
-- TRIGGER 4: TRG_AUDIT_SYSTEM_USERS
-- Audit trail for every change to user accounts (activation, deactivation,
-- role changes).  History requirement.
-- Type: AFTER INSERT OR UPDATE OR DELETE, row-level
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_AUDIT_SYSTEM_USERS
AFTER INSERT OR UPDATE OR DELETE ON SYSTEM_USERS
FOR EACH ROW
DECLARE
    v_operation  VARCHAR2(10);
    v_old_values VARCHAR2(2000);
    v_new_values VARCHAR2(2000);
    v_record_id  NUMBER;
BEGIN
    IF INSERTING THEN
        v_operation  := 'INSERT';
        v_record_id  := :NEW.user_id;
        v_old_values := NULL;
        v_new_values := 'username='    || :NEW.username    ||
                        ', role='      || :NEW.user_role   ||
                        ', status='    || :NEW.account_status;

    ELSIF UPDATING THEN
        v_operation  := 'UPDATE';
        v_record_id  := :NEW.user_id;
        v_old_values := 'role='        || :OLD.user_role   ||
                        ', status='    || :OLD.account_status;
        v_new_values := 'role='        || :NEW.user_role   ||
                        ', status='    || :NEW.account_status;

    ELSIF DELETING THEN
        v_operation  := 'DELETE';
        v_record_id  := :OLD.user_id;
        v_old_values := 'username='    || :OLD.username    ||
                        ', role='      || :OLD.user_role;
        v_new_values := NULL;
    END IF;

    INSERT INTO AUDIT_LOG (
        audit_id, table_name, operation, record_id,
        changed_by, change_date, old_values, new_values
    ) VALUES (
        SEQ_AUDIT_LOG.NEXTVAL,
        'SYSTEM_USERS', v_operation, v_record_id,
        USER, SYSDATE, v_old_values, v_new_values
    );
END TRG_AUDIT_SYSTEM_USERS;
/

-- =============================================================================
-- TRIGGER 5: TRG_VALIDATE_DELAY_LOG
-- BEFORE INSERT – enforces Business Rule 3 (non-negative) and Rule 6
-- (incident classification required for delays > 15 min) at the database level
-- so that the constraint cannot be bypassed even by direct SQL inserts.
-- Type: BEFORE INSERT, row-level
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_VALIDATE_DELAY_LOG
BEFORE INSERT ON DELAY_LOGS
FOR EACH ROW
DECLARE
    v_is_valid_incident NUMBER := 0;
BEGIN
    -- Business Rule 3: non-negative durations
    IF :NEW.min_delay < 0 THEN
        RAISE_APPLICATION_ERROR(-20003,
            'TRG_VALIDATE: Business Rule 3 — min_delay cannot be negative (' ||
            :NEW.min_delay || ').');
    END IF;

    IF :NEW.min_gap < 0 THEN
        RAISE_APPLICATION_ERROR(-20003,
            'TRG_VALIDATE: Business Rule 3 — min_gap cannot be negative (' ||
            :NEW.min_gap || ').');
    END IF;

    -- Business Rule 6: incident type required when delay > 15 min
    IF :NEW.min_delay > 15 AND :NEW.incident_type_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20006,
            'TRG_VALIDATE: Business Rule 6 — a delay of ' || :NEW.min_delay ||
            ' minutes requires a valid incident_type_id (delay > 15 min).');
    END IF;
END TRG_VALIDATE_DELAY_LOG;
/

-- =============================================================================
-- TRIGGER 6: TRG_AUDIT_BUS_STATUS
-- Logs every fleet status change on the BUSES table.
-- Type: AFTER UPDATE OF fleet_status, row-level
-- =============================================================================
CREATE OR REPLACE TRIGGER TRG_AUDIT_BUS_STATUS
AFTER UPDATE OF fleet_status ON BUSES
FOR EACH ROW
WHEN (NEW.fleet_status != OLD.fleet_status)
BEGIN
    INSERT INTO AUDIT_LOG (
        audit_id, table_name, operation, record_id,
        changed_by, change_date, old_values, new_values
    ) VALUES (
        SEQ_AUDIT_LOG.NEXTVAL,
        'BUSES', 'UPDATE', :NEW.bus_id,
        USER, SYSDATE,
        'fleet_status=' || :OLD.fleet_status || ' vehicle=' || :OLD.vehicle_no,
        'fleet_status=' || :NEW.fleet_status || ' vehicle=' || :NEW.vehicle_no
    );
END TRG_AUDIT_BUS_STATUS;
/

-- =============================================================================
-- CONFIRMATION
-- =============================================================================
SELECT trigger_name,
       trigger_type,
       triggering_event,
       table_name,
       status
FROM   user_triggers
WHERE  trigger_name IN (
    'TRG_HIGH_DELAY_ALERT',
    'TRG_FLEET_INSPECTION',
    'TRG_AUDIT_DELAY_LOGS',
    'TRG_AUDIT_SYSTEM_USERS',
    'TRG_VALIDATE_DELAY_LOG',
    'TRG_AUDIT_BUS_STATUS'
)
ORDER  BY trigger_name;

