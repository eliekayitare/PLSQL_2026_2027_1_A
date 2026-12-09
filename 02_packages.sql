-- ==========================================================
-- 02_packages.sql
-- Core PL/SQL Packages, Security Checks & Bulk ETL Loader
-- ==========================================================

-- 1. LIVE-EDITABLE RULES PACKAGE
CREATE OR REPLACE PACKAGE pkg_rules AS
    c_min_severity       CONSTANT NUMBER := 1;
    c_max_severity       CONSTANT NUMBER := 5;
    c_urgent_threshold   CONSTANT NUMBER := 80;
    c_max_repair_cost    CONSTANT NUMBER := 500000;
END pkg_rules;
/

-- 2. CENTRALIZED ROLE & ACCOUNT SECURITY CHECK
CREATE OR REPLACE PACKAGE pkg_security AS
    PROCEDURE check_access(
        p_user_id       IN  NUMBER,
        p_required_role IN  VARCHAR2,
        p_username      OUT VARCHAR2
    );
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
    PROCEDURE check_access(
        p_user_id       IN  NUMBER,
        p_required_role IN  VARCHAR2,
        p_username      OUT VARCHAR2
    ) IS
        v_status VARCHAR2(20);
        v_role   VARCHAR2(50);
    BEGIN
        SELECT u.username, u.status, r.role_name
        INTO p_username, v_status, v_role
        FROM app_users u
        JOIN user_roles r ON u.role_id = r.role_id
        WHERE u.user_id = p_user_id;

        IF v_status != 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin.');
        END IF;

        IF UPPER(v_role) != UPPER(p_required_role) THEN
            RAISE_APPLICATION_ERROR(-20002, 'Role ' || UPPER(v_role) || ' cannot perform ' || p_required_role || ' actions.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20003, 'User ID does not exist.');
    END check_access;
END pkg_security;
/

-- 3. ETL DATA LOADER WITH BULK COLLECT
CREATE OR REPLACE PACKAGE pkg_load AS
    PROCEDURE run(p_user_id IN NUMBER);
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS
    PROCEDURE run(p_user_id IN NUMBER) IS
        CURSOR c_stage IS SELECT * FROM staging_water_points;
        TYPE t_stage IS TABLE OF staging_water_points%ROWTYPE;
        v_batch     t_stage;
        v_run_id    NUMBER := TRUNC(DBMS_RANDOM.VALUE(10, 99));
        v_read      NUMBER := 0;
        v_loaded    NUMBER := 0;
        v_rejected  NUMBER := 0;
        v_type_id   NUMBER;
        v_loc_id    NUMBER;
        v_user      VARCHAR2(50);
    BEGIN
        pkg_security.check_access(p_user_id, 'System Administrator', v_user);

        OPEN c_stage;
        LOOP
            FETCH c_stage BULK COLLECT INTO v_batch LIMIT 1000;
            EXIT WHEN v_batch.COUNT = 0;
            v_read := v_read + v_batch.COUNT;

            FOR i IN 1 .. v_batch.COUNT LOOP
                IF v_batch(i).wpdx_id IS NULL THEN
                    INSERT INTO load_rejects (load_run_id, reason, raw_wpdx_id, raw_district, raw_type)
                    VALUES (v_run_id, 'MISSING_WPDX_ID', v_batch(i).wpdx_id, v_batch(i).district_name, v_batch(i).facility_type);
                    v_rejected := v_rejected + 1;
                ELSIF v_batch(i).facility_type IS NULL THEN
                    INSERT INTO load_rejects (load_run_id, reason, raw_wpdx_id, raw_district, raw_type)
                    VALUES (v_run_id, 'MISSING_FACILITY_TYPE', v_batch(i).wpdx_id, v_batch(i).district_name, NULL);
                    v_rejected := v_rejected + 1;
                ELSE
                    BEGIN
                        MERGE INTO facility_types ft
                        USING (SELECT v_batch(i).facility_type AS tname, v_batch(i).water_source AS wsrc FROM dual) s
                        ON (ft.type_name = s.tname)
                        WHEN NOT MATCHED THEN
                            INSERT (type_name, water_source) VALUES (s.tname, s.wsrc);

                        SELECT type_id INTO v_type_id
                        FROM facility_types
                        WHERE type_name = v_batch(i).facility_type;

                        INSERT INTO locations (country, region, district, latitude, longitude)
                        VALUES (NVL(v_batch(i).country_name, 'Rwanda'), v_batch(i).region_name, v_batch(i).district_name, v_batch(i).latitude, v_batch(i).longitude)
                        RETURNING location_id INTO v_loc_id;

                        INSERT INTO water_facilities (wpdx_code, type_id, location_id, install_year)
                        VALUES (v_batch(i).wpdx_id, v_type_id, v_loc_id, v_batch(i).install_year);
                        v_loaded := v_loaded + 1;
                    EXCEPTION
                        WHEN DUP_VAL_ON_INDEX THEN
                            INSERT INTO load_rejects (load_run_id, reason, raw_wpdx_id, raw_district, raw_type)
                            VALUES (v_run_id, 'DUPLICATE_ROW', v_batch(i).wpdx_id, v_batch(i).district_name, v_batch(i).facility_type);
                            v_rejected := v_rejected + 1;
                    END;
                END IF;
            END LOOP;
        END LOOP;
        CLOSE c_stage;
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Load run ' || v_run_id || ' completed.');
        DBMS_OUTPUT.PUT_LINE('Rows read from staging ...... ' || v_read);
        DBMS_OUTPUT.PUT_LINE('Rows loaded into FACILITIES . ' || v_loaded);
        DBMS_OUTPUT.PUT_LINE('Rows rejected ............... ' || v_rejected);
    END run;
END pkg_load;
/

-- 4. CORE WATER OPERATIONS PACKAGE
CREATE OR REPLACE PACKAGE pkg_water_ops AS
    PROCEDURE submit_fault(
        p_user_id       IN NUMBER,
        p_facility_id   IN NUMBER,
        p_fault_type_id IN NUMBER,
        p_severity      IN NUMBER,
        p_desc          IN VARCHAR2
    );
    PROCEDURE assign_technician(
        p_user_id   IN NUMBER,
        p_report_id IN NUMBER,
        p_tech_id   IN NUMBER
    );
    PROCEDURE complete_repair(
        p_user_id IN NUMBER,
        p_task_id IN NUMBER,
        p_cost    IN NUMBER,
        p_notes   IN VARCHAR2
    );
END pkg_water_ops;
/

CREATE OR REPLACE PACKAGE BODY pkg_water_ops AS
    PROCEDURE submit_fault(
        p_user_id       IN NUMBER,
        p_facility_id   IN NUMBER,
        p_fault_type_id IN NUMBER,
        p_severity      IN NUMBER,
        p_desc          IN VARCHAR2
    ) IS
        v_user   VARCHAR2(50);
        v_pop    NUMBER;
        v_score  NUMBER;
        v_rep_id NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'Community Member', v_user);

        IF p_severity < pkg_rules.c_min_severity OR p_severity > pkg_rules.c_max_severity THEN
            RAISE_APPLICATION_ERROR(-20011, 'Severity must be between ' || pkg_rules.c_min_severity || ' and ' || pkg_rules.c_max_severity || ' (rule R2).');
        END IF;

        SELECT population_served INTO v_pop
        FROM water_facilities
        WHERE facility_id = p_facility_id;

        v_score := (p_severity * 15) + LEAST(ROUND(v_pop / 100), 40);

        INSERT INTO fault_reports (facility_id, reported_by, fault_type_id, severity, priority_score, description)
        VALUES (p_facility_id, p_user_id, p_fault_type_id, p_severity, v_score, p_desc)
        RETURNING report_id INTO v_rep_id;

        INSERT INTO audit_log (changed_by, action, table_name, record_id, new_value)
        VALUES (v_user, 'INSERT', 'FAULT_REPORTS', v_rep_id, 'Score: ' || v_score);

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Fault saved (id ' || v_rep_id || '). Priority Score: ' || v_score);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20012, 'Water facility ID ' || p_facility_id || ' does not exist (rule R3).');
    END submit_fault;

    PROCEDURE assign_technician(
        p_user_id   IN NUMBER,
        p_report_id IN NUMBER,
        p_tech_id   IN NUMBER
    ) IS
        v_user    VARCHAR2(50);
        v_avail   VARCHAR2(20);
        v_task_id NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'Maintenance Officer', v_user);

        SELECT availability INTO v_avail
        FROM technicians
        WHERE tech_id = p_tech_id;

        IF v_avail != 'AVAILABLE' THEN
            RAISE_APPLICATION_ERROR(-20015, 'Technician is currently BUSY and cannot be assigned (rule R5).');
        END IF;

        INSERT INTO maintenance_tasks (report_id, tech_id, assigned_by)
        VALUES (p_report_id, p_tech_id, p_user_id)
        RETURNING task_id INTO v_task_id;

        UPDATE fault_reports
        SET status = 'IN_PROGRESS'
        WHERE report_id = p_report_id;

        INSERT INTO audit_log (changed_by, action, table_name, record_id, new_value)
        VALUES (v_user, 'ASSIGN', 'MAINTENANCE_TASKS', v_task_id, 'Tech ID ' || p_tech_id);

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Task ' || v_task_id || ' assigned by ' || v_user);
    END assign_technician;

    PROCEDURE complete_repair(
        p_user_id IN NUMBER,
        p_task_id IN NUMBER,
        p_cost    IN NUMBER,
        p_notes   IN VARCHAR2
    ) IS
        v_user      VARCHAR2(50);
        v_repair_id NUMBER;
    BEGIN
        pkg_security.check_access(p_user_id, 'Technician', v_user);

        IF p_cost < 0 OR p_cost > pkg_rules.c_max_repair_cost THEN
            RAISE_APPLICATION_ERROR(-20016, 'Repair cost exceeds officer limit of ' || pkg_rules.c_max_repair_cost || ' (rule R6).');
        END IF;

        INSERT INTO repair_records (task_id, repair_cost, work_notes)
        VALUES (p_task_id, p_cost, p_notes)
        RETURNING repair_id INTO v_repair_id;

        INSERT INTO audit_log (changed_by, action, table_name, record_id, new_value)
        VALUES (v_user, 'COMPLETE', 'REPAIR_RECORDS', v_repair_id, 'Cost: ' || p_cost);

        COMMIT;
    END complete_repair;
END pkg_water_ops;
/
