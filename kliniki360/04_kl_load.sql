/* =====================================================================
   Kliniki360 - 04_kl_load.sql
   Creates:
     KL_CTX   - session context (current app user, bulk-load flag used by
                the triggers)
     KL_UTIL  - small helpers: text cleaning, distance in metres,
                care level of a facility type, settings
     KL_LOAD  - the data load: external table -> STG_FACILITY ->
                clean tables, with rejected rows and a load report
     Views    - V_LOAD_SUMMARY, V_LOAD_REJECTS_BY_REASON

   KL_LOAD is not called by the website directly: kl_app.run_load checks
   the ADMIN role first and then calls KL_LOAD.

   CLEANING DECISIONS (problems found in the real file)
   -------------------------------------------------------------------
   Problem                                   Rows      Decision
   Exact duplicate rows                         3      REJECT copy (EXACT_DUPLICATE), keep first
   Same country+name+type within 100 m         317     REJECT later one (DUPLICATE_SAME_PLACE),
                                                       business rule 2
   Missing coordinates (and source)          2,347     LOAD, location_status = MISSING
   Missing ownership                        30,335     LOAD as UNKNOWN (never guessed)
   Ownership written 20 ways                  all      MAP to 9 standard categories (OWNERSHIP_ALIAS)
   Coordinate source written 16 ways          all      MATCH on UPPER(TRIM) -> 9 sources
   Extra / double spaces in names,         4,801 /     TRIM and collapse spaces
     types, regions                        220 / 679
   Coordinates far outside the rest of         103     LOAD, location_status = SUSPECT
     the country's facilities                          (officer reviews, not deleted)
   Missing country / region / name / type      0       REJECT (MISSING_REQUIRED), rule kept
   Text in a coordinate field                  0       REJECT (BAD_COORDINATE), rule kept
   Coordinates outside sub-Saharan Africa      0       REJECT (COORD_OUT_OF_RANGE), business rule 1
   Unknown ownership / coordinate source       0       REJECT, so new spellings are noticed
   Result: 98,745 rows read, 98,425 loaded, 320 rejected, 31,288 flagged.
   ===================================================================== */

SET DEFINE OFF

-- One extra setting used by the SUSPECT check
MERGE INTO app_setting s
USING (SELECT 'SUSPECT_MARGIN_DEG' k FROM dual) x ON (s.setting_key = x.k)
WHEN NOT MATCHED THEN INSERT (setting_key, setting_value, description)
VALUES ('SUSPECT_MARGIN_DEG', 1,
        'A located facility is SUSPECT if it lies this many degrees outside the box holding 98% of its country''s facilities');
COMMIT;

/* =====================================================================
   KL_CTX: who is acting, and whether a bulk load is running
   ===================================================================== */
CREATE OR REPLACE PACKAGE kl_ctx AS
  g_app_user_id  NUMBER  := NULL;    -- set by the security package after a token check
  g_bulk_load    BOOLEAN := FALSE;   -- TRUE during KL_LOAD: row triggers skip their work
  g_reason       VARCHAR2(400 CHAR); -- reason for the current change, read by the history trigger

  PROCEDURE set_user (p_user_id NUMBER);
  FUNCTION  current_user_id RETURN NUMBER;
  FUNCTION  is_bulk_load    RETURN BOOLEAN;
END kl_ctx;
/

CREATE OR REPLACE PACKAGE BODY kl_ctx AS
  PROCEDURE set_user (p_user_id NUMBER) IS
  BEGIN
    g_app_user_id := p_user_id;
  END;

  FUNCTION current_user_id RETURN NUMBER IS
  BEGIN
    RETURN g_app_user_id;
  END;

  FUNCTION is_bulk_load RETURN BOOLEAN IS
  BEGIN
    RETURN g_bulk_load;
  END;
END kl_ctx;
/

/* =====================================================================
   KL_UTIL: helpers used by the load and the application packages
   ===================================================================== */
CREATE OR REPLACE PACKAGE kl_util AS
  -- Trim, turn non-breaking spaces into spaces, collapse repeated spaces.
  FUNCTION clean_text (p_text VARCHAR2) RETURN VARCHAR2 DETERMINISTIC;

  -- Text -> number, or NULL if the text is not a valid number.
  FUNCTION to_num (p_text VARCHAR2) RETURN NUMBER;

  -- Great-circle distance between two points, in metres (haversine).
  FUNCTION distance_m (p_lat1 NUMBER, p_lon1 NUMBER,
                       p_lat2 NUMBER, p_lon2 NUMBER) RETURN NUMBER DETERMINISTIC;

  -- Care level of a facility type name, in any of the languages in the file:
  -- HOSPITAL, HEALTH_CENTRE, HEALTH_POST, CLINIC or OTHER.
  FUNCTION level_group (p_type_name VARCHAR2) RETURN VARCHAR2 DETERMINISTIC;

  -- Value of a row in APP_SETTING (error if missing).
  FUNCTION setting (p_key VARCHAR2) RETURN NUMBER;
END kl_util;
/

CREATE OR REPLACE PACKAGE BODY kl_util AS

  FUNCTION clean_text (p_text VARCHAR2) RETURN VARCHAR2 DETERMINISTIC IS
  BEGIN
    IF p_text IS NULL THEN RETURN NULL; END IF;
    RETURN TRIM(REGEXP_REPLACE(REPLACE(p_text, UNISTR('\00A0'), ' '), '[[:space:]]+', ' '));
  END clean_text;

  FUNCTION to_num (p_text VARCHAR2) RETURN NUMBER IS
  BEGIN
    IF TRIM(p_text) IS NULL THEN RETURN NULL; END IF;
    -- The file always uses '.' as decimal point, whatever the laptop's language.
    RETURN TO_NUMBER(TRIM(p_text), '9999999999D99999999999999999999',
                     'NLS_NUMERIC_CHARACTERS=''.,''');
  EXCEPTION
    WHEN VALUE_ERROR OR INVALID_NUMBER THEN
      RETURN NULL;
  END to_num;

  FUNCTION distance_m (p_lat1 NUMBER, p_lon1 NUMBER,
                       p_lat2 NUMBER, p_lon2 NUMBER) RETURN NUMBER DETERMINISTIC IS
    c_r    CONSTANT NUMBER := 6371000;              -- earth radius in metres
    c_rad  CONSTANT NUMBER := ACOS(-1) / 180;
    v_dlat NUMBER;
    v_dlon NUMBER;
    v_a    NUMBER;
  BEGIN
    IF p_lat1 IS NULL OR p_lon1 IS NULL OR p_lat2 IS NULL OR p_lon2 IS NULL THEN
      RETURN NULL;
    END IF;
    v_dlat := (p_lat2 - p_lat1) * c_rad;
    v_dlon := (p_lon2 - p_lon1) * c_rad;
    v_a := POWER(SIN(v_dlat / 2), 2)
         + COS(p_lat1 * c_rad) * COS(p_lat2 * c_rad) * POWER(SIN(v_dlon / 2), 2);
    RETURN 2 * c_r * ASIN(LEAST(1, SQRT(v_a)));
  END distance_m;

  FUNCTION level_group (p_type_name VARCHAR2) RETURN VARCHAR2 DETERMINISTIC IS
    v VARCHAR2(200 CHAR) := UPPER(p_type_name);
  BEGIN
    -- Order matters: a "Centre de Santé et de Promotion Sociale" (CSPS) is a
    -- health centre, not a post, so centres are tested before posts.
    IF REGEXP_LIKE(v, 'HOSPITA|H(Ô|O)PITAL|(^|[^A-Z])(CHU|CHR|CHD)([^A-Z]|$)') THEN
      RETURN 'HOSPITAL';
    ELSIF REGEXP_LIKE(v, 'CENT(RE|ER)|CENTRO|(^|[^A-Z])(CSPS|CSI|CSB[0-9]?|CS)([^A-Z]|$)') THEN
      RETURN 'HEALTH_CENTRE';
    ELSIF REGEXP_LIKE(v, 'POST|(^|[^A-Z])PS([^A-Z]|$)|HUT|STATION|UNIT|CHPS|COMMUNITY-BASED') THEN
      RETURN 'HEALTH_POST';
    ELSIF REGEXP_LIKE(v, 'CLINI|DISPENS|MATERN|CABINET') THEN
      RETURN 'CLINIC';
    END IF;
    RETURN 'OTHER';
  END level_group;

  FUNCTION setting (p_key VARCHAR2) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT setting_value INTO v FROM app_setting WHERE setting_key = p_key;
    RETURN v;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20900, 'Setting "' || p_key || '" is missing from APP_SETTING.');
  END setting;

END kl_util;
/

/* =====================================================================
   KL_LOAD: external table -> staging -> clean tables
   ===================================================================== */
CREATE OR REPLACE PACKAGE kl_load AS
  e_already_loaded EXCEPTION;
  e_file_problem   EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_already_loaded, -20101);
  PRAGMA EXCEPTION_INIT(e_file_problem,   -20102);

  -- Loads ssa_mfl.csv. Returns nothing, prints the report and stores totals
  -- in LOAD_RUN. p_run_by = APP_USER.user_id of the admin (NULL for first setup).
  PROCEDURE load_facilities (p_run_by NUMBER DEFAULT NULL,
                             p_source_file VARCHAR2 DEFAULT 'ssa_mfl.csv');

  -- Prints the report of a load (latest load if p_load_run_id is NULL).
  PROCEDURE print_load_report (p_load_run_id NUMBER DEFAULT NULL);
END kl_load;
/

CREATE OR REPLACE PACKAGE BODY kl_load AS

  c_batch CONSTANT PLS_INTEGER := 2000;

  -- caches: text key -> id
  TYPE t_id_map  IS TABLE OF NUMBER        INDEX BY VARCHAR2(600);
  TYPE t_flag    IS TABLE OF BOOLEAN       INDEX BY VARCHAR2(2000);
  TYPE t_points  IS TABLE OF VARCHAR2(60);                       -- 'lat|lon'
  TYPE t_pt_map  IS TABLE OF t_points      INDEX BY VARCHAR2(600);

  g_country   t_id_map;
  g_admin1    t_id_map;
  g_type      t_id_map;
  g_owner     t_id_map;
  g_coordsrc  t_id_map;
  g_seen_raw  t_flag;          -- exact duplicate check
  g_seen_pts  t_pt_map;        -- near-duplicate check (same country+name+type)
  g_unknown_owner_id NUMBER;

  /* ---------- lookups that create missing reference rows ---------- */
  FUNCTION country_id (p_name VARCHAR2) RETURN NUMBER IS
    v_key VARCHAR2(600) := UPPER(p_name);
    v_id  NUMBER;
  BEGIN
    IF g_country.EXISTS(v_key) THEN RETURN g_country(v_key); END IF;
    BEGIN
      SELECT country_id INTO v_id FROM country WHERE UPPER(country_name) = v_key;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      INSERT INTO country (country_name) VALUES (p_name) RETURNING country_id INTO v_id;
    END;
    g_country(v_key) := v_id;
    RETURN v_id;
  END country_id;

  FUNCTION admin1_id (p_country_id NUMBER, p_name VARCHAR2) RETURN NUMBER IS
    v_key VARCHAR2(600) := p_country_id || '|' || UPPER(p_name);
    v_id  NUMBER;
  BEGIN
    IF g_admin1.EXISTS(v_key) THEN RETURN g_admin1(v_key); END IF;
    BEGIN
      SELECT admin1_id INTO v_id FROM admin1_region
      WHERE country_id = p_country_id AND UPPER(admin1_name) = UPPER(p_name);
    EXCEPTION WHEN NO_DATA_FOUND THEN
      INSERT INTO admin1_region (country_id, admin1_name)
      VALUES (p_country_id, p_name) RETURNING admin1_id INTO v_id;
    END;
    g_admin1(v_key) := v_id;
    RETURN v_id;
  END admin1_id;

  FUNCTION type_id (p_country_id NUMBER, p_name VARCHAR2) RETURN NUMBER IS
    v_key VARCHAR2(600) := p_country_id || '|' || UPPER(p_name);
    v_id  NUMBER;
  BEGIN
    IF g_type.EXISTS(v_key) THEN RETURN g_type(v_key); END IF;
    BEGIN
      SELECT type_id INTO v_id FROM facility_type
      WHERE country_id = p_country_id AND UPPER(type_name) = UPPER(p_name);
    EXCEPTION WHEN NO_DATA_FOUND THEN
      INSERT INTO facility_type (country_id, type_name, level_group)
      VALUES (p_country_id, p_name, kl_util.level_group(p_name))
      RETURNING type_id INTO v_id;
    END;
    g_type(v_key) := v_id;
    RETURN v_id;
  END type_id;

  /* ---------- fill the ownership and coordinate-source caches ---------- */
  PROCEDURE load_caches IS
  BEGIN
    g_country.DELETE; g_admin1.DELETE; g_type.DELETE;
    g_owner.DELETE;   g_coordsrc.DELETE;
    g_seen_raw.DELETE; g_seen_pts.DELETE;

    FOR r IN (SELECT raw_value, ownership_id FROM ownership_alias) LOOP
      g_owner(UPPER(kl_util.clean_text(r.raw_value))) := r.ownership_id;
    END LOOP;
    FOR r IN (SELECT source_name, coord_source_id FROM coordinate_source) LOOP
      g_coordsrc(UPPER(r.source_name)) := r.coord_source_id;
    END LOOP;
    SELECT ownership_id INTO g_unknown_owner_id
    FROM ownership_type WHERE ownership_code = 'UNKNOWN';
  END load_caches;

  /* ---------- is there an accepted facility with the same key within N metres? ---------- */
  FUNCTION near_duplicate (p_key VARCHAR2, p_lat NUMBER, p_lon NUMBER,
                           p_limit_m NUMBER) RETURN BOOLEAN IS
    v_lat NUMBER; v_lon NUMBER; v_pos PLS_INTEGER;
  BEGIN
    IF p_lat IS NULL OR NOT g_seen_pts.EXISTS(p_key) THEN RETURN FALSE; END IF;
    FOR i IN 1 .. g_seen_pts(p_key).COUNT LOOP
      v_pos := INSTR(g_seen_pts(p_key)(i), '|');
      v_lat := TO_NUMBER(SUBSTR(g_seen_pts(p_key)(i), 1, v_pos - 1));
      v_lon := TO_NUMBER(SUBSTR(g_seen_pts(p_key)(i), v_pos + 1));
      IF kl_util.distance_m(p_lat, p_lon, v_lat, v_lon) <= p_limit_m THEN
        RETURN TRUE;
      END IF;
    END LOOP;
    RETURN FALSE;
  END near_duplicate;

  PROCEDURE remember_point (p_key VARCHAR2, p_lat NUMBER, p_lon NUMBER) IS
  BEGIN
    IF p_lat IS NULL THEN RETURN; END IF;
    IF NOT g_seen_pts.EXISTS(p_key) THEN g_seen_pts(p_key) := t_points(); END IF;
    g_seen_pts(p_key).EXTEND;
    -- stored with '.' decimals and read back by TO_NUMBER in the same session
    g_seen_pts(p_key)(g_seen_pts(p_key).COUNT) := TO_CHAR(p_lat) || '|' || TO_CHAR(p_lon);
  END remember_point;

  /* =================================================================
     MAIN LOAD
     ================================================================= */
  PROCEDURE load_facilities (p_run_by NUMBER DEFAULT NULL,
                             p_source_file VARCHAR2 DEFAULT 'ssa_mfl.csv') IS

    -- raw rows read from the external table
    TYPE t_ext IS TABLE OF stg_facility_ext%ROWTYPE;
    l_ext t_ext;
    TYPE t_rowno IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    l_rowno t_rowno;            -- file row numbers for the batch (FORALL cannot compute v_row_no + i)
    v_errmsg VARCHAR2(400);
    CURSOR c_ext IS SELECT * FROM stg_facility_ext;

    -- staging rows to clean
    TYPE t_stg IS TABLE OF stg_facility%ROWTYPE;
    l_stg t_stg;
    CURSOR c_stg (p_run NUMBER) IS
      SELECT * FROM stg_facility WHERE load_run_id = p_run ORDER BY source_row_no;

    -- rows accepted in the current batch
    TYPE t_num  IS TABLE OF NUMBER;
    TYPE t_txt  IS TABLE OF VARCHAR2(100 CHAR);
    TYPE t_loc  IS TABLE OF VARCHAR2(10);
    a_admin1 t_num := t_num(); a_type t_num := t_num(); a_owner t_num := t_num();
    a_csrc   t_num := t_num(); a_lat  t_num := t_num(); a_lon   t_num := t_num();
    a_rowno  t_num := t_num(); a_stgid t_num := t_num();
    a_name   t_txt := t_txt(); a_loc  t_loc := t_loc();

    -- rows rejected in the current batch
    TYPE t_reason IS TABLE OF VARCHAR2(30);
    TYPE t_rtext  IS TABLE OF VARCHAR2(400 CHAR);
    TYPE t_raw    IS TABLE OF VARCHAR2(1500 CHAR);
    r_stgid t_num := t_num(); r_rowno t_num := t_num();
    r_code  t_reason := t_reason(); r_text t_rtext := t_rtext(); r_raw t_raw := t_raw();

    v_run_id      NUMBER;
    v_row_no      NUMBER := 0;
    v_read        NUMBER := 0;
    v_loaded      NUMBER := 0;
    v_rejected    NUMBER := 0;
    v_flagged     NUMBER := 0;
    v_dup_limit   NUMBER;
    v_margin      NUMBER;
    v_existing    NUMBER;

    -- cleaned values of one row
    v_country  VARCHAR2(200 CHAR); v_admin1 VARCHAR2(200 CHAR);
    v_name     VARCHAR2(400 CHAR); v_type   VARCHAR2(200 CHAR);
    v_owner    VARCHAR2(200 CHAR); v_csrc   VARCHAR2(200 CHAR);
    v_lat      NUMBER; v_lon NUMBER;
    v_owner_id NUMBER; v_csrc_id NUMBER; v_cid NUMBER;
    v_rawkey   VARCHAR2(2000 CHAR); v_dupkey VARCHAR2(600 CHAR);
    v_reason   VARCHAR2(30); v_reason_txt VARCHAR2(400 CHAR);

    e_bulk_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk_errors, -24381);

    PROCEDURE add_reject (p_stg stg_facility%ROWTYPE, p_code VARCHAR2, p_text VARCHAR2) IS
    BEGIN
      r_stgid.EXTEND; r_stgid(r_stgid.COUNT) := p_stg.stg_id;
      r_rowno.EXTEND; r_rowno(r_rowno.COUNT) := p_stg.source_row_no;
      r_code.EXTEND;  r_code(r_code.COUNT)   := p_code;
      r_text.EXTEND;  r_text(r_text.COUNT)   := SUBSTR(p_text, 1, 400);
      r_raw.EXTEND;   r_raw(r_raw.COUNT)     := SUBSTR(
          p_stg.raw_country || '|' || p_stg.raw_admin1 || '|' || p_stg.raw_facility_name || '|' ||
          p_stg.raw_facility_type || '|' || p_stg.raw_ownership || '|' || p_stg.raw_lat || '|' ||
          p_stg.raw_long || '|' || p_stg.raw_ll_source, 1, 1500);
    END add_reject;

    PROCEDURE flush_batch IS
      v_err_idx PLS_INTEGER;
    BEGIN
      -- 1. accepted rows -> FACILITY (rows that still fail a constraint become rejects)
      IF a_name.COUNT > 0 THEN
        BEGIN
          FORALL i IN 1 .. a_name.COUNT SAVE EXCEPTIONS
            INSERT INTO facility (admin1_id, type_id, ownership_id, coord_source_id,
                                  facility_name, latitude, longitude,
                                  status, location_status, data_source, source_row_no, created_by)
            VALUES (a_admin1(i), a_type(i), a_owner(i), a_csrc(i),
                    a_name(i), a_lat(i), a_lon(i),
                    'OPEN', a_loc(i), 'KWTRP-2019', a_rowno(i), p_run_by);
          v_loaded := v_loaded + a_name.COUNT;
        EXCEPTION
          WHEN e_bulk_errors THEN
            v_loaded := v_loaded + a_name.COUNT - SQL%BULK_EXCEPTIONS.COUNT;
            FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              v_err_idx := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
              r_stgid.EXTEND; r_stgid(r_stgid.COUNT) := a_stgid(v_err_idx);
              r_rowno.EXTEND; r_rowno(r_rowno.COUNT) := a_rowno(v_err_idx);
              r_code.EXTEND;  r_code(r_code.COUNT)   := 'OTHER';
              r_text.EXTEND;  r_text(r_text.COUNT)   :=
                  SUBSTR('Insert failed: ' || SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE), 1, 400);
              r_raw.EXTEND;   r_raw(r_raw.COUNT)     := a_name(v_err_idx);
            END LOOP;
        END;
      END IF;

      -- 2. rejected rows -> REJECTED_ROW (bad rows are never lost)
      IF r_code.COUNT > 0 THEN
        FORALL i IN 1 .. r_code.COUNT
          INSERT INTO rejected_row (load_run_id, stg_id, source_row_no, reason_code, reason_text, raw_row)
          VALUES (v_run_id, r_stgid(i), r_rowno(i), r_code(i), r_text(i), r_raw(i));
        v_rejected := v_rejected + r_code.COUNT;
      END IF;

      a_admin1.DELETE; a_type.DELETE; a_owner.DELETE; a_csrc.DELETE; a_lat.DELETE;
      a_lon.DELETE; a_rowno.DELETE; a_stgid.DELETE; a_name.DELETE; a_loc.DELETE;
      r_stgid.DELETE; r_rowno.DELETE; r_code.DELETE; r_text.DELETE; r_raw.DELETE;
    END flush_batch;

  BEGIN
    /* ---------- 0. safety checks ---------- */
    SELECT COUNT(*) INTO v_existing FROM facility WHERE data_source = 'KWTRP-2019';
    IF v_existing > 0 THEN
      RAISE_APPLICATION_ERROR(-20101,
        'The facility file is already loaded (' || v_existing || ' facilities). '
        || 'Re-run 01_create_tables.sql and 02_seed_reference.sql to start from empty tables.');
    END IF;

    v_dup_limit := kl_util.setting('DUPLICATE_DISTANCE_M');
    v_margin    := kl_util.setting('SUSPECT_MARGIN_DEG');
    load_caches;
    kl_ctx.g_bulk_load := TRUE;          -- row triggers skip per-row work during the bulk load

    INSERT INTO load_run (source_file, run_by) VALUES (p_source_file, p_run_by)
    RETURNING load_run_id INTO v_run_id;

    /* ---------- 1. external table -> STG_FACILITY (BULK COLLECT + FORALL) ---------- */
    BEGIN
      OPEN c_ext;
      LOOP
        FETCH c_ext BULK COLLECT INTO l_ext LIMIT 5000;
        EXIT WHEN l_ext.COUNT = 0;
        l_rowno.DELETE;
        FOR i IN 1 .. l_ext.COUNT LOOP
          l_rowno(i) := v_row_no + i;
        END LOOP;
        FORALL i IN 1 .. l_ext.COUNT
          INSERT INTO stg_facility (load_run_id, source_row_no, raw_country, raw_admin1,
                                    raw_facility_name, raw_facility_type, raw_ownership,
                                    raw_lat, raw_long, raw_ll_source)
          VALUES (v_run_id, l_rowno(i), l_ext(i).raw_country, l_ext(i).raw_admin1,
                  l_ext(i).raw_facility_name, l_ext(i).raw_facility_type, l_ext(i).raw_ownership,
                  l_ext(i).raw_lat, l_ext(i).raw_long, l_ext(i).raw_ll_source);
        v_row_no := v_row_no + l_ext.COUNT;
      END LOOP;
      CLOSE c_ext;
    EXCEPTION
      WHEN OTHERS THEN
        IF c_ext%ISOPEN THEN CLOSE c_ext; END IF;
        RAISE_APPLICATION_ERROR(-20102,
          'Could not read the CSV file through STG_FACILITY_EXT. Check that ' || p_source_file
          || ' is in the KLINIKI_DATA_DIR folder. Oracle said: ' || SQLERRM);
    END;
    v_read := v_row_no;

    /* ---------- 2. clean each staging row ---------- */
    OPEN c_stg(v_run_id);
    LOOP
      FETCH c_stg BULK COLLECT INTO l_stg LIMIT c_batch;
      EXIT WHEN l_stg.COUNT = 0;

      FOR i IN 1 .. l_stg.COUNT LOOP
        v_reason := NULL; v_reason_txt := NULL;

        v_country := kl_util.clean_text(l_stg(i).raw_country);
        v_admin1  := kl_util.clean_text(l_stg(i).raw_admin1);
        v_name    := kl_util.clean_text(l_stg(i).raw_facility_name);
        v_type    := kl_util.clean_text(l_stg(i).raw_facility_type);
        v_owner   := kl_util.clean_text(l_stg(i).raw_ownership);
        v_csrc    := kl_util.clean_text(l_stg(i).raw_ll_source);
        v_lat     := kl_util.to_num(l_stg(i).raw_lat);
        v_lon     := kl_util.to_num(l_stg(i).raw_long);

        v_rawkey := SUBSTR(l_stg(i).raw_country || '|' || l_stg(i).raw_admin1 || '|' ||
                    l_stg(i).raw_facility_name || '|' || l_stg(i).raw_facility_type || '|' ||
                    l_stg(i).raw_ownership || '|' || l_stg(i).raw_lat || '|' ||
                    l_stg(i).raw_long || '|' || l_stg(i).raw_ll_source, 1, 2000);
        v_dupkey := SUBSTR(UPPER(v_country || '|' || v_name || '|' || v_type), 1, 600);

        -- checks in order, the first problem found is the reason recorded
        IF v_country IS NULL OR v_admin1 IS NULL OR v_name IS NULL OR v_type IS NULL THEN
          v_reason := 'MISSING_REQUIRED';
          v_reason_txt := 'Country, region, facility name and facility type are all required.';
        ELSIF LENGTH(v_name) > 100 THEN
          v_reason := 'NAME_TOO_LONG';
          v_reason_txt := 'Facility name is longer than 100 characters.';
        ELSIF g_seen_raw.EXISTS(v_rawkey) THEN
          v_reason := 'EXACT_DUPLICATE';
          v_reason_txt := 'Identical to an earlier row in the file.';
        ELSIF (TRIM(l_stg(i).raw_lat) IS NOT NULL AND v_lat IS NULL)
           OR (TRIM(l_stg(i).raw_long) IS NOT NULL AND v_lon IS NULL)
           OR ((v_lat IS NULL) <> (v_lon IS NULL)) THEN
          v_reason := 'BAD_COORDINATE';
          v_reason_txt := 'Latitude/longitude is not a valid number, or only one of them is given.';
        ELSIF v_lat IS NOT NULL AND (v_lat NOT BETWEEN -35 AND 26 OR v_lon NOT BETWEEN -26 AND 64) THEN
          v_reason := 'COORD_OUT_OF_RANGE';
          v_reason_txt := 'Coordinates ' || v_lat || ', ' || v_lon || ' are outside sub-Saharan Africa.';
        ELSIF v_owner IS NOT NULL AND NOT g_owner.EXISTS(UPPER(v_owner)) THEN
          v_reason := 'UNKNOWN_OWNERSHIP';
          v_reason_txt := 'Ownership "' || v_owner || '" is not in OWNERSHIP_ALIAS.';
        ELSIF v_csrc IS NOT NULL AND NOT g_coordsrc.EXISTS(UPPER(v_csrc)) THEN
          v_reason := 'UNKNOWN_COORD_SOURCE';
          v_reason_txt := 'Coordinate source "' || v_csrc || '" is not in COORDINATE_SOURCE.';
        ELSIF near_duplicate(v_dupkey, v_lat, v_lon, v_dup_limit) THEN
          v_reason := 'DUPLICATE_SAME_PLACE';
          v_reason_txt := 'Same country, name and type as an earlier facility within '
                          || v_dup_limit || ' m (business rule 2).';
        END IF;

        g_seen_raw(v_rawkey) := TRUE;

        IF v_reason IS NOT NULL THEN
          add_reject(l_stg(i), v_reason, v_reason_txt);
        ELSE
          v_owner_id := CASE WHEN v_owner IS NULL THEN g_unknown_owner_id
                             ELSE g_owner(UPPER(v_owner)) END;
          v_csrc_id  := CASE WHEN v_csrc IS NULL THEN NULL
                             ELSE g_coordsrc(UPPER(v_csrc)) END;
          v_cid      := country_id(v_country);

          a_admin1.EXTEND; a_admin1(a_admin1.COUNT) := admin1_id(v_cid, v_admin1);
          a_type.EXTEND;   a_type(a_type.COUNT)     := type_id(v_cid, v_type);
          a_owner.EXTEND;  a_owner(a_owner.COUNT)   := v_owner_id;
          a_csrc.EXTEND;   a_csrc(a_csrc.COUNT)     := v_csrc_id;
          a_lat.EXTEND;    a_lat(a_lat.COUNT)       := ROUND(v_lat, 6);
          a_lon.EXTEND;    a_lon(a_lon.COUNT)       := ROUND(v_lon, 6);
          a_name.EXTEND;   a_name(a_name.COUNT)     := v_name;
          a_loc.EXTEND;    a_loc(a_loc.COUNT)       := CASE WHEN v_lat IS NULL THEN 'MISSING' ELSE 'OK' END;
          a_rowno.EXTEND;  a_rowno(a_rowno.COUNT)   := l_stg(i).source_row_no;
          a_stgid.EXTEND;  a_stgid(a_stgid.COUNT)   := l_stg(i).stg_id;

          remember_point(v_dupkey, v_lat, v_lon);
        END IF;
      END LOOP;

      flush_batch;
    END LOOP;
    CLOSE c_stg;

    /* ---------- 3. flag SUSPECT locations (far outside the country's usual area) ---------- */
    UPDATE facility f
    SET    f.location_status = 'SUSPECT'
    WHERE  f.location_status = 'OK'
    AND    f.data_source = 'KWTRP-2019'
    AND    EXISTS (
             SELECT 1
             FROM   admin1_region a
             JOIN  (SELECT a2.country_id,
                           PERCENTILE_CONT(0.01) WITHIN GROUP (ORDER BY f2.latitude)  lat_lo,
                           PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY f2.latitude)  lat_hi,
                           PERCENTILE_CONT(0.01) WITHIN GROUP (ORDER BY f2.longitude) lon_lo,
                           PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY f2.longitude) lon_hi
                    FROM   facility f2
                    JOIN   admin1_region a2 ON a2.admin1_id = f2.admin1_id
                    WHERE  f2.latitude IS NOT NULL
                    GROUP  BY a2.country_id) b
                    ON b.country_id = a.country_id
             WHERE  a.admin1_id = f.admin1_id
             AND   (f.latitude  < b.lat_lo - v_margin OR f.latitude  > b.lat_hi + v_margin
                 OR f.longitude < b.lon_lo - v_margin OR f.longitude > b.lon_hi + v_margin));

    /* ---------- 4. totals per region ---------- */
    UPDATE admin1_region a
    SET    a.facility_count = (SELECT COUNT(*) FROM facility f WHERE f.admin1_id = a.admin1_id);

    SELECT COUNT(*) INTO v_flagged
    FROM   facility
    WHERE  data_source = 'KWTRP-2019'
    AND   (location_status <> 'OK' OR ownership_id = g_unknown_owner_id);

    /* ---------- 5. close the run, record history ---------- */
    UPDATE load_run
    SET    finished_at   = SYSTIMESTAMP,
           rows_read     = v_read,
           rows_loaded   = v_loaded,
           rows_rejected = v_rejected,
           rows_flagged  = v_flagged,
           status        = 'DONE'
    WHERE  load_run_id = v_run_id;

    INSERT INTO audit_log (table_name, record_id, action, new_values, app_user_id)
    VALUES ('LOAD_RUN', TO_CHAR(v_run_id), 'LOAD',
            'read=' || v_read || ', loaded=' || v_loaded || ', rejected=' || v_rejected
            || ', flagged=' || v_flagged, p_run_by);

    COMMIT;
    kl_ctx.g_bulk_load := FALSE;
    g_seen_raw.DELETE; g_seen_pts.DELETE;    -- free memory

    print_load_report(v_run_id);

  EXCEPTION
    WHEN OTHERS THEN
      kl_ctx.g_bulk_load := FALSE;
      IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
      ROLLBACK;
      -- keep a trace of the failed attempt
      v_errmsg := SUBSTR(SQLERRM, 1, 120);     -- SQLERRM cannot be used inside a SQL statement
      IF v_run_id IS NOT NULL THEN
        INSERT INTO load_run (source_file, status, finished_at, run_by)
        VALUES (SUBSTR(p_source_file || ' (failed: ' || v_errmsg || ')', 1, 200), 'FAILED', SYSTIMESTAMP, p_run_by);
        COMMIT;
      END IF;
      RAISE;
  END load_facilities;

  /* =================================================================
     LOAD REPORT
     ================================================================= */
  PROCEDURE print_load_report (p_load_run_id NUMBER DEFAULT NULL) IS
    v_run load_run%ROWTYPE;
    v_unknown NUMBER; v_missing NUMBER; v_suspect NUMBER;
    v_countries NUMBER; v_regions NUMBER; v_types NUMBER;
  BEGIN
    IF p_load_run_id IS NULL THEN
      SELECT * INTO v_run FROM load_run
      WHERE load_run_id = (SELECT MAX(load_run_id) FROM load_run WHERE status = 'DONE');
    ELSE
      SELECT * INTO v_run FROM load_run WHERE load_run_id = p_load_run_id;
    END IF;

    SELECT COUNT(CASE WHEN o.ownership_code = 'UNKNOWN' THEN 1 END),
           COUNT(CASE WHEN f.location_status = 'MISSING' THEN 1 END),
           COUNT(CASE WHEN f.location_status = 'SUSPECT' THEN 1 END)
    INTO   v_unknown, v_missing, v_suspect
    FROM   facility f JOIN ownership_type o ON o.ownership_id = f.ownership_id
    WHERE  f.data_source = 'KWTRP-2019';

    SELECT COUNT(*) INTO v_countries FROM country;
    SELECT COUNT(*) INTO v_regions   FROM admin1_region;
    SELECT COUNT(*) INTO v_types     FROM facility_type;

    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE(' KLINIKI360 LOAD REPORT  (run ' || v_run.load_run_id || ')');
    DBMS_OUTPUT.PUT_LINE(' File     : ' || v_run.source_file);
    DBMS_OUTPUT.PUT_LINE(' Finished : ' || TO_CHAR(v_run.finished_at, 'YYYY-MM-DD HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE(RPAD(' Rows read', 32)     || LPAD(TO_CHAR(v_run.rows_read,     '999G999'), 10));
    DBMS_OUTPUT.PUT_LINE(RPAD(' Rows loaded', 32)   || LPAD(TO_CHAR(v_run.rows_loaded,   '999G999'), 10));
    DBMS_OUTPUT.PUT_LINE(RPAD(' Rows rejected', 32) || LPAD(TO_CHAR(v_run.rows_rejected, '999G999'), 10));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------------');
    DBMS_OUTPUT.PUT_LINE(' Rejected, by reason:');
    FOR r IN (SELECT reason_code, COUNT(*) n FROM rejected_row
              WHERE load_run_id = v_run.load_run_id GROUP BY reason_code ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE('   ' || RPAD(r.reason_code, 29) || LPAD(TO_CHAR(r.n, '999G999'), 10));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('----------------------------------------------');
    DBMS_OUTPUT.PUT_LINE(' Loaded but flagged for review:');
    DBMS_OUTPUT.PUT_LINE('   ' || RPAD('Ownership UNKNOWN', 29)   || LPAD(TO_CHAR(v_unknown, '999G999'), 10));
    DBMS_OUTPUT.PUT_LINE('   ' || RPAD('Location MISSING', 29)    || LPAD(TO_CHAR(v_missing, '999G999'), 10));
    DBMS_OUTPUT.PUT_LINE('   ' || RPAD('Location SUSPECT', 29)    || LPAD(TO_CHAR(v_suspect, '999G999'), 10));
    DBMS_OUTPUT.PUT_LINE('   ' || RPAD('Facilities with any flag', 29) || LPAD(TO_CHAR(v_run.rows_flagged, '999G999'), 10));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------------');
    DBMS_OUTPUT.PUT_LINE(' Reference data built from the file:');
    DBMS_OUTPUT.PUT_LINE('   ' || RPAD('Countries', 29)      || LPAD(v_countries, 10));
    DBMS_OUTPUT.PUT_LINE('   ' || RPAD('Regions (admin1)', 29) || LPAD(v_regions, 10));
    DBMS_OUTPUT.PUT_LINE('   ' || RPAD('Facility types', 29) || LPAD(v_types, 10));
    DBMS_OUTPUT.PUT_LINE('==============================================');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('No finished load found.');
  END print_load_report;

END kl_load;
/

/* =====================================================================
   Views for the load report (used by the website)
   ===================================================================== */
CREATE OR REPLACE VIEW v_load_summary AS
SELECT load_run_id, source_file, started_at, finished_at, status,
       rows_read, rows_loaded, rows_rejected, rows_flagged,
       ROUND(100 * rows_loaded / NULLIF(rows_read, 0), 2) AS pct_loaded
FROM   load_run;

CREATE OR REPLACE VIEW v_load_rejects_by_reason AS
SELECT load_run_id, reason_code, COUNT(*) AS rows_rejected,
       MIN(reason_text) AS example_reason
FROM   rejected_row
GROUP  BY load_run_id, reason_code;

SHOW ERRORS PACKAGE BODY kl_util
SHOW ERRORS PACKAGE BODY kl_load
