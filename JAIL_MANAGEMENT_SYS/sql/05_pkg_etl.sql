-- =====================================================================
-- JailWatch | 05_pkg_etl.sql
-- Run this script as JAILWATCH.
--
-- OUT_PKG contains small procedures and functions for displaying
-- information neatly in the SQL Developer output window.
-- ETL_PKG moves data from the staging table into the main tables.
-- It uses BULK COLLECT and FORALL to process records in groups.
--
-- How the data-loading process works (ETL_PKG.RUN_LOAD):
-- 1. Read the CSV file through JDI_EXT and copy its raw values into STG_JDI_RAW.
-- 2. Create or update facility records using the roster information.
-- 3. Check the staged records and separate them into:
--    - Valid records, which are saved in DAILY_COUNTS.
--    - Invalid records, which are saved in REJECTED_ROWS.
--    - Records with warnings, which are saved in DATA_QUALITY_FLAGS.
-- 4. Update facility information, capacity estimates, status, and initial alerts.
-- 5. Display a report showing what was loaded, rejected, flagged, or corrected.
-- Every row is accounted for: rows_read = rows_loaded + rows_rejected.
-- =====================================================================
SET DEFINE OFF

CREATE OR REPLACE PACKAGE out_pkg AS
  PROCEDURE p     (p_text IN VARCHAR2 DEFAULT NULL);
  PROCEDURE title (p_text IN VARCHAR2);
  PROCEDURE hr    (p_char IN VARCHAR2 DEFAULT '-', p_len IN PLS_INTEGER DEFAULT 78);
  PROCEDURE kv    (p_key IN VARCHAR2, p_value IN VARCHAR2);
  FUNCTION  col   (p_text IN VARCHAR2, p_width IN PLS_INTEGER) RETURN VARCHAR2;   -- left aligned
  FUNCTION  rcol  (p_text IN VARCHAR2, p_width IN PLS_INTEGER) RETURN VARCHAR2;   -- right aligned
  FUNCTION  n     (p_num IN NUMBER, p_dec IN PLS_INTEGER DEFAULT 0) RETURN VARCHAR2; -- 1,234.5
END out_pkg;
/
CREATE OR REPLACE PACKAGE BODY out_pkg AS
  PROCEDURE p (p_text IN VARCHAR2 DEFAULT NULL) IS BEGIN DBMS_OUTPUT.PUT_LINE(p_text); END;
  PROCEDURE hr (p_char IN VARCHAR2 DEFAULT '-', p_len IN PLS_INTEGER DEFAULT 78) IS
  BEGIN DBMS_OUTPUT.PUT_LINE(RPAD(p_char, p_len, p_char)); END;
  PROCEDURE title (p_text IN VARCHAR2) IS
  BEGIN
    hr('=');
    DBMS_OUTPUT.PUT_LINE('  ' || UPPER(p_text));
    hr('=');
  END;
  PROCEDURE kv (p_key IN VARCHAR2, p_value IN VARCHAR2) IS
  BEGIN DBMS_OUTPUT.PUT_LINE('  ' || RPAD(p_key, 28, '.') || ' ' || p_value); END;
  FUNCTION col (p_text IN VARCHAR2, p_width IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN RETURN RPAD(NVL(SUBSTR(p_text, 1, p_width), ' '), p_width); END;
  FUNCTION rcol (p_text IN VARCHAR2, p_width IN PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN RETURN LPAD(NVL(SUBSTR(p_text, 1, p_width), ' '), p_width); END;
  FUNCTION n (p_num IN NUMBER, p_dec IN PLS_INTEGER DEFAULT 0) RETURN VARCHAR2 IS
  BEGIN
    IF p_num IS NULL THEN RETURN '-'; END IF;
    IF p_dec = 0 THEN
      RETURN TRIM(TO_CHAR(ROUND(p_num), '999G999G999G990', 'NLS_NUMERIC_CHARACTERS=''.,'''));
    END IF;
    RETURN TRIM(TO_CHAR(ROUND(p_num, p_dec), '999G999G999G990D' || RPAD('0', p_dec, '0'),
                        'NLS_NUMERIC_CHARACTERS=''.,'''));
  END n;
END out_pkg;
/

CREATE OR REPLACE PACKAGE etl_pkg AS
  c_batch_size      CONSTANT PLS_INTEGER := 10000;
  c_median_min      CONSTANT NUMBER := 20;   -- outlier / zero rules only for jails with median >= 20
  c_extreme_factor  CONSTANT NUMBER := 5;    -- reject
  c_moderate_factor CONSTANT NUMBER := 3;    -- flag
  c_flow_spike_min  CONSTANT NUMBER := 50;
  c_min_days        CONSTANT NUMBER := 30;   -- INSUFFICIENT_HISTORY below this
  c_stale_days      CONSTANT NUMBER := 90;   -- STALE if last scrape older than this

  PROCEDURE stage_from_external;
  -- Runs the complete load and returns its batch ID. Set p_stage to FALSE
  -- when the staging table has already been filled using SQL*Loader.
  FUNCTION  run_load (p_source_file IN VARCHAR2 DEFAULT 'jdi_full_data.csv',
                      p_stage       IN BOOLEAN  DEFAULT TRUE) RETURN NUMBER;
  PROCEDURE print_load_report (p_batch_id IN NUMBER DEFAULT NULL);
END etl_pkg;
/

CREATE OR REPLACE PACKAGE BODY etl_pkg AS

  -- Step 1: Copy the data from the external table into the staging table.
  PROCEDURE stage_from_external IS
  BEGIN
    EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_jdi_raw';
    INSERT /*+ APPEND */ INTO stg_jdi_raw
          (stg_row_id, state, roster_id, count_date, population, admissions, releases,
           missing_ind, first_scraped, last_scraped, as_of)
    SELECT ROWNUM, TRIM(state), TRIM(roster_id), TRIM(count_date), TRIM(population),
           TRIM(admissions), TRIM(releases), TRIM(missing_ind), TRIM(first_scraped),
           TRIM(last_scraped), TRIM(RTRIM(as_of, CHR(13)))
      FROM jdi_ext;
    COMMIT;
  END stage_from_external;

  -- Step 2: Create new facility records or update existing ones.
  PROCEDURE load_facilities IS
  BEGIN
    MERGE INTO facilities f
    USING (
      SELECT r.roster_id,
             st.state_code,
             st.state_name,
             MIN(TO_DATE(r.first_scraped DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD'))        AS first_scraped,
             MAX(TO_DATE(r.last_scraped  DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD'))        AS last_scraped,
             MAX(TO_DATE(SUBSTR(r.as_of, 1, 10) DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD')) AS data_as_of,
             MEDIAN(TO_NUMBER(r.population DEFAULT NULL ON CONVERSION ERROR))                   AS median_pop
        FROM stg_jdi_raw r
        JOIN states st ON st.state_code = SUBSTR(r.roster_id, 1, 2)
       WHERE REGEXP_LIKE(r.roster_id, '^[A-Z]{2}-[A-Za-z0-9_.''-]+$')
       GROUP BY r.roster_id, st.state_code, st.state_name
    ) s
    ON (f.roster_id = s.roster_id)
    WHEN MATCHED THEN UPDATE SET
         f.first_scraped     = s.first_scraped,
         f.last_scraped      = s.last_scraped,
         f.data_as_of        = s.data_as_of,
         f.median_population = s.median_pop,
         f.updated_at        = SYSTIMESTAMP
    WHEN NOT MATCHED THEN INSERT
         (roster_id, state_code, facility_name, facility_type,
          first_scraped, last_scraped, data_as_of, median_population)
    VALUES
         (s.roster_id, s.state_code,
          CASE WHEN s.roster_id LIKE '__-All' THEN s.state_name || ' statewide system'
               ELSE REPLACE(SUBSTR(s.roster_id, 4), '_', ' ') END,
          CASE WHEN s.roster_id LIKE '__-All' THEN 'STATEWIDE' ELSE 'LOCAL' END,
          s.first_scraped, s.last_scraped, s.data_as_of, s.median_pop);
    COMMIT;
  END load_facilities;

  -- Step 3: Check the staged records and load the valid ones.
  PROCEDURE load_counts (p_batch_id IN NUMBER) IS
    CURSOR c_rows IS
      SELECT s.stg_row_id, s.state, s.roster_id, s.count_date, s.population,
             s.admissions, s.releases, s.missing_ind,
             f.facility_id, f.median_population,
             TO_DATE(s.count_date   DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD') AS d_date,
             TO_DATE(s.last_scraped DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD') AS d_last,
             TO_NUMBER(s.population DEFAULT NULL ON CONVERSION ERROR)              AS n_pop,
             TO_NUMBER(s.admissions DEFAULT NULL ON CONVERSION ERROR)              AS n_adm,
             TO_NUMBER(s.releases   DEFAULT NULL ON CONVERSION ERROR)              AS n_rel,
             ROW_NUMBER() OVER (PARTITION BY s.roster_id, s.count_date
                                ORDER BY s.stg_row_id)                             AS rn
        FROM stg_jdi_raw s
        LEFT JOIN facilities f ON f.roster_id = s.roster_id;

    TYPE t_rows  IS TABLE OF c_rows%ROWTYPE;
    TYPE t_good  IS TABLE OF daily_counts%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_src   IS TABLE OF PLS_INTEGER INDEX BY PLS_INTEGER;
    TYPE r_rej   IS RECORD (src PLS_INTEGER, rule_code VARCHAR2(30), detail VARCHAR2(400));
    TYPE t_rej   IS TABLE OF r_rej INDEX BY PLS_INTEGER;
    TYPE r_flag  IS RECORD (count_id NUMBER, rule_code VARCHAR2(30), detail VARCHAR2(300));
    TYPE t_flag  IS TABLE OF r_flag INDEX BY PLS_INTEGER;
    TYPE t_bool  IS TABLE OF BOOLEAN INDEX BY PLS_INTEGER;

    -- These collections hold the values that will be inserted using FORALL.
    TYPE t_num   IS TABLE OF NUMBER        INDEX BY PLS_INTEGER;
    TYPE t_v30   IS TABLE OF VARCHAR2(30)  INDEX BY PLS_INTEGER;
    TYPE t_v100  IS TABLE OF VARCHAR2(100) INDEX BY PLS_INTEGER;
    TYPE t_v400  IS TABLE OF VARCHAR2(400) INDEX BY PLS_INTEGER;

    l_rows     t_rows;
    l_good     t_good;
    l_src      t_src;
    l_rej      t_rej;
    l_flag     t_flag;
    l_failed   t_bool;          -- Marks records that Oracle could not insert.
    l_flagged  t_bool;          -- Marks records that have one or more warnings.

    -- These collections hold the details of records that must be rejected.
    j_stg t_num; j_rule t_v30; j_det t_v400; j_state t_v30; j_roster t_v100; j_date t_v30;
    j_pop t_v30; j_adm t_v30; j_rel t_v30; j_mi t_v30;
    -- These collections hold the details of records that need a warning.
    k_cid t_num; k_rule t_v30; k_det t_v400;

    l_code     VARCHAR2(30);
    l_detail   VARCHAR2(400);
    l_pop      NUMBER;
    l_med      NUMBER;
    l_user     NUMBER := sec_pkg.current_user_id;
    l_loaded   NUMBER := 0;
    l_rejected NUMBER := 0;
    l_flagcnt  NUMBER := 0;
    l_fixed    NUMBER := 0;
    l_idx      PLS_INTEGER;
    l_cid      NUMBER;
    e_bulk     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk, -24381);

    PROCEDURE add_reject (p_src PLS_INTEGER, p_code VARCHAR2, p_detail VARCHAR2) IS
      i PLS_INTEGER := l_rej.COUNT + 1;
    BEGIN
      l_rej(i).src := p_src; l_rej(i).rule_code := p_code; l_rej(i).detail := SUBSTR(p_detail, 1, 400);
    END;
    PROCEDURE add_flag (p_cid NUMBER, p_code VARCHAR2, p_detail VARCHAR2) IS
      i PLS_INTEGER := l_flag.COUNT + 1;
    BEGIN
      l_flag(i).count_id := p_cid; l_flag(i).rule_code := p_code; l_flag(i).detail := SUBSTR(p_detail, 1, 300);
    END;
  BEGIN
    OPEN c_rows;
    LOOP
      FETCH c_rows BULK COLLECT INTO l_rows LIMIT c_batch_size;
      EXIT WHEN l_rows.COUNT = 0;
      l_good.DELETE; l_src.DELETE; l_rej.DELETE; l_flag.DELETE; l_failed.DELETE; l_flagged.DELETE;

      -- Check each record in the current group before inserting it.
      FOR i IN 1 .. l_rows.COUNT LOOP
        l_code := NULL; l_detail := NULL;
        l_med  := l_rows(i).median_population;

        IF l_rows(i).facility_id IS NULL THEN
          l_code := 'UNKNOWN_FACILITY';
          l_detail := 'Roster "' || l_rows(i).roster_id || '" is not a valid jail id of a US state';
        ELSIF l_rows(i).d_date IS NULL THEN
          l_code := 'BAD_DATE';   l_detail := 'Date "' || l_rows(i).count_date || '" is not YYYY-MM-DD';
        ELSIF l_rows(i).population IS NULL THEN
          l_code := 'MISSING_POPULATION'; l_detail := 'Population is empty';
        ELSIF l_rows(i).n_pop IS NULL
           OR (l_rows(i).admissions IS NOT NULL AND l_rows(i).n_adm IS NULL)
           OR (l_rows(i).releases   IS NOT NULL AND l_rows(i).n_rel IS NULL) THEN
          l_code := 'BAD_NUMBER'; l_detail := 'Not a number: pop=' || l_rows(i).population ||
                    ' adm=' || l_rows(i).admissions || ' rel=' || l_rows(i).releases;
        ELSIF l_rows(i).n_pop < 0 OR NVL(l_rows(i).n_adm, 0) < 0 OR NVL(l_rows(i).n_rel, 0) < 0 THEN
          l_code := 'NEGATIVE_VALUE'; l_detail := 'Negative value found';
        ELSIF l_rows(i).rn > 1 THEN
          l_code := 'DUPLICATE'; l_detail := 'Same roster and date already in this file (copy #' || l_rows(i).rn || ')';
        ELSIF l_rows(i).d_last IS NOT NULL AND l_rows(i).d_date > l_rows(i).d_last THEN
          l_code := 'AFTER_LAST_SCRAPE';
          l_detail := 'Date ' || l_rows(i).count_date || ' is after last scrape ' || TO_CHAR(l_rows(i).d_last, 'YYYY-MM-DD');
        ELSE
          l_pop := ROUND(l_rows(i).n_pop);
          IF l_med >= c_median_min AND l_pop = 0 THEN
            l_code := 'ZERO_POPULATION';
            l_detail := 'Population 0 but median of this jail is ' || ROUND(l_med, 1);
          ELSIF l_med >= c_median_min
                AND (l_pop > c_extreme_factor * l_med OR l_pop < l_med / c_extreme_factor) THEN
            l_code := 'EXTREME_OUTLIER';
            l_detail := 'Population ' || l_pop || ' vs jail median ' || ROUND(l_med, 1) ||
                        ' (x' || ROUND(l_pop / l_med, 2) || ')';
          END IF;
        END IF;

        IF l_code IS NOT NULL THEN
          add_reject(i, l_code, l_detail);
        ELSE
          -- This record passed validation, so prepare it for insertion.
          l_idx := l_good.COUNT + 1;
          l_cid := seq_count_id.NEXTVAL;
          l_src(l_idx)                  := i;
          l_good(l_idx).count_id        := l_cid;
          l_good(l_idx).facility_id     := l_rows(i).facility_id;
          l_good(l_idx).count_date      := l_rows(i).d_date;
          l_good(l_idx).population      := l_pop;                           -- Population is rounded to a whole number.
          l_good(l_idx).admissions      := ROUND(l_rows(i).n_adm, 2);
          l_good(l_idx).releases        := ROUND(l_rows(i).n_rel, 2);
          l_good(l_idx).net_flow        := NULL;                            -- The trigger calculates this value.
          l_good(l_idx).is_interpolated := CASE WHEN l_rows(i).missing_ind = '1' THEN 'Y' ELSE 'N' END;
          l_good(l_idx).source          := 'JDI_LOAD';
          l_good(l_idx).batch_id        := p_batch_id;
          l_good(l_idx).entered_by      := l_user;
          l_good(l_idx).entered_at      := SYSTIMESTAMP;
          l_good(l_idx).note            := NULL;
          IF l_rows(i).n_pop <> TRUNC(l_rows(i).n_pop) THEN l_fixed := l_fixed + 1; END IF;

          -- Keep this record, but add a warning if any quality rule is triggered.
          IF l_rows(i).n_adm IS NULL OR l_rows(i).n_rel IS NULL THEN
            add_flag(l_cid, 'MISSING_FLOW', 'admissions=' || NVL(l_rows(i).admissions, 'NULL') ||
                     ' releases=' || NVL(l_rows(i).releases, 'NULL'));
          END IF;
          IF l_med >= c_median_min
             AND (l_pop > c_moderate_factor * l_med OR l_pop < l_med / c_moderate_factor) THEN
            add_flag(l_cid, 'OUTLIER_MODERATE', 'Population ' || l_pop || ' vs median ' || ROUND(l_med, 1));
          END IF;
          IF l_good(l_idx).admissions > l_pop AND l_good(l_idx).admissions > c_flow_spike_min THEN
            add_flag(l_cid, 'FLOW_SPIKE', 'Admissions ' || l_good(l_idx).admissions || ' > population ' || l_pop);
          END IF;
        END IF;
      END LOOP;

      -- Insert all valid records together. SAVE EXCEPTIONS lets the load
      -- continue even if some individual records cause errors.
      IF l_good.COUNT > 0 THEN
        BEGIN
          FORALL i IN 1 .. l_good.COUNT SAVE EXCEPTIONS
            INSERT INTO daily_counts VALUES l_good(i);
        EXCEPTION
          WHEN e_bulk THEN
            FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              l_idx := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
              l_failed(l_good(l_idx).count_id) := TRUE;
              add_reject(l_src(l_idx),
                         CASE WHEN SQL%BULK_EXCEPTIONS(j).ERROR_CODE = 1 THEN 'DUPLICATE' ELSE 'DB_ERROR' END,
                         CASE WHEN SQL%BULK_EXCEPTIONS(j).ERROR_CODE = 1
                              THEN 'This jail already has a count for this date in the database'
                              ELSE SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE) END);
            END LOOP;
        END;
        l_loaded := l_loaded + l_good.COUNT - l_failed.COUNT;
      END IF;

      -- Save rejected records with their original values so they can be checked later.
      IF l_rej.COUNT > 0 THEN
        j_stg.DELETE; j_rule.DELETE; j_det.DELETE; j_state.DELETE; j_roster.DELETE; j_date.DELETE;
        j_pop.DELETE; j_adm.DELETE; j_rel.DELETE; j_mi.DELETE;
        FOR i IN 1 .. l_rej.COUNT LOOP
          l_idx := l_rej(i).src;
          j_stg(i)    := l_rows(l_idx).stg_row_id;
          j_rule(i)   := l_rej(i).rule_code;
          j_det(i)    := l_rej(i).detail;
          j_state(i)  := l_rows(l_idx).state;
          j_roster(i) := l_rows(l_idx).roster_id;
          j_date(i)   := l_rows(l_idx).count_date;
          j_pop(i)    := l_rows(l_idx).population;
          j_adm(i)    := l_rows(l_idx).admissions;
          j_rel(i)    := l_rows(l_idx).releases;
          j_mi(i)     := l_rows(l_idx).missing_ind;
        END LOOP;
        FORALL i IN 1 .. l_rej.COUNT
          INSERT INTO rejected_rows (batch_id, stg_row_id, rule_code, reject_detail, raw_state, raw_roster_id,
                                     raw_date, raw_population, raw_admissions, raw_releases, raw_missing_ind)
          VALUES (p_batch_id, j_stg(i), j_rule(i), j_det(i), j_state(i), j_roster(i),
                  j_date(i), j_pop(i), j_adm(i), j_rel(i), j_mi(i));
        l_rejected := l_rejected + l_rej.COUNT;
      END IF;

      -- Save warnings only for records that were successfully inserted.
      IF l_flag.COUNT > 0 THEN
        k_cid.DELETE; k_rule.DELETE; k_det.DELETE;
        FOR i IN 1 .. l_flag.COUNT LOOP
          IF NOT l_failed.EXISTS(l_flag(i).count_id) THEN
            l_idx := k_cid.COUNT + 1;
            k_cid(l_idx) := l_flag(i).count_id; k_rule(l_idx) := l_flag(i).rule_code; k_det(l_idx) := l_flag(i).detail;
            l_flagged(l_flag(i).count_id) := TRUE;
          END IF;
        END LOOP;
        IF k_cid.COUNT > 0 THEN
          FORALL i IN 1 .. k_cid.COUNT
            INSERT INTO data_quality_flags (count_id, rule_code, batch_id, detail)
            VALUES (k_cid(i), k_rule(i), p_batch_id, k_det(i));
        END IF;
        l_flagcnt := l_flagcnt + l_flagged.COUNT;
      END IF;

      UPDATE load_batches
         SET rows_loaded = l_loaded, rows_rejected = l_rejected,
             rows_flagged = l_flagcnt, rows_fixed = l_fixed
       WHERE batch_id = p_batch_id;
      COMMIT;     -- Commit each group to keep Oracle XE's undo usage manageable.
    END LOOP;
    CLOSE c_rows;
  EXCEPTION
    WHEN OTHERS THEN
      IF c_rows%ISOPEN THEN CLOSE c_rows; END IF;
      RAISE;
  END load_counts;

  -- Step 4: Update facility information and create any alerts needed after loading.
  PROCEDURE finalize (p_batch_id IN NUMBER) IS
    l_as_of DATE;
  BEGIN
    -- Update each facility with its latest reported population and reporting date.
    MERGE INTO facilities f
    USING (SELECT facility_id,
                  MAX(count_date) AS latest_date,
                  COUNT(*)        AS days,
                  MAX(population) KEEP (DENSE_RANK LAST ORDER BY count_date) AS latest_pop
             FROM daily_counts
            GROUP BY facility_id) a
    ON (f.facility_id = a.facility_id)
    WHEN MATCHED THEN UPDATE SET
         f.latest_count_date = a.latest_date,
         f.latest_population = a.latest_pop,
         f.days_reported     = a.days,
         f.updated_at        = SYSTIMESTAMP;

    -- Estimate capacity using the 95th percentile of population values from the last year.
    -- Moderate outliers are excluded from this estimate.
    -- The source data does not provide official capacity figures, so a manager
    -- can enter the actual approved capacity later.
    MERGE INTO facilities f
    USING (SELECT dc.facility_id,
                  CEIL(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY dc.population)) AS p95
             FROM daily_counts dc
             JOIN facilities fx ON fx.facility_id = dc.facility_id
            WHERE dc.count_date > fx.latest_count_date - 365
              AND NOT EXISTS (SELECT 1 FROM data_quality_flags q
                               WHERE q.count_id = dc.count_id AND q.rule_code = 'OUTLIER_MODERATE')
            GROUP BY dc.facility_id) b
    ON (f.facility_id = b.facility_id)
    WHEN MATCHED THEN UPDATE SET f.baseline_capacity = b.p95;

    SELECT MAX(data_as_of) INTO l_as_of FROM facilities;
    UPDATE facilities
       SET status = CASE WHEN days_reported < c_min_days             THEN 'INSUFFICIENT_HISTORY'
                         WHEN last_scraped < l_as_of - c_stale_days  THEN 'STALE'
                         ELSE 'ACTIVE' END
     WHERE status <> 'CLOSED';

    -- Create the first capacity alerts using the latest figures for active local facilities.
    INSERT INTO alerts (facility_id, rule_code, count_id, alert_date, observed_value, threshold_value, message)
    SELECT x.facility_id, x.rule_code, x.count_id, x.latest_count_date, x.latest_population, x.cap,
           x.facility_name || ' (' || x.state_code || '): ' || x.latest_population || ' people = ' ||
           TO_CHAR(ROUND(x.pct, 1), 'FM9990.0') || '% of capacity ' || x.cap
      FROM (SELECT f.*, dc.count_id,
                   NVL(f.rated_capacity, f.baseline_capacity) AS cap,
                   100 * f.latest_population / NVL(f.rated_capacity, f.baseline_capacity) AS pct,
                   CASE WHEN f.latest_population >= NVL(f.rated_capacity, f.baseline_capacity)
                        THEN 'OVER_CAPACITY' ELSE 'NEAR_CAPACITY' END AS rule_code
              FROM facilities f
              JOIN daily_counts dc ON dc.facility_id = f.facility_id AND dc.count_date = f.latest_count_date
             WHERE f.status = 'ACTIVE' AND f.facility_type = 'LOCAL'
               AND NVL(f.rated_capacity, f.baseline_capacity) > 0) x
     WHERE x.pct >= (SELECT threshold_pct FROM alert_rules WHERE rule_code = 'NEAR_CAPACITY')
       AND NOT EXISTS (SELECT 1 FROM alerts a
                        WHERE a.facility_id = x.facility_id AND a.rule_code = x.rule_code
                          AND a.status <> 'CLOSED');
    COMMIT;
  END finalize;

  -- Main procedure: runs all steps needed to load a data batch.
  FUNCTION run_load (p_source_file IN VARCHAR2 DEFAULT 'jdi_full_data.csv',
                     p_stage       IN BOOLEAN  DEFAULT TRUE) RETURN NUMBER IS
    l_batch NUMBER;
    l_read  NUMBER;
    l_err   VARCHAR2(4000);
    l_code  NUMBER;
  BEGIN
    sec_pkg.require('RUN_ETL');
    EXECUTE IMMEDIATE q'[ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,']';

    INSERT INTO load_batches (source_file, run_by) VALUES (p_source_file, sec_pkg.current_user_id)
    RETURNING batch_id INTO l_batch;
    COMMIT;

    sec_pkg.g_bulk_mode := TRUE;
    IF p_stage THEN
      stage_from_external;
    END IF;
    SELECT COUNT(*) INTO l_read FROM stg_jdi_raw;
    IF l_read = 0 THEN
      err_pkg.raise_error(-20061, 'Staging table is empty: check that ' || p_source_file ||
                                  ' is in directory JW_DATA_DIR.');
    END IF;
    UPDATE load_batches SET rows_read = l_read WHERE batch_id = l_batch;

    load_facilities;
    load_counts(l_batch);
    finalize(l_batch);
    sec_pkg.g_bulk_mode := FALSE;

    UPDATE load_batches SET status = 'DONE', finished_at = SYSTIMESTAMP WHERE batch_id = l_batch;
    FOR b IN (SELECT * FROM load_batches WHERE batch_id = l_batch) LOOP
      sec_pkg.log_audit('LOAD_BATCHES', TO_CHAR(l_batch), 'RUN',
        p_note => 'Read ' || b.rows_read || ', loaded ' || b.rows_loaded || ', rejected ' ||
                  b.rows_rejected || ', flagged ' || b.rows_flagged || ', fixed ' || b.rows_fixed);
    END LOOP;
    COMMIT;
    RETURN l_batch;
  EXCEPTION
    WHEN OTHERS THEN
      sec_pkg.g_bulk_mode := FALSE;
      l_err  := SQLERRM;
      l_code := SQLCODE;
      ROLLBACK;
      IF l_batch IS NOT NULL THEN
        UPDATE load_batches SET status = 'FAILED', finished_at = SYSTIMESTAMP,
               error_message = SUBSTR(l_err || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000)
         WHERE batch_id = l_batch;
        COMMIT;
      END IF;
      IF l_code BETWEEN -20999 AND -20000 THEN RAISE; END IF;
      err_pkg.raise_error(-20061, 'Load failed: ' || l_err);
  END run_load;

  -- Step 5: Display a summary of the completed data load.
  PROCEDURE print_load_report (p_batch_id IN NUMBER DEFAULT NULL) IS
    l_b load_batches%ROWTYPE;
  BEGIN
    BEGIN
      IF p_batch_id IS NULL THEN
        SELECT * INTO l_b FROM load_batches
         WHERE batch_id = (SELECT MAX(batch_id) FROM load_batches WHERE status = 'DONE');
      ELSE
        SELECT * INTO l_b FROM load_batches WHERE batch_id = p_batch_id;
      END IF;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      err_pkg.raise_error(-20060, 'Load batch ' || NVL(TO_CHAR(p_batch_id), '(latest)') || ' not found.');
    END;

    out_pkg.title('Data load report - batch ' || l_b.batch_id);
    out_pkg.kv('Source file', l_b.source_file);
    out_pkg.kv('Status', l_b.status);
    out_pkg.kv('Started / finished', TO_CHAR(l_b.started_at, 'YYYY-MM-DD HH24:MI:SS') || ' / ' ||
                                     TO_CHAR(l_b.finished_at, 'HH24:MI:SS'));
    out_pkg.kv('Rows read from file', out_pkg.n(l_b.rows_read));
    out_pkg.kv('Rows loaded', out_pkg.n(l_b.rows_loaded) || ' (' ||
               out_pkg.n(100 * l_b.rows_loaded / NULLIF(l_b.rows_read, 0), 2) || '%)');
    out_pkg.kv('Rows rejected (kept)', out_pkg.n(l_b.rows_rejected));
    out_pkg.kv('Loaded rows with a flag', out_pkg.n(l_b.rows_flagged));
    out_pkg.kv('Population values rounded', out_pkg.n(l_b.rows_fixed));
    out_pkg.kv('Check read = loaded+rejected',
               CASE WHEN l_b.rows_read = l_b.rows_loaded + l_b.rows_rejected THEN 'OK - no row lost'
                    ELSE 'MISMATCH' END);
    out_pkg.p;
    out_pkg.p(out_pkg.col('TYPE', 7) || out_pkg.col('RULE', 20) || out_pkg.rcol('ROWS', 10) || '  DECISION');
    out_pkg.hr;
    FOR r IN (
      SELECT 'REJECT' t, q.rule_code, COUNT(*) c, MAX(q.decision) d
        FROM rejected_rows j JOIN dq_rules q ON q.rule_code = j.rule_code
       WHERE j.batch_id = l_b.batch_id GROUP BY q.rule_code
      UNION ALL
      SELECT 'FLAG', q.rule_code, COUNT(*), MAX(q.decision)
        FROM data_quality_flags g JOIN dq_rules q ON q.rule_code = g.rule_code
       WHERE g.batch_id = l_b.batch_id GROUP BY q.rule_code
      UNION ALL
      SELECT 'FIX', q.rule_code, COUNT(dc.count_id), MAX(q.decision)
        FROM dq_rules q
        LEFT JOIN daily_counts dc ON dc.batch_id = l_b.batch_id AND dc.is_interpolated = 'Y'
       WHERE q.rule_code = 'INTERPOLATED_DAY' GROUP BY q.rule_code
      ORDER BY 1 DESC, 3 DESC)
    LOOP
      out_pkg.p(out_pkg.col(r.t, 7) || out_pkg.col(r.rule_code, 20) || out_pkg.rcol(out_pkg.n(r.c), 10) ||
                '  ' || SUBSTR(r.d, 1, 60));
    END LOOP;
    out_pkg.p;
    out_pkg.p('Jails by status after the load:');
    FOR r IN (SELECT status, facility_type, COUNT(*) c FROM facilities GROUP BY status, facility_type ORDER BY 1, 2) LOOP
      out_pkg.p('  ' || out_pkg.col(r.status, 22) || out_pkg.col(r.facility_type, 11) || out_pkg.rcol(r.c, 6));
    END LOOP;
    out_pkg.p;
    out_pkg.p('States with the most rejected rows:');
    FOR r IN (SELECT raw_state, COUNT(*) c FROM rejected_rows WHERE batch_id = l_b.batch_id
               GROUP BY raw_state ORDER BY 2 DESC FETCH FIRST 5 ROWS ONLY) LOOP
      out_pkg.p('  ' || out_pkg.col(r.raw_state, 6) || out_pkg.rcol(out_pkg.n(r.c), 8));
    END LOOP;
  END print_load_report;

END etl_pkg;
/
