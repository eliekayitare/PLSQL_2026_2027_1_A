-- =====================================================
-- Script 05: users, roles and access (rules R1 and R2)
-- Run as BIKESHARE after script 04. Press F5.
-- Two packages:
--   pkg_access  = who is logged in, is the account active, is the role allowed
--   pkg_actions = what each role can do (one procedure per action)
-- =====================================================

SET SERVEROUTPUT ON


-- ===== PART 1: PACKAGE PKG_ACCESS =====
-- A package has two parts: the SPECIFICATION (what is visible) and the
-- BODY (the code).

CREATE OR REPLACE PACKAGE pkg_access IS
    -- custom exceptions (each one has its own error number)
    e_not_logged_in  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_not_logged_in, -20001);
    e_unknown_user   EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_unknown_user, -20002);
    e_inactive_user  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_inactive_user, -20003);
    e_not_allowed    EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_not_allowed, -20004);

    PROCEDURE login (p_email VARCHAR2);
    PROCEDURE logout;
    PROCEDURE check_logged_in;
    PROCEDURE check_role (p_role1 VARCHAR2, p_role2 VARCHAR2 DEFAULT NULL);
    FUNCTION current_user_id RETURN NUMBER;
    FUNCTION current_email RETURN VARCHAR2;
END pkg_access;
/

CREATE OR REPLACE PACKAGE BODY pkg_access IS

    -- remembers who is logged in for this session
    g_user_id  NUMBER;
    g_email    VARCHAR2(120);

    PROCEDURE login (p_email VARCHAR2) IS
        v_id      NUMBER;
        v_status  VARCHAR2(10);
        v_role    VARCHAR2(30);
    BEGIN
        SELECT u.user_id, u.status, r.role_name
        INTO v_id, v_status, v_role
        FROM users u
        JOIN roles r ON r.role_id = u.role_id
        WHERE LOWER(u.email) = LOWER(p_email);

        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20003, 'Login refused: this account is inactive.');
        END IF;

        g_user_id := v_id;
        g_email   := p_email;
        DBMS_OUTPUT.PUT_LINE('Logged in as ' || p_email || ' (' || v_role || ')');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20002, 'Login refused: no user with email ' || p_email);
    END login;

    PROCEDURE logout IS
    BEGIN
        g_user_id := NULL;
        g_email   := NULL;
        DBMS_OUTPUT.PUT_LINE('Logged out.');
    END logout;

    -- Rule R1: nobody can do anything if not logged in or if inactive
    PROCEDURE check_logged_in IS
        v_status VARCHAR2(10);
    BEGIN
        IF g_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(-20001,
                'You must log in first. Example: EXEC pkg_access.login(''rider@bikeshare.test'')');
        END IF;

        SELECT status INTO v_status FROM users WHERE user_id = g_user_id;

        IF v_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20003, 'Action refused: your account is inactive.');
        END IF;
    END check_logged_in;

    -- Rule R2: the role must be one of the allowed roles
    PROCEDURE check_role (p_role1 VARCHAR2, p_role2 VARCHAR2 DEFAULT NULL) IS
        v_role VARCHAR2(30);
    BEGIN
        check_logged_in;

        SELECT r.role_name
        INTO v_role
        FROM users u
        JOIN roles r ON r.role_id = u.role_id
        WHERE u.user_id = g_user_id;

        IF v_role <> p_role1 AND (p_role2 IS NULL OR v_role <> p_role2) THEN
            RAISE_APPLICATION_ERROR(-20004,
                'Action refused: the role ' || v_role || ' is not allowed to do this.');
        END IF;
    END check_role;

    FUNCTION current_user_id RETURN NUMBER IS
    BEGIN
        RETURN g_user_id;
    END current_user_id;

    FUNCTION current_email RETURN VARCHAR2 IS
    BEGIN
        RETURN g_email;
    END current_email;

END pkg_access;
/


-- ===== PART 2: PACKAGE PKG_ACTIONS =====
-- One procedure for each action a user can do.
-- Every procedure starts by checking the role.

CREATE OR REPLACE PACKAGE pkg_actions IS
    e_trip_not_found     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_trip_not_found, -20010);
    e_duplicate_dispute  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_duplicate_dispute, -20011);
    e_bad_decision       EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bad_decision, -20012);
    e_dispute_closed     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_dispute_closed, -20013);
    e_flag_not_found     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_flag_not_found, -20014);
    e_bike_not_found     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bike_not_found, -20015);
    e_bad_status         EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bad_status, -20016);
    e_dispute_not_found  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_dispute_not_found, -20017);
    e_user_not_found     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_user_not_found, -20018);

    -- any logged in active user
    PROCEDURE show_fare (p_trip_id NUMBER);
    -- RIDER
    PROCEDURE file_dispute (p_trip_id NUMBER, p_reason VARCHAR2);
    -- FINANCE_OFFICER
    PROCEDURE list_open_disputes;
    PROCEDURE decide_dispute (p_dispute_id NUMBER, p_decision VARCHAR2, p_new_amount NUMBER DEFAULT NULL);
    -- STATION_MANAGER
    PROCEDURE list_open_flags;
    PROCEDURE review_flag (p_flag_id NUMBER);
    PROCEDURE request_maintenance (p_bike_id NUMBER, p_reason VARCHAR2);
    -- ADMIN
    PROCEDURE set_user_status (p_user_id NUMBER, p_status VARCHAR2);
    PROCEDURE run_trip_checks;
END pkg_actions;
/

CREATE OR REPLACE PACKAGE BODY pkg_actions IS

    -- Show the fare of a trip (this is what a rider uses)
    PROCEDURE show_fare (p_trip_id NUMBER) IS
        v_minutes  NUMBER;
        v_pass     VARCHAR2(40);
        v_bike     VARCHAR2(20);
        v_amount   NUMBER;
    BEGIN
        pkg_access.check_logged_in;

        SELECT t.duration_min, p.passholder_type, bt.bike_type_name, f.amount
        INTO v_minutes, v_pass, v_bike, v_amount
        FROM trips t
        JOIN fares f       ON f.trip_id = t.trip_id
        JOIN pass_plans p  ON p.plan_id = t.plan_id
        JOIN bikes b       ON b.bike_id = t.bike_id
        JOIN bike_types bt ON bt.bike_type_id = b.bike_type_id
        WHERE t.trip_id = p_trip_id;

        DBMS_OUTPUT.PUT_LINE('Trip ' || p_trip_id || ' | pass: ' || v_pass ||
                             ' | bike: ' || v_bike || ' | minutes: ' || v_minutes ||
                             ' | fare: ' || v_amount);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20010, 'Trip ' || p_trip_id || ' was not found or has no fare.');
    END show_fare;

    -- A rider disputes the fare of a trip
    PROCEDURE file_dispute (p_trip_id NUMBER, p_reason VARCHAR2) IS
        v_count  NUMBER;
        v_user   NUMBER;
    BEGIN
        pkg_access.check_role('RIDER');
        v_user := pkg_access.current_user_id;

        SELECT COUNT(*) INTO v_count FROM trips WHERE trip_id = p_trip_id;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20010, 'Trip ' || p_trip_id || ' does not exist.');
        END IF;

        SELECT COUNT(*) INTO v_count
        FROM fare_disputes
        WHERE trip_id = p_trip_id AND user_id = v_user AND status = 'OPEN';
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20011, 'You already have an open dispute for this trip.');
        END IF;

        INSERT INTO fare_disputes (dispute_id, trip_id, user_id, reason)
        VALUES (seq_disputes.NEXTVAL, p_trip_id, v_user, p_reason);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Dispute filed for trip ' || p_trip_id);
    END file_dispute;

    -- The finance officer sees the open disputes (explicit CURSOR)
    PROCEDURE list_open_disputes IS
        CURSOR c_disputes IS
            SELECT d.dispute_id, d.trip_id, f.amount, d.reason
            FROM fare_disputes d
            JOIN fares f ON f.trip_id = d.trip_id
            WHERE d.status = 'OPEN'
            ORDER BY d.dispute_id;
        v_found NUMBER := 0;
    BEGIN
        pkg_access.check_role('FINANCE_OFFICER');

        FOR r IN c_disputes LOOP
            DBMS_OUTPUT.PUT_LINE('Dispute ' || r.dispute_id || ' | trip ' || r.trip_id ||
                                 ' | fare ' || r.amount || ' | ' || r.reason);
            v_found := v_found + 1;
        END LOOP;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No open disputes.');
        END IF;
    END list_open_disputes;

    -- The finance officer approves or rejects a dispute
    PROCEDURE decide_dispute (p_dispute_id NUMBER, p_decision VARCHAR2, p_new_amount NUMBER DEFAULT NULL) IS
        v_status  VARCHAR2(10);
        v_trip    NUMBER;
        v_user    NUMBER;
    BEGIN
        pkg_access.check_role('FINANCE_OFFICER');
        v_user := pkg_access.current_user_id;

        IF UPPER(p_decision) NOT IN ('APPROVED', 'REJECTED') THEN
            RAISE_APPLICATION_ERROR(-20012, 'The decision must be APPROVED or REJECTED.');
        END IF;

        BEGIN
            SELECT status, trip_id INTO v_status, v_trip
            FROM fare_disputes
            WHERE dispute_id = p_dispute_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20017, 'Dispute ' || p_dispute_id || ' does not exist.');
        END;

        IF v_status <> 'OPEN' THEN
            RAISE_APPLICATION_ERROR(-20013, 'This dispute was already decided.');
        END IF;

        UPDATE fare_disputes
        SET status = UPPER(p_decision), decided_by = v_user
        WHERE dispute_id = p_dispute_id;

        -- if approved, the finance officer can give the corrected fare
        IF UPPER(p_decision) = 'APPROVED' AND p_new_amount IS NOT NULL THEN
            UPDATE fares SET amount = p_new_amount WHERE trip_id = v_trip;
        END IF;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Dispute ' || p_dispute_id || ' is now ' || UPPER(p_decision));
    END decide_dispute;

    -- The station manager sees the open flags (first 20)
    PROCEDURE list_open_flags IS
        CURSOR c_flags IS
            SELECT flag_id, trip_id, flag_type
            FROM trip_flags
            WHERE status = 'OPEN'
            ORDER BY flag_id
            FETCH FIRST 20 ROWS ONLY;
        v_found NUMBER := 0;
    BEGIN
        pkg_access.check_role('STATION_MANAGER', 'ADMIN');

        FOR r IN c_flags LOOP
            DBMS_OUTPUT.PUT_LINE('Flag ' || r.flag_id || ' | trip ' || r.trip_id || ' | ' || r.flag_type);
            v_found := v_found + 1;
        END LOOP;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No open flags.');
        END IF;
    END list_open_flags;

    -- The station manager marks a flag as reviewed
    PROCEDURE review_flag (p_flag_id NUMBER) IS
        v_user NUMBER;
    BEGIN
        pkg_access.check_role('STATION_MANAGER');
        v_user := pkg_access.current_user_id;

        UPDATE trip_flags
        SET status = 'REVIEWED', reviewed_by = v_user
        WHERE flag_id = p_flag_id AND status = 'OPEN';

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20014, 'Flag ' || p_flag_id || ' not found or already reviewed.');
        END IF;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Flag ' || p_flag_id || ' reviewed.');
    END review_flag;

    -- The station manager marks a bike for maintenance
    PROCEDURE request_maintenance (p_bike_id NUMBER, p_reason VARCHAR2) IS
        v_count  NUMBER;
        v_user   NUMBER;
    BEGIN
        pkg_access.check_role('STATION_MANAGER');
        v_user := pkg_access.current_user_id;

        SELECT COUNT(*) INTO v_count FROM bikes WHERE bike_id = p_bike_id;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20015, 'Bike ' || p_bike_id || ' does not exist.');
        END IF;

        INSERT INTO maintenance_requests (request_id, bike_id, requested_by, reason)
        VALUES (seq_maintenance.NEXTVAL, p_bike_id, v_user, p_reason);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Maintenance requested for bike ' || p_bike_id);
    END request_maintenance;

    -- The admin activates or deactivates an account
    PROCEDURE set_user_status (p_user_id NUMBER, p_status VARCHAR2) IS
    BEGIN
        pkg_access.check_role('ADMIN');

        IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE') THEN
            RAISE_APPLICATION_ERROR(-20016, 'The status must be ACTIVE or INACTIVE.');
        END IF;

        UPDATE users SET status = UPPER(p_status) WHERE user_id = p_user_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20018, 'User ' || p_user_id || ' does not exist.');
        END IF;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('User ' || p_user_id || ' is now ' || UPPER(p_status));
    END set_user_status;

    -- The admin runs the checks that flag trips (R5 and R6)
    PROCEDURE run_trip_checks IS
    BEGIN
        pkg_access.check_role('ADMIN');
        flag_long_trips;
        flag_bike_overlaps;
    END run_trip_checks;

END pkg_actions;
/


-- ===== PART 3: TEST ACCOUNTS =====
-- These accounts are part of YOUR system design (the trip data has no users).

INSERT INTO users (user_id, full_name, email, role_id)
VALUES (seq_users.NEXTVAL, 'Test Admin', 'admin@bikeshare.test',
        (SELECT role_id FROM roles WHERE role_name = 'ADMIN'));

INSERT INTO users (user_id, full_name, email, role_id)
VALUES (seq_users.NEXTVAL, 'Test Station Manager', 'manager@bikeshare.test',
        (SELECT role_id FROM roles WHERE role_name = 'STATION_MANAGER'));

INSERT INTO users (user_id, full_name, email, role_id)
VALUES (seq_users.NEXTVAL, 'Test Finance Officer', 'finance@bikeshare.test',
        (SELECT role_id FROM roles WHERE role_name = 'FINANCE_OFFICER'));

INSERT INTO users (user_id, full_name, email, role_id)
VALUES (seq_users.NEXTVAL, 'Test Rider', 'rider@bikeshare.test',
        (SELECT role_id FROM roles WHERE role_name = 'RIDER'));

COMMIT;

SELECT u.user_id, u.full_name, u.email, r.role_name, u.status
FROM users u
JOIN roles r ON r.role_id = u.role_id
ORDER BY u.user_id;

-- If a package shows errors, run this to see them:
-- SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;
