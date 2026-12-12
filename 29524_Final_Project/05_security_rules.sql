-- =====================================================================
-- Urban Waste & Recycling Monitoring System
-- 05_security_rules.sql : roles, access control, business rules,
--                         triggers, history and the user-action package
-- Run AFTER 04_loader.sql (cities must be loaded). Run with F5.
-- Safe to run again.
--
-- ROLES (3):   ADMIN     manages users, settings, sees everything
--              OPERATOR  control center: readings, truck assignment
--              DRIVER    sees own tasks and confirms collections
-- Every action procedure takes the username first and checks, in PL/SQL:
--   user exists  ->  account ACTIVE  ->  role allowed for that action
--
-- BUSINESS RULES enforced (error codes in brackets):
--   R1  Fill level must be 0-100                       (-20010, trigger)
--   R2  Weight cannot be negative                      (-20011, trigger)
--   R3  A bin can have only one open collection task   (-20021)
--   R4  Truck must be approved for the bin's category  (-20022, trigger)
--   R5  Only AVAILABLE trucks can be assigned          (-20023, trigger)
--   R6  Only a FULL (RED) bin can be assigned          (-20026, trigger)
--   R7  A closed task cannot be changed                (-20024, trigger)
--   R8  A driver can close only his own truck's tasks  (-20025)
--   R9  FULL threshold must be higher than NEARLY_FULL (-20032)
--   R10 Inactive users cannot do anything              (-20002)
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ---------------------------------------------------------------------
-- 1. Which role may do which action
-- ---------------------------------------------------------------------
BEGIN
  EXECUTE IMMEDIATE 'CREATE TABLE role_permissions (
    role_name    VARCHAR2(20) NOT NULL,
    action_name  VARCHAR2(40) NOT NULL,
    CONSTRAINT pk_role_permissions PRIMARY KEY (role_name, action_name),
    CONSTRAINT ck_perm_role CHECK (role_name IN (''ADMIN'',''OPERATOR'',''DRIVER''))
  )';
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE != -955 THEN RAISE; END IF;   -- ignore "table already exists"
END;
/

DELETE FROM role_permissions;
INSERT INTO role_permissions VALUES ('ADMIN','MANAGE_USERS');
INSERT INTO role_permissions VALUES ('ADMIN','CHANGE_SETTINGS');
INSERT INTO role_permissions VALUES ('ADMIN','RECORD_READING');
INSERT INTO role_permissions VALUES ('ADMIN','ASSIGN_TRUCK');
INSERT INTO role_permissions VALUES ('ADMIN','CANCEL_TASK');
INSERT INTO role_permissions VALUES ('ADMIN','COMPLETE_COLLECTION');
INSERT INTO role_permissions VALUES ('ADMIN','VIEW_DASHBOARD');
INSERT INTO role_permissions VALUES ('ADMIN','VIEW_FULL_BINS');
INSERT INTO role_permissions VALUES ('ADMIN','VIEW_MY_TASKS');
INSERT INTO role_permissions VALUES ('ADMIN','VIEW_AUDIT');
INSERT INTO role_permissions VALUES ('ADMIN','VIEW_REPORTS');
INSERT INTO role_permissions VALUES ('ADMIN','RUN_LOAD');
INSERT INTO role_permissions VALUES ('OPERATOR','RECORD_READING');
INSERT INTO role_permissions VALUES ('OPERATOR','ASSIGN_TRUCK');
INSERT INTO role_permissions VALUES ('OPERATOR','CANCEL_TASK');
INSERT INTO role_permissions VALUES ('OPERATOR','VIEW_DASHBOARD');
INSERT INTO role_permissions VALUES ('OPERATOR','VIEW_FULL_BINS');
INSERT INTO role_permissions VALUES ('OPERATOR','VIEW_REPORTS');
INSERT INTO role_permissions VALUES ('DRIVER','COMPLETE_COLLECTION');
INSERT INTO role_permissions VALUES ('DRIVER','VIEW_MY_TASKS');
INSERT INTO role_permissions VALUES ('DRIVER','VIEW_FULL_BINS');
COMMIT;

-- ---------------------------------------------------------------------
-- 2. Demo data for the live-monitoring part (users, trucks, bins)
--    Bins are placed in 5 cities that exist in the real dataset.
-- ---------------------------------------------------------------------
INSERT INTO app_users (username, full_name, role_name, status)
SELECT s.u, s.n, s.r, s.st
FROM (SELECT 'admin_divin'    u, 'Ishimwe Divin'   n, 'ADMIN'    r, 'ACTIVE'   st FROM dual UNION ALL
      SELECT 'operator_aline',   'Aline Uwase',      'OPERATOR',    'ACTIVE'      FROM dual UNION ALL
      SELECT 'driver_jean',      'Jean Habimana',    'DRIVER',      'ACTIVE'      FROM dual UNION ALL
      SELECT 'driver_marie',     'Marie Mukamana',   'DRIVER',      'ACTIVE'      FROM dual UNION ALL
      SELECT 'driver_paul',      'Paul Nsengiyumva', 'DRIVER',      'ACTIVE'      FROM dual UNION ALL
      SELECT 'driver_old',       'Old Driver',       'DRIVER',      'INACTIVE'    FROM dual) s
WHERE NOT EXISTS (SELECT 1 FROM app_users a WHERE a.username = s.u);

INSERT INTO trucks (plate_number, capacity_kg, status)
SELECT s.p, s.c, 'AVAILABLE'
FROM (SELECT 'TRK-01' p, 8000 c FROM dual UNION ALL
      SELECT 'TRK-02', 5000 FROM dual UNION ALL
      SELECT 'TRK-03', 6000 FROM dual) s
WHERE NOT EXISTS (SELECT 1 FROM trucks t WHERE t.plate_number = s.p);

-- which waste categories each truck may carry
INSERT INTO truck_categories (truck_id, category_id)
SELECT t.truck_id, c.category_id
FROM (SELECT 'TRK-01' p, 'Organic' cat FROM dual UNION ALL SELECT 'TRK-01','Recyclable' FROM dual UNION ALL
      SELECT 'TRK-01','General' FROM dual UNION ALL
      SELECT 'TRK-02','Hazardous' FROM dual UNION ALL SELECT 'TRK-02','Electronic' FROM dual UNION ALL
      SELECT 'TRK-02','Liquid' FROM dual UNION ALL
      SELECT 'TRK-03','Organic' FROM dual UNION ALL SELECT 'TRK-03','Recyclable' FROM dual UNION ALL
      SELECT 'TRK-03','General' FROM dual UNION ALL SELECT 'TRK-03','Electronic' FROM dual) m
JOIN trucks t ON t.plate_number = m.p
JOIN waste_categories c ON c.category_name = m.cat
WHERE NOT EXISTS (SELECT 1 FROM truck_categories x
                  WHERE x.truck_id = t.truck_id AND x.category_id = c.category_id);

INSERT INTO drivers (user_id, truck_id, phone)
SELECT u.user_id, t.truck_id, m.ph
FROM (SELECT 'driver_jean' un, 'TRK-01' p, '0788000001' ph FROM dual UNION ALL
      SELECT 'driver_marie', 'TRK-02', '0788000002' FROM dual UNION ALL
      SELECT 'driver_paul',  'TRK-03', '0788000003' FROM dual UNION ALL
      SELECT 'driver_old',   'TRK-01', '0788000009' FROM dual) m
JOIN app_users u ON u.username = m.un
JOIN trucks t ON t.plate_number = m.p
WHERE NOT EXISTS (SELECT 1 FROM drivers d WHERE d.user_id = u.user_id);

INSERT INTO areas (area_name, district)
SELECT c.city_name, c.state_name FROM cities c
WHERE c.city_name IN ('Mumbai','Delhi','Bangalore','Pune','Chennai')
  AND NOT EXISTS (SELECT 1 FROM areas a WHERE a.area_name = c.city_name);

INSERT INTO bins (bin_code, area_id, category_id, latitude, longitude, capacity_liters)
SELECT s.code, a.area_id, w.category_id, s.lat, s.lon, s.cap
FROM (SELECT 'BIN-001' code,'Mumbai' city,'Organic' cat, 19.0760 lat, 72.8777 lon, 240 cap FROM dual UNION ALL
      SELECT 'BIN-002','Mumbai','Recyclable', 19.0896, 72.8656, 240 FROM dual UNION ALL
      SELECT 'BIN-003','Mumbai','Hazardous',  19.0728, 72.8826, 120 FROM dual UNION ALL
      SELECT 'BIN-004','Delhi','General',     28.6139, 77.2090, 360 FROM dual UNION ALL
      SELECT 'BIN-005','Delhi','Electronic',  28.6304, 77.2177, 120 FROM dual UNION ALL
      SELECT 'BIN-006','Delhi','Organic',     28.6448, 77.2167, 240 FROM dual UNION ALL
      SELECT 'BIN-007','Bangalore','Recyclable', 12.9716, 77.5946, 240 FROM dual UNION ALL
      SELECT 'BIN-008','Pune','General',      18.5204, 73.8567, 360 FROM dual UNION ALL
      SELECT 'BIN-009','Chennai','Liquid',    13.0827, 80.2707, 200 FROM dual UNION ALL
      SELECT 'BIN-010','Chennai','Organic',   13.0674, 80.2376, 240 FROM dual) s
JOIN areas a ON a.area_name = s.city
JOIN waste_categories w ON w.category_name = s.cat
WHERE NOT EXISTS (SELECT 1 FROM bins b WHERE b.bin_code = s.code);
COMMIT;

-- ---------------------------------------------------------------------
-- 3. SECURITY package: checks who you are and what you may do
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_security AS
  PROCEDURE check_access(p_username IN VARCHAR2, p_action IN VARCHAR2);
  FUNCTION  current_app_user RETURN VARCHAR2;
END pkg_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_security AS
  g_user VARCHAR2(50);   -- the application user of the current session

  PROCEDURE check_access(p_username IN VARCHAR2, p_action IN VARCHAR2) IS
    v_role   app_users.role_name%TYPE;
    v_status app_users.status%TYPE;
    v_cnt    PLS_INTEGER;
  BEGIN
    BEGIN
      SELECT role_name, status INTO v_role, v_status
      FROM app_users WHERE LOWER(username) = LOWER(p_username);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001,
          'Access denied: user ''' || p_username || ''' does not exist.');
    END;

    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Access denied: account ''' || p_username || ''' is inactive.');
    END IF;

    SELECT COUNT(*) INTO v_cnt FROM role_permissions
    WHERE role_name = v_role AND action_name = p_action;
    IF v_cnt = 0 THEN
      RAISE_APPLICATION_ERROR(-20003,
        'Access denied: role ' || v_role || ' is not allowed to do ' || p_action || '.');
    END IF;

    g_user := LOWER(p_username);   -- remembered for the history log
  END check_access;

  FUNCTION current_app_user RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(g_user, SYS_CONTEXT('USERENV', 'SESSION_USER'));
  END current_app_user;
END pkg_security;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- 4. OPERATIONS package: every user action, with role check + rules
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_waste_ops AS
  -- helpers used by the triggers
  FUNCTION  get_setting(p_name IN VARCHAR2) RETURN NUMBER;
  FUNCTION  get_bin_color(p_fill IN NUMBER, p_temp IN NUMBER DEFAULT NULL) RETURN VARCHAR2;
  PROCEDURE raise_alert(p_bin_id IN NUMBER, p_type IN VARCHAR2, p_msg IN VARCHAR2);
  -- admin actions
  PROCEDURE add_user(p_user IN VARCHAR2, p_username IN VARCHAR2,
                     p_full_name IN VARCHAR2, p_role IN VARCHAR2);
  PROCEDURE set_user_status(p_user IN VARCHAR2, p_username IN VARCHAR2, p_status IN VARCHAR2);
  PROCEDURE set_threshold(p_user IN VARCHAR2, p_name IN VARCHAR2, p_value IN NUMBER);
  -- operator actions
  PROCEDURE record_reading(p_user IN VARCHAR2, p_bin_code IN VARCHAR2, p_fill IN NUMBER,
                           p_weight IN NUMBER DEFAULT NULL, p_temp IN NUMBER DEFAULT NULL);
  PROCEDURE assign_truck(p_user IN VARCHAR2, p_bin_code IN VARCHAR2,
                         p_plate IN VARCHAR2 DEFAULT NULL);
  PROCEDURE cancel_task(p_user IN VARCHAR2, p_task_id IN NUMBER);
  -- driver action
  PROCEDURE complete_collection(p_user IN VARCHAR2, p_task_id IN NUMBER, p_weight_kg IN NUMBER);
  -- views of the system (printed with DBMS_OUTPUT)
  PROCEDURE show_dashboard(p_user IN VARCHAR2);
  PROCEDURE show_full_bins(p_user IN VARCHAR2);
  PROCEDURE show_my_tasks(p_user IN VARCHAR2);
  PROCEDURE show_audit(p_user IN VARCHAR2, p_rows IN NUMBER DEFAULT 10);
END pkg_waste_ops;
/

CREATE OR REPLACE PACKAGE BODY pkg_waste_ops AS

  PROCEDURE p(p_text IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_text);
  END p;

  FUNCTION get_setting(p_name IN VARCHAR2) RETURN NUMBER IS
    v_val NUMBER;
  BEGIN
    SELECT setting_value INTO v_val FROM system_settings WHERE setting_name = p_name;
    RETURN v_val;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20031, 'Setting not found: ' || p_name);
  END get_setting;

  -- RED when full or too hot, YELLOW when filling up, GREEN when it has space
  FUNCTION get_bin_color(p_fill IN NUMBER, p_temp IN NUMBER DEFAULT NULL) RETURN VARCHAR2 IS
  BEGIN
    IF p_fill >= get_setting('FULL_THRESHOLD_PCT')
       OR (p_temp IS NOT NULL AND p_temp > get_setting('MAX_TEMPERATURE_C')) THEN
      RETURN 'RED';
    ELSIF p_fill >= get_setting('NEARLY_FULL_THRESHOLD_PCT') THEN
      RETURN 'YELLOW';
    END IF;
    RETURN 'GREEN';
  END get_bin_color;

  -- create an alert, but only if the same alert is not already open
  PROCEDURE raise_alert(p_bin_id IN NUMBER, p_type IN VARCHAR2, p_msg IN VARCHAR2) IS
    v_cnt PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO v_cnt FROM alerts
    WHERE bin_id = p_bin_id AND alert_type = p_type AND status = 'OPEN';
    IF v_cnt = 0 THEN
      INSERT INTO alerts (bin_id, alert_type, message) VALUES (p_bin_id, p_type, p_msg);
    END IF;
  END raise_alert;

  FUNCTION bin_id_of(p_bin_code IN VARCHAR2) RETURN NUMBER IS
    v_id NUMBER;
  BEGIN
    SELECT bin_id INTO v_id FROM bins WHERE bin_code = p_bin_code;
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20030, 'Bin not found: ' || p_bin_code);
  END bin_id_of;

  -- ============================ ADMIN ================================
  PROCEDURE add_user(p_user IN VARCHAR2, p_username IN VARCHAR2,
                     p_full_name IN VARCHAR2, p_role IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user, 'MANAGE_USERS');
    IF UPPER(p_role) NOT IN ('ADMIN', 'OPERATOR', 'DRIVER') THEN
      RAISE_APPLICATION_ERROR(-20040, 'Invalid role: ' || p_role || '. Use ADMIN, OPERATOR or DRIVER.');
    END IF;
    BEGIN
      INSERT INTO app_users (username, full_name, role_name)
      VALUES (LOWER(TRIM(p_username)), p_full_name, UPPER(p_role));
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20041, 'Username already exists: ' || p_username);
    END;
    COMMIT;
    p('User created: ' || p_username || ' (' || UPPER(p_role) || ')');
  END add_user;

  PROCEDURE set_user_status(p_user IN VARCHAR2, p_username IN VARCHAR2, p_status IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user, 'MANAGE_USERS');
    IF UPPER(p_status) NOT IN ('ACTIVE', 'INACTIVE') THEN
      RAISE_APPLICATION_ERROR(-20042, 'Status must be ACTIVE or INACTIVE.');
    END IF;
    UPDATE app_users SET status = UPPER(p_status) WHERE LOWER(username) = LOWER(p_username);
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'User does not exist: ' || p_username);
    END IF;
    COMMIT;
    p('User ' || p_username || ' is now ' || UPPER(p_status));
  END set_user_status;

  PROCEDURE set_threshold(p_user IN VARCHAR2, p_name IN VARCHAR2, p_value IN NUMBER) IS
    v_full   NUMBER;
    v_nearly NUMBER;
  BEGIN
    pkg_security.check_access(p_user, 'CHANGE_SETTINGS');
    v_full   := get_setting('FULL_THRESHOLD_PCT');
    v_nearly := get_setting('NEARLY_FULL_THRESHOLD_PCT');
    IF p_name = 'FULL_THRESHOLD_PCT'        THEN v_full   := p_value; END IF;
    IF p_name = 'NEARLY_FULL_THRESHOLD_PCT' THEN v_nearly := p_value; END IF;
    IF v_nearly >= v_full THEN
      RAISE_APPLICATION_ERROR(-20032,
        'Rule violated: the FULL threshold must be higher than the NEARLY_FULL threshold.');
    END IF;
    UPDATE system_settings SET setting_value = p_value WHERE setting_name = p_name;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20031, 'Setting not found: ' || p_name);
    END IF;
    COMMIT;
    p('Setting ' || p_name || ' changed to ' || p_value);
  END set_threshold;

  -- =========================== OPERATOR ==============================
  PROCEDURE record_reading(p_user IN VARCHAR2, p_bin_code IN VARCHAR2, p_fill IN NUMBER,
                           p_weight IN NUMBER DEFAULT NULL, p_temp IN NUMBER DEFAULT NULL) IS
    v_bin_id NUMBER;
    v_status VARCHAR2(10);
  BEGIN
    pkg_security.check_access(p_user, 'RECORD_READING');
    v_bin_id := bin_id_of(p_bin_code);
    INSERT INTO sensor_readings (bin_id, fill_level_pct, weight_kg, temperature_c)
    VALUES (v_bin_id, p_fill, p_weight, p_temp);     -- triggers update status and alerts
    SELECT status INTO v_status FROM bins WHERE bin_id = v_bin_id;
    COMMIT;
    p('Reading saved for ' || p_bin_code || ': fill ' || p_fill || '% -> bin is ' || v_status);
  END record_reading;

  PROCEDURE assign_truck(p_user IN VARCHAR2, p_bin_code IN VARCHAR2,
                         p_plate IN VARCHAR2 DEFAULT NULL) IS
    v_bin_id   NUMBER;
    v_cat_id   NUMBER;
    v_cat_name VARCHAR2(60);
    v_truck_id NUMBER;
    v_plate    VARCHAR2(20);
    v_user_id  NUMBER;
    v_task_id  NUMBER;
    v_open     PLS_INTEGER;
  BEGIN
    pkg_security.check_access(p_user, 'ASSIGN_TRUCK');
    v_bin_id := bin_id_of(p_bin_code);
    SELECT b.category_id, c.category_name INTO v_cat_id, v_cat_name
    FROM bins b JOIN waste_categories c ON c.category_id = b.category_id
    WHERE b.bin_id = v_bin_id;

    SELECT COUNT(*) INTO v_open FROM collection_tasks
    WHERE bin_id = v_bin_id AND status = 'ASSIGNED';
    IF v_open > 0 THEN
      RAISE_APPLICATION_ERROR(-20021,
        'Rule violated: bin ' || p_bin_code || ' already has an open collection task.');
    END IF;

    IF p_plate IS NOT NULL THEN
      BEGIN
        SELECT truck_id INTO v_truck_id FROM trucks WHERE plate_number = p_plate;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20028, 'Truck not found: ' || p_plate);
      END;
    ELSE
      -- automatic choice: the biggest AVAILABLE truck approved for this waste category
      BEGIN
        SELECT truck_id INTO v_truck_id FROM (
          SELECT t.truck_id FROM trucks t
          JOIN truck_categories tc ON tc.truck_id = t.truck_id
          WHERE tc.category_id = v_cat_id AND t.status = 'AVAILABLE'
          ORDER BY t.capacity_kg DESC)
        WHERE ROWNUM = 1;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20027,
            'No available truck is approved for ' || v_cat_name || ' waste.');
      END;
    END IF;

    SELECT user_id INTO v_user_id FROM app_users WHERE LOWER(username) = LOWER(p_user);
    BEGIN
      INSERT INTO collection_tasks (bin_id, truck_id, assigned_by)
      VALUES (v_bin_id, v_truck_id, v_user_id)
      RETURNING task_id INTO v_task_id;           -- trigger checks rules R4, R5, R6
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20021,
          'Rule violated: bin ' || p_bin_code || ' already has an open collection task.');
    END;
    COMMIT;

    SELECT plate_number INTO v_plate FROM trucks WHERE truck_id = v_truck_id;
    p('Task ' || v_task_id || ' created: truck ' || v_plate || ' -> bin ' || p_bin_code ||
      ' (' || v_cat_name || ')');
    FOR d IN (SELECT u.full_name FROM drivers dr JOIN app_users u ON u.user_id = dr.user_id
              WHERE dr.truck_id = v_truck_id AND u.status = 'ACTIVE') LOOP
      p('NOTIFICATION to driver ' || d.full_name || ': please collect bin ' || p_bin_code ||
        ' (' || v_cat_name || ') - task ' || v_task_id);
    END LOOP;
  END assign_truck;

  PROCEDURE cancel_task(p_user IN VARCHAR2, p_task_id IN NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user, 'CANCEL_TASK');
    UPDATE collection_tasks SET status = 'CANCELLED' WHERE task_id = p_task_id;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20029, 'Task not found: ' || p_task_id);
    END IF;
    COMMIT;
    p('Task ' || p_task_id || ' cancelled.');
  END cancel_task;

  -- ============================ DRIVER ===============================
  PROCEDURE complete_collection(p_user IN VARCHAR2, p_task_id IN NUMBER, p_weight_kg IN NUMBER) IS
    v_bin_id       NUMBER;
    v_task_truck   NUMBER;
    v_status       VARCHAR2(12);
    v_role         VARCHAR2(20);
    v_driver_truck NUMBER;
    v_cat_name     VARCHAR2(60);
    v_site_id      NUMBER;
    v_site_name    VARCHAR2(150);
    v_outcome      VARCHAR2(15);
  BEGIN
    pkg_security.check_access(p_user, 'COMPLETE_COLLECTION');
    IF p_weight_kg IS NULL OR p_weight_kg < 0 THEN
      RAISE_APPLICATION_ERROR(-20012, 'Rule violated: collected weight cannot be negative.');
    END IF;

    BEGIN
      SELECT bin_id, truck_id, status INTO v_bin_id, v_task_truck, v_status
      FROM collection_tasks WHERE task_id = p_task_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20029, 'Task not found: ' || p_task_id);
    END;

    IF v_status <> 'ASSIGNED' THEN
      RAISE_APPLICATION_ERROR(-20024,
        'Rule violated: task ' || p_task_id || ' is already ' || v_status || ' and cannot be changed.');
    END IF;

    SELECT u.role_name, d.truck_id INTO v_role, v_driver_truck
    FROM app_users u LEFT JOIN drivers d ON d.user_id = u.user_id
    WHERE LOWER(u.username) = LOWER(p_user);
    IF v_role = 'DRIVER' AND NVL(v_driver_truck, -1) <> v_task_truck THEN
      RAISE_APPLICATION_ERROR(-20025,
        'Rule violated: task ' || p_task_id || ' belongs to another truck.');
    END IF;

    SELECT c.category_name, c.site_id, s.site_name INTO v_cat_name, v_site_id, v_site_name
    FROM bins b JOIN waste_categories c ON c.category_id = b.category_id
                JOIN disposal_sites s   ON s.site_id = c.site_id
    WHERE b.bin_id = v_bin_id;

    v_outcome := CASE v_cat_name
                   WHEN 'Organic'    THEN 'COMPOSTED'
                   WHEN 'Recyclable' THEN 'RECYCLED'
                   WHEN 'Electronic' THEN 'RECOVERED'
                   WHEN 'General'    THEN 'LANDFILLED'
                   ELSE 'TREATED' END;

    UPDATE collection_tasks
       SET status = 'COLLECTED', collected_at = SYSTIMESTAMP, weight_collected_kg = p_weight_kg
     WHERE task_id = p_task_id;                -- trigger resets the bin and frees the truck

    INSERT INTO waste_outcomes (task_id, outcome, site_id) VALUES (p_task_id, v_outcome, v_site_id);
    COMMIT;
    p('Collection confirmed for task ' || p_task_id || ': ' || p_weight_kg || ' kg of ' ||
      v_cat_name || ' waste. Take it to: ' || v_site_name || ' (' || v_outcome || ').');
    p('The bin was reset to GREEN and the truck is available again.');
  END complete_collection;

  -- ====================== SCREENS (DBMS_OUTPUT) ======================
  PROCEDURE show_dashboard(p_user IN VARCHAR2) IS
    v_open   PLS_INTEGER;
    v_avail  PLS_INTEGER;
    v_alerts PLS_INTEGER;
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_DASHBOARD');
    p('============ DASHBOARD (' || TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI') || ') ============');
    FOR r IN (SELECT status, COUNT(*) n FROM bins GROUP BY status ORDER BY status) LOOP
      p(RPAD(r.status, 10) || ' bins: ' || r.n);
    END LOOP;
    SELECT COUNT(*) INTO v_open   FROM collection_tasks WHERE status = 'ASSIGNED';
    SELECT COUNT(*) INTO v_avail  FROM trucks WHERE status = 'AVAILABLE';
    SELECT COUNT(*) INTO v_alerts FROM alerts WHERE status = 'OPEN';
    p('Open collection tasks: ' || v_open || ' | Available trucks: ' || v_avail ||
      ' | Open alerts: ' || v_alerts);
    p('--- Areas with RED bins ---');
    FOR r IN (SELECT a.area_name, COUNT(*) n FROM bins b JOIN areas a ON a.area_id = b.area_id
              WHERE b.status = 'RED' GROUP BY a.area_name ORDER BY n DESC) LOOP
      p(RPAD(r.area_name, 15) || r.n || ' full bin(s)');
    END LOOP;
  END show_dashboard;

  PROCEDURE show_full_bins(p_user IN VARCHAR2) IS
    CURSOR c IS
      SELECT b.bin_code, a.area_name, w.category_name, b.fill_level_pct,
             (SELECT COUNT(*) FROM collection_tasks t
               WHERE t.bin_id = b.bin_id AND t.status = 'ASSIGNED') AS has_task
      FROM bins b JOIN areas a ON a.area_id = b.area_id
                  JOIN waste_categories w ON w.category_id = b.category_id
      WHERE b.status = 'RED'
      ORDER BY b.fill_level_pct DESC;
    v_n PLS_INTEGER := 0;
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_FULL_BINS');
    p('=========== BINS TO COLLECT (most full first) ===========');
    FOR r IN c LOOP
      v_n := v_n + 1;
      p(v_n || '. ' || RPAD(r.bin_code, 8) || RPAD(r.area_name, 12) || RPAD(r.category_name, 12) ||
        LPAD(r.fill_level_pct || '%', 6) || CASE WHEN r.has_task > 0 THEN '  [truck assigned]' ELSE '  [WAITING]' END);
    END LOOP;
    IF v_n = 0 THEN p('No full bins right now.'); END IF;
  END show_full_bins;

  PROCEDURE show_my_tasks(p_user IN VARCHAR2) IS
    v_n PLS_INTEGER := 0;
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_MY_TASKS');
    p('=========== TASKS FOR ' || UPPER(p_user) || ' ===========');
    FOR r IN (SELECT t.task_id, b.bin_code, a.area_name, w.category_name, s.site_name
              FROM collection_tasks t
              JOIN drivers d ON d.truck_id = t.truck_id
              JOIN app_users u ON u.user_id = d.user_id
              JOIN bins b ON b.bin_id = t.bin_id
              JOIN areas a ON a.area_id = b.area_id
              JOIN waste_categories w ON w.category_id = b.category_id
              JOIN disposal_sites s ON s.site_id = w.site_id
              WHERE LOWER(u.username) = LOWER(p_user) AND t.status = 'ASSIGNED'
              ORDER BY t.task_id) LOOP
      v_n := v_n + 1;
      p('Task ' || r.task_id || ': collect ' || r.bin_code || ' in ' || r.area_name ||
        ' (' || r.category_name || ') -> deliver to ' || r.site_name);
    END LOOP;
    IF v_n = 0 THEN p('No open tasks.'); END IF;
  END show_my_tasks;

  PROCEDURE show_audit(p_user IN VARCHAR2, p_rows IN NUMBER DEFAULT 10) IS
  BEGIN
    pkg_security.check_access(p_user, 'VIEW_AUDIT');
    p('=========== LAST ' || p_rows || ' CHANGES (history) ===========');
    FOR r IN (SELECT * FROM (SELECT * FROM audit_log ORDER BY audit_id DESC)
              WHERE ROWNUM <= p_rows) LOOP
      p(TO_CHAR(r.changed_at, 'MM-DD HH24:MI:SS') || ' | ' || RPAD(r.changed_by, 15) || ' | ' ||
        RPAD(r.table_name, 17) || ' | ' || r.action || ' | ' || r.record_id || ' | ' ||
        r.old_value || ' -> ' || r.new_value);
    END LOOP;
  END show_audit;

END pkg_waste_ops;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- 5. TRIGGERS (automatic actions)
-- ---------------------------------------------------------------------

-- T1 (blocks): refuse impossible sensor values with a clear message
CREATE OR REPLACE TRIGGER trg_reading_validate
BEFORE INSERT ON sensor_readings
FOR EACH ROW
BEGIN
  IF :NEW.fill_level_pct IS NULL OR :NEW.fill_level_pct NOT BETWEEN 0 AND 100 THEN
    RAISE_APPLICATION_ERROR(-20010,
      'Rule violated: fill level must be between 0 and 100 (received ' ||
      NVL(TO_CHAR(:NEW.fill_level_pct), 'nothing') || ').');
  END IF;
  IF :NEW.weight_kg IS NOT NULL AND :NEW.weight_kg < 0 THEN
    RAISE_APPLICATION_ERROR(-20011, 'Rule violated: weight cannot be negative.');
  END IF;
END;
/

-- T2 (updates status + creates alerts): a new reading sets the bin color
CREATE OR REPLACE TRIGGER trg_reading_status
AFTER INSERT ON sensor_readings
FOR EACH ROW
DECLARE
  v_color  VARCHAR2(10);
  v_full   NUMBER;
  v_nearly NUMBER;
  v_maxt   NUMBER;
BEGIN
  v_full   := pkg_waste_ops.get_setting('FULL_THRESHOLD_PCT');
  v_nearly := pkg_waste_ops.get_setting('NEARLY_FULL_THRESHOLD_PCT');
  v_maxt   := pkg_waste_ops.get_setting('MAX_TEMPERATURE_C');
  v_color  := pkg_waste_ops.get_bin_color(:NEW.fill_level_pct, :NEW.temperature_c);

  UPDATE bins SET fill_level_pct = :NEW.fill_level_pct, status = v_color
   WHERE bin_id = :NEW.bin_id;

  IF :NEW.fill_level_pct >= v_full THEN
    pkg_waste_ops.raise_alert(:NEW.bin_id, 'FULL',
      'Bin is full (' || :NEW.fill_level_pct || '%) - collection needed');
  ELSIF :NEW.fill_level_pct >= v_nearly THEN
    pkg_waste_ops.raise_alert(:NEW.bin_id, 'NEARLY_FULL',
      'Bin is filling up (' || :NEW.fill_level_pct || '%)');
  END IF;
  IF :NEW.temperature_c IS NOT NULL AND :NEW.temperature_c > v_maxt THEN
    pkg_waste_ops.raise_alert(:NEW.bin_id, 'CONDITION',
      'Temperature too high (' || :NEW.temperature_c || ' C) - check the bin');
  END IF;
END;
/

-- T3 (blocks): rules for a new collection task
CREATE OR REPLACE TRIGGER trg_task_rules
BEFORE INSERT ON collection_tasks
FOR EACH ROW
DECLARE
  v_bin_status VARCHAR2(10);
  v_cat_id     NUMBER;
  v_cat_name   VARCHAR2(60);
  v_truck_stat VARCHAR2(15);
  v_ok         PLS_INTEGER;
  v_user_stat  VARCHAR2(10);
BEGIN
  IF :NEW.assigned_by IS NOT NULL THEN
    SELECT status INTO v_user_stat FROM app_users WHERE user_id = :NEW.assigned_by;
    IF v_user_stat <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20002, 'Access denied: the account that assigns the task is inactive.');
    END IF;
  END IF;

  SELECT b.status, b.category_id, c.category_name INTO v_bin_status, v_cat_id, v_cat_name
  FROM bins b JOIN waste_categories c ON c.category_id = b.category_id
  WHERE b.bin_id = :NEW.bin_id;

  IF v_bin_status <> 'RED' THEN
    RAISE_APPLICATION_ERROR(-20026,
      'Rule violated: only a FULL (RED) bin can be assigned. This bin is ' || v_bin_status || '.');
  END IF;

  SELECT status INTO v_truck_stat FROM trucks WHERE truck_id = :NEW.truck_id;
  IF v_truck_stat <> 'AVAILABLE' THEN
    RAISE_APPLICATION_ERROR(-20023,
      'Rule violated: the truck is ' || v_truck_stat || ', only AVAILABLE trucks can be assigned.');
  END IF;

  SELECT COUNT(*) INTO v_ok FROM truck_categories
  WHERE truck_id = :NEW.truck_id AND category_id = v_cat_id;
  IF v_ok = 0 THEN
    RAISE_APPLICATION_ERROR(-20022,
      'Rule violated: this truck is not approved to carry ' || v_cat_name || ' waste.');
  END IF;
END;
/

-- T4 (updates status): a task makes its truck BUSY
CREATE OR REPLACE TRIGGER trg_task_truck_busy
AFTER INSERT ON collection_tasks
FOR EACH ROW
BEGIN
  UPDATE trucks SET status = 'BUSY' WHERE truck_id = :NEW.truck_id;
END;
/

-- T5 (blocks): a closed task cannot be changed again
CREATE OR REPLACE TRIGGER trg_task_closed_guard
BEFORE UPDATE ON collection_tasks
FOR EACH ROW
BEGIN
  IF :OLD.status <> 'ASSIGNED' THEN
    RAISE_APPLICATION_ERROR(-20024,
      'Rule violated: task ' || :OLD.task_id || ' is already ' || :OLD.status || ' and cannot be changed.');
  END IF;
END;
/

-- T6 (updates status): closing a task frees the truck, resets the bin, resolves alerts
CREATE OR REPLACE TRIGGER trg_task_closed
AFTER UPDATE OF status ON collection_tasks
FOR EACH ROW
WHEN (OLD.status = 'ASSIGNED' AND NEW.status IN ('COLLECTED', 'CANCELLED'))
BEGIN
  UPDATE trucks SET status = 'AVAILABLE' WHERE truck_id = :NEW.truck_id;
  IF :NEW.status = 'COLLECTED' THEN
    UPDATE bins SET fill_level_pct = 0, status = 'GREEN' WHERE bin_id = :NEW.bin_id;
    UPDATE alerts SET status = 'RESOLVED' WHERE bin_id = :NEW.bin_id AND status = 'OPEN';
  END IF;
END;
/

-- ---------------------------------------------------------------------
-- 6. HISTORY: who changed what, and when (AUDIT_LOG)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_tasks
AFTER INSERT OR UPDATE ON collection_tasks
FOR EACH ROW
DECLARE
  v_action VARCHAR2(10);
  v_old    VARCHAR2(200);
BEGIN
  IF INSERTING THEN
    v_action := 'INSERT';
    v_old    := NULL;
  ELSE
    v_action := 'UPDATE';
    v_old    := 'status=' || :OLD.status;
  END IF;
  INSERT INTO audit_log (table_name, action, record_id, old_value, new_value, changed_by)
  VALUES ('COLLECTION_TASKS', v_action, TO_CHAR(:NEW.task_id), v_old,
          'bin=' || :NEW.bin_id || ' truck=' || :NEW.truck_id || ' status=' || :NEW.status,
          pkg_security.current_app_user);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_users
AFTER INSERT OR UPDATE OR DELETE ON app_users
FOR EACH ROW
DECLARE
  v_action VARCHAR2(10);
  v_id     VARCHAR2(50);
  v_old    VARCHAR2(500);
  v_new    VARCHAR2(500);
BEGIN
  IF INSERTING THEN
    v_action := 'INSERT';
    v_id     := TO_CHAR(:NEW.user_id);
    v_new    := :NEW.username || ' role=' || :NEW.role_name || ' status=' || :NEW.status;
  ELSIF UPDATING THEN
    v_action := 'UPDATE';
    v_id     := TO_CHAR(:NEW.user_id);
    v_old    := :OLD.username || ' role=' || :OLD.role_name || ' status=' || :OLD.status;
    v_new    := :NEW.username || ' role=' || :NEW.role_name || ' status=' || :NEW.status;
  ELSE
    v_action := 'DELETE';
    v_id     := TO_CHAR(:OLD.user_id);
    v_old    := :OLD.username || ' role=' || :OLD.role_name || ' status=' || :OLD.status;
  END IF;
  INSERT INTO audit_log (table_name, action, record_id, old_value, new_value, changed_by)
  VALUES ('APP_USERS', v_action, v_id, v_old, v_new, pkg_security.current_app_user);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_settings
AFTER UPDATE ON system_settings
FOR EACH ROW
BEGIN
  INSERT INTO audit_log (table_name, action, record_id, old_value, new_value, changed_by)
  VALUES ('SYSTEM_SETTINGS', 'UPDATE', :OLD.setting_name,
          TO_CHAR(:OLD.setting_value), TO_CHAR(:NEW.setting_value), pkg_security.current_app_user);
END;
/

CREATE OR REPLACE TRIGGER trg_audit_bin_status
AFTER UPDATE OF status ON bins
FOR EACH ROW
WHEN (OLD.status <> NEW.status)
BEGIN
  INSERT INTO audit_log (table_name, action, record_id, old_value, new_value, changed_by)
  VALUES ('BINS', 'UPDATE', TO_CHAR(:NEW.bin_id), 'status=' || :OLD.status,
          'status=' || :NEW.status, pkg_security.current_app_user);
END;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- 7. Check: everything compiled?  (expect: no rows)
-- ---------------------------------------------------------------------
SELECT object_name, object_type, status FROM user_objects
WHERE status = 'INVALID';

SELECT trigger_name, status FROM user_triggers ORDER BY trigger_name;
