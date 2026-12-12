-- 06_load_pkg.sql
-- kb_load_pkg - cleans the staging rows and puts them in the real tables.
--
-- problems i check for and what i decided:
--  * no UID / not a number / duplicate UID -> reject
--  * type code not 0-9, or 0 for both years -> reject
--  * change code not 1-6 -> reject
--  * area empty, < 5 m2 (dataset minimum) or > 100000 m2 -> reject
--  * height not a number, negative or > 120m -> reject (kigali has nothing that tall)
--  * height 0 or empty -> keep the building, height = null
--  * perimeter 0 or negative -> null
--  * name doesnt match the type code -> use the code
--  * 12,5 instead of 12.5, spaces, windows line endings -> fixed
--  * no sector / coordinates outside kigali -> reject
-- rejected rows go to rejected_rows with the reason. load_runs has the counts.
-- uses bulk collect with limit + forall save exceptions

CREATE OR REPLACE PACKAGE kb_load_pkg IS
  -- csv -> stg_buildings
  PROCEDURE stage_raw_data(p_username IN VARCHAR2);

  -- stg_buildings -> real tables
  PROCEDURE clean_and_load(p_username IN VARCHAR2, p_run_id OUT NUMBER);

  -- prints the load report
  PROCEDURE print_load_report(p_run_id IN NUMBER);

  -- recalculates sector_stats
  PROCEDURE rebuild_sector_stats;

  -- deletes building data so i can load again
  PROCEDURE reset_project_data(p_username IN VARCHAR2);

  -- helpers
  FUNCTION to_num(p_text IN VARCHAR2) RETURN NUMBER;
  FUNCTION clean_text(p_text IN VARCHAR2) RETURN VARCHAR2;
END kb_load_pkg;
/

CREATE OR REPLACE PACKAGE BODY kb_load_pkg IS

  c_batch_size CONSTANT PLS_INTEGER := 5000;

  FUNCTION clean_text(p_text IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN TRIM(REPLACE(REPLACE(p_text, CHR(13)), CHR(9), ' '));
  END clean_text;

  -- text to number, null if its not a number. also takes 12,5
  FUNCTION to_num(p_text IN VARCHAR2) RETURN NUMBER IS
    v VARCHAR2(100) := REPLACE(clean_text(p_text), ' ');
  BEGIN
    IF v IS NULL THEN
      RETURN NULL;
    END IF;
    IF INSTR(v, ',') > 0 AND INSTR(v, '.') = 0 THEN
      v := REPLACE(v, ',', '.');
    END IF;
    RETURN TO_NUMBER(v);
  EXCEPTION
    WHEN VALUE_ERROR OR INVALID_NUMBER THEN
      RETURN NULL;
  END to_num;

  PROCEDURE stage_raw_data(p_username IN VARCHAR2) IS
    v_count NUMBER;
  BEGIN
    kb_sec_pkg.check_access(p_username, 'LOAD_DATA');

    EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_buildings';

    INSERT /*+ APPEND */ INTO stg_buildings
      (uid_raw, model_raw, change_raw, ty2015_raw, ty2009_raw, name2015_raw,
       name2009_raw, height_raw, perim_raw, area_raw, lon_raw, lat_raw,
       sector_raw, district_raw)
    SELECT uid_raw, model_raw, change_raw, ty2015_raw, ty2009_raw, name2015_raw,
           name2009_raw, height_raw, perim_raw, area_raw, lon_raw, lat_raw,
           sector_raw, district_raw
      FROM stg_buildings_ext;
    v_count := SQL%ROWCOUNT;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Staged ' || v_count || ' raw rows into STG_BUILDINGS.');
  END stage_raw_data;

  PROCEDURE rebuild_sector_stats IS
  BEGIN
    DELETE FROM sector_stats;
    INSERT INTO sector_stats (sector_id, period_id, building_count, total_area_m2, multistorey_count)
    SELECT b.sector_id, o.period_id, COUNT(*), SUM(b.area_m2),
           SUM(CASE WHEN o.type_code IN (5,6) OR NVL(o.est_floors,0) >= 3 THEN 1 ELSE 0 END)
      FROM building_observations o
      JOIN buildings b ON b.building_id = o.building_id
     GROUP BY b.sector_id, o.period_id;
  END rebuild_sector_stats;

  PROCEDURE reset_project_data(p_username IN VARCHAR2) IS
  BEGIN
    kb_sec_pkg.check_access(p_username, 'LOAD_DATA');
    kb_sec_pkg.g_bulk_mode := TRUE;
    DELETE FROM predictions;
    DELETE FROM alerts;
    DELETE FROM inspections;
    DELETE FROM sector_stats;
    DELETE FROM building_observations;
    DELETE FROM buildings;
    kb_sec_pkg.g_bulk_mode := FALSE;

    INSERT INTO audit_log (table_name, record_id, action, new_value, changed_by)
    VALUES ('BUILDINGS', NULL, 'RESET', 'All building data removed before reload',
            kb_sec_pkg.current_actor);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Building data removed. You can now run the load again.');
  EXCEPTION
    WHEN OTHERS THEN
      kb_sec_pkg.g_bulk_mode := FALSE;
      ROLLBACK;
      RAISE;
  END reset_project_data;

  PROCEDURE clean_and_load(p_username IN VARCHAR2, p_run_id OUT NUMBER) IS
    CURSOR c_stg IS
      SELECT * FROM stg_buildings ORDER BY stg_id;
    TYPE t_stg_tab IS TABLE OF c_stg%ROWTYPE;
    l_rows t_stg_tab;

    TYPE t_num   IS TABLE OF NUMBER         INDEX BY PLS_INTEGER;
    TYPE t_flag  IS TABLE OF CHAR(1)        INDEX BY PLS_INTEGER;
    TYPE t_v20   IS TABLE OF VARCHAR2(20)   INDEX BY PLS_INTEGER;
    TYPE t_v50   IS TABLE OF VARCHAR2(50)   INDEX BY PLS_INTEGER;
    TYPE t_v200  IS TABLE OF VARCHAR2(200)  INDEX BY PLS_INTEGER;
    TYPE t_v1000 IS TABLE OF VARCHAR2(1000) INDEX BY PLS_INTEGER;
    TYPE t_seen  IS TABLE OF BOOLEAN        INDEX BY VARCHAR2(50);
    TYPE t_map   IS TABLE OF NUMBER         INDEX BY VARCHAR2(130);
    TYPE t_names IS TABLE OF VARCHAR2(20)   INDEX BY PLS_INTEGER;

    -- good buildings
    b_id t_num; b_sector t_num; b_change t_num; b_area t_num; b_perim t_num;
    b_lon t_num; b_lat t_num; b_split t_flag; b_status t_v20;
    b_stg t_num; b_line t_v1000;
    -- observations
    o_bid t_num; o_period t_num; o_type t_num; o_height t_num;
    -- rejects
    r_stg t_num; r_uid t_v50; r_line t_v1000; r_reason t_v200;

    l_seen     t_seen;
    l_sector   t_map;
    l_typename t_names;

    n_bld PLS_INTEGER; n_obs PLS_INTEGER; n_rej PLS_INTEGER;

    v_run_id    load_runs.run_id%TYPE;
    v_read      NUMBER := 0;
    v_loaded    NUMBER := 0;
    v_rejected  NUMBER := 0;
    v_fixed     NUMBER := 0;
    v_existing  NUMBER;

    -- current row
    v_uid NUMBER; v_ty15 NUMBER; v_ty09 NUMBER; v_change NUMBER;
    v_area NUMBER; v_perim NUMBER; v_height NUMBER; v_lon NUMBER; v_lat NUMBER;
    v_key VARCHAR2(130); v_reason VARCHAR2(200); v_line VARCHAR2(1000);
    v_name15 VARCHAR2(50); v_row_fixed BOOLEAN;

    e_bulk_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk_errors, -24381);

    PROCEDURE add_reject(p_stg NUMBER, p_uid VARCHAR2, p_line VARCHAR2, p_reason VARCHAR2) IS
    BEGIN
      n_rej := n_rej + 1;
      r_stg(n_rej) := p_stg; r_uid(n_rej) := SUBSTR(p_uid,1,50);
      r_line(n_rej) := p_line; r_reason(n_rej) := SUBSTR(p_reason,1,200);
    END add_reject;

    PROCEDURE clear_batch IS
    BEGIN
      b_id.DELETE; b_sector.DELETE; b_change.DELETE; b_area.DELETE; b_perim.DELETE;
      b_lon.DELETE; b_lat.DELETE; b_split.DELETE; b_status.DELETE; b_stg.DELETE; b_line.DELETE;
      o_bid.DELETE; o_period.DELETE; o_type.DELETE; o_height.DELETE;
      r_stg.DELETE; r_uid.DELETE; r_line.DELETE; r_reason.DELETE;
      n_bld := 0; n_obs := 0; n_rej := 0;
    END clear_batch;

    FUNCTION is_whole(p NUMBER) RETURN BOOLEAN IS
    BEGIN
      RETURN p IS NOT NULL AND p = TRUNC(p);
    END is_whole;

  BEGIN
    kb_sec_pkg.check_access(p_username, 'LOAD_DATA');

    SELECT COUNT(*) INTO v_existing FROM buildings;
    IF v_existing > 0 THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_duplicate,
        'Data is already loaded (' || v_existing || ' buildings). Run reset_project_data first.');
    END IF;

    -- some PCs use , as decimal so force .
    EXECUTE IMMEDIATE q'[ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,']';

    INSERT INTO load_runs (run_by) VALUES (kb_sec_pkg.current_actor)
    RETURNING run_id INTO v_run_id;
    p_run_id := v_run_id;

    -- districts and sectors from the data
    MERGE INTO districts d
    USING (SELECT DISTINCT INITCAP(kb_load_pkg.clean_text(district_raw)) AS dname
             FROM stg_buildings
            WHERE kb_load_pkg.clean_text(district_raw) IS NOT NULL) s
       ON (d.district_name = s.dname)
     WHEN NOT MATCHED THEN INSERT (district_name) VALUES (s.dname);

    MERGE INTO sectors se
    USING (SELECT DISTINCT INITCAP(kb_load_pkg.clean_text(st.sector_raw)) AS sname, d.district_id
             FROM stg_buildings st
             JOIN districts d ON d.district_name = INITCAP(kb_load_pkg.clean_text(st.district_raw))
            WHERE kb_load_pkg.clean_text(st.sector_raw) IS NOT NULL) s
       ON (se.sector_name = s.sname AND se.district_id = s.district_id)
     WHEN NOT MATCHED THEN INSERT (sector_name, district_id) VALUES (s.sname, s.district_id);

    -- lookups in memory
    FOR r IN (SELECT se.sector_id, UPPER(se.sector_name) || '|' || UPPER(d.district_name) AS k
                FROM sectors se JOIN districts d ON d.district_id = se.district_id) LOOP
      l_sector(r.k) := r.sector_id;
    END LOOP;
    FOR r IN (SELECT type_code, UPPER(type_name) AS tname FROM building_types) LOOP
      l_typename(r.type_code) := r.tname;
    END LOOP;

    kb_sec_pkg.g_bulk_mode := TRUE;

    -- 5000 rows at a time
    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO l_rows LIMIT c_batch_size;
      EXIT WHEN l_rows.COUNT = 0;
      clear_batch;

      FOR i IN 1 .. l_rows.COUNT LOOP
        v_read      := v_read + 1;
        v_reason    := NULL;
        v_row_fixed := FALSE;
        v_line := SUBSTR(l_rows(i).uid_raw || '|' || l_rows(i).model_raw || '|' ||
                  l_rows(i).change_raw || '|' || l_rows(i).ty2015_raw || '|' ||
                  l_rows(i).ty2009_raw || '|' || l_rows(i).name2015_raw || '|' ||
                  l_rows(i).name2009_raw || '|' || l_rows(i).height_raw || '|' ||
                  l_rows(i).perim_raw || '|' || l_rows(i).area_raw || '|' ||
                  l_rows(i).lon_raw || '|' || l_rows(i).lat_raw || '|' ||
                  l_rows(i).sector_raw || '|' || clean_text(l_rows(i).district_raw), 1, 1000);

        v_uid    := to_num(l_rows(i).uid_raw);
        v_ty15   := to_num(l_rows(i).ty2015_raw);
        v_ty09   := to_num(l_rows(i).ty2009_raw);
        v_change := to_num(l_rows(i).change_raw);
        v_area   := to_num(l_rows(i).area_raw);
        v_perim  := to_num(l_rows(i).perim_raw);
        v_height := to_num(l_rows(i).height_raw);
        v_lon    := to_num(l_rows(i).lon_raw);
        v_lat    := to_num(l_rows(i).lat_raw);
        v_key    := UPPER(INITCAP(clean_text(l_rows(i).sector_raw))) || '|' ||
                    UPPER(INITCAP(clean_text(l_rows(i).district_raw)));

        -- checks (first problem found = reason)
        IF NOT is_whole(v_uid) OR v_uid <= 0 THEN
          v_reason := 'Missing or invalid building UID';
        ELSIF l_seen.EXISTS(TO_CHAR(v_uid)) THEN
          v_reason := 'Duplicate building UID';
        ELSIF NOT is_whole(v_ty15) OR NOT is_whole(v_ty09)
              OR v_ty15 NOT BETWEEN 0 AND 9 OR v_ty09 NOT BETWEEN 0 AND 9 THEN
          v_reason := 'Invalid building type code';
        ELSIF v_ty15 = 0 AND v_ty09 = 0 THEN
          v_reason := 'Building type missing for both periods';
        ELSIF NOT is_whole(v_change) OR v_change NOT BETWEEN 1 AND 6 THEN
          v_reason := 'Invalid change code';
        ELSIF v_area IS NULL THEN
          v_reason := 'Missing or non-numeric footprint area';
        ELSIF v_area < 5 THEN
          v_reason := 'Footprint below 5 m2 minimum';
        ELSIF v_area > 100000 THEN
          v_reason := 'Footprint outlier (above 100,000 m2)';
        ELSIF v_ty15 > 0 AND clean_text(l_rows(i).height_raw) IS NOT NULL AND v_height IS NULL THEN
          v_reason := 'Height is not a number';
        ELSIF v_ty15 > 0 AND v_height < 0 THEN
          v_reason := 'Negative height';
        ELSIF v_ty15 > 0 AND v_height > 120 THEN
          v_reason := 'Height outlier (above 120 m)';
        ELSIF clean_text(l_rows(i).sector_raw) IS NULL OR NOT l_sector.EXISTS(v_key) THEN
          v_reason := 'No sector (building outside sector boundaries)';
        ELSIF v_lon IS NOT NULL AND (v_lon NOT BETWEEN 29.8 AND 30.5
              OR v_lat IS NULL OR v_lat NOT BETWEEN -2.2 AND -1.7) THEN
          v_reason := 'Coordinates outside the Kigali area';
        END IF;

        IF v_reason IS NOT NULL THEN
          add_reject(l_rows(i).stg_id, l_rows(i).uid_raw, v_line, v_reason);
        ELSE
          -- fixes
          IF v_ty15 = 0 OR v_height = 0 OR v_height IS NULL THEN
            IF v_ty15 > 0 THEN v_row_fixed := TRUE; END IF;
            v_height := NULL;
          END IF;
          IF v_perim IS NOT NULL AND v_perim <= 0 THEN
            v_perim := NULL; v_row_fixed := TRUE;
          END IF;
          v_name15 := UPPER(clean_text(l_rows(i).name2015_raw));
          IF v_ty15 > 0 AND v_name15 IS NOT NULL AND v_name15 <> l_typename(v_ty15) THEN
            v_row_fixed := TRUE;   -- wrong name, keep code
          END IF;
          IF INSTR(l_rows(i).area_raw, ',') > 0 OR INSTR(l_rows(i).height_raw, ',') > 0 THEN
            v_row_fixed := TRUE;
          END IF;
          IF v_row_fixed THEN v_fixed := v_fixed + 1; END IF;

          l_seen(TO_CHAR(v_uid)) := TRUE;

          n_bld := n_bld + 1;
          b_id(n_bld)     := v_uid;
          b_sector(n_bld) := l_sector(v_key);
          b_change(n_bld) := v_change;
          b_area(n_bld)   := ROUND(v_area, 2);
          b_perim(n_bld)  := ROUND(v_perim, 2);
          b_lon(n_bld)    := ROUND(v_lon, 6);
          b_lat(n_bld)    := ROUND(v_lat, 6);
          b_split(n_bld)  := CASE WHEN clean_text(l_rows(i).model_raw) = '1' THEN 'Y' ELSE 'N' END;
          b_status(n_bld) := CASE WHEN v_ty15 = 0 THEN 'DEMOLISHED'
                               WHEN v_ty15 = 9 THEN 'UNDER_CONSTRUCTION'
                               ELSE 'ACTIVE' END;
          b_stg(n_bld)    := l_rows(i).stg_id;
          b_line(n_bld)   := v_line;

          IF v_ty09 > 0 THEN   -- 2009
            n_obs := n_obs + 1;
            o_bid(n_obs) := v_uid; o_period(n_obs) := 1; o_type(n_obs) := v_ty09; o_height(n_obs) := NULL;
          END IF;
          IF v_ty15 > 0 THEN   -- 2015
            n_obs := n_obs + 1;
            o_bid(n_obs) := v_uid; o_period(n_obs) := 2; o_type(n_obs) := v_ty15;
            o_height(n_obs) := ROUND(v_height, 2);
          END IF;
        END IF;
      END LOOP;

      -- insert the batch
      IF n_bld > 0 THEN
        BEGIN
          FORALL i IN 1 .. n_bld SAVE EXCEPTIONS
            INSERT INTO buildings (building_id, sector_id, change_code, area_m2, perimeter_m,
                                   lon, lat, split_model, status)
            VALUES (b_id(i), b_sector(i), b_change(i), b_area(i), b_perim(i),
                    b_lon(i), b_lat(i), b_split(i), b_status(i));
          v_loaded := v_loaded + n_bld;
        EXCEPTION
          WHEN e_bulk_errors THEN
            v_loaded := v_loaded + n_bld - SQL%BULK_EXCEPTIONS.COUNT;
            FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              add_reject(b_stg(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX),
                         TO_CHAR(b_id(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX)),
                         b_line(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX),
                         'Database rejected: ' || SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE));
            END LOOP;
        END;
      END IF;

      IF n_obs > 0 THEN
        -- only if the building was inserted
        FORALL i IN 1 .. n_obs
          INSERT INTO building_observations (building_id, period_id, type_code, height_m, source)
          SELECT o_bid(i), o_period(i), o_type(i), o_height(i), 'SURVEY'
            FROM dual
           WHERE EXISTS (SELECT 1 FROM buildings WHERE building_id = o_bid(i));
      END IF;

      IF n_rej > 0 THEN
        FORALL i IN 1 .. n_rej
          INSERT INTO rejected_rows (run_id, stg_id, uid_raw, raw_line, reason)
          VALUES (v_run_id, r_stg(i), r_uid(i), r_line(i), r_reason(i));
        v_rejected := v_rejected + n_rej;
      END IF;

      COMMIT;
    END LOOP;
    CLOSE c_stg;

    kb_sec_pkg.g_bulk_mode := FALSE;

    -- totals and summary
    rebuild_sector_stats;

    UPDATE load_runs
       SET finished_at = SYSDATE, rows_read = v_read, rows_loaded = v_loaded,
           rows_rejected = v_rejected, rows_fixed = v_fixed
     WHERE run_id = v_run_id;

    INSERT INTO audit_log (table_name, record_id, action, new_value, changed_by)
    VALUES ('LOAD_RUNS', TO_CHAR(v_run_id), 'DATA_LOAD',
            'read=' || v_read || '; loaded=' || v_loaded || '; rejected=' || v_rejected ||
            '; fixed=' || v_fixed, kb_sec_pkg.current_actor);

    INSERT INTO alerts (alert_type, message)
    VALUES ('DATA_LOAD', 'Load run ' || v_run_id || ': ' || v_loaded || ' buildings loaded, ' ||
            v_rejected || ' rows rejected, ' || v_fixed || ' rows fixed.');
    COMMIT;

    print_load_report(v_run_id);
  EXCEPTION
    WHEN OTHERS THEN
      kb_sec_pkg.g_bulk_mode := FALSE;
      IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
      ROLLBACK;
      RAISE;
  END clean_and_load;

  PROCEDURE print_load_report(p_run_id IN NUMBER) IS
    v_run load_runs%ROWTYPE;
    CURSOR c_reasons IS
      SELECT reason, COUNT(*) AS n
        FROM rejected_rows
       WHERE run_id = p_run_id
       GROUP BY reason
       ORDER BY n DESC;
  BEGIN
    SELECT * INTO v_run FROM load_runs WHERE run_id = p_run_id;

    DBMS_OUTPUT.PUT_LINE('==================================================');
    DBMS_OUTPUT.PUT_LINE(' LOAD REPORT - run ' || p_run_id || '  by ' || v_run.run_by);
    DBMS_OUTPUT.PUT_LINE('==================================================');
    DBMS_OUTPUT.PUT_LINE(RPAD(' Rows read', 25)     || LPAD(TO_CHAR(v_run.rows_read,     '999,999,990'), 14));
    DBMS_OUTPUT.PUT_LINE(RPAD(' Buildings loaded', 25) || LPAD(TO_CHAR(v_run.rows_loaded,  '999,999,990'), 14));
    DBMS_OUTPUT.PUT_LINE(RPAD(' Rows rejected', 25) || LPAD(TO_CHAR(v_run.rows_rejected, '999,999,990'), 14));
    DBMS_OUTPUT.PUT_LINE(RPAD(' Rows fixed', 25)    || LPAD(TO_CHAR(v_run.rows_fixed,    '999,999,990'), 14));
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE(' Rejected by reason:');
    FOR r IN c_reasons LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(SUBSTR(r.reason, 1, 40), 40) || LPAD(r.n, 8));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('==================================================');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('No load run with id ' || p_run_id || '.');
  END print_load_report;

END kb_load_pkg;
/
