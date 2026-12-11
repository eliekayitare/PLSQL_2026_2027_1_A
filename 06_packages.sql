
-- 06_packages.sql
-- Author: GAJU Belyse | ID: 28915
-- EcoTrail: National Park Visitation & Seasonal Trend Analyzer

CREATE OR REPLACE PACKAGE pkg_access AS
  PROCEDURE check_access(p_user_id NUMBER, p_action VARCHAR2);
END pkg_access;
/
CREATE OR REPLACE PACKAGE BODY pkg_access AS
  PROCEDURE check_access(p_user_id NUMBER, p_action VARCHAR2) IS
    v_active app_users.is_active%TYPE;
    v_role   roles.role_name%TYPE;
    v_ok     BOOLEAN := FALSE;
  BEGIN
    BEGIN
      SELECT u.is_active, r.role_name INTO v_active, v_role
      FROM app_users u JOIN roles r ON r.role_id = u.role_id
      WHERE u.user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20003, 'User ' || p_user_id || ' does not exist.');
    END;
    IF v_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. Contact the admin.');
    END IF;
    IF p_action = 'VIEW_ALERTS' THEN
      v_ok := v_role IN ('ADMIN','PLANNER','RANGER');
    ELSIF p_action IN ('RUN_ANALYTICS','PREDICT') THEN
      v_ok := v_role IN ('ADMIN','PLANNER');
    ELSIF p_action IN ('SET_THRESHOLD','RUN_LOAD','MANAGE_USERS') THEN
      v_ok := v_role = 'ADMIN';
    END IF;
    IF NOT v_ok THEN
      RAISE_APPLICATION_ERROR(-20002, 'Role ' || v_role || ' cannot ' || p_action || '.');
    END IF;
  END check_access;
END pkg_access;
/

CREATE OR REPLACE PACKAGE pkg_load AS
  PROCEDURE run_load(p_user_id NUMBER);
END pkg_load;
/
CREATE OR REPLACE PACKAGE BODY pkg_load AS
  PROCEDURE run_load(p_user_id NUMBER) IS
  BEGIN
    pkg_access.check_access(p_user_id, 'RUN_LOAD');
    DELETE FROM visitation_stats;
    load_visits;
  END run_load;
END pkg_load;
/

CREATE OR REPLACE PACKAGE pkg_planner AS
  FUNCTION yoy_growth(p_park VARCHAR2, p_year NUMBER) RETURN NUMBER;
  PROCEDURE show_yoy(p_user_id NUMBER, p_park VARCHAR2);
  PROCEDURE classify_seasons(p_user_id NUMBER);
  PROCEDURE top_parks(p_user_id NUMBER, p_n NUMBER DEFAULT 10);
END pkg_planner;
/
CREATE OR REPLACE PACKAGE BODY pkg_planner AS
  FUNCTION yoy_growth(p_park VARCHAR2, p_year NUMBER) RETURN NUMBER IS
    v_cur NUMBER; v_prev NUMBER;
  BEGIN
    SELECT NVL(SUM(visits),0) INTO v_cur  FROM visitation_stats
     WHERE park_code = p_park AND stat_year = p_year;
    SELECT NVL(SUM(visits),0) INTO v_prev FROM visitation_stats
     WHERE park_code = p_park AND stat_year = p_year - 1;
    IF v_prev = 0 THEN RETURN NULL; END IF;
    RETURN ROUND((v_cur - v_prev) / v_prev * 100, 2);
  END yoy_growth;

  PROCEDURE show_yoy(p_user_id NUMBER, p_park VARCHAR2) IS
    v_exists NUMBER;
    CURSOR c_years IS
      SELECT DISTINCT stat_year FROM visitation_stats
       WHERE park_code = p_park ORDER BY stat_year;
  BEGIN
    pkg_access.check_access(p_user_id, 'RUN_ANALYTICS');
    SELECT COUNT(*) INTO v_exists FROM parks_sites WHERE park_code = p_park;
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Park ' || p_park || ' does not exist.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('YoY growth for ' || p_park);
    FOR r IN c_years LOOP
      DBMS_OUTPUT.PUT_LINE(r.stat_year || ' : ' ||
        NVL(TO_CHAR(yoy_growth(p_park, r.stat_year)), 'n/a') || ' %');
    END LOOP;
  END show_yoy;

  PROCEDURE classify_seasons(p_user_id NUMBER) IS
    CURSOR c_months IS
      SELECT park_code, stat_month, avg_v,
             MAX(avg_v) OVER (PARTITION BY park_code) AS max_v
        FROM (SELECT park_code, stat_month, AVG(visits) AS avg_v
                FROM visitation_stats GROUP BY park_code, stat_month);
    v_season VARCHAR2(10);
    v_count  NUMBER := 0;
  BEGIN
    pkg_access.check_access(p_user_id, 'RUN_ANALYTICS');
    DELETE FROM season_classification;
    FOR r IN c_months LOOP
      IF r.max_v = 0 THEN v_season := 'LOW';
      ELSIF r.avg_v >= 0.70 * r.max_v THEN v_season := 'PEAK';
      ELSIF r.avg_v >= 0.40 * r.max_v THEN v_season := 'SHOULDER';
      ELSE v_season := 'LOW';
      END IF;
      INSERT INTO season_classification (park_code, stat_month, avg_visits, season)
      VALUES (r.park_code, r.stat_month, ROUND(r.avg_v, 2), v_season);
      v_count := v_count + 1;
    END LOOP;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Season rows written: ' || v_count);
  END classify_seasons;

  PROCEDURE top_parks(p_user_id NUMBER, p_n NUMBER DEFAULT 10) IS
    CURSOR c_top IS
      SELECT park_code, SUM(visits) AS total_visits
        FROM visitation_stats GROUP BY park_code
       ORDER BY total_visits DESC FETCH FIRST p_n ROWS ONLY;
    v_rank NUMBER := 0;
  BEGIN
    pkg_access.check_access(p_user_id, 'RUN_ANALYTICS');
    FOR r IN c_top LOOP
      v_rank := v_rank + 1;
      DBMS_OUTPUT.PUT_LINE(LPAD(v_rank,3) || '. ' || RPAD(r.park_code,8) ||
                           TO_CHAR(r.total_visits, '999,999,999,999'));
    END LOOP;
  END top_parks;
END pkg_planner;
/

CREATE OR REPLACE PACKAGE pkg_admin AS
  PROCEDURE set_threshold(p_user_id NUMBER, p_park VARCHAR2, p_limit NUMBER);
END pkg_admin;
/
CREATE OR REPLACE PACKAGE BODY pkg_admin AS
  PROCEDURE set_threshold(p_user_id NUMBER, p_park VARCHAR2, p_limit NUMBER) IS
    v_exists NUMBER;
  BEGIN
    pkg_access.check_access(p_user_id, 'SET_THRESHOLD');
    IF p_limit IS NULL OR p_limit <= 0 THEN
      RAISE_APPLICATION_ERROR(-20005, 'Monthly limit must be greater than 0.');
    END IF;
    SELECT COUNT(*) INTO v_exists FROM parks_sites WHERE park_code = p_park;
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, 'Park ' || p_park || ' does not exist.');
    END IF;
    MERGE INTO capacity_thresholds t
    USING (SELECT p_park AS park_code FROM dual) s ON (t.park_code = s.park_code)
    WHEN MATCHED THEN UPDATE SET monthly_limit = p_limit, updated_by = p_user_id,
                                 updated_at = SYSTIMESTAMP
    WHEN NOT MATCHED THEN INSERT (park_code, monthly_limit, updated_by)
                          VALUES (p_park, p_limit, p_user_id);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Threshold for ' || p_park || ' set to ' || p_limit);
  END set_threshold;
END pkg_admin;
/