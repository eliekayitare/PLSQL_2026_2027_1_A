/* =====================================================================
   05_etl_pkg.sql           RUN AS: remit_app
   Moves the raw World Bank data from staging into the project tables.

   Problems found in the real file and what we do with each one
   (REJECT = row kept in rejected_rows with its reason;
    FIX    = row loaded after correction, counted in cleaning_log)

   REJECT  DUPLICATE       189 rows are exact copies of another row
                           (only the World Bank id differs)
   REJECT  MISSING_COST    tier-1 fee / FX rate / margin / total is empty
   REJECT  BAD_NUMBER      text in a numeric column
   REJECT  INVALID_FX      exchange rate <= 0
   REJECT  NEGATIVE_FEE    fee below zero
   REJECT  UNIT_MISMATCH   amount typed in USD instead of local currency
                           (e.g. 200 RWF instead of 150,000 RWF): more
                           than 5x away from the corridor/quarter median
   REJECT  OUTLIER_COST    total cost above 100 % of the amount sent
   REJECT  OUTLIER_MARGIN  FX margin below -20 % (parallel-market rates,
                           e.g. Nigeria/Malawi 2021-22: not comparable)
   REJECT  COST_MISMATCH   fee% + margin% differs from the published
                           total cost by more than 0.5 points
   REJECT  INVALID_PERIOD / INVALID_DATE / INVALID_FLAG / INVALID_CURRENCY
   FIX     CORRIDOR_FORMULA 2024_4Q rows hold an Excel formula
                           (=C191162&I191162) instead of the corridor code
                           -> rebuilt from source + destination codes
   FIX     KOSOVO_CODE     Kosovo appears as KSV and XKX -> XKX
   FIX     CFA_CURRENCY    "CFA" is not an ISO code -> replaced by the
                           code the same country uses elsewhere (XOF/XAF)
   FIX     DATE_FORMAT     two date formats (14/Jun/2021 and 2025-08-14)
   FIX     TEXT_CASE       Yes/yes, Low/low, Next Day/Next day ...
   FIX     FIRM_SPACES     provider names with extra spaces
   FIX     PLACEHOLDER     ".." used for unknown region/income -> NULL
   FIX     MISSING_TIER2   USD 500 tier missing -> kept, tier 2 left NULL
   FIX     NEGATIVE_MARGIN small negative margins = promotions -> PROMO
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF

CREATE OR REPLACE PACKAGE etl_pkg AS
  -- Full load: staging -> reference tables -> price_quotes -> FX rates.
  -- Only an ADMIN may run it.
  PROCEDURE run_load(p_user_id IN NUMBER);

  -- Loaded / rejected / fixed report (DBMS_OUTPUT, for SQL Developer)
  PROCEDURE print_report(p_load_id IN NUMBER DEFAULT NULL);

  -- Cleaning helpers. They are public because SQL statements inside the
  -- package call them (Oracle only allows public functions in SQL).
  FUNCTION std_country(p VARCHAR2) RETURN VARCHAR2;
  FUNCTION std_firm(p VARCHAR2) RETURN VARCHAR2;
  FUNCTION std_placeholder(p VARCHAR2) RETURN VARCHAR2;
  FUNCTION std_firm_type(p VARCHAR2) RETURN VARCHAR2;

  -- Same report as result sets (for the website)
  PROCEDURE get_report(p_user_id IN  NUMBER,
                       o_summary OUT SYS_REFCURSOR,
                       o_reasons OUT SYS_REFCURSOR,
                       o_fixes   OUT SYS_REFCURSOR);
END etl_pkg;
/

CREATE OR REPLACE PACKAGE BODY etl_pkg AS

  c_batch        CONSTANT PLS_INTEGER := 5000;
  c_unit_factor  CONSTANT NUMBER := 5;      -- UNIT_MISMATCH: > 5x or < 1/5 of median
  c_max_cost     CONSTANT NUMBER := 100;    -- OUTLIER_COST
  c_min_margin   CONSTANT NUMBER := -20;    -- OUTLIER_MARGIN
  c_tolerance    CONSTANT NUMBER := 0.5;    -- COST_MISMATCH

  g_load_id      NUMBER;

  -- counters for the FIX issues
  TYPE t_counts IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(20);
  g_fix t_counts;

  -- lookups kept in memory for speed
  TYPE t_map_num IS TABLE OF NUMBER      INDEX BY VARCHAR2(200);
  TYPE t_map_str IS TABLE OF VARCHAR2(3) INDEX BY VARCHAR2(10);
  g_corridor_id  t_map_num;     -- corridor code      -> corridor_id
  g_provider_id  t_map_num;     -- UPPER(firm name)   -> provider_id
  g_valid_cur    t_map_num;     -- ISO currency code  -> 1
  g_period_ok    t_map_num;     -- period code        -> 1
  g_country_cur  t_map_str;     -- country code       -> its normal currency

  -- ------------------------------------------------------------------
  -- small helpers
  -- ------------------------------------------------------------------
  PROCEDURE add_fix(p_code VARCHAR2) IS
  BEGIN
    IF g_fix.EXISTS(p_code) THEN g_fix(p_code) := g_fix(p_code) + 1;
    ELSE g_fix(p_code) := 1; END IF;
  END;

  -- Text -> number. Returns NULL for empty text, raises VALUE_ERROR
  -- for text that is not a number (caught by the caller as BAD_NUMBER).
  FUNCTION num(p VARCHAR2) RETURN NUMBER IS
  BEGIN
    IF TRIM(p) IS NULL THEN RETURN NULL; END IF;
    RETURN TO_NUMBER(TRIM(p));
  END;

  -- Kosovo has two codes in the file
  FUNCTION std_country(p VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE UPPER(TRIM(p)) WHEN 'KSV' THEN 'XKX' ELSE UPPER(TRIM(p)) END;
  END;

  FUNCTION std_firm(p VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REGEXP_REPLACE(TRIM(p), '[[:space:]]+', ' ');
  END;

  FUNCTION std_placeholder(p VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN TRIM(p) IN ('..', '') OR p IS NULL THEN NULL ELSE TRIM(p) END;
  END;

  FUNCTION std_firm_type(p VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REPLACE(REPLACE(TRIM(p), 'Post office', 'Post Office'), 'Bank/Post', 'Bank / Post');
  END;

  -- Where the money is collected -> simple channel used in Question 1
  FUNCTION channel_of(p_pickup VARCHAR2) RETURN VARCHAR2 IS
    v VARCHAR2(200) := UPPER(p_pickup);
  BEGIN
    RETURN CASE
             WHEN v LIKE '%MOBILE%'                       THEN 'MOBILE_MONEY'
             WHEN v LIKE '%BANK%'                         THEN 'BANK'
             WHEN v LIKE '%CASH%' OR v LIKE '%HOME%'      THEN 'CASH'
             WHEN v LIKE '%CARD%' OR v LIKE '%ATM%'       THEN 'CARD'
             ELSE 'OTHER'
           END;
  END;

  -- ------------------------------------------------------------------
  -- Step 1: raw file -> stg_rpw_raw (all text, nothing can fail)
  -- ------------------------------------------------------------------
  PROCEDURE load_staging(o_rows OUT NUMBER) IS
  BEGIN
    EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_rpw_raw';
    INSERT /*+ APPEND */ INTO stg_rpw_raw
      SELECT ROWNUM, e.* FROM stg_rpw_ext e;
    o_rows := SQL%ROWCOUNT;
    COMMIT;   -- needed after APPEND before the table can be read
    IF o_rows = 0 THEN
      err_pkg.raise_err(-20030, 'No rows read from C:\rpw_data. Check that rpw_raw_part00.csv ... ' ||
                        'rpw_raw_part03.csv are in the folder.');
    END IF;
  END load_staging;

  -- ------------------------------------------------------------------
  -- Step 2: reference tables (countries, periods, providers, corridors)
  -- ------------------------------------------------------------------
  PROCEDURE load_reference IS
    v_n       NUMBER;
    v_src_cur VARCHAR2(3);
  BEGIN
    -- placeholder ".." count (for the report)
    SELECT COUNT(*) INTO v_n FROM stg_rpw_raw
     WHERE TRIM(source_region) = '..' OR TRIM(destination_region) = '..'
        OR TRIM(source_income) = '..' OR TRIM(destination_lending) = '..';
    g_fix('PLACEHOLDER') := v_n;

    -- countries: latest name/region seen for each (standardised) code
    MERGE INTO countries c
    USING (
      SELECT code, name, region, income, lending
        FROM (SELECT code, name, region, income, lending,
                     ROW_NUMBER() OVER (PARTITION BY code ORDER BY CASE WHEN region IS NULL THEN 1 ELSE 0 END, period DESC) rn
                FROM (SELECT std_country(source_code) code, TRIM(source_name) name,
                             std_placeholder(source_region) region, std_placeholder(source_income) income,
                             std_placeholder(source_lending) lending, period
                        FROM stg_rpw_raw
                      UNION ALL
                      SELECT std_country(destination_code), TRIM(destination_name),
                             std_placeholder(destination_region), std_placeholder(destination_income),
                             std_placeholder(destination_lending), period
                        FROM stg_rpw_raw))
       WHERE rn = 1 AND REGEXP_LIKE(code, '^[A-Z]{3}$')
    ) s
    ON (c.country_code = s.code)
    WHEN NOT MATCHED THEN
      INSERT (country_code, country_name, region, income_group, lending_category)
      VALUES (s.code, s.name, s.region, s.income, s.lending);

    -- periods
    INSERT INTO periods (period_code, year_num, quarter_num, period_index, start_date)
    SELECT p, TO_NUMBER(SUBSTR(p, 1, 4)), TO_NUMBER(SUBSTR(p, 6, 1)),
           TO_NUMBER(SUBSTR(p, 1, 4)) * 4 + TO_NUMBER(SUBSTR(p, 6, 1)),
           ADD_MONTHS(TO_DATE(SUBSTR(p, 1, 4) || '-01-01', 'YYYY-MM-DD'), (TO_NUMBER(SUBSTR(p, 6, 1)) - 1) * 3)
      FROM (SELECT DISTINCT TRIM(period) p FROM stg_rpw_raw)
     WHERE REGEXP_LIKE(p, '^[0-9]{4}_[1-4]Q$')
       AND p NOT IN (SELECT period_code FROM periods);

    -- providers: one row per name, ignoring case and extra spaces;
    -- the most common spelling and firm type win
    INSERT INTO providers (provider_name, firm_type)
    SELECT name, ftype
      FROM (SELECT name, ftype,
                   ROW_NUMBER() OVER (PARTITION BY UPPER(name) ORDER BY cnt DESC, name) rn
              FROM (SELECT std_firm(firm) name, std_firm_type(firm_type) ftype, COUNT(*) cnt
                      FROM stg_rpw_raw
                     WHERE TRIM(firm) IS NOT NULL
                     GROUP BY std_firm(firm), std_firm_type(firm_type)))
     WHERE rn = 1
       AND UPPER(name) NOT IN (SELECT UPPER(provider_name) FROM providers);

    -- the normal (valid ISO) currency of each sending country
    g_country_cur.DELETE;
    FOR r IN (SELECT code, cur
                FROM (SELECT std_country(source_code) code, TRIM(cc1_lcu_code) cur,
                             ROW_NUMBER() OVER (PARTITION BY std_country(source_code)
                                                ORDER BY COUNT(*) DESC) rn
                        FROM stg_rpw_raw
                       WHERE TRIM(cc1_lcu_code) IN (SELECT currency_code FROM currencies)
                       GROUP BY std_country(source_code), TRIM(cc1_lcu_code))
               WHERE rn = 1) LOOP
      g_country_cur(r.code) := r.cur;
    END LOOP;

    -- corridors: built from the country codes (the corridor column in
    -- the file is broken for 2024_4Q, see header)
    FOR r IN (SELECT DISTINCT std_country(source_code) src, std_country(destination_code) dst
                FROM stg_rpw_raw
               WHERE std_country(source_code) IN (SELECT country_code FROM countries)
                 AND std_country(destination_code) IN (SELECT country_code FROM countries)
                 AND std_country(source_code) <> std_country(destination_code)) LOOP
      v_src_cur := CASE WHEN g_country_cur.EXISTS(r.src) THEN g_country_cur(r.src) END;
      MERGE INTO corridors c
      USING (SELECT r.src || r.dst code FROM dual) s
      ON (c.corridor_code = s.code)
      WHEN NOT MATCHED THEN
        INSERT (corridor_code, source_country, dest_country, source_currency,
                is_rwanda_corridor, is_east_africa)
        VALUES (s.code, r.src, r.dst, v_src_cur,
                CASE WHEN 'RWA' IN (r.src, r.dst) THEN 'Y' ELSE 'N' END,
                CASE WHEN r.src IN ('RWA','KEN','UGA','TZA','BDI','SSD','COD','SOM')
                       OR r.dst IN ('RWA','KEN','UGA','TZA','BDI','SSD','COD','SOM') THEN 'Y' ELSE 'N' END);
    END LOOP;
    COMMIT;

    -- fill the in-memory lookups
    g_corridor_id.DELETE; g_provider_id.DELETE; g_valid_cur.DELETE; g_period_ok.DELETE;
    FOR r IN (SELECT corridor_code, corridor_id FROM corridors) LOOP
      g_corridor_id(r.corridor_code) := r.corridor_id;
    END LOOP;
    FOR r IN (SELECT UPPER(provider_name) k, provider_id FROM providers) LOOP
      g_provider_id(r.k) := r.provider_id;
    END LOOP;
    FOR r IN (SELECT currency_code FROM currencies) LOOP
      g_valid_cur(r.currency_code) := 1;
    END LOOP;
    FOR r IN (SELECT period_code FROM periods) LOOP
      g_period_ok(r.period_code) := 1;
    END LOOP;
  END load_reference;

  -- ------------------------------------------------------------------
  -- Step 3: validate every staging row, load good ones in bulk
  -- ------------------------------------------------------------------
  PROCEDURE load_quotes(o_loaded OUT NUMBER, o_rejected OUT NUMBER) IS
    -- dup_rank  > 1 : exact copy of an earlier row (all columns but id)
    -- med_amount    : median amount sent in the same corridor + quarter
    CURSOR c_stg IS
      SELECT s.*,
             ROW_NUMBER() OVER (
               PARTITION BY STANDARD_HASH(
                 period || '|' || source_code || '|' || destination_code || '|' || firm || '|' ||
                 firm_type || '|' || payment_instrument || '|' || access_point || '|' || speed_actual || '|' ||
                 cc1_lcu_amount || '|' || cc1_lcu_code || '|' || cc1_lcu_fee || '|' || cc1_lcu_fx_rate || '|' ||
                 cc1_fx_margin || '|' || cc1_total_cost || '|' || cc2_lcu_amount || '|' || cc2_lcu_fee || '|' ||
                 cc2_lcu_fx_rate || '|' || cc2_fx_margin || '|' || cc2_total_cost || '|' || inter_lcu_bank_fx || '|' ||
                 transparent || '|' || network_coverage || '|' || pickup_location || '|' || pickup_method || '|' ||
                 date_collected || '|' || SUBSTR(standard_note, 1, 500), 'MD5')
               ORDER BY s.stg_row_id) AS dup_rank,
             MEDIAN(TO_NUMBER(TRIM(cc1_lcu_amount) DEFAULT NULL ON CONVERSION ERROR))
               OVER (PARTITION BY std_country(source_code), std_country(destination_code), period) AS med_amount
        FROM stg_rpw_raw s
       ORDER BY s.stg_row_id;

    TYPE t_stg  IS TABLE OF c_stg%ROWTYPE;
    TYPE t_good IS TABLE OF price_quotes%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_rej  IS TABLE OF rejected_rows%ROWTYPE INDEX BY PLS_INTEGER;
    TYPE t_num  IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

    l_stg      t_stg;
    l_good     t_good;
    l_good_stg t_num;        -- staging row of each good row (for bulk errors)
    l_rej      t_rej;
    r          c_stg%ROWTYPE;
    q          price_quotes%ROWTYPE;
    q_empty    price_quotes%ROWTYPE;
    v_reason   VARCHAR2(20);
    v_text     VARCHAR2(400);
    v_src      VARCHAR2(30);
    v_dst      VARCHAR2(30);
    v_code     VARCHAR2(60);
    v_cur      VARCHAR2(10);
    v_firm     VARCHAR2(200);
    v_speed    VARCHAR2(50);
    v_cov      VARCHAR2(30);
    v_tr       VARCHAR2(20);
    v_calc     NUMBER;
    v_errors   NUMBER;
    v_idx      PLS_INTEGER;
    e_bulk     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk, -24381);

    PROCEDURE reject(p_code VARCHAR2, p_text VARCHAR2) IS
    BEGIN
      v_reason := p_code;
      v_text   := p_text;
    END;

    PROCEDURE add_reject(p_row c_stg%ROWTYPE, p_code VARCHAR2, p_text VARCHAR2) IS
      i PLS_INTEGER := l_rej.COUNT + 1;
    BEGIN
      l_rej(i).load_id       := g_load_id;
      l_rej(i).stg_row_id    := p_row.stg_row_id;
      l_rej(i).source_id     := SUBSTR(TRIM(p_row.src_id), 1, 20);
      l_rej(i).period_code   := SUBSTR(TRIM(p_row.period), 1, 20);
      l_rej(i).corridor_code := SUBSTR(std_country(p_row.source_code) || std_country(p_row.destination_code), 1, 20);
      l_rej(i).firm          := SUBSTR(std_firm(p_row.firm), 1, 200);
      l_rej(i).reason_code   := p_code;
      l_rej(i).reason_text   := SUBSTR(p_text, 1, 400);
      l_rej(i).rejected_at   := SYSTIMESTAMP;
    END;
  BEGIN
    o_loaded := 0; o_rejected := 0;

    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO l_stg LIMIT c_batch;
      EXIT WHEN l_stg.COUNT = 0;

      l_good.DELETE; l_good_stg.DELETE; l_rej.DELETE;

      FOR i IN 1 .. l_stg.COUNT LOOP
        r := l_stg(i);
        v_reason := NULL; v_text := NULL;
        q := q_empty;

        BEGIN
          v_src  := std_country(r.source_code);
          v_dst  := std_country(r.destination_code);
          v_code := v_src || v_dst;
          v_cur  := UPPER(TRIM(r.cc1_lcu_code));
          v_firm := std_firm(r.firm);

          -- ---------- checks that REJECT the row ----------
          IF r.dup_rank > 1 THEN
            reject('DUPLICATE', 'Exact copy of an earlier row (only the id differs).');
          ELSIF NOT g_period_ok.EXISTS(NVL(TRIM(r.period), '?')) THEN
            reject('INVALID_PERIOD', 'Period "' || r.period || '" is not in the form YYYY_nQ.');
          ELSIF NOT g_corridor_id.EXISTS(NVL(v_code, '?')) THEN
            reject('BAD_CORRIDOR', 'Unknown country codes ' || r.source_code || '/' || r.destination_code || '.');
          ELSIF v_firm IS NULL OR NOT g_provider_id.EXISTS(UPPER(v_firm)) THEN
            reject('MISSING_FIRM', 'Provider name is empty.');
          ELSIF TRIM(r.cc1_lcu_fee) IS NULL OR TRIM(r.cc1_lcu_fx_rate) IS NULL
             OR TRIM(r.cc1_fx_margin) IS NULL OR TRIM(r.cc1_total_cost) IS NULL
             OR TRIM(r.cc1_lcu_amount) IS NULL OR TRIM(r.inter_lcu_bank_fx) IS NULL THEN
            reject('MISSING_COST', 'Fee, FX rate, margin or total cost for the USD 200 tier is empty.');
          END IF;

          IF v_reason IS NULL THEN
            -- numbers (a non-number raises VALUE_ERROR -> BAD_NUMBER)
            q.amount1_lcu     := num(r.cc1_lcu_amount);
            q.fee1_lcu        := num(r.cc1_lcu_fee);
            q.fx_rate1        := num(r.cc1_lcu_fx_rate);
            q.fx_margin1_pct  := num(r.cc1_fx_margin);
            q.total_cost1_pct := num(r.cc1_total_cost);
            q.amount2_lcu     := num(r.cc2_lcu_amount);
            q.fee2_lcu        := num(r.cc2_lcu_fee);
            q.fx_margin2_pct  := num(r.cc2_fx_margin);
            q.total_cost2_pct := num(r.cc2_total_cost);
            q.interbank_fx    := num(r.inter_lcu_bank_fx);

            v_calc := q.fee1_lcu / NULLIF(q.amount1_lcu, 0) * 100 + q.fx_margin1_pct;

            IF q.fx_rate1 <= 0 OR q.interbank_fx <= 0 THEN
              reject('INVALID_FX', 'Exchange rate is zero or negative.');
            ELSIF q.fee1_lcu < 0 OR q.fee2_lcu < 0 THEN
              reject('NEGATIVE_FEE', 'Fee is below zero.');
            ELSIF r.med_amount > 0 AND (q.amount1_lcu / r.med_amount > c_unit_factor
                                     OR q.amount1_lcu / r.med_amount < 1 / c_unit_factor) THEN
              reject('UNIT_MISMATCH', 'Amount ' || q.amount1_lcu || ' ' || v_cur ||
                     ' is far from the corridor median ' || r.med_amount ||
                     ' (probably typed in USD, not local currency).');
            ELSIF q.total_cost1_pct > c_max_cost THEN
              reject('OUTLIER_COST', 'Total cost ' || q.total_cost1_pct || '% is above 100% of the amount sent.');
            ELSIF q.fx_margin1_pct < c_min_margin THEN
              reject('OUTLIER_MARGIN', 'FX margin ' || q.fx_margin1_pct ||
                     '% (parallel-market rate, not comparable).');
            ELSIF ABS(v_calc - q.total_cost1_pct) > c_tolerance THEN
              reject('COST_MISMATCH', 'Fee% + margin% = ' || ROUND(v_calc, 2) ||
                     ' but published total = ' || q.total_cost1_pct || '.');
            END IF;
          END IF;

          -- currency (CFA is fixed, any other unknown code is rejected)
          IF v_reason IS NULL AND NOT g_valid_cur.EXISTS(NVL(v_cur, '?')) THEN
            IF v_cur = 'CFA' AND g_country_cur.EXISTS(v_src) THEN
              add_fix('CFA_CURRENCY');
              v_cur := g_country_cur(v_src);
            ELSE
              reject('INVALID_CURRENCY', 'Currency code "' || v_cur || '" is not a valid ISO code.');
            END IF;
          END IF;

          -- date: two formats in the file
          IF v_reason IS NULL THEN
            BEGIN
              IF REGEXP_LIKE(TRIM(r.date_collected), '^[0-9]{4}-[0-9]{2}-[0-9]{2}$') THEN
                q.collected_on := TO_DATE(TRIM(r.date_collected), 'YYYY-MM-DD');
                add_fix('DATE_FORMAT');
              ELSE
                q.collected_on := TO_DATE(TRIM(r.date_collected), 'DD/Mon/YYYY',
                                          'NLS_DATE_LANGUAGE=ENGLISH');
              END IF;
            EXCEPTION
              WHEN OTHERS THEN
                reject('INVALID_DATE', 'Date "' || r.date_collected || '" cannot be read.');
            END;
          END IF;

          -- yes/no flag
          IF v_reason IS NULL THEN
            v_tr := UPPER(TRIM(r.transparent));
            IF v_tr NOT IN ('YES', 'Y', 'NO', 'N') OR v_tr IS NULL THEN
              reject('INVALID_FLAG', 'Transparent flag "' || r.transparent || '" is not yes/no.');
            END IF;
          END IF;

          -- ---------- row is good: apply the FIXES ----------
          IF v_reason IS NULL THEN
            IF NVL(TRIM(r.corridor), '?') <> TRIM(r.source_code) || TRIM(r.destination_code) THEN
              add_fix('CORRIDOR_FORMULA');
            END IF;
            IF 'KSV' IN (UPPER(TRIM(r.source_code)), UPPER(TRIM(r.destination_code))) THEN
              add_fix('KOSOVO_CODE');
            END IF;
            IF r.firm <> v_firm THEN
              add_fix('FIRM_SPACES');
            END IF;

            v_speed := UPPER(SUBSTR(TRIM(r.speed_actual), 1, 1)) || LOWER(SUBSTR(TRIM(r.speed_actual), 2));
            v_cov   := INITCAP(LOWER(TRIM(r.network_coverage)));
            IF v_speed <> TRIM(r.speed_actual) OR v_cov <> TRIM(r.network_coverage)
               OR TRIM(r.transparent) NOT IN ('yes', 'no') THEN
              add_fix('TEXT_CASE');
            END IF;
            IF q.total_cost2_pct IS NULL OR q.fee2_lcu IS NULL THEN
              add_fix('MISSING_TIER2');
              q.amount2_lcu := NULL; q.fee2_lcu := NULL; q.fx_margin2_pct := NULL; q.total_cost2_pct := NULL;
            END IF;
            IF q.fx_margin1_pct < 0 THEN
              add_fix('NEGATIVE_MARGIN');    -- trigger marks it PROMO
            END IF;

            q.quote_id           := num(r.src_id);
            q.period_code        := TRIM(r.period);
            q.corridor_id        := g_corridor_id(v_code);
            q.provider_id        := g_provider_id(UPPER(v_firm));
            q.payment_instrument := SUBSTR(TRIM(r.payment_instrument), 1, 100);
            q.access_point       := SUBSTR(TRIM(r.access_point), 1, 100);
            q.pickup_method      := SUBSTR(TRIM(r.pickup_method), 1, 60);
            q.channel            := channel_of(r.pickup_method);
            q.speed              := SUBSTR(v_speed, 1, 30);
            q.lcu_code           := v_cur;
            q.transparent        := CASE WHEN v_tr IN ('YES', 'Y') THEN 'Y' ELSE 'N' END;
            q.network_coverage   := CASE WHEN v_cov IN ('High', 'Medium', 'Low') THEN v_cov END;
            q.cost_flag          := 'NORMAL';          -- trigger sets the real flag
            q.load_id            := g_load_id;

            v_idx := l_good.COUNT + 1;
            l_good(v_idx)     := q;
            l_good_stg(v_idx) := i;
          ELSE
            add_reject(r, v_reason, v_text);
          END IF;

        EXCEPTION
          WHEN VALUE_ERROR OR INVALID_NUMBER THEN
            add_reject(r, 'BAD_NUMBER', 'A numeric column contains text that is not a number.');
        END;
      END LOOP;

      -- bulk insert of good rows; rows the database refuses (constraint
      -- errors) are caught one by one and kept as rejected rows
      BEGIN
        FORALL i IN INDICES OF l_good SAVE EXCEPTIONS
          INSERT INTO price_quotes VALUES l_good(i);
        o_loaded := o_loaded + l_good.COUNT;
      EXCEPTION
        WHEN e_bulk THEN
          v_errors := SQL%BULK_EXCEPTIONS.COUNT;
          o_loaded := o_loaded + l_good.COUNT - v_errors;
          FOR j IN 1 .. v_errors LOOP
            add_reject(l_stg(l_good_stg(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX)), 'DB_CONSTRAINT',
                       SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE));
          END LOOP;
      END;

      -- bulk insert of rejected rows (nothing is lost)
      FORALL i IN INDICES OF l_rej
        INSERT INTO rejected_rows (load_id, stg_row_id, source_id, period_code, corridor_code,
                                   firm, reason_code, reason_text, rejected_at)
        VALUES (l_rej(i).load_id, l_rej(i).stg_row_id, l_rej(i).source_id, l_rej(i).period_code,
                l_rej(i).corridor_code, l_rej(i).firm, l_rej(i).reason_code, l_rej(i).reason_text,
                l_rej(i).rejected_at);
      o_rejected := o_rejected + l_rej.COUNT;

      COMMIT;
    END LOOP;
    CLOSE c_stg;
  EXCEPTION
    WHEN OTHERS THEN
      IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
      RAISE;
  END load_quotes;

  -- ------------------------------------------------------------------
  -- Step 4: RWF value of the currencies used on the Rwanda corridors
  --   GBP, CAD, KES, TZS -> median interbank rate of X -> Rwanda
  --   RWF = 1
  -- ------------------------------------------------------------------
  PROCEDURE build_fx_rates IS
  BEGIN
    MERGE INTO fx_reference_rates f
    USING (
      SELECT q.lcu_code cur, q.period_code per, MEDIAN(q.interbank_fx) rate
        FROM price_quotes q JOIN corridors c ON c.corridor_id = q.corridor_id
       WHERE c.dest_country = 'RWA'
       GROUP BY q.lcu_code, q.period_code
      UNION ALL
      SELECT 'RWF', period_code, 1 FROM periods
    ) s
    ON (f.currency_code = s.cur AND f.period_code = s.per)
    WHEN MATCHED THEN UPDATE SET f.rwf_per_unit = s.rate
    WHEN NOT MATCHED THEN
      INSERT (currency_code, period_code, rwf_per_unit, source_note)
      VALUES (s.cur, s.per, s.rate,
              CASE WHEN s.cur = 'RWF' THEN 'Base currency'
                   ELSE 'Median interbank rate of ' || s.cur || ' -> RWA corridors' END);
    COMMIT;
  END build_fx_rates;

  -- ------------------------------------------------------------------
  -- cleaning_log: what was FIXED and how
  -- ------------------------------------------------------------------
  PROCEDURE save_fixes IS
    PROCEDURE ins(p_code VARCHAR2, p_issue VARCHAR2, p_action VARCHAR2) IS
      v_rows NUMBER := 0;
    BEGIN
      -- collection methods (EXISTS) cannot be used inside SQL,
      -- so the count is read into a variable first
      IF g_fix.EXISTS(p_code) THEN
        v_rows := g_fix(p_code);
      END IF;
      INSERT INTO cleaning_log (load_id, issue_code, issue, action_taken, rows_affected)
      VALUES (g_load_id, p_code, p_issue, p_action, v_rows);
    END;
  BEGIN
    ins('CORRIDOR_FORMULA', 'Corridor column holds an Excel formula or a wrong code',
        'Corridor rebuilt from source + destination country codes');
    ins('KOSOVO_CODE', 'Kosovo coded both KSV and XKX', 'KSV replaced by XKX (World Bank code)');
    ins('CFA_CURRENCY', '"CFA" is not an ISO currency code',
        'Replaced by the ISO code the same country uses in other rows (XOF/XAF)');
    ins('DATE_FORMAT', 'Two date formats (DD/Mon/YYYY and YYYY-MM-DD)', 'Both read into a DATE column');
    ins('TEXT_CASE', 'Mixed spelling: Yes/yes, Low/low, Next Day/Next day',
        'Standardised (Y/N flag, Initcap coverage, Sentence-case speed)');
    ins('FIRM_SPACES', 'Provider names with leading/trailing/double spaces',
        'Trimmed; providers matched ignoring case');
    ins('PLACEHOLDER', '".." used for unknown region / income / lending', 'Stored as NULL');
    ins('MISSING_TIER2', 'USD 500 tier values missing', 'Row kept, tier-2 columns left NULL');
    ins('NEGATIVE_MARGIN', 'Negative FX margin between -20% and 0% (promotions)',
        'Row kept, flagged PROMO by trigger');
    COMMIT;
  END save_fixes;

  -- ------------------------------------------------------------------
  PROCEDURE run_load(p_user_id IN NUMBER) IS
    v_read     NUMBER;
    v_loaded   NUMBER;
    v_rejected NUMBER;
    v_existing NUMBER;
  BEGIN
    sec_pkg.check_access(p_user_id, 'RUN_ETL');

    SELECT COUNT(*) INTO v_existing FROM price_quotes;
    IF v_existing > 0 THEN
      err_pkg.raise_err(-20030, 'Data is already loaded (' || v_existing ||
                        ' quotes). Run 01_tables.sql again for a completely fresh load.');
    END IF;

    -- read numbers like 0.084 correctly whatever the PC language is
    EXECUTE IMMEDIATE q'[ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,']';

    g_fix.DELETE;
    g_load_id := NULL;
    INSERT INTO load_runs (run_by) VALUES (p_user_id) RETURNING load_id INTO g_load_id;
    COMMIT;

    load_staging(v_read);
    load_reference;
    load_quotes(v_loaded, v_rejected);
    build_fx_rates;
    save_fixes;

    UPDATE load_runs
       SET finished_at = SYSTIMESTAMP, rows_read = v_read, rows_loaded = v_loaded,
           rows_rejected = v_rejected, status = 'DONE'
     WHERE load_id = g_load_id;
    COMMIT;

    print_report(g_load_id);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      IF g_load_id IS NOT NULL THEN
        UPDATE load_runs SET status = 'FAILED', finished_at = SYSTIMESTAMP WHERE load_id = g_load_id;
        COMMIT;
      END IF;
      RAISE;
  END run_load;

  -- ------------------------------------------------------------------
  PROCEDURE print_report(p_load_id IN NUMBER DEFAULT NULL) IS
    v_run load_runs%ROWTYPE;
  BEGIN
    SELECT * INTO v_run FROM load_runs
     WHERE load_id = NVL(p_load_id, (SELECT MAX(load_id) FROM load_runs WHERE status = 'DONE'));

    DBMS_OUTPUT.PUT_LINE('==================================================');
    DBMS_OUTPUT.PUT_LINE(' DATA LOAD REPORT  (load ' || v_run.load_id || ', ' ||
                         TO_CHAR(v_run.finished_at, 'YYYY-MM-DD HH24:MI') || ')');
    DBMS_OUTPUT.PUT_LINE('==================================================');
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows read from file', 30) || LPAD(TO_CHAR(v_run.rows_read, 'FM999,999'), 10));
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows loaded', 30)         || LPAD(TO_CHAR(v_run.rows_loaded, 'FM999,999'), 10));
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows rejected', 30)       || LPAD(TO_CHAR(v_run.rows_rejected, 'FM999,999'), 10));
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('REJECTED by reason:');
    FOR r IN (SELECT reason_code, COUNT(*) n FROM rejected_rows
               WHERE load_id = v_run.load_id GROUP BY reason_code ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.reason_code, 28) || LPAD(TO_CHAR(r.n, 'FM999,999'), 10));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('FIXED (row kept):');
    FOR r IN (SELECT issue_code, rows_affected n FROM cleaning_log
               WHERE load_id = v_run.load_id ORDER BY rows_affected DESC) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.issue_code, 28) || LPAD(TO_CHAR(r.n, 'FM999,999'), 10));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('==================================================');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('No finished load found.');
  END print_report;

  -- ------------------------------------------------------------------
  PROCEDURE get_report(p_user_id IN  NUMBER,
                       o_summary OUT SYS_REFCURSOR,
                       o_reasons OUT SYS_REFCURSOR,
                       o_fixes   OUT SYS_REFCURSOR) IS
  BEGIN
    sec_pkg.check_access(p_user_id, 'VIEW_LOAD_REPORT');
    OPEN o_summary FOR
      SELECT load_id, started_at, finished_at, rows_read, rows_loaded, rows_rejected, status
        FROM load_runs ORDER BY load_id DESC;
    OPEN o_reasons FOR
      SELECT reason_code, COUNT(*) AS rows_rejected, MIN(reason_text) AS example
        FROM rejected_rows
       WHERE load_id = (SELECT MAX(load_id) FROM load_runs WHERE status = 'DONE')
       GROUP BY reason_code ORDER BY 2 DESC;
    OPEN o_fixes FOR
      SELECT issue_code, issue, action_taken, rows_affected
        FROM cleaning_log
       WHERE load_id = (SELECT MAX(load_id) FROM load_runs WHERE status = 'DONE')
       ORDER BY rows_affected DESC;
  END get_report;

END etl_pkg;
/

PROMPT 05_etl_pkg.sql finished.
