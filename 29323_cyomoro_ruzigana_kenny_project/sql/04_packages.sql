-- =============================================================================
-- Name         : Cyomoro Ruzigana Kenny
-- ID           : 29323
-- Document     : 04_packages.sql  —  PL/SQL Packages (Business Logic)
-- Description  : Contains three packages:
--                  BUS_UTIL_PKG  – helper / validation functions
--                  BUS_CLEAN_PKG – staging-to-production data cleaning
--                                  (uses BULK COLLECT + FORALL)
--                  BUS_OPS_PKG   – all operational procedures for the
--                                  three user roles, enforcing every
--                                  business rule from the proposal
-- =============================================================================

SET SERVEROUTPUT ON;

-- =============================================================================
-- PACKAGE 1: BUS_UTIL_PKG
-- Small utility / helper package used by the other two packages.
-- =============================================================================

CREATE OR REPLACE PACKAGE BUS_UTIL_PKG IS

    FUNCTION get_user_id (p_username IN VARCHAR2) RETURN NUMBER;

    PROCEDURE check_active (p_username IN VARCHAR2);

    PROCEDURE check_role (
        p_username     IN VARCHAR2,
        p_allowed_role IN VARCHAR2    
    );

    FUNCTION bus_is_available (p_vehicle_no IN VARCHAR2) RETURN VARCHAR2;

    FUNCTION normalise_direction (p_raw IN VARCHAR2) RETURN VARCHAR2;

    -- Returns the incident_type_id for a given incident_code, or NULL.
    FUNCTION get_incident_id (p_incident_code IN VARCHAR2) RETURN NUMBER;

    -- Returns the route_id for a given route_no, or NULL.
    FUNCTION get_route_id (p_route_no IN VARCHAR2) RETURN NUMBER;

    -- Returns the bus_id for a given vehicle_no, or NULL.
    FUNCTION get_bus_id (p_vehicle_no IN VARCHAR2) RETURN NUMBER;

END BUS_UTIL_PKG;
/

-- ---- Body -------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY BUS_UTIL_PKG IS

    -- -------------------------------------------------------------------------
    FUNCTION get_user_id (p_username IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT user_id INTO v_id
        FROM   SYSTEM_USERS
        WHERE  username = p_username;
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20010,
                'User "' || p_username || '" does not exist in the system.');
    END get_user_id;

    PROCEDURE check_active (p_username IN VARCHAR2) IS
        v_status VARCHAR2(10);
    BEGIN
        SELECT account_status INTO v_status
        FROM   SYSTEM_USERS
        WHERE  username = p_username;

        IF v_status = 'INACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20001,
                'Access denied: account "' || p_username ||
                '" is INACTIVE.  Contact the system administrator.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20010,
                'User "' || p_username || '" does not exist in the system.');
    END check_active;

    PROCEDURE check_role (
        p_username     IN VARCHAR2,
        p_allowed_role IN VARCHAR2
    ) IS
        v_role VARCHAR2(20);
    BEGIN
        check_active(p_username);

        SELECT user_role INTO v_role
        FROM   SYSTEM_USERS
        WHERE  username = p_username;

        IF INSTR(',' || p_allowed_role || ',', ',' || v_role || ',') = 0 THEN
            RAISE_APPLICATION_ERROR(-20002,
                'Access denied: user "' || p_username || '" has role ' || v_role ||
                '.  This action requires: ' || p_allowed_role || '.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20010,
                'User "' || p_username || '" does not exist in the system.');
    END check_role;

    FUNCTION bus_is_available (p_vehicle_no IN VARCHAR2) RETURN VARCHAR2 IS
        v_status VARCHAR2(25);
    BEGIN
        SELECT fleet_status INTO v_status
        FROM   BUSES
        WHERE  vehicle_no = p_vehicle_no;

        IF v_status IN ('UNDER_MAINTENANCE','NEEDS_INSPECTION','RETIRED') THEN
            RETURN 'NO';
        END IF;
        RETURN 'YES';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'NO';
    END bus_is_available;

    FUNCTION normalise_direction (p_raw IN VARCHAR2) RETURN VARCHAR2 IS
        v_up VARCHAR2(10) := UPPER(TRIM(NVL(p_raw, '')));
    BEGIN
        IF v_up IN ('N','NB','NORTH')     THEN RETURN 'N';
        ELSIF v_up IN ('S','SB','SOUTH')  THEN RETURN 'S';
        ELSIF v_up IN ('E','EB','EAST')   THEN RETURN 'E';
        ELSIF v_up IN ('W','WB','WEST')   THEN RETURN 'W';
        ELSE                                   RETURN 'UNKNOWN';
        END IF;
    END normalise_direction;

    FUNCTION get_incident_id (p_incident_code IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT incident_type_id INTO v_id
        FROM   INCIDENT_TYPES
        WHERE  UPPER(incident_code) = UPPER(TRIM(p_incident_code));
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END get_incident_id;

    FUNCTION get_route_id (p_route_no IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT route_id INTO v_id
        FROM   BUS_ROUTES
        WHERE  route_no = TRIM(p_route_no)
          AND  is_active = 'YES'
          AND  ROWNUM = 1;
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END get_route_id;

    FUNCTION get_bus_id (p_vehicle_no IN VARCHAR2) RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT bus_id INTO v_id
        FROM   BUSES
        WHERE  vehicle_no = TRIM(p_vehicle_no);
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN NULL;
    END get_bus_id;

END BUS_UTIL_PKG;
/


-- =============================================================================
-- PACKAGE 2: BUS_CLEAN_PKG
-- Cleans staging data and loads production tables.
-- Uses BULK COLLECT + FORALL as required by the project specification.
-- =============================================================================

CREATE OR REPLACE PACKAGE BUS_CLEAN_PKG IS

    PROCEDURE clean_staging (p_batch_size IN NUMBER DEFAULT 1000);

    PROCEDURE loading_report;

END BUS_CLEAN_PKG;
/

CREATE OR REPLACE PACKAGE BODY BUS_CLEAN_PKG IS
    PROCEDURE reject_row (
        p_stg       IN STG_BUS_DELAYS%ROWTYPE,
        p_reason    IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO REJECTED_RECORDS (
            rejected_id, stg_id,
            raw_delay_date, raw_route_no, raw_delay_time, raw_day,
            raw_location, raw_incident, raw_min_delay, raw_min_gap,
            raw_direction, raw_vehicle_no, rejection_reason
        ) VALUES (
            SEQ_REJECTED_RECORDS.NEXTVAL, p_stg.stg_id,
            p_stg.raw_delay_date, p_stg.raw_route_no, p_stg.raw_delay_time,
            p_stg.raw_day, p_stg.raw_location, p_stg.raw_incident,
            p_stg.raw_min_delay, p_stg.raw_min_gap,
            p_stg.raw_direction, p_stg.raw_vehicle_no, p_reason
        );

        UPDATE STG_BUS_DELAYS
        SET    load_status = 'REJECTED'
        WHERE  stg_id = p_stg.stg_id;
    END reject_row;

    -- -------------------------------------------------------------------------
    -- CLEAN_STAGING
    -- Reads staging rows in bulk, validates each one, inserts good rows into
    -- TRIPS + DELAY_LOGS, and moves bad rows to REJECTED_RECORDS.
    -- -------------------------------------------------------------------------
    PROCEDURE clean_staging (p_batch_size IN NUMBER DEFAULT 1000) IS

        TYPE t_stg_tab IS TABLE OF STG_BUS_DELAYS%ROWTYPE;
        v_stg_rows t_stg_tab;

        TYPE t_num_tab    IS TABLE OF NUMBER;
        TYPE t_date_tab   IS TABLE OF DATE;
        TYPE t_vc5_tab    IS TABLE OF VARCHAR2(5);
        TYPE t_vc10_tab   IS TABLE OF VARCHAR2(10);
        TYPE t_vc200_tab  IS TABLE OF VARCHAR2(200);

        v_trip_ids       t_num_tab  := t_num_tab();
        v_inc_type_ids   t_num_tab  := t_num_tab();
        v_delay_dates    t_date_tab := t_date_tab();
        v_delay_times    t_vc5_tab  := t_vc5_tab();
        v_days           t_vc10_tab := t_vc10_tab();
        v_locations      t_vc200_tab:= t_vc200_tab();
        v_min_delays     t_num_tab  := t_num_tab();
        v_min_gaps       t_num_tab  := t_num_tab();
        v_vehicle_nos    t_vc10_tab := t_vc10_tab();
        v_delay_ids      t_num_tab  := t_num_tab();

        v_total_read     NUMBER := 0;
        v_loaded         NUMBER := 0;
        v_rejected       NUMBER := 0;
        v_ptr            NUMBER := 0;  

        v_delay_date     DATE;
        v_route_no       VARCHAR2(10);
        v_min_delay      NUMBER;
        v_min_gap        NUMBER;
        v_direction      VARCHAR2(10);
        v_incident_id    NUMBER;
        v_route_id       NUMBER;
        v_bus_id         NUMBER;
        v_trip_id        NUMBER;
        v_delay_id       NUMBER;
        v_reject_reason  VARCHAR2(500);

        v_admin_id       NUMBER;

        CURSOR c_stg IS
            SELECT * FROM STG_BUS_DELAYS
            WHERE  load_status = 'NEW'
            ORDER  BY stg_id;

    BEGIN
        BEGIN
            SELECT user_id INTO v_admin_id
            FROM   SYSTEM_USERS
            WHERE  user_role = 'ADMIN'
              AND  account_status = 'ACTIVE'
              AND  ROWNUM = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20099,
                    'No active ADMIN user found.  Run 02_seed_reference_data.sql first.');
        END;

        OPEN c_stg;
        LOOP
            FETCH c_stg BULK COLLECT INTO v_stg_rows LIMIT p_batch_size;
            EXIT WHEN v_stg_rows.COUNT = 0;

            v_total_read := v_total_read + v_stg_rows.COUNT;

            -- Reset clean arrays for this batch
            v_trip_ids.DELETE;    v_inc_type_ids.DELETE;
            v_delay_dates.DELETE; v_delay_times.DELETE;
            v_days.DELETE;        v_locations.DELETE;
            v_min_delays.DELETE;  v_min_gaps.DELETE;
            v_vehicle_nos.DELETE; v_delay_ids.DELETE;
            v_ptr := 0;

            -- ---- Validate row-by-row ----
            FOR i IN 1 .. v_stg_rows.COUNT LOOP
                v_reject_reason := NULL;

                -- ---- RULE: date must be parseable ----
                BEGIN
                    v_delay_date := TO_DATE(v_stg_rows(i).raw_delay_date, 'YYYY-MM-DD');
                EXCEPTION
                    WHEN OTHERS THEN
                        v_delay_date    := NULL;
                        v_reject_reason := 'Invalid date format: ' || v_stg_rows(i).raw_delay_date;
                END;

                -- ---- RULE: route_no must not be null/empty ----
                v_route_no := TRIM(v_stg_rows(i).raw_route_no);
                IF v_route_no IS NULL OR v_route_no = '' THEN
                    v_reject_reason := NVL(v_reject_reason, 'Missing route number');
                END IF;

                -- ---- RULE: min_delay must be a non-negative integer ----
                BEGIN
                    v_min_delay := TO_NUMBER(v_stg_rows(i).raw_min_delay);
                    IF v_min_delay < 0 THEN
                        v_reject_reason := NVL(v_reject_reason,
                            'Negative min_delay: ' || v_stg_rows(i).raw_min_delay);
                    END IF;
                EXCEPTION
                    WHEN OTHERS THEN
                        v_min_delay     := 0;
                        v_reject_reason := NVL(v_reject_reason,
                            'Non-numeric min_delay: ' || v_stg_rows(i).raw_min_delay);
                END;

                -- ---- RULE: min_gap must be a non-negative integer ----
                BEGIN
                    v_min_gap := TO_NUMBER(v_stg_rows(i).raw_min_gap);
                    IF v_min_gap < 0 THEN
                        v_reject_reason := NVL(v_reject_reason,
                            'Negative min_gap: ' || v_stg_rows(i).raw_min_gap);
                    END IF;
                EXCEPTION
                    WHEN OTHERS THEN
                        v_min_gap       := 0;
                        v_reject_reason := NVL(v_reject_reason,
                            'Non-numeric min_gap: ' || v_stg_rows(i).raw_min_gap);
                END;

                -- ---- RULE: outlier – delay > 600 minutes is an outlier ----
                IF v_reject_reason IS NULL AND v_min_delay > 600 THEN
                    v_reject_reason := 'Outlier delay (' || v_min_delay || ' min > 600 min threshold)';
                END IF;

                -- ---- If any validation failed, reject the row ----
                IF v_reject_reason IS NOT NULL THEN
                    reject_row(v_stg_rows(i), v_reject_reason);
                    v_rejected := v_rejected + 1;
                    CONTINUE;
                END IF;

                -- ---- Clean transformations ----
                v_direction   := BUS_UTIL_PKG.normalise_direction(v_stg_rows(i).raw_direction);
                v_incident_id := BUS_UTIL_PKG.get_incident_id(v_stg_rows(i).raw_incident);
                v_route_id    := BUS_UTIL_PKG.get_route_id(v_route_no);
                v_bus_id      := BUS_UTIL_PKG.get_bus_id(TRIM(v_stg_rows(i).raw_vehicle_no));

                -- ---- Upsert route if not in BUS_ROUTES yet ----
                IF v_route_id IS NULL THEN
                    INSERT INTO BUS_ROUTES (route_id, route_no, route_name, is_active)
                    VALUES (SEQ_BUS_ROUTES.NEXTVAL, v_route_no,
                            'Route ' || v_route_no, 'YES')
                    RETURNING route_id INTO v_route_id;
                END IF;

                -- ---- Upsert bus if not in BUSES yet ----
                IF v_bus_id IS NULL AND TRIM(v_stg_rows(i).raw_vehicle_no) IS NOT NULL
                       AND TRIM(v_stg_rows(i).raw_vehicle_no) != '0' THEN
                    INSERT INTO BUSES (bus_id, vehicle_no, bus_model, year_of_mfg, fleet_status)
                    VALUES (SEQ_BUSES.NEXTVAL,
                            TRIM(v_stg_rows(i).raw_vehicle_no),
                            'TTC Bus', 2015, 'ACTIVE')
                    RETURNING bus_id INTO v_bus_id;
                END IF;

                -- ---- Create a matching TRIP record ----
                INSERT INTO TRIPS (
                    trip_id, route_id, bus_id, trip_date,
                    scheduled_depart, direction, trip_status, logged_by
                ) VALUES (
                    SEQ_TRIPS.NEXTVAL, v_route_id, v_bus_id, v_delay_date,
                    SUBSTR(TRIM(v_stg_rows(i).raw_delay_time),1,5),
                    v_direction, 'COMPLETED', v_admin_id
                ) RETURNING trip_id INTO v_trip_id;

                -- ---- Add clean row to FORALL arrays ----
                v_ptr := v_ptr + 1;
                v_trip_ids.EXTEND;    v_trip_ids(v_ptr)       := v_trip_id;
                v_inc_type_ids.EXTEND; v_inc_type_ids(v_ptr)  := v_incident_id;
                v_delay_dates.EXTEND; v_delay_dates(v_ptr)    := v_delay_date;
                v_delay_times.EXTEND; v_delay_times(v_ptr)    :=
                    SUBSTR(TRIM(v_stg_rows(i).raw_delay_time),1,5);
                v_days.EXTEND;        v_days(v_ptr)           :=
                    INITCAP(TRIM(v_stg_rows(i).raw_day));
                v_locations.EXTEND;   v_locations(v_ptr)      :=
                    UPPER(TRIM(v_stg_rows(i).raw_location));
                v_min_delays.EXTEND;  v_min_delays(v_ptr)     := v_min_delay;
                v_min_gaps.EXTEND;    v_min_gaps(v_ptr)       := v_min_gap;
                v_vehicle_nos.EXTEND; v_vehicle_nos(v_ptr)    :=
                    SUBSTR(TRIM(v_stg_rows(i).raw_vehicle_no),1,10);
                v_delay_ids.EXTEND;   v_delay_ids(v_ptr)      := SEQ_DELAY_LOGS.NEXTVAL;

                -- Mark staging row processed
                UPDATE STG_BUS_DELAYS
                SET    load_status = 'PROCESSED'
                WHERE  stg_id = v_stg_rows(i).stg_id;

            END LOOP;  -- row validation loop

            -- ---- FORALL bulk insert into DELAY_LOGS ----
            IF v_ptr > 0 THEN
                FORALL j IN 1 .. v_ptr
                    INSERT INTO DELAY_LOGS (
                        delay_id, trip_id, incident_type_id, delay_date,
                        delay_time, day_of_week, location,
                        min_delay, min_gap, vehicle_no, logged_by
                    ) VALUES (
                        v_delay_ids(j), v_trip_ids(j), v_inc_type_ids(j),
                        v_delay_dates(j), v_delay_times(j), v_days(j),
                        v_locations(j), v_min_delays(j), v_min_gaps(j),
                        v_vehicle_nos(j), v_admin_id
                    );

                v_loaded := v_loaded + v_ptr;
            END IF;

            COMMIT;

            DBMS_OUTPUT.PUT_LINE(
                'Batch processed | Read: ' || v_total_read ||
                '  Loaded: ' || v_loaded ||
                '  Rejected: ' || v_rejected
            );

        END LOOP;  -- batch loop
        CLOSE c_stg;

        DBMS_OUTPUT.PUT_LINE('=================================================');
        DBMS_OUTPUT.PUT_LINE('CLEAN_STAGING complete.');
        DBMS_OUTPUT.PUT_LINE('Total rows read   : ' || v_total_read);
        DBMS_OUTPUT.PUT_LINE('Rows loaded       : ' || v_loaded);
        DBMS_OUTPUT.PUT_LINE('Rows rejected     : ' || v_rejected);
        DBMS_OUTPUT.PUT_LINE('=================================================');

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('FATAL ERROR in clean_staging: ' || SQLERRM);
            RAISE;
    END clean_staging;

    -- -------------------------------------------------------------------------
    -- LOADING_REPORT – prints a formatted summary after cleaning
    -- -------------------------------------------------------------------------
    PROCEDURE loading_report IS
        v_total     NUMBER;
        v_processed NUMBER;
        v_rejected  NUMBER;
        v_in_dl     NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_total     FROM STG_BUS_DELAYS;
        SELECT COUNT(*) INTO v_processed FROM STG_BUS_DELAYS WHERE load_status = 'PROCESSED';
        SELECT COUNT(*) INTO v_rejected  FROM STG_BUS_DELAYS WHERE load_status = 'REJECTED';
        SELECT COUNT(*) INTO v_in_dl     FROM DELAY_LOGS;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('=================================================');
        DBMS_OUTPUT.PUT_LINE(' DATA LOADING REPORT');
        DBMS_OUTPUT.PUT_LINE('=================================================');
        DBMS_OUTPUT.PUT_LINE(' Total rows in staging  : ' || v_total);
        DBMS_OUTPUT.PUT_LINE(' Successfully processed : ' || v_processed);
        DBMS_OUTPUT.PUT_LINE(' Rejected               : ' || v_rejected);
        DBMS_OUTPUT.PUT_LINE(' Rows in DELAY_LOGS     : ' || v_in_dl);
        DBMS_OUTPUT.PUT_LINE('');

        DBMS_OUTPUT.PUT_LINE(' Top 5 rejection reasons:');
        DBMS_OUTPUT.PUT_LINE(' ------------------------------------------------');
        FOR r IN (
            SELECT rejection_reason, COUNT(*) AS cnt
            FROM   REJECTED_RECORDS
            GROUP  BY rejection_reason
            ORDER  BY cnt DESC
            FETCH  FIRST 5 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(SUBSTR(r.rejection_reason,1,50),52) ||
                                 LPAD(r.cnt,6));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('=================================================');
    END loading_report;

END BUS_CLEAN_PKG;
/


-- =============================================================================
-- PACKAGE 3: BUS_OPS_PKG
-- All operational actions.  Every procedure begins by checking the caller's
-- account status and role (Business Rules 1 and 2).
-- =============================================================================

-- ---- Specification ----------------------------------------------------------
CREATE OR REPLACE PACKAGE BUS_OPS_PKG IS

    -- ---- DISPATCHER / ADMIN actions ----

    -- Log a new delay incident (Business Rules 1–6)
    PROCEDURE log_delay (
        p_username    IN VARCHAR2,
        p_route_no    IN VARCHAR2,
        p_vehicle_no  IN VARCHAR2,
        p_delay_date  IN DATE,
        p_delay_time  IN VARCHAR2,   -- HH24:MI
        p_day_of_week IN VARCHAR2,
        p_location    IN VARCHAR2,
        p_incident    IN VARCHAR2,
        p_min_delay   IN NUMBER,
        p_min_gap     IN NUMBER,
        p_direction   IN VARCHAR2 DEFAULT NULL
    );

    -- Assign a bus to a trip (Business Rule 5 – maintenance lock)
    PROCEDURE assign_bus (
        p_username   IN VARCHAR2,
        p_trip_id    IN NUMBER,
        p_vehicle_no IN VARCHAR2
    );

    -- Update a service alert to resolved
    PROCEDURE resolve_alert (
        p_username  IN VARCHAR2,
        p_alert_id  IN NUMBER
    );

    -- ---- ADMIN-only actions ----

    -- Activate or deactivate a user account
    PROCEDURE set_user_status (
        p_admin_username IN VARCHAR2,
        p_target_username IN VARCHAR2,
        p_new_status      IN VARCHAR2   -- 'ACTIVE' or 'INACTIVE'
    );

    -- Update a bus fleet status
    PROCEDURE update_bus_status (
        p_admin_username IN VARCHAR2,
        p_vehicle_no     IN VARCHAR2,
        p_new_status     IN VARCHAR2
    );

    -- ---- PASSENGER / all roles (read procedures) ----

    -- View active alerts for a route
    PROCEDURE view_route_alerts (
        p_username  IN VARCHAR2,
        p_route_no  IN VARCHAR2
    );

    -- View reliability summary for a route
    PROCEDURE view_route_reliability (
        p_username  IN VARCHAR2,
        p_route_no  IN VARCHAR2
    );

    -- View top delayed routes (dashboard)
    PROCEDURE view_top_delayed_routes (
        p_username  IN VARCHAR2,
        p_top_n     IN NUMBER DEFAULT 5
    );

END BUS_OPS_PKG;
/

-- ---- Body -------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY BUS_OPS_PKG IS

    -- =========================================================================
    -- LOG_DELAY
    -- Enforces Business Rules 1-6 and inserts into TRIPS + DELAY_LOGS.
    -- =========================================================================
    PROCEDURE log_delay (
        p_username    IN VARCHAR2,
        p_route_no    IN VARCHAR2,
        p_vehicle_no  IN VARCHAR2,
        p_delay_date  IN DATE,
        p_delay_time  IN VARCHAR2,
        p_day_of_week IN VARCHAR2,
        p_location    IN VARCHAR2,
        p_incident    IN VARCHAR2,
        p_min_delay   IN NUMBER,
        p_min_gap     IN NUMBER,
        p_direction   IN VARCHAR2 DEFAULT NULL
    ) IS
        v_user_id     NUMBER;
        v_route_id    NUMBER;
        v_bus_id      NUMBER;
        v_incident_id NUMBER;
        v_trip_id     NUMBER;
        v_delay_id    NUMBER;
        v_direction   VARCHAR2(10);

        -- Custom exceptions
        e_bad_duration   EXCEPTION;
        e_incident_req   EXCEPTION;
        e_bus_unavail    EXCEPTION;
    BEGIN
        -- Business Rule 1 & 2: active + role check
        BUS_UTIL_PKG.check_role(p_username, 'DISPATCHER,ADMIN');

        -- Business Rule 3: non-negative durations
        IF p_min_delay < 0 THEN RAISE e_bad_duration; END IF;
        IF p_min_gap   < 0 THEN RAISE e_bad_duration; END IF;

        -- Business Rule 5: maintenance lock
        IF BUS_UTIL_PKG.bus_is_available(p_vehicle_no) = 'NO' THEN
            RAISE e_bus_unavail;
        END IF;

        -- Business Rule 6: delays > 15 min need a valid incident code
        v_incident_id := BUS_UTIL_PKG.get_incident_id(p_incident);
        IF p_min_delay > 15 AND v_incident_id IS NULL THEN
            RAISE e_incident_req;
        END IF;

        v_user_id   := BUS_UTIL_PKG.get_user_id(p_username);
        v_route_id  := BUS_UTIL_PKG.get_route_id(p_route_no);
        v_bus_id    := BUS_UTIL_PKG.get_bus_id(p_vehicle_no);
        v_direction := BUS_UTIL_PKG.normalise_direction(p_direction);

        -- Auto-create route if unknown
        IF v_route_id IS NULL THEN
            INSERT INTO BUS_ROUTES (route_id, route_no, route_name, is_active)
            VALUES (SEQ_BUS_ROUTES.NEXTVAL, p_route_no, 'Route ' || p_route_no, 'YES')
            RETURNING route_id INTO v_route_id;
        END IF;

        -- Create trip record
        INSERT INTO TRIPS (
            trip_id, route_id, bus_id, trip_date,
            scheduled_depart, direction, trip_status, logged_by
        ) VALUES (
            SEQ_TRIPS.NEXTVAL, v_route_id, v_bus_id,
            p_delay_date, p_delay_time, v_direction,
            'COMPLETED', v_user_id
        ) RETURNING trip_id INTO v_trip_id;

        -- Insert delay log
        INSERT INTO DELAY_LOGS (
            delay_id, trip_id, incident_type_id, delay_date,
            delay_time, day_of_week, location, min_delay, min_gap,
            vehicle_no, logged_by
        ) VALUES (
            SEQ_DELAY_LOGS.NEXTVAL, v_trip_id, v_incident_id, p_delay_date,
            p_delay_time, p_day_of_week, UPPER(TRIM(p_location)),
            p_min_delay, p_min_gap, p_vehicle_no, v_user_id
        ) RETURNING delay_id INTO v_delay_id;

        COMMIT;

        DBMS_OUTPUT.PUT_LINE('SUCCESS: Delay logged.');
        DBMS_OUTPUT.PUT_LINE('  Delay ID  : ' || v_delay_id);
        DBMS_OUTPUT.PUT_LINE('  Route     : ' || p_route_no);
        DBMS_OUTPUT.PUT_LINE('  Location  : ' || UPPER(TRIM(p_location)));
        DBMS_OUTPUT.PUT_LINE('  Delay     : ' || p_min_delay || ' min');
        DBMS_OUTPUT.PUT_LINE('  Incident  : ' || p_incident);

    EXCEPTION
        WHEN e_bad_duration THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20003,
                'Business Rule 3 violated: delay_minutes and gap_minutes must be >= 0.');
        WHEN e_bus_unavail THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20005,
                'Business Rule 5 violated: vehicle ' || p_vehicle_no ||
                ' is under maintenance or needs inspection and cannot be assigned.');
        WHEN e_incident_req THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20006,
                'Business Rule 6 violated: a delay of ' || p_min_delay ||
                ' minutes (> 15) must reference a valid incident type. ' ||
                '"' || p_incident || '" was not found in INCIDENT_TYPES.');
        WHEN OTHERS THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('ERROR in log_delay: ' || SQLERRM);
            RAISE;
    END log_delay;

    -- =========================================================================
    -- ASSIGN_BUS
    -- =========================================================================
    PROCEDURE assign_bus (
        p_username   IN VARCHAR2,
        p_trip_id    IN NUMBER,
        p_vehicle_no IN VARCHAR2
    ) IS
        v_user_id  NUMBER;
        v_bus_id   NUMBER;
        v_trip_cnt NUMBER;
    BEGIN
        BUS_UTIL_PKG.check_role(p_username, 'DISPATCHER,ADMIN');

        -- Business Rule 5
        IF BUS_UTIL_PKG.bus_is_available(p_vehicle_no) = 'NO' THEN
            RAISE_APPLICATION_ERROR(-20005,
                'Business Rule 5: vehicle ' || p_vehicle_no ||
                ' is not available for assignment (status is not ACTIVE).');
        END IF;

        -- Verify the trip exists
        SELECT COUNT(*) INTO v_trip_cnt FROM TRIPS WHERE trip_id = p_trip_id;
        IF v_trip_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20011,
                'Trip ID ' || p_trip_id || ' does not exist.');
        END IF;

        v_user_id := BUS_UTIL_PKG.get_user_id(p_username);
        v_bus_id  := BUS_UTIL_PKG.get_bus_id(p_vehicle_no);

        UPDATE TRIPS SET bus_id = v_bus_id WHERE trip_id = p_trip_id;

        INSERT INTO DRIVER_ASSIGNMENTS (
            assignment_id, trip_id, driver_id, assigned_by
        )
        SELECT SEQ_DRIVER_ASSIGNMENTS.NEXTVAL, p_trip_id,
               d.driver_id, v_user_id
        FROM   DRIVERS d
        WHERE  d.driver_status = 'ACTIVE'
          AND  ROWNUM = 1;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Bus ' || p_vehicle_no ||
                             ' assigned to trip ' || p_trip_id || '.');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('ERROR in assign_bus: ' || SQLERRM);
            RAISE;
    END assign_bus;

    -- =========================================================================
    -- RESOLVE_ALERT
    -- =========================================================================
    PROCEDURE resolve_alert (
        p_username  IN VARCHAR2,
        p_alert_id  IN NUMBER
    ) IS
        v_cnt NUMBER;
    BEGIN
        BUS_UTIL_PKG.check_role(p_username, 'DISPATCHER,ADMIN');

        SELECT COUNT(*) INTO v_cnt
        FROM   SERVICE_ALERTS
        WHERE  alert_id = p_alert_id AND is_resolved = 'NO';

        IF v_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20012,
                'Alert ID ' || p_alert_id ||
                ' does not exist or is already resolved.');
        END IF;

        UPDATE SERVICE_ALERTS
        SET    is_resolved = 'YES',
               resolved_date = SYSDATE
        WHERE  alert_id = p_alert_id;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Alert ' || p_alert_id || ' marked as resolved.');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('ERROR in resolve_alert: ' || SQLERRM);
            RAISE;
    END resolve_alert;

    -- =========================================================================
    -- SET_USER_STATUS
    -- =========================================================================
    PROCEDURE set_user_status (
        p_admin_username  IN VARCHAR2,
        p_target_username IN VARCHAR2,
        p_new_status      IN VARCHAR2
    ) IS
        v_cnt NUMBER;
    BEGIN
        BUS_UTIL_PKG.check_role(p_admin_username, 'ADMIN');

        IF p_new_status NOT IN ('ACTIVE','INACTIVE') THEN
            RAISE_APPLICATION_ERROR(-20013,
                'Invalid status "' || p_new_status || '".  Use ACTIVE or INACTIVE.');
        END IF;

        SELECT COUNT(*) INTO v_cnt
        FROM   SYSTEM_USERS WHERE username = p_target_username;

        IF v_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20010,
                'User "' || p_target_username || '" does not exist.');
        END IF;

        UPDATE SYSTEM_USERS
        SET    account_status = p_new_status
        WHERE  username = p_target_username;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('SUCCESS: User "' || p_target_username ||
                             '" status set to ' || p_new_status || '.');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('ERROR in set_user_status: ' || SQLERRM);
            RAISE;
    END set_user_status;

    -- =========================================================================
    -- UPDATE_BUS_STATUS
    -- =========================================================================
    PROCEDURE update_bus_status (
        p_admin_username IN VARCHAR2,
        p_vehicle_no     IN VARCHAR2,
        p_new_status     IN VARCHAR2
    ) IS
        v_cnt NUMBER;
    BEGIN
        BUS_UTIL_PKG.check_role(p_admin_username, 'ADMIN');

        SELECT COUNT(*) INTO v_cnt FROM BUSES WHERE vehicle_no = p_vehicle_no;
        IF v_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20014,
                'Vehicle ' || p_vehicle_no || ' does not exist in BUSES.');
        END IF;

        IF p_new_status NOT IN ('ACTIVE','UNDER_MAINTENANCE','NEEDS_INSPECTION','RETIRED') THEN
            RAISE_APPLICATION_ERROR(-20015,
                'Invalid fleet status "' || p_new_status || '".');
        END IF;

        UPDATE BUSES
        SET    fleet_status = p_new_status
        WHERE  vehicle_no   = p_vehicle_no;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Bus ' || p_vehicle_no ||
                             ' fleet status updated to ' || p_new_status || '.');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('ERROR in update_bus_status: ' || SQLERRM);
            RAISE;
    END update_bus_status;

    -- =========================================================================
    -- VIEW_ROUTE_ALERTS  (read – all roles)
    -- =========================================================================
    PROCEDURE view_route_alerts (
        p_username IN VARCHAR2,
        p_route_no IN VARCHAR2
    ) IS
        v_found BOOLEAN := FALSE;
    BEGIN
        BUS_UTIL_PKG.check_active(p_username);

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('=== Active Alerts for Route ' || p_route_no || ' ===');
        DBMS_OUTPUT.PUT_LINE(RPAD('Alert ID',10) || RPAD('Type',15) ||
                             RPAD('Date',12) || 'Message');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',10,'-') || RPAD('-',15,'-') ||
                             RPAD('-',12,'-') || RPAD('-',40,'-'));

        FOR r IN (
            SELECT sa.alert_id, sa.alert_type,
                   TO_CHAR(sa.alert_date,'YYYY-MM-DD') AS alert_dt,
                   sa.alert_message
            FROM   SERVICE_ALERTS sa
            JOIN   BUS_ROUTES     br ON sa.route_id = br.route_id
            WHERE  br.route_no    = p_route_no
              AND  sa.is_resolved = 'NO'
            ORDER  BY sa.alert_date DESC
        ) LOOP
            v_found := TRUE;
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.alert_id,10) ||
                RPAD(r.alert_type,15) ||
                RPAD(r.alert_dt,12) ||
                SUBSTR(r.alert_message,1,60)
            );
        END LOOP;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('  No active alerts for route ' || p_route_no || '.');
        END IF;
    END view_route_alerts;

    -- =========================================================================
    -- VIEW_ROUTE_RELIABILITY
    -- =========================================================================
    PROCEDURE view_route_reliability (
        p_username IN VARCHAR2,
        p_route_no IN VARCHAR2
    ) IS
        v_route_name  VARCHAR2(150);
        v_total       NUMBER;
        v_avg_delay   NUMBER;
        v_max_delay   NUMBER;
        v_avg_gap     NUMBER;
        v_mech_pct    NUMBER;
    BEGIN
        BUS_UTIL_PKG.check_active(p_username);

        BEGIN
            SELECT br.route_name,
                   COUNT(dl.delay_id),
                   ROUND(AVG(dl.min_delay),1),
                   MAX(dl.min_delay),
                   ROUND(AVG(dl.min_gap),1),
                   ROUND(
                       100 * SUM(CASE WHEN it.is_mechanical = 'YES' THEN 1 ELSE 0 END)
                           / NULLIF(COUNT(dl.delay_id),0), 1
                   )
            INTO v_route_name, v_total, v_avg_delay,
                 v_max_delay, v_avg_gap, v_mech_pct
            FROM   BUS_ROUTES br
            LEFT JOIN TRIPS      t  ON br.route_id      = t.route_id
            LEFT JOIN DELAY_LOGS dl ON t.trip_id        = dl.trip_id
            LEFT JOIN INCIDENT_TYPES it ON dl.incident_type_id = it.incident_type_id
            WHERE  br.route_no = p_route_no
            GROUP  BY br.route_name;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Route ' || p_route_no || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('=== Route Reliability: ' ||
                             p_route_no || ' – ' || NVL(v_route_name,'(unknown)') || ' ===');
        DBMS_OUTPUT.PUT_LINE('  Total delay incidents : ' || v_total);
        DBMS_OUTPUT.PUT_LINE('  Average delay         : ' || NVL(TO_CHAR(v_avg_delay),'N/A') || ' min');
        DBMS_OUTPUT.PUT_LINE('  Worst single delay    : ' || NVL(TO_CHAR(v_max_delay),'N/A') || ' min');
        DBMS_OUTPUT.PUT_LINE('  Average bus gap       : ' || NVL(TO_CHAR(v_avg_gap),'N/A') || ' min');
        DBMS_OUTPUT.PUT_LINE('  Mechanical incident % : ' || NVL(TO_CHAR(v_mech_pct),'0') || '%');
    END view_route_reliability;

    -- =========================================================================
    -- VIEW_TOP_DELAYED_ROUTES  (dashboard)
    -- =========================================================================
    PROCEDURE view_top_delayed_routes (
        p_username IN VARCHAR2,
        p_top_n    IN NUMBER DEFAULT 5
    ) IS
    BEGIN
        BUS_UTIL_PKG.check_active(p_username);

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('=== Top ' || p_top_n || ' Most Delayed Routes (2023) ===');
        DBMS_OUTPUT.PUT_LINE(
            RPAD('Route',8) || RPAD('Name',24) ||
            LPAD('Incidents',11) || LPAD('Avg Delay',11) || LPAD('Total Min',11)
        );
        DBMS_OUTPUT.PUT_LINE(RPAD('-',65,'-'));

        FOR r IN (
            SELECT br.route_no,
                   NVL(br.route_name,'') AS route_name,
                   COUNT(dl.delay_id)         AS incidents,
                   ROUND(AVG(dl.min_delay),1) AS avg_delay,
                   SUM(dl.min_delay)          AS total_delay
            FROM   BUS_ROUTES br
            JOIN   TRIPS      t  ON br.route_id = t.route_id
            JOIN   DELAY_LOGS dl ON t.trip_id   = dl.trip_id
            GROUP  BY br.route_no, br.route_name
            ORDER  BY total_delay DESC
            FETCH  FIRST p_top_n ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.route_no,8) ||
                RPAD(SUBSTR(r.route_name,1,22),24) ||
                LPAD(r.incidents,11) ||
                LPAD(r.avg_delay,11) ||
                LPAD(r.total_delay,11)
            );
        END LOOP;
    END view_top_delayed_routes;

END BUS_OPS_PKG;
/
