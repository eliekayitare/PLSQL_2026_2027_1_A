-- 05_load_data.sql

-- Roles and sample users (one inactive, for the "inactive user blocked" rule)
INSERT INTO roles (role_name) VALUES ('ADMIN');
INSERT INTO roles (role_name) VALUES ('PLANNER');
INSERT INTO roles (role_name) VALUES ('RANGER');
INSERT INTO app_users (username, full_name, role_id, is_active)
  SELECT 'admin1','Admin One',role_id,'Y' FROM roles WHERE role_name='ADMIN';
INSERT INTO app_users (username, full_name, role_id, is_active)
  SELECT 'planner1','Planner One',role_id,'Y' FROM roles WHERE role_name='PLANNER';
INSERT INTO app_users (username, full_name, role_id, is_active)
  SELECT 'ranger1','Ranger One',role_id,'Y' FROM roles WHERE role_name='RANGER';
INSERT INTO app_users (username, full_name, role_id, is_active)
  SELECT 'ranger_old','Old Ranger',role_id,'N' FROM roles WHERE role_name='RANGER';

-- Lookup tables from staging
INSERT INTO states (state_code)
  SELECT DISTINCT state_id FROM stg_nps_state_raw WHERE state_id IS NOT NULL;
INSERT INTO parks_sites (park_code)
  SELECT DISTINCT unit_code FROM stg_nps_raw WHERE unit_code IS NOT NULL;
INSERT INTO park_states (park_code, state_code)
  SELECT DISTINCT unit_code, state_id FROM stg_nps_state_raw
  WHERE state_id IS NOT NULL
    AND unit_code IN (SELECT park_code FROM parks_sites);
COMMIT;

-- Trigger 1: fills zero_flag automatically
CREATE OR REPLACE TRIGGER trg_vs_zero_flag
BEFORE INSERT OR UPDATE OF visits ON visitation_stats
FOR EACH ROW
BEGIN
  :NEW.zero_flag := CASE WHEN :NEW.visits = 0 THEN 'Y' ELSE 'N' END;
END;
/

-- Load procedure: BULK COLLECT + FORALL, bad rows kept with a reason
CREATE OR REPLACE PROCEDURE load_visits IS
  CURSOR c_src IS
    SELECT unit_code, year_txt, month_txt, value_txt,
           CASE
             WHEN VALIDATE_CONVERSION(year_txt  AS NUMBER) = 0 THEN 'Year is not a number'
             WHEN VALIDATE_CONVERSION(month_txt AS NUMBER) = 0 THEN 'Month is not a number'
             WHEN VALIDATE_CONVERSION(value_txt AS NUMBER) = 0 THEN 'Visits is not a number'
             WHEN TO_NUMBER(year_txt)  NOT BETWEEN 1979 AND 2025 THEN 'Year outside 1979-2025'
             WHEN TO_NUMBER(month_txt) NOT BETWEEN 1 AND 12     THEN 'Month outside 1-12'
             WHEN TO_NUMBER(value_txt) < 0 THEN 'Negative visitor count'
             WHEN dup_rn > 1 THEN 'Duplicate park-year-month'
             ELSE NULL
           END AS reason
    FROM (SELECT s.*,
                 ROW_NUMBER() OVER (PARTITION BY unit_code, year_txt, month_txt
                                    ORDER BY ROWNUM) AS dup_rn
          FROM stg_nps_raw s
          WHERE statistic = 'TRV');

  TYPE t_src IS TABLE OF c_src%ROWTYPE;
  l_src t_src;

  TYPE t_vc  IS TABLE OF VARCHAR2(200) INDEX BY PLS_INTEGER;
  TYPE t_num IS TABLE OF NUMBER        INDEX BY PLS_INTEGER;
  ok_park t_vc; ok_year t_num; ok_month t_num; ok_visits t_num;
  bad_unit t_vc; bad_year t_vc; bad_month t_vc; bad_val t_vc; bad_reason t_vc;

  v_load_id NUMBER; v_read NUMBER := 0; v_ok NUMBER := 0; v_bad NUMBER := 0;
BEGIN
  INSERT INTO data_load_runs (rows_read) VALUES (0)
    RETURNING load_id INTO v_load_id;

  OPEN c_src;
  LOOP
    FETCH c_src BULK COLLECT INTO l_src LIMIT 20000;
    EXIT WHEN l_src.COUNT = 0;
    ok_park.DELETE; ok_year.DELETE; ok_month.DELETE; ok_visits.DELETE;
    bad_unit.DELETE; bad_year.DELETE; bad_month.DELETE; bad_val.DELETE; bad_reason.DELETE;

    FOR i IN 1 .. l_src.COUNT LOOP
      IF l_src(i).reason IS NULL THEN
        ok_park(ok_park.COUNT + 1)     := l_src(i).unit_code;
        ok_year(ok_year.COUNT + 1)     := TO_NUMBER(l_src(i).year_txt);
        ok_month(ok_month.COUNT + 1)   := TO_NUMBER(l_src(i).month_txt);
        ok_visits(ok_visits.COUNT + 1) := TO_NUMBER(l_src(i).value_txt);
      ELSE
        bad_unit(bad_unit.COUNT + 1)     := l_src(i).unit_code;
        bad_year(bad_year.COUNT + 1)     := l_src(i).year_txt;
        bad_month(bad_month.COUNT + 1)   := l_src(i).month_txt;
        bad_val(bad_val.COUNT + 1)       := l_src(i).value_txt;
        bad_reason(bad_reason.COUNT + 1) := l_src(i).reason;
      END IF;
    END LOOP;

    FORALL j IN 1 .. ok_park.COUNT
      INSERT INTO visitation_stats (park_code, stat_year, stat_month, visits)
      VALUES (ok_park(j), ok_year(j), ok_month(j), ok_visits(j));

    FORALL k IN 1 .. bad_unit.COUNT
      INSERT INTO rejected_rows (load_id, unit_code, year_txt, month_txt, statistic, value_txt, reason)
      VALUES (v_load_id, bad_unit(k), bad_year(k), bad_month(k), 'TRV', bad_val(k), bad_reason(k));

    v_read := v_read + l_src.COUNT;
    v_ok   := v_ok  + ok_park.COUNT;
    v_bad  := v_bad + bad_unit.COUNT;
  END LOOP;
  CLOSE c_src;

  UPDATE data_load_runs
     SET finished_at = SYSTIMESTAMP, rows_read = v_read,
         rows_loaded = v_ok, rows_rejected = v_bad
   WHERE load_id = v_load_id;
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Read: '||v_read||'  Loaded: '||v_ok||'  Rejected: '||v_bad);
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20001, 'Load failed: ' || SQLERRM);
END load_visits;
/

SET SERVEROUTPUT ON
BEGIN load_visits; END;
/

-- Loaded-vs-rejected report
SELECT reason, COUNT(*) AS n FROM rejected_rows GROUP BY reason;
SELECT * FROM data_load_runs;