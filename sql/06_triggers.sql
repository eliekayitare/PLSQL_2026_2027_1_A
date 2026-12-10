-- =====================================================
-- Script 06: triggers (automatic actions + history)
-- Run as BIKESHARE after script 05. Press F5.
-- A trigger is code that Oracle runs by itself when something happens
-- to a table (INSERT, UPDATE or DELETE).
-- =====================================================


-- ===== PART 1: FOUR AUTOMATIC ACTIONS =====

-- Automatic action 1: when a new trip is inserted, calculate its fare
-- (a value that is calculated from other data, rule R4)
CREATE OR REPLACE TRIGGER trigger_trip_fare
AFTER INSERT ON trips
FOR EACH ROW
DECLARE
    v_base  NUMBER;
    v_rate  NUMBER;
BEGIN
    SELECT p.base_fee, bt.rate_per_minute
    INTO v_base, v_rate
    FROM pass_plans p, bikes b, bike_types bt
    WHERE p.plan_id = :NEW.plan_id
      AND b.bike_id = :NEW.bike_id
      AND bt.bike_type_id = b.bike_type_id;

    INSERT INTO fares (fare_id, trip_id, amount)
    VALUES (seq_fares.NEXTVAL, :NEW.trip_id, fn_fare(v_base, v_rate, :NEW.duration_min));
END;
/

-- Automatic action 2: when a new trip is too long, flag it (rule R5)
CREATE OR REPLACE TRIGGER trigger_trip_long_flag
AFTER INSERT ON trips
FOR EACH ROW
BEGIN
    IF :NEW.duration_min > fn_long_trip_limit THEN
        INSERT INTO trip_flags (flag_id, trip_id, flag_type)
        VALUES (seq_trip_flags.NEXTVAL, :NEW.trip_id, 'LONG_TRIP');
    END IF;
END;
/

-- Automatic action 3: block a dispute if the user is inactive or not a rider
CREATE OR REPLACE TRIGGER trigger_dispute_guard
BEFORE INSERT ON fare_disputes
FOR EACH ROW
DECLARE
    v_status  VARCHAR2(10);
    v_role    VARCHAR2(30);
BEGIN
    SELECT u.status, r.role_name
    INTO v_status, v_role
    FROM users u
    JOIN roles r ON r.role_id = u.role_id
    WHERE u.user_id = :NEW.user_id;

    IF v_status <> 'ACTIVE' THEN
        RAISE_APPLICATION_ERROR(-20020, 'Dispute blocked: this account is inactive.');
    END IF;

    IF v_role <> 'RIDER' THEN
        RAISE_APPLICATION_ERROR(-20021, 'Dispute blocked: only riders can file a dispute.');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20022, 'Dispute blocked: the user does not exist.');
END;
/

-- Automatic action 4: update the status of a dispute.
-- It fills decided_at when the dispute is decided, and it blocks
-- any change to a dispute that was already decided.
CREATE OR REPLACE TRIGGER trigger_dispute_status
BEFORE UPDATE ON fare_disputes
FOR EACH ROW
BEGIN
    IF :OLD.status <> 'OPEN' AND :NEW.status <> :OLD.status THEN
        RAISE_APPLICATION_ERROR(-20023, 'A decided dispute cannot be changed again.');
    END IF;

    IF :OLD.status = 'OPEN' AND :NEW.status <> 'OPEN' THEN
        :NEW.decided_at := SYSTIMESTAMP;
    END IF;
END;
/


-- ===== PART 2: HISTORY (AUDIT LOG) =====
-- One small procedure writes a line in AUDIT_LOG: who, what, when.
-- If someone is logged in with pkg_access we use their email,
-- otherwise we use the database user name.

CREATE OR REPLACE PROCEDURE log_change (
    p_table   VARCHAR2,
    p_id      VARCHAR2,
    p_action  VARCHAR2,
    p_old     VARCHAR2,
    p_new     VARCHAR2
) IS
BEGIN
    INSERT INTO audit_log (audit_id, table_name, record_id, action, old_value, new_value, changed_by)
    VALUES (seq_audit.NEXTVAL, p_table, p_id, p_action,
            SUBSTR(p_old, 1, 500), SUBSTR(p_new, 1, 500),
            NVL(pkg_access.current_email, USER));
END;
/

-- Users: every insert, update and delete
CREATE OR REPLACE TRIGGER trigger_audit_users
AFTER INSERT OR UPDATE OR DELETE ON users
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        log_change('USERS', :NEW.user_id, 'INSERT', NULL,
                   'email=' || :NEW.email || ', role_id=' || :NEW.role_id || ', status=' || :NEW.status);
    ELSIF UPDATING THEN
        log_change('USERS', :NEW.user_id, 'UPDATE',
                   'role_id=' || :OLD.role_id || ', status=' || :OLD.status,
                   'role_id=' || :NEW.role_id || ', status=' || :NEW.status);
    ELSE
        log_change('USERS', :OLD.user_id, 'DELETE', 'email=' || :OLD.email, NULL);
    END IF;
END;
/

-- Prices: every change of a pass fee or a bike rate
CREATE OR REPLACE TRIGGER trigger_audit_pass_plans
AFTER UPDATE ON pass_plans
FOR EACH ROW
BEGIN
    log_change('PASS_PLANS', :NEW.plan_id, 'UPDATE',
               'base_fee=' || :OLD.base_fee, 'base_fee=' || :NEW.base_fee);
END;
/

CREATE OR REPLACE TRIGGER trigger_audit_bike_types
AFTER UPDATE ON bike_types
FOR EACH ROW
BEGIN
    log_change('BIKE_TYPES', :NEW.bike_type_id, 'UPDATE',
               'rate_per_minute=' || :OLD.rate_per_minute, 'rate_per_minute=' || :NEW.rate_per_minute);
END;
/

-- Fares: every change of an amount (a new fare is automatic, so we only log changes)
CREATE OR REPLACE TRIGGER trigger_audit_fares
AFTER UPDATE OR DELETE ON fares
FOR EACH ROW
BEGIN
    IF UPDATING THEN
        log_change('FARES', :NEW.fare_id, 'UPDATE',
                   'amount=' || :OLD.amount, 'amount=' || :NEW.amount);
    ELSE
        log_change('FARES', :OLD.fare_id, 'DELETE', 'amount=' || :OLD.amount, NULL);
    END IF;
END;
/

-- Disputes: every insert and every decision
CREATE OR REPLACE TRIGGER trigger_audit_disputes
AFTER INSERT OR UPDATE ON fare_disputes
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        log_change('FARE_DISPUTES', :NEW.dispute_id, 'INSERT', NULL,
                   'trip_id=' || :NEW.trip_id || ', status=' || :NEW.status);
    ELSE
        log_change('FARE_DISPUTES', :NEW.dispute_id, 'UPDATE',
                   'status=' || :OLD.status, 'status=' || :NEW.status);
    END IF;
END;
/

-- Flags: every review (a new flag is automatic)
CREATE OR REPLACE TRIGGER trigger_audit_flags
AFTER UPDATE ON trip_flags
FOR EACH ROW
BEGIN
    log_change('TRIP_FLAGS', :NEW.flag_id, 'UPDATE',
               'status=' || :OLD.status, 'status=' || :NEW.status);
END;
/

-- Maintenance: every request and every status change
CREATE OR REPLACE TRIGGER trigger_audit_maintenance
AFTER INSERT OR UPDATE ON maintenance_requests
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        log_change('MAINTENANCE_REQUESTS', :NEW.request_id, 'INSERT', NULL,
                   'bike_id=' || :NEW.bike_id || ', status=' || :NEW.status);
    ELSE
        log_change('MAINTENANCE_REQUESTS', :NEW.request_id, 'UPDATE',
                   'status=' || :OLD.status, 'status=' || :NEW.status);
    END IF;
END;
/


-- ===== PART 3: CHECK =====

SELECT trigger_name, status
FROM user_triggers
ORDER BY trigger_name;

-- If a trigger shows errors, run this to see them:
-- SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;
