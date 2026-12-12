-- =====================================================================
-- Urban Waste & Recycling Monitoring System
-- 04_loader.sql : PL/SQL package that cleans and loads the real data
-- Run AFTER 03_core_tables.sql. Run the whole file with F5.
--
-- What it does:
--   staging tables (raw text)  ->  clean tables (right data types)
--   * every row is checked (city exists, numbers valid, ranges, lists)
--   * bad rows are NOT lost: they go to REJECTED_ROWS with the reason
--   * uses cursors, BULK COLLECT, FORALL ... SAVE EXCEPTIONS
--   * rows where recycling+composting+landfill rates exceed 100 are
--     loaded but flagged RATES_OVER_100 in WASTE_RECORDS
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ---------------------------------------------------------------------
-- Report view: what was loaded and what was rejected, per table
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_load_report AS
SELECT 'cities' AS target_table,
       (SELECT COUNT(*) FROM stg_cities)                                   AS rows_in_staging,
       (SELECT COUNT(*) FROM cities)                                       AS rows_loaded,
       (SELECT COUNT(*) FROM rejected_rows WHERE source_name = 'stg_cities') AS rows_rejected
FROM dual
UNION ALL
SELECT 'landfill_sites',
       (SELECT COUNT(*) FROM stg_waste_landfill),
       (SELECT COUNT(*) FROM landfill_sites),
       (SELECT COUNT(*) FROM rejected_rows WHERE source_name = 'stg_waste_landfill')
FROM dual
UNION ALL
SELECT 'waste_records',
       (SELECT COUNT(*) FROM stg_waste_20k),
       (SELECT COUNT(*) FROM waste_records),
       (SELECT COUNT(*) FROM rejected_rows WHERE source_name = 'stg_waste_20k')
FROM dual;

-- ---------------------------------------------------------------------
-- Package specification (what the outside world can call)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_waste_loader AS
  FUNCTION  safe_num(p_text IN VARCHAR2) RETURN NUMBER;
  PROCEDURE reset_targets;
  PROCEDURE load_cities;
  PROCEDURE load_aliases;
  PROCEDURE load_landfills;
  PROCEDURE load_waste_records;
  PROCEDURE print_report;
  PROCEDURE run_full_load(p_reset IN BOOLEAN DEFAULT TRUE);
END pkg_waste_loader;
/

-- ---------------------------------------------------------------------
-- Package body (the work)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY pkg_waste_loader AS

  -- remove spaces and stray line-break characters from CSV text
  FUNCTION clean(p_text IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN TRIM(REPLACE(REPLACE(p_text, CHR(13), ''), CHR(10), ''));
  END clean;

  -- convert text to a number; returns NULL when the text is not a number
  FUNCTION safe_num(p_text IN VARCHAR2) RETURN NUMBER IS
  BEGIN
    IF clean(p_text) IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN TO_NUMBER(clean(p_text));
  EXCEPTION
    WHEN VALUE_ERROR OR INVALID_NUMBER THEN
      RETURN NULL;
  END safe_num;

  -- keep a rejected row together with the reason
  PROCEDURE log_reject(p_source IN VARCHAR2, p_data IN VARCHAR2, p_reason IN VARCHAR2) IS
  BEGIN
    INSERT INTO rejected_rows (source_name, row_data, reason)
    VALUES (p_source, SUBSTR(p_data, 1, 4000), SUBSTR(p_reason, 1, 300));
  END log_reject;

  -- find a city id from its name, or from an alias (other spelling)
  FUNCTION resolve_city(p_name IN VARCHAR2) RETURN NUMBER IS
    v_id NUMBER;
  BEGIN
    BEGIN
      SELECT city_id INTO v_id FROM cities WHERE city_name = p_name;
      RETURN v_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN NULL;
    END;
    BEGIN
      SELECT c.city_id INTO v_id
      FROM city_aliases a JOIN cities c ON c.city_name = a.city_name
      WHERE a.alias_name = p_name;
      RETURN v_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RETURN NULL;
    END;
  END resolve_city;

  -- empty the target tables so the load can be repeated safely
  PROCEDURE reset_targets IS
  BEGIN
    DELETE FROM waste_records;
    DELETE FROM landfill_sites;
    DELETE FROM city_aliases;
    DELETE FROM cities;
    DELETE FROM rejected_rows
     WHERE source_name IN ('stg_cities', 'stg_waste_landfill', 'stg_waste_20k');
    COMMIT;
  END reset_targets;

  -- -------------------------------------------------------------------
  -- 1. Cities
  -- -------------------------------------------------------------------
  PROCEDURE load_cities IS
    CURSOR c IS SELECT * FROM stg_cities;
    TYPE t_stg IS TABLE OF stg_cities%ROWTYPE;
    v t_stg;
    TYPE t_vc IS TABLE OF VARCHAR2(200) INDEX BY PLS_INTEGER;
    TYPE t_nm IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    a_name t_vc; a_state t_vc; a_region t_vc; a_cat t_vc; a_tour t_vc; a_hill t_vc;
    a_lat t_nm;  a_lon t_nm;
    v_n      PLS_INTEGER := 0;
    v_failed PLS_INTEGER := 0;
    v_rej    PLS_INTEGER := 0;
    v_lat NUMBER; v_lon NUMBER;
    v_reason VARCHAR2(300);
    e_bulk EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk, -24381);
  BEGIN
    EXECUTE IMMEDIATE 'ALTER SESSION SET NLS_NUMERIC_CHARACTERS=''.,''';
    OPEN c;
    FETCH c BULK COLLECT INTO v;
    CLOSE c;

    FOR i IN 1 .. v.COUNT LOOP
      v_reason := NULL;
      v_lat := safe_num(v(i).latitude);
      v_lon := safe_num(v(i).longitude);

      IF clean(v(i).city) IS NULL THEN
        v_reason := 'Missing city name';
      ELSIF NVL(clean(v(i).region), '?') NOT IN ('North','South','East','West','Central','Northeast') THEN
        v_reason := 'Invalid region: ' || clean(v(i).region);
      ELSIF NVL(clean(v(i).city_category), '?') NOT IN ('Metro','Tier-1','Tier-2','Tier-3') THEN
        v_reason := 'Invalid city category: ' || clean(v(i).city_category);
      ELSIF v_lat IS NULL OR v_lat NOT BETWEEN 6 AND 38 THEN
        v_reason := 'Latitude missing or outside India';
      ELSIF v_lon IS NULL OR v_lon NOT BETWEEN 68 AND 98 THEN
        v_reason := 'Longitude missing or outside India';
      END IF;

      IF v_reason IS NULL THEN
        v_n := v_n + 1;
        a_name(v_n)   := clean(v(i).city);
        a_state(v_n)  := clean(v(i).state);
        a_region(v_n) := clean(v(i).region);
        a_cat(v_n)    := clean(v(i).city_category);
        a_lat(v_n)    := v_lat;
        a_lon(v_n)    := v_lon;
        a_tour(v_n)   := CASE clean(v(i).is_tourist)      WHEN '1' THEN 'Y' ELSE 'N' END;
        a_hill(v_n)   := CASE clean(v(i).is_hill_station) WHEN '1' THEN 'Y' ELSE 'N' END;
      ELSE
        log_reject('stg_cities', v(i).city, v_reason);
        v_rej := v_rej + 1;
      END IF;
    END LOOP;

    BEGIN
      FORALL i IN 1 .. v_n SAVE EXCEPTIONS
        INSERT INTO cities (city_name, state_name, region, city_category,
                            latitude, longitude, is_tourist, is_hill_station)
        VALUES (a_name(i), a_state(i), a_region(i), a_cat(i),
                a_lat(i), a_lon(i), a_tour(i), a_hill(i));
    EXCEPTION
      WHEN e_bulk THEN
        v_failed := SQL%BULK_EXCEPTIONS.COUNT;
        FOR j IN 1 .. v_failed LOOP
          log_reject('stg_cities', a_name(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX),
                     SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE));
        END LOOP;
    END;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('cities: loaded ' || (v_n - v_failed) ||
                         ', rejected ' || (v_rej + v_failed));
  END load_cities;

  -- -------------------------------------------------------------------
  -- 2. City aliases (same city, different spelling in another file)
  -- -------------------------------------------------------------------
  PROCEDURE load_aliases IS
  BEGIN
    MERGE INTO city_aliases a
    USING (SELECT 'Allahabad' AS alias_name, 'Prayagraj' AS city_name FROM dual
           UNION ALL
           SELECT 'Bengaluru', 'Bangalore' FROM dual) s
    ON (a.alias_name = s.alias_name)
    WHEN NOT MATCHED THEN
      INSERT (alias_name, city_name) VALUES (s.alias_name, s.city_name);
    COMMIT;
  END load_aliases;

  -- -------------------------------------------------------------------
  -- 3. Landfill sites (850-row file -> one row per landfill)
  -- -------------------------------------------------------------------
  PROCEDURE load_landfills IS
    CURSOR c IS SELECT * FROM stg_waste_landfill;
    TYPE t_stg IS TABLE OF stg_waste_landfill%ROWTYPE;
    v t_stg;
    TYPE t_seen IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(150);
    v_seen t_seen;
    v_name   VARCHAR2(150);
    v_loc    VARCHAR2(100);
    v_pos    PLS_INTEGER;
    v_city   NUMBER;
    v_lat    NUMBER; v_lon NUMBER; v_cap NUMBER;
    v_loaded PLS_INTEGER := 0;
    v_rej    PLS_INTEGER := 0;
  BEGIN
    EXECUTE IMMEDIATE 'ALTER SESSION SET NLS_NUMERIC_CHARACTERS=''.,''';
    OPEN c;
    FETCH c BULK COLLECT INTO v;
    CLOSE c;

    FOR i IN 1 .. v.COUNT LOOP
      v_name := clean(v(i).landfill_name);
      v_city := resolve_city(clean(v(i).city_district));

      IF v_name IS NULL THEN
        log_reject('stg_waste_landfill', v(i).city_district, 'Missing landfill name');
        v_rej := v_rej + 1;
      ELSIF v_city IS NULL THEN
        log_reject('stg_waste_landfill', v(i).city_district || ' | ' || v_name,
                   'City not found in cities table: ' || clean(v(i).city_district));
        v_rej := v_rej + 1;
      ELSIF NOT v_seen.EXISTS(v_name) THEN
        v_loc := clean(v(i).landfill_location);
        v_pos := INSTR(v_loc, ',');
        v_lat := safe_num(SUBSTR(v_loc, 1, v_pos - 1));
        v_lon := safe_num(SUBSTR(v_loc, v_pos + 1));
        v_cap := safe_num(v(i).landfill_capacity_tons);
        IF v_pos = 0 OR v_lat IS NULL OR v_lon IS NULL OR v_cap IS NULL OR v_cap <= 0 THEN
          log_reject('stg_waste_landfill', v_name, 'Invalid location or capacity');
          v_rej := v_rej + 1;
        ELSE
          INSERT INTO landfill_sites (landfill_name, city_id, latitude, longitude, capacity_tons)
          VALUES (v_name, v_city, v_lat, v_lon, v_cap);
          v_seen(v_name) := 1;
          v_loaded := v_loaded + 1;
        END IF;
      END IF;   -- a landfill repeated on later rows is not an error: skipped
    END LOOP;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('landfill_sites: loaded ' || v_loaded ||
                         ' landfills, rejected ' || v_rej || ' source rows');
  END load_landfills;

  -- -------------------------------------------------------------------
  -- 4. Waste records (25,203 rows): checks + BULK COLLECT + FORALL
  -- -------------------------------------------------------------------
  PROCEDURE load_waste_records IS
    CURSOR c_stg IS
      SELECT s.*, c.city_id AS resolved_city_id
      FROM stg_waste_20k s
      LEFT JOIN cities c ON c.city_name = TRIM(s.city);
    TYPE t_stg IS TABLE OF c_stg%ROWTYPE;
    v_rows t_stg;

    TYPE t_wr  IS TABLE OF waste_records%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_txt IS TABLE OF VARCHAR2(4000) INDEX BY PLS_INTEGER;
    TYPE t_set IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(30);
    v_ok     t_wr;
    r_data   t_txt;
    r_reason t_txt;
    v_types  t_set;

    r        waste_records%ROWTYPE;
    r_empty  waste_records%ROWTYPE;
    v_reason VARCHAR2(300);
    v_n      PLS_INTEGER;
    v_r      PLS_INTEGER;
    v_total  PLS_INTEGER := 0;
    v_loaded PLS_INTEGER := 0;
    v_rej    PLS_INTEGER := 0;
    v_flag   PLS_INTEGER := 0;
    e_bulk EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk, -24381);

    PROCEDURE add_reject(p_data IN VARCHAR2, p_reason IN VARCHAR2) IS
    BEGIN
      v_r := v_r + 1;
      r_data(v_r)   := p_data;
      r_reason(v_r) := p_reason;
    END add_reject;
  BEGIN
    EXECUTE IMMEDIATE 'ALTER SESSION SET NLS_NUMERIC_CHARACTERS=''.,''';
    FOR t IN (SELECT waste_type FROM waste_type_map) LOOP
      v_types(t.waste_type) := 1;
    END LOOP;

    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO v_rows LIMIT 1000;
      EXIT WHEN v_rows.COUNT = 0;
      v_ok.DELETE; r_data.DELETE; r_reason.DELETE;
      v_n := 0; v_r := 0;

      FOR i IN 1 .. v_rows.COUNT LOOP
        v_total  := v_total + 1;
        v_reason := NULL;
        r        := r_empty;

        r.record_id                 := clean(v_rows(i).record_id);
        r.city_id                   := v_rows(i).resolved_city_id;
        r.record_year               := safe_num(v_rows(i).year);
        r.record_month              := safe_num(v_rows(i).month);
        r.season                    := clean(v_rows(i).season);
        r.waste_type                := clean(v_rows(i).waste_type);
        r.population                := safe_num(v_rows(i).population);
        r.population_density        := safe_num(v_rows(i).population_density);
        r.urbanization_rate         := safe_num(v_rows(i).urbanization_rate);
        r.daily_waste_tons          := safe_num(v_rows(i).daily_waste_generation_tons);
        r.waste_per_capita_kg       := safe_num(v_rows(i).waste_per_capita_kg);
        r.collection_efficiency_pct := safe_num(v_rows(i).collection_efficiency_percentage);
        r.segregation_rate_pct      := safe_num(v_rows(i).waste_segregation_rate);
        r.recycling_rate_pct        := safe_num(v_rows(i).recycling_rate);
        r.composting_rate_pct       := safe_num(v_rows(i).composting_rate);
        r.landfill_dependency_pct   := safe_num(v_rows(i).landfill_dependency_rate);
        r.processing_capacity_tons  := safe_num(v_rows(i).waste_processing_capacity);
        r.treatment_method          := clean(v_rows(i).treatment_method);
        r.municipal_efficiency_score:= safe_num(v_rows(i).municipal_efficiency_score);
        r.awareness_campaigns       := safe_num(v_rows(i).awareness_campaigns_count);
        r.smart_bins_count          := safe_num(v_rows(i).smart_bins_count);
        r.collection_vehicles       := safe_num(v_rows(i).waste_collection_vehicles);
        r.collection_frequency      := safe_num(v_rows(i).garbage_collection_frequency);
        r.worker_count              := safe_num(v_rows(i).worker_count);
        r.budget_inr                := safe_num(v_rows(i).waste_management_budget_inr);
        r.cost_per_ton_inr          := safe_num(v_rows(i).cost_per_ton_inr);
        r.carbon_emission           := safe_num(v_rows(i).carbon_emission_from_waste);
        r.landfill_capacity_tons    := safe_num(v_rows(i).landfill_capacity_tons);
        r.landfill_remaining_pct    := safe_num(v_rows(i).landfill_remaining_capacity);
        r.air_quality_index         := safe_num(v_rows(i).air_quality_index);
        r.rainfall_mm               := safe_num(v_rows(i).rainfall_mm);
        r.tourism_impact_score      := safe_num(v_rows(i).tourism_impact_score);
        r.industrial_activity_level := safe_num(v_rows(i).industrial_activity_level);
        r.population_growth_rate    := safe_num(v_rows(i).population_growth_rate);
        r.sustainability_index      := safe_num(v_rows(i).sustainability_index);
        r.performance_level         := clean(v_rows(i).waste_management_performance_level);
        r.sustainability_category   := clean(v_rows(i).sustainability_category);
        r.data_quality_flag         := 'OK';
        r.loaded_at                 := SYSTIMESTAMP;

        -- ---- checks: the first problem found becomes the reason ----
        IF r.record_id IS NULL THEN
          v_reason := 'Missing Record_ID';
        ELSIF r.city_id IS NULL THEN
          v_reason := 'City not found in cities table: ' || v_rows(i).city;
        ELSIF r.record_year IS NULL OR r.record_year NOT BETWEEN 2015 AND 2030 THEN
          v_reason := 'Invalid or missing year: ' || v_rows(i).year;
        ELSIF r.record_month IS NULL OR r.record_month NOT BETWEEN 1 AND 12 THEN
          v_reason := 'Invalid or missing month: ' || v_rows(i).month;
        ELSIF NVL(r.season, '?') NOT IN ('Winter','Summer','Monsoon') THEN
          v_reason := 'Invalid season: ' || r.season;
        ELSIF NOT v_types.EXISTS(NVL(r.waste_type, '?')) THEN
          v_reason := 'Unknown waste type: ' || r.waste_type;
        ELSIF r.population IS NULL OR r.population <= 0 THEN
          v_reason := 'Invalid or missing population';
        ELSIF r.daily_waste_tons IS NULL OR r.daily_waste_tons < 0 THEN
          v_reason := 'Invalid or missing daily waste tons';
        ELSIF NVL(r.collection_efficiency_pct, -1) NOT BETWEEN 0 AND 100
           OR NVL(r.segregation_rate_pct,      -1) NOT BETWEEN 0 AND 100
           OR NVL(r.recycling_rate_pct,        -1) NOT BETWEEN 0 AND 100
           OR NVL(r.composting_rate_pct,       -1) NOT BETWEEN 0 AND 100
           OR NVL(r.landfill_dependency_pct,   -1) NOT BETWEEN 0 AND 100
           OR NVL(r.landfill_remaining_pct,    -1) NOT BETWEEN 0 AND 100 THEN
          v_reason := 'A percentage is missing or outside 0-100';
        ELSIF NVL(r.treatment_method, '?') NOT IN
              ('Landfill','Recycling','Composting','Biogas','Incineration','Waste_to_Energy') THEN
          v_reason := 'Invalid treatment method: ' || r.treatment_method;
        END IF;

        IF v_reason IS NULL THEN
          -- keep the row, but flag a suspicious combination of rates
          IF r.recycling_rate_pct + r.composting_rate_pct + r.landfill_dependency_pct > 100 THEN
            r.data_quality_flag := 'RATES_OVER_100';
            v_flag := v_flag + 1;
          END IF;
          v_n := v_n + 1;
          v_ok(v_n) := r;
        ELSE
          add_reject(v_rows(i).record_id || '|' || v_rows(i).city || '|' ||
                     v_rows(i).year || '-' || v_rows(i).month || '|' || v_rows(i).waste_type,
                     v_reason);
        END IF;
      END LOOP;

      -- ---- insert the good rows of this batch in one go ----
      BEGIN
        FORALL i IN 1 .. v_n SAVE EXCEPTIONS
          INSERT INTO waste_records VALUES v_ok(i);
        v_loaded := v_loaded + v_n;
      EXCEPTION
        WHEN e_bulk THEN
          v_loaded := v_loaded + v_n - SQL%BULK_EXCEPTIONS.COUNT;
          FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
            add_reject(v_ok(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX).record_id,
                       SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE));
          END LOOP;
      END;

      -- ---- save the rejected rows of this batch with their reasons ----
      FORALL j IN 1 .. v_r
        INSERT INTO rejected_rows (source_name, row_data, reason)
        VALUES ('stg_waste_20k', SUBSTR(r_data(j), 1, 4000), SUBSTR(r_reason(j), 1, 300));
      v_rej := v_rej + v_r;
      COMMIT;
    END LOOP;
    CLOSE c_stg;

    DBMS_OUTPUT.PUT_LINE('waste_records: read ' || v_total || ', loaded ' || v_loaded ||
                         ', rejected ' || v_rej || ', flagged RATES_OVER_100 ' || v_flag);
  END load_waste_records;

  -- -------------------------------------------------------------------
  -- Report of what was loaded and rejected
  -- -------------------------------------------------------------------
  PROCEDURE print_report IS
    v_flagged PLS_INTEGER;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('================ LOAD REPORT ================');
    FOR r IN (SELECT * FROM v_load_report) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.target_table, 16) ||
        ' staging=' || r.rows_in_staging ||
        '  loaded=' || r.rows_loaded ||
        '  rejected=' || r.rows_rejected);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('--------- Rejection reasons ---------');
    FOR r IN (SELECT source_name, reason, COUNT(*) AS n
              FROM rejected_rows GROUP BY source_name, reason ORDER BY source_name, n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(r.source_name || ': ' || r.reason || '  (' || r.n || ' rows)');
    END LOOP;
    SELECT COUNT(*) INTO v_flagged FROM waste_records WHERE data_quality_flag = 'RATES_OVER_100';
    DBMS_OUTPUT.PUT_LINE('Rows flagged RATES_OVER_100 (loaded, but suspicious): ' || v_flagged);
  END print_report;

  -- -------------------------------------------------------------------
  -- One call that does everything
  -- -------------------------------------------------------------------
  PROCEDURE run_full_load(p_reset IN BOOLEAN DEFAULT TRUE) IS
  BEGIN
    IF p_reset THEN
      reset_targets;
    END IF;
    load_cities;
    load_aliases;
    load_landfills;
    load_waste_records;
    print_report;
  END run_full_load;

END pkg_waste_loader;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- Run the full load (takes about 1 minute)
-- ---------------------------------------------------------------------
BEGIN
  pkg_waste_loader.run_full_load(TRUE);
END;
/

-- Check: what was loaded and what was rejected
SELECT * FROM v_load_report;
SELECT source_name, reason, COUNT(*) AS rows_rejected
FROM rejected_rows GROUP BY source_name, reason ORDER BY 1, 3 DESC;
