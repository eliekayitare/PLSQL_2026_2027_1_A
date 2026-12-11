/* =====================================================================
   Kliniki360 - 15_population_forecast.sql
   Reads population.csv (World Bank, SP.POP.TOTL) through an external
   table in KLINIKI_DATA_DIR.

   PREDICTION (project rule 8)
   ---------------------------------------------------------------------
   Value predicted : population of each country in a target year (2030),
                     and from it PUBLIC FACILITIES PER 10,000 PEOPLE if no
                     new facilities are built. This tells health
                     authorities where coverage will fall fastest.
   Method LINEAR   : straight-line trend (least squares, REGR_SLOPE /
                     REGR_INTERCEPT) over the last 15 known years.
   Method CAGR     : constant yearly growth rate between the first and
                     last of those years, compounded to the target year.
   Comparison      : both methods are fitted WITHOUT the last 5 known
                     years and asked to predict them. The average % error
                     (MAPE) decides which method is used for each country.
   Use in system   : the chosen forecast is saved in COVERAGE_FORECAST; a
                     trigger raises a LOW_DENSITY_FORECAST alert when the
                     density would fall by 15 % or more, and the website
                     shows the forecasts and warnings.

   DATA PROBLEMS IN THE POPULATION FILE AND DECISIONS
   ---------------------------------------------------------------------
   Lines end with a hidden carriage return ...... removed (clean_text) before
     (Windows-style CSV)                         reading numbers
   Missing value (World Bank has no number) .... REJECT row, keep reason
   Text that is not a number / bad year ........ REJECT row, keep reason
   Same country and year twice ................. REJECT the later row
   Zero or negative population ................. REJECT row
   Country too few or too old years ............ NO FORECAST, reported
   Zanzibar has no World Bank code ............. no population: no forecast
                                                 (Tanzania's population
                                                 includes Zanzibar)
   ===================================================================== */

SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

/* ---------- 1. World Bank codes for the 50 countries ---------- */
MERGE INTO country c
USING (
  SELECT 'Angola' n, 'AGO' iso FROM dual UNION ALL SELECT 'Benin', 'BEN' FROM dual UNION ALL
  SELECT 'Botswana', 'BWA' FROM dual UNION ALL SELECT 'Burkina Faso', 'BFA' FROM dual UNION ALL
  SELECT 'Burundi', 'BDI' FROM dual UNION ALL SELECT 'Cameroon', 'CMR' FROM dual UNION ALL
  SELECT 'Cape Verde', 'CPV' FROM dual UNION ALL SELECT 'Central African Republic', 'CAF' FROM dual UNION ALL
  SELECT 'Chad', 'TCD' FROM dual UNION ALL SELECT 'Comoros', 'COM' FROM dual UNION ALL
  SELECT 'Congo', 'COG' FROM dual UNION ALL SELECT 'Cote d''Ivoire', 'CIV' FROM dual UNION ALL
  SELECT 'Democratic Republic of the Congo', 'COD' FROM dual UNION ALL SELECT 'Djibouti', 'DJI' FROM dual UNION ALL
  SELECT 'Equatorial Guinea', 'GNQ' FROM dual UNION ALL SELECT 'Eritrea', 'ERI' FROM dual UNION ALL
  SELECT 'Ethiopia', 'ETH' FROM dual UNION ALL SELECT 'Gabon', 'GAB' FROM dual UNION ALL
  SELECT 'Gambia', 'GMB' FROM dual UNION ALL SELECT 'Ghana', 'GHA' FROM dual UNION ALL
  SELECT 'Guinea', 'GIN' FROM dual UNION ALL SELECT 'Guinea Bissau', 'GNB' FROM dual UNION ALL
  SELECT 'Kenya', 'KEN' FROM dual UNION ALL SELECT 'Lesotho', 'LSO' FROM dual UNION ALL
  SELECT 'Liberia', 'LBR' FROM dual UNION ALL SELECT 'Madagascar', 'MDG' FROM dual UNION ALL
  SELECT 'Malawi', 'MWI' FROM dual UNION ALL SELECT 'Mali', 'MLI' FROM dual UNION ALL
  SELECT 'Mauritania', 'MRT' FROM dual UNION ALL SELECT 'Mauritius', 'MUS' FROM dual UNION ALL
  SELECT 'Mozambique', 'MOZ' FROM dual UNION ALL SELECT 'Namibia', 'NAM' FROM dual UNION ALL
  SELECT 'Niger', 'NER' FROM dual UNION ALL SELECT 'Nigeria', 'NGA' FROM dual UNION ALL
  SELECT 'Rwanda', 'RWA' FROM dual UNION ALL SELECT 'Sao Tome and Principe', 'STP' FROM dual UNION ALL
  SELECT 'Senegal', 'SEN' FROM dual UNION ALL SELECT 'Seychelles', 'SYC' FROM dual UNION ALL
  SELECT 'Sierra Leone', 'SLE' FROM dual UNION ALL SELECT 'Somalia', 'SOM' FROM dual UNION ALL
  SELECT 'South Africa', 'ZAF' FROM dual UNION ALL SELECT 'South Sudan', 'SSD' FROM dual UNION ALL
  SELECT 'Sudan', 'SDN' FROM dual UNION ALL SELECT 'Tanzania', 'TZA' FROM dual UNION ALL
  SELECT 'Togo', 'TGO' FROM dual UNION ALL SELECT 'Uganda', 'UGA' FROM dual UNION ALL
  SELECT 'Zambia', 'ZMB' FROM dual UNION ALL SELECT 'Zimbabwe', 'ZWE' FROM dual UNION ALL
  SELECT 'eSwatini', 'SWZ' FROM dual
) m ON (c.country_name = m.n)
WHEN MATCHED THEN UPDATE SET c.iso3_code = m.iso;
COMMIT;

/* ---------- 2. settings ---------- */
MERGE INTO app_setting s USING (
  SELECT 'FORECAST_FIT_YEARS' k, 15 v, 'Known years used to fit the population forecast' d FROM dual UNION ALL
  SELECT 'FORECAST_TEST_YEARS', 5, 'Last known years hidden to test (back-test) each forecast method' FROM dual UNION ALL
  SELECT 'FORECAST_TARGET_YEAR', 2030, 'Default year to forecast' FROM dual UNION ALL
  SELECT 'DENSITY_DROP_ALERT_PCT', 15, 'Alert when forecast facilities per 10,000 people fall by this % or more' FROM dual
) x ON (s.setting_key = x.k)
WHEN NOT MATCHED THEN INSERT (setting_key, setting_value, description) VALUES (x.k, x.v, x.d);
COMMIT;

/* ---------- 3. rejected population rows (bad rows are never lost) ---------- */
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE population_rejected PURGE';
EXCEPTION WHEN OTHERS THEN IF SQLCODE != -942 THEN RAISE; END IF;
END;
/
CREATE TABLE population_rejected (
  rejected_id   NUMBER GENERATED ALWAYS AS IDENTITY,
  load_run_id   NUMBER        NOT NULL,
  source_row_no NUMBER        NOT NULL,
  raw_iso3      VARCHAR2(20 CHAR),
  raw_year      VARCHAR2(20 CHAR),
  raw_value     VARCHAR2(50 CHAR),
  reason_code   VARCHAR2(30 CHAR)  NOT NULL,
  reason_text   VARCHAR2(200 CHAR) NOT NULL,
  CONSTRAINT pk_population_rejected PRIMARY KEY (rejected_id),
  CONSTRAINT fk_poprej_load FOREIGN KEY (load_run_id) REFERENCES load_run (load_run_id),
  CONSTRAINT ck_poprej_reason CHECK (reason_code IN ('MISSING_VALUE','BAD_NUMBER','BAD_YEAR',
                                                     'DUPLICATE_YEAR','NOT_POSITIVE','UNKNOWN_COUNTRY'))
);

/* ---------- 4. external table over population.csv ---------- */
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE stg_population_ext';
EXCEPTION WHEN OTHERS THEN IF SQLCODE != -942 THEN RAISE; END IF;
END;
/
CREATE TABLE stg_population_ext (
  raw_iso3     VARCHAR2(20 CHAR),
  raw_country  VARCHAR2(100 CHAR),
  raw_year     VARCHAR2(20 CHAR),
  raw_value    VARCHAR2(50 CHAR)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY kliniki_data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET AL32UTF8
    SKIP 1
    BADFILE kliniki_data_dir:'population.bad'
    LOGFILE kliniki_data_dir:'population.log'
    FIELDS CSV WITHOUT EMBEDDED
    MISSING FIELD VALUES ARE NULL
    ( raw_iso3 CHAR(20), raw_country CHAR(100), raw_year CHAR(20), raw_value CHAR(50) )
  )
  LOCATION ('population.csv')
)
REJECT LIMIT UNLIMITED
NOPARALLEL;

/* ---------- 5. forecast alert trigger (replaces the earlier version) ---------- */
CREATE OR REPLACE TRIGGER trg_forecast_low_density
AFTER INSERT OR UPDATE OF is_chosen ON coverage_forecast
FOR EACH ROW
WHEN (NEW.is_chosen = 'Y')
DECLARE
  v_limit    NUMBER := kl_util.setting('DENSITY_DROP_ALERT_PCT');
  v_name     country.country_name%TYPE;
  v_year     NUMBER;
  v_pop      NUMBER;
  v_now      NUMBER;
  v_drop     NUMBER;
  v_existing NUMBER;
BEGIN
  SELECT country_name INTO v_name FROM country WHERE country_id = :NEW.country_id;
  SELECT MAX(stat_year) INTO v_year FROM population_stat WHERE country_id = :NEW.country_id;
  SELECT population INTO v_pop FROM population_stat WHERE country_id = :NEW.country_id AND stat_year = v_year;

  v_now  := :NEW.facility_count / v_pop * 10000;                -- density today
  v_drop := (v_now - :NEW.facilities_per_10k) / v_now * 100;    -- % fall by the target year

  IF v_drop >= v_limit THEN
    SELECT COUNT(*) INTO v_existing FROM alert
    WHERE country_id = :NEW.country_id AND alert_type = 'LOW_DENSITY_FORECAST' AND status = 'NEW';
    IF v_existing = 0 THEN
      INSERT INTO alert (alert_type, severity, country_id, message)
      VALUES ('LOW_DENSITY_FORECAST', CASE WHEN v_drop >= 2 * v_limit THEN 'HIGH' ELSE 'MEDIUM' END,
              :NEW.country_id,
              SUBSTR(v_name || ': without new facilities, public facilities per 10,000 people fall from '
                     || TO_CHAR(v_now, 'FM990.00') || ' (' || v_year || ') to '
                     || TO_CHAR(:NEW.facilities_per_10k, 'FM990.00') || ' in ' || :NEW.target_year
                     || ' (-' || TO_CHAR(v_drop, 'FM990.0') || '%, ' || :NEW.method || ' forecast).', 1, 400));
    END IF;
  END IF;
END;
/

/* =====================================================================
   6. KL_FORECAST
   ===================================================================== */
CREATE OR REPLACE PACKAGE kl_forecast AS
  -- ADMIN: population.csv -> POPULATION_STAT (BULK COLLECT + FORALL, rejects kept)
  PROCEDURE load_population (p_token VARCHAR2);
  -- ADMIN or HEALTH_OFFICER: both methods, back-test, choose, save
  PROCEDURE run_forecast (p_token VARCHAR2, p_target_year NUMBER DEFAULT NULL);
END kl_forecast;
/

CREATE OR REPLACE PACKAGE BODY kl_forecast AS

  PROCEDURE load_population (p_token VARCHAR2) IS
    v_user   NUMBER := kl_security.require_role(p_token, 'ADMIN');

    TYPE t_ext IS TABLE OF stg_population_ext%ROWTYPE;
    l_ext t_ext;
    CURSOR c_ext IS SELECT * FROM stg_population_ext;

    TYPE t_num IS TABLE OF NUMBER;
    TYPE t_txt IS TABLE OF VARCHAR2(200 CHAR);
    g_cid t_num := t_num(); g_year t_num := t_num(); g_pop t_num := t_num();
    r_row t_num := t_num(); r_iso t_txt := t_txt(); r_year t_txt := t_txt(); r_val t_txt := t_txt();
    r_code t_txt := t_txt(); r_text t_txt := t_txt();

    TYPE t_map IS TABLE OF NUMBER INDEX BY VARCHAR2(10);
    TYPE t_seen IS TABLE OF BOOLEAN INDEX BY VARCHAR2(30);
    m_country t_map;
    m_seen    t_seen;

    v_run  NUMBER;
    v_row  NUMBER := 0;
    v_iso  VARCHAR2(20 CHAR);
    v_year NUMBER;
    v_pop  NUMBER;
    v_code VARCHAR2(30);
    v_text VARCHAR2(200 CHAR);
    v_loaded NUMBER;
    v_rej    NUMBER;

    PROCEDURE reject (p_code VARCHAR2, p_text VARCHAR2, p_rec stg_population_ext%ROWTYPE) IS
    BEGIN
      r_row.EXTEND;  r_row(r_row.COUNT)   := v_row;
      r_iso.EXTEND;  r_iso(r_iso.COUNT)   := SUBSTR(p_rec.raw_iso3, 1, 20);
      r_year.EXTEND; r_year(r_year.COUNT) := SUBSTR(p_rec.raw_year, 1, 20);
      r_val.EXTEND;  r_val(r_val.COUNT)   := SUBSTR(p_rec.raw_value, 1, 50);
      r_code.EXTEND; r_code(r_code.COUNT) := p_code;
      r_text.EXTEND; r_text(r_text.COUNT) := p_text;
    END reject;
  BEGIN
    FOR r IN (SELECT country_id, iso3_code FROM country WHERE iso3_code IS NOT NULL) LOOP
      m_country(r.iso3_code) := r.country_id;
    END LOOP;

    INSERT INTO load_run (source_file, run_by) VALUES ('population.csv', v_user)
    RETURNING load_run_id INTO v_run;

    OPEN c_ext;
    LOOP
      FETCH c_ext BULK COLLECT INTO l_ext LIMIT 1000;
      EXIT WHEN l_ext.COUNT = 0;
      FOR i IN 1 .. l_ext.COUNT LOOP
        v_row  := v_row + 1;
        -- clean_text also removes the hidden carriage return (CR) that ends each
        -- line of a Windows-style CSV; without it the last column is not a number
        v_iso  := UPPER(kl_util.clean_text(l_ext(i).raw_iso3));
        v_year := kl_util.to_num(kl_util.clean_text(l_ext(i).raw_year));
        v_pop  := kl_util.to_num(kl_util.clean_text(l_ext(i).raw_value));
        v_code := NULL;

        IF v_iso IS NULL OR NOT m_country.EXISTS(v_iso) THEN
          v_code := 'UNKNOWN_COUNTRY'; v_text := 'Country code "' || v_iso || '" is not a Kliniki360 country.';
        ELSIF v_year IS NULL OR v_year <> TRUNC(v_year) OR v_year NOT BETWEEN 1960 AND 2100 THEN
          v_code := 'BAD_YEAR'; v_text := 'Year "' || l_ext(i).raw_year || '" is not valid.';
        ELSIF kl_util.clean_text(l_ext(i).raw_value) IS NULL THEN
          v_code := 'MISSING_VALUE'; v_text := 'The World Bank has no population for ' || v_iso || ' ' || v_year || '.';
        ELSIF v_pop IS NULL THEN
          v_code := 'BAD_NUMBER'; v_text := 'Population "' || l_ext(i).raw_value || '" is not a number.';
        ELSIF v_pop <= 0 THEN
          v_code := 'NOT_POSITIVE'; v_text := 'Population must be greater than zero.';
        ELSIF m_seen.EXISTS(v_iso || '|' || v_year) THEN
          v_code := 'DUPLICATE_YEAR'; v_text := v_iso || ' ' || v_year || ' appears twice; the first row is kept.';
        END IF;

        IF v_code IS NOT NULL THEN
          reject(v_code, v_text, l_ext(i));
        ELSE
          m_seen(v_iso || '|' || v_year) := TRUE;
          g_cid.EXTEND;  g_cid(g_cid.COUNT)   := m_country(v_iso);
          g_year.EXTEND; g_year(g_year.COUNT) := v_year;
          g_pop.EXTEND;  g_pop(g_pop.COUNT)   := ROUND(v_pop);
        END IF;
      END LOOP;
    END LOOP;
    CLOSE c_ext;

    -- replace the population data with this load
    DELETE FROM coverage_forecast;
    DELETE FROM population_stat;
    FORALL i IN 1 .. g_cid.COUNT
      INSERT INTO population_stat (country_id, stat_year, population)
      VALUES (g_cid(i), g_year(i), g_pop(i));
    FORALL i IN 1 .. r_code.COUNT
      INSERT INTO population_rejected (load_run_id, source_row_no, raw_iso3, raw_year, raw_value,
                                       reason_code, reason_text)
      VALUES (v_run, r_row(i), r_iso(i), r_year(i), r_val(i), r_code(i), r_text(i));

    -- collection .COUNT cannot be used inside SQL: copy to variables first
    v_loaded := g_cid.COUNT;
    v_rej    := r_code.COUNT;
    UPDATE load_run SET finished_at = CAST(SYSTIMESTAMP AS TIMESTAMP), rows_read = v_row,
           rows_loaded = v_loaded, rows_rejected = v_rej, status = 'DONE'
    WHERE load_run_id = v_run;
    INSERT INTO audit_log (table_name, record_id, action, new_values, app_user_id)
    VALUES ('POPULATION_STAT', TO_CHAR(v_run), 'LOAD',
            'read=' || v_row || ', loaded=' || v_loaded || ', rejected=' || v_rej, v_user);
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('=== POPULATION LOAD (run ' || v_run || ') ===');
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows read', 26)     || LPAD(v_row, 8));
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows loaded', 26)   || LPAD(g_cid.COUNT, 8));
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows rejected', 26) || LPAD(r_code.COUNT, 8));
    FOR r IN (SELECT reason_code, COUNT(*) n, LISTAGG(DISTINCT raw_iso3, ', ') WITHIN GROUP (ORDER BY raw_iso3) who
              FROM population_rejected WHERE load_run_id = v_run GROUP BY reason_code) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.reason_code, 24) || LPAD(r.n, 8) || '   (' || SUBSTR(r.who, 1, 60) || ')');
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN
      IF c_ext%ISOPEN THEN CLOSE c_ext; END IF;
      ROLLBACK;
      RAISE;
  END load_population;

  /* ---------------------------------------------------------------- */
  PROCEDURE run_forecast (p_token VARCHAR2, p_target_year NUMBER DEFAULT NULL) IS
    v_user   NUMBER := kl_security.require_role(p_token, 'HEALTH_OFFICER,ADMIN');
    v_target NUMBER := NVL(p_target_year, kl_util.setting('FORECAST_TARGET_YEAR'));
    v_fit    NUMBER := kl_util.setting('FORECAST_FIT_YEARS');
    v_test   NUMBER := kl_util.setting('FORECAST_TEST_YEARS');

    CURSOR c_countries IS
      SELECT c.country_id, c.country_name,
             MAX(p.stat_year) AS last_year, COUNT(p.stat_year) AS n_years,
             (SELECT COUNT(*) FROM facility f JOIN admin1_region a ON a.admin1_id = f.admin1_id
              WHERE a.country_id = c.country_id AND f.status <> 'CLOSED') AS facilities
      FROM   country c
      LEFT   JOIN population_stat p ON p.country_id = c.country_id
      GROUP  BY c.country_id, c.country_name
      ORDER  BY c.country_name;

    v_from      NUMBER;
    v_slope     NUMBER; v_icpt NUMBER;
    v_first_y   NUMBER; v_first_p NUMBER; v_last_p NUMBER; v_rate NUMBER;
    t_slope     NUMBER; t_icpt NUMBER;
    t_first_y   NUMBER; t_first_p NUMBER; t_last_y NUMBER; t_last_p NUMBER; t_rate NUMBER;
    v_err_lin   NUMBER; v_err_cagr NUMBER; v_n NUMBER;
    v_pred_lin  NUMBER; v_pred_cagr NUMBER;
    v_done      NUMBER := 0;
    v_skipped   VARCHAR2(4000);
  BEGIN
    IF v_target NOT BETWEEN EXTRACT(YEAR FROM SYSDATE) AND EXTRACT(YEAR FROM SYSDATE) + 30 THEN
      RAISE_APPLICATION_ERROR(-20019, 'Choose a target year between this year and 30 years ahead.');
    END IF;

    FOR c IN c_countries LOOP
      -- enough recent data?
      IF c.n_years < v_fit OR c.last_year < EXTRACT(YEAR FROM SYSDATE) - 5 THEN
        v_skipped := v_skipped || c.country_name || ' (' || c.n_years || ' years, last '
                     || NVL(TO_CHAR(c.last_year), '-') || '); ';
        CONTINUE;
      END IF;
      v_from := c.last_year - v_fit + 1;

      /* ---- models on all fit years (used for the forecast) ---- */
      SELECT REGR_SLOPE(population, stat_year), REGR_INTERCEPT(population, stat_year)
      INTO   v_slope, v_icpt
      FROM   population_stat WHERE country_id = c.country_id AND stat_year >= v_from;

      SELECT MIN(stat_year) INTO v_first_y FROM population_stat
      WHERE country_id = c.country_id AND stat_year >= v_from;
      SELECT population INTO v_first_p FROM population_stat WHERE country_id = c.country_id AND stat_year = v_first_y;
      SELECT population INTO v_last_p  FROM population_stat WHERE country_id = c.country_id AND stat_year = c.last_year;
      v_rate := POWER(v_last_p / v_first_p, 1 / (c.last_year - v_first_y)) - 1;

      /* ---- the same models WITHOUT the last v_test years (back-test) ---- */
      -- last known year before the hidden ones (a year may be missing in the data)
      SELECT MAX(stat_year) INTO t_last_y FROM population_stat
      WHERE country_id = c.country_id AND stat_year BETWEEN v_from AND c.last_year - v_test;
      SELECT REGR_SLOPE(population, stat_year), REGR_INTERCEPT(population, stat_year)
      INTO   t_slope, t_icpt
      FROM   population_stat WHERE country_id = c.country_id AND stat_year BETWEEN v_from AND t_last_y;
      SELECT MIN(stat_year) INTO t_first_y FROM population_stat
      WHERE country_id = c.country_id AND stat_year BETWEEN v_from AND t_last_y;
      SELECT population INTO t_first_p FROM population_stat WHERE country_id = c.country_id AND stat_year = t_first_y;
      SELECT population INTO t_last_p  FROM population_stat WHERE country_id = c.country_id AND stat_year = t_last_y;
      t_rate := POWER(t_last_p / t_first_p, 1 / (t_last_y - t_first_y)) - 1;

      -- average % error of each method on the hidden years
      SELECT AVG(ABS((t_icpt + t_slope * stat_year) - population) / population) * 100,
             AVG(ABS(t_last_p * POWER(1 + t_rate, stat_year - t_last_y) - population) / population) * 100,
             COUNT(*)
      INTO   v_err_lin, v_err_cagr, v_n
      FROM   population_stat
      WHERE  country_id = c.country_id AND stat_year > t_last_y;

      v_pred_lin  := ROUND(v_icpt + v_slope * v_target);
      v_pred_cagr := ROUND(v_last_p * POWER(1 + v_rate, v_target - c.last_year));

      DELETE FROM coverage_forecast WHERE country_id = c.country_id AND target_year = v_target;

      -- the losing method first, then the chosen one (its insert fires the alert trigger)
      INSERT INTO coverage_forecast (country_id, target_year, method, predicted_population, facility_count,
                                     facilities_per_10k, backtest_mape, is_chosen)
      SELECT c.country_id, v_target, m, p, c.facilities, ROUND(c.facilities / p * 10000, 3), e, ch
      FROM (
        SELECT 'LINEAR' m, v_pred_lin p, ROUND(v_err_lin, 3) e,
               CASE WHEN v_err_lin <= v_err_cagr THEN 'Y' ELSE 'N' END ch, 1 ord FROM dual
        UNION ALL
        SELECT 'CAGR', v_pred_cagr, ROUND(v_err_cagr, 3),
               CASE WHEN v_err_lin <= v_err_cagr THEN 'N' ELSE 'Y' END, 2 FROM dual
      )
      ORDER BY ch;          -- 'N' row first
      v_done := v_done + 1;
    END LOOP;

    INSERT INTO audit_log (table_name, record_id, action, new_values, app_user_id)
    VALUES ('COVERAGE_FORECAST', TO_CHAR(v_target), 'INSERT',
            'forecast for ' || v_target || ' for ' || v_done || ' countries', v_user);
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('=== FORECAST FOR ' || v_target || ': ' || v_done || ' countries ===');
    IF v_skipped IS NOT NULL THEN
      DBMS_OUTPUT.PUT_LINE('No forecast (not enough recent population data): ' || v_skipped);
    END IF;
  END run_forecast;

END kl_forecast;
/

SHOW ERRORS PACKAGE BODY kl_forecast

/* =====================================================================
   7. Views for the website and the AI
   ===================================================================== */
CREATE OR REPLACE VIEW v_population_history AS
SELECT c.country_name AS country, p.stat_year, p.population
FROM   population_stat p JOIN country c ON c.country_id = p.country_id;

CREATE OR REPLACE VIEW v_density_forecast AS
SELECT c.country_name AS country,
       ly.stat_year                                       AS base_year,
       ly.population                                      AS base_population,
       ch.facility_count                                  AS public_facilities,
       ROUND(ch.facility_count / ly.population * 10000, 3) AS per_10k_now,
       ch.target_year,
       ch.method                                          AS chosen_method,
       ch.predicted_population,
       ch.facilities_per_10k                              AS per_10k_forecast,
       ROUND((ch.facility_count / ly.population * 10000 - ch.facilities_per_10k)
             / (ch.facility_count / ly.population * 10000) * 100, 1) AS drop_pct,
       lin.backtest_mape AS linear_error_pct,
       cg.backtest_mape  AS cagr_error_pct,
       ROUND(ch.predicted_population / ly.population * ch.facility_count) - ch.facility_count
                                                          AS new_facilities_needed,
       CASE WHEN (ch.facility_count / ly.population * 10000 - ch.facilities_per_10k)
                 / (ch.facility_count / ly.population * 10000) * 100
                 >= (SELECT setting_value FROM app_setting WHERE setting_key = 'DENSITY_DROP_ALERT_PCT')
            THEN 'COVERAGE AT RISK' ELSE 'OK' END        AS warning
FROM   coverage_forecast ch
JOIN   country c ON c.country_id = ch.country_id
JOIN   population_stat ly ON ly.country_id = ch.country_id
       AND ly.stat_year = (SELECT MAX(stat_year) FROM population_stat WHERE country_id = ch.country_id)
LEFT   JOIN coverage_forecast lin ON lin.country_id = ch.country_id AND lin.target_year = ch.target_year AND lin.method = 'LINEAR'
LEFT   JOIN coverage_forecast cg  ON cg.country_id  = ch.country_id AND cg.target_year  = ch.target_year AND cg.method  = 'CAGR'
WHERE  ch.is_chosen = 'Y';

GRANT SELECT ON v_population_history TO kliniki_web;
GRANT SELECT ON v_density_forecast   TO kliniki_web;
GRANT SELECT ON v_population_history TO kliniki_ai;
GRANT SELECT ON v_density_forecast   TO kliniki_ai;
GRANT EXECUTE ON kl_forecast TO kliniki_web;

/* =====================================================================
   8. Run: admin loads the population, then forecasts 2030
   ===================================================================== */
SELECT COUNT(*) AS rows_in_population_csv FROM stg_population_ext;

DECLARE
  t VARCHAR2(64) := kl_security.login('admin', 'Admin#2026');
BEGIN
  kl_forecast.load_population(t);
  kl_forecast.run_forecast(t, 2030);
  kl_security.logout(t);
END;
/

PROMPT Method comparison (average % error on the 5 hidden years)
SELECT ROUND(AVG(linear_error_pct), 2) AS avg_linear_error_pct,
       ROUND(AVG(cagr_error_pct), 2)   AS avg_cagr_error_pct,
       COUNT(CASE WHEN chosen_method = 'LINEAR' THEN 1 END) AS countries_linear_wins,
       COUNT(CASE WHEN chosen_method = 'CAGR'   THEN 1 END) AS countries_cagr_wins
FROM   v_density_forecast;

PROMPT Largest falls in coverage by 2030
SELECT country, base_year, per_10k_now, per_10k_forecast, drop_pct, chosen_method, new_facilities_needed
FROM   v_density_forecast ORDER BY drop_pct DESC FETCH FIRST 10 ROWS ONLY;

PROMPT Alerts created by the forecast trigger
SELECT severity, SUBSTR(message, 1, 150) AS message FROM alert
WHERE alert_type = 'LOW_DENSITY_FORECAST' AND status = 'NEW' ORDER BY severity, alert_id;
