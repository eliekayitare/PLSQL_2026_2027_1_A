-- 06_access_and_load_pkg.sql
-- Step 3.6: two packages.
--   ACCESS_PKG : checks who is acting (rules 5 and 6). Every later package will use it too.
--   LOAD_PKG   : moves the staging data (STG_COMTRADE_EXT) into the project tables,
--                rejects bad rows with a reason, checks rule 2, and prints a load report.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).

------------------------------------------------------------------------------
-- 0. One extra column: rule 2 says mismatches are flagged, so the load report
--    stores how many year/flow totals did not match the World total.
------------------------------------------------------------------------------
ALTER TABLE load_batches ADD (totals_mismatches NUMBER DEFAULT 0
                              CONSTRAINT ck_lb_mismatch CHECK (totals_mismatches >= 0));

-- The CSV values have up to 3 decimals (e.g. 1541754942.022). Keeping all 3 avoids
-- rounding every row, so the rule 2 check compares exact totals. Allowed now because
-- the tables are still empty.
ALTER TABLE trade_records MODIFY (cif_value_usd   NUMBER(18,3),
                                  fob_value_usd   NUMBER(18,3),
                                  trade_value_usd NUMBER(18,3));
ALTER TABLE world_totals  MODIFY (trade_value_usd NUMBER(18,3));

------------------------------------------------------------------------------
-- 1. ACCESS_PKG specification
------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE access_pkg AS

  -- Custom exceptions, so callers can catch them by name
  e_unknown_user   EXCEPTION;
  e_inactive_user  EXCEPTION;
  e_not_allowed    EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_unknown_user,  -20001);
  PRAGMA EXCEPTION_INIT(e_inactive_user, -20002);
  PRAGMA EXCEPTION_INIT(e_not_allowed,   -20003);

  -- Returns the user's id if the user exists, is active and has the required role.
  -- Otherwise stops with a clear error message.
  FUNCTION require_role (p_username  IN app_users.username%TYPE,
                         p_role_name IN roles.role_name%TYPE) RETURN app_users.user_id%TYPE;

END access_pkg;
/

------------------------------------------------------------------------------
-- 2. ACCESS_PKG body
------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY access_pkg AS

  FUNCTION require_role (p_username  IN app_users.username%TYPE,
                         p_role_name IN roles.role_name%TYPE) RETURN app_users.user_id%TYPE
  IS
    l_user_id    app_users.user_id%TYPE;
    l_is_active  app_users.is_active%TYPE;
    l_role_name  roles.role_name%TYPE;
  BEGIN
    SELECT u.user_id, u.is_active, r.role_name
    INTO   l_user_id, l_is_active, l_role_name
    FROM   app_users u
    JOIN   roles r ON r.role_id = u.role_id
    WHERE  u.username = LOWER(TRIM(p_username));

    -- Rule 6: an inactive account cannot do anything
    IF l_is_active = 'N' THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Account "' || p_username || '" is inactive and cannot perform any action.');
    END IF;

    -- Rule 5: the action must match the user's role
    IF l_role_name <> p_role_name THEN
      RAISE_APPLICATION_ERROR(-20003,
        'Action not allowed: "' || p_username || '" is a ' || l_role_name ||
        '. Only a ' || p_role_name || ' can do this.');
    END IF;

    RETURN l_user_id;

  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001, 'Unknown user "' || p_username || '".');
  END require_role;

END access_pkg;
/

------------------------------------------------------------------------------
-- 3. LOAD_PKG specification
------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE load_pkg AS

  c_first_year  CONSTANT PLS_INTEGER := 2014;
  c_last_year   CONSTANT PLS_INTEGER := 2025;
  c_tolerance   CONSTANT NUMBER      := 1;      -- rule 2: up to 1 US$ difference counts as a match

  e_already_loaded EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_already_loaded, -20010);

  -- Loads everything once. Only the database manager may run it.
  PROCEDURE run_full_load (p_username IN app_users.username%TYPE);

  -- Prints what was read, loaded and rejected for one load, and the rule 2 check.
  PROCEDURE print_load_report (p_batch_id IN load_batches.batch_id%TYPE);

END load_pkg;
/

------------------------------------------------------------------------------
-- 4. LOAD_PKG body
------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY load_pkg AS

  c_batch_size CONSTANT PLS_INTEGER := 5000;   -- rows fetched per BULK COLLECT

  -- All staging rows except the World totals
  CURSOR c_partner_rows IS
    SELECT ref_year, flow_code, partner_code, partner_desc, cmd_code, classification_code,
           qty_unit_code, qty, is_qty_estimated, alt_qty_unit_code, alt_qty,
           net_wgt, is_net_wgt_estimated, cif_value, fob_value, primary_value
    FROM   stg_comtrade_ext
    WHERE  NVL(partner_code, 'x') <> '0';

  -- Only the World totals (partner code 0)
  CURSOR c_world_rows IS
    SELECT ref_year, flow_code, cmd_code, net_wgt, primary_value
    FROM   stg_comtrade_ext
    WHERE  partner_code = '0';

  TYPE t_partner_tab IS TABLE OF c_partner_rows%ROWTYPE INDEX BY PLS_INTEGER;
  TYPE t_world_tab   IS TABLE OF c_world_rows%ROWTYPE   INDEX BY PLS_INTEGER;

  -- One cleaned trade row, ready to insert
  TYPE r_trade IS RECORD (
    period_year         NUMBER(4),
    flow_code           VARCHAR2(2),
    partner_code        NUMBER(4),
    hs_code             VARCHAR2(4),
    classification_code VARCHAR2(2),
    qty_unit_code       NUMBER(3),
    quantity            NUMBER,
    qty_estimated       CHAR(1),
    alt_qty_unit_code   NUMBER(3),
    alt_quantity        NUMBER,
    net_weight_kg       NUMBER,
    weight_estimated    CHAR(1),
    cif_value_usd       NUMBER,
    fob_value_usd       NUMBER,
    trade_value_usd     NUMBER);
  TYPE t_trade_tab IS TABLE OF r_trade INDEX BY PLS_INTEGER;

  -- One cleaned World total
  TYPE r_world IS RECORD (
    period_year      NUMBER(4),
    flow_code        VARCHAR2(2),
    hs_code          VARCHAR2(4),
    trade_value_usd  NUMBER,
    net_weight_kg    NUMBER);
  TYPE t_world_out_tab IS TABLE OF r_world INDEX BY PLS_INTEGER;

  -- One rejected row, kept as raw text with its reason
  TYPE r_reject IS RECORD (
    raw_year     VARCHAR2(20),
    raw_flow     VARCHAR2(20),
    raw_partner  VARCHAR2(100),
    raw_product  VARCHAR2(20),
    raw_value    VARCHAR2(50),
    reason       VARCHAR2(400));
  TYPE t_reject_tab IS TABLE OF r_reject INDEX BY PLS_INTEGER;

  ----------------------------------------------------------------------------
  -- Helpers
  ----------------------------------------------------------------------------

  -- Converts CSV text such as '6261.63' to a number; returns NULL if it is not a number.
  FUNCTION to_num (p_text IN VARCHAR2) RETURN NUMBER IS
  BEGIN
    IF p_text IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN TO_NUMBER(p_text, '99999999999999999D999999', 'NLS_NUMERIC_CHARACTERS=''.,''');
  EXCEPTION
    WHEN VALUE_ERROR OR INVALID_NUMBER THEN
      RETURN NULL;
  END to_num;

  -- TRUE when the text is present and is a valid number
  FUNCTION is_num (p_text IN VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN p_text IS NOT NULL AND to_num(p_text) IS NOT NULL;
  END is_num;

  -- Cleaning decisions: 0 or N/A means "not reported", stored as NULL
  FUNCTION zero_to_null (p_value IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN p_value = 0 THEN NULL ELSE p_value END;
  END zero_to_null;

  FUNCTION unit_or_null (p_code IN VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN p_code IS NULL OR p_code = '-1' THEN NULL ELSE to_num(p_code) END;
  END unit_or_null;

  FUNCTION yes_no (p_flag IN VARCHAR2) RETURN CHAR IS
  BEGIN
    RETURN CASE WHEN LOWER(p_flag) = 'true' THEN 'Y' ELSE 'N' END;
  END yes_no;

  -- Checks one row. Returns NULL when it is valid, otherwise the reason it is rejected.
  FUNCTION check_row (p_year IN VARCHAR2, p_flow IN VARCHAR2, p_partner IN VARCHAR2,
                      p_product IN VARCHAR2, p_class IN VARCHAR2, p_value IN VARCHAR2,
                      p_weight IN VARCHAR2, p_qty IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF NOT is_num(p_year) OR to_num(p_year) NOT BETWEEN c_first_year AND c_last_year THEN
      RETURN 'Year missing, not a number or outside ' || c_first_year || '-' || c_last_year;
    ELSIF p_flow IS NULL OR p_flow NOT IN ('X', 'M', 'RX') THEN
      RETURN 'Flow must be X, M or RX';
    ELSIF NOT is_num(p_partner) THEN
      RETURN 'Partner code missing or not a number';
    ELSIF p_product IS NULL OR NOT REGEXP_LIKE(p_product, '^[0-9]{4}$') THEN
      RETURN 'Product code must be exactly 4 digits';
    ELSIF p_class IS NULL OR p_class NOT IN ('H4', 'H5', 'H6') THEN
      RETURN 'HS version must be H4, H5 or H6';
    ELSIF NOT is_num(p_value) THEN
      RETURN 'Trade value missing or not a number';
    ELSIF to_num(p_value) < 0 THEN
      RETURN 'Trade value is negative';
    ELSIF p_weight IS NOT NULL AND NOT is_num(p_weight) THEN
      RETURN 'Net weight is not a number';
    ELSIF p_qty IS NOT NULL AND NOT is_num(p_qty) THEN
      RETURN 'Quantity is not a number';
    END IF;
    RETURN NULL;
  END check_row;

  ----------------------------------------------------------------------------
  -- Step A: fill the lookup tables from the staging data (only well-formed values)
  ----------------------------------------------------------------------------
  PROCEDURE load_lookups IS
  BEGIN
    INSERT INTO periods (period_year, ref_period_id, is_actual)
    SELECT DISTINCT TO_NUMBER(ref_year), TO_NUMBER(ref_period_id), 'Y'
    FROM   stg_comtrade_ext
    WHERE  REGEXP_LIKE(ref_year, '^[0-9]{4}$')
    AND    REGEXP_LIKE(ref_period_id, '^[0-9]{8}$');

    INSERT INTO flow_types (flow_code, flow_name)
    SELECT DISTINCT flow_code, flow_desc
    FROM   stg_comtrade_ext
    WHERE  flow_code IN ('X', 'M', 'RX');

    INSERT INTO classifications (classification_code, system_name)
    SELECT DISTINCT classification_code, classification_search_code
    FROM   stg_comtrade_ext
    WHERE  classification_code IN ('H4', 'H5', 'H6');

    INSERT INTO products (hs_code, hs_level)
    SELECT DISTINCT cmd_code, TO_NUMBER(aggr_level)
    FROM   stg_comtrade_ext
    WHERE  REGEXP_LIKE(cmd_code, '^[0-9]{4}$')
    AND    REGEXP_LIKE(aggr_level, '^[0-9]$');

    INSERT INTO product_descriptions (hs_code, classification_code, description)
    SELECT DISTINCT cmd_code, classification_code, cmd_desc
    FROM   stg_comtrade_ext
    WHERE  REGEXP_LIKE(cmd_code, '^[0-9]{4}$')
    AND    classification_code IN ('H4', 'H5', 'H6')
    AND    cmd_desc IS NOT NULL;

    -- Units come from two CSV columns; code -1 ("N/A") is not a unit
    INSERT INTO quantity_units (unit_code, unit_abbr)
    SELECT TO_NUMBER(code), abbr
    FROM  (SELECT qty_unit_code AS code, qty_unit_abbr AS abbr FROM stg_comtrade_ext
           UNION
           SELECT alt_qty_unit_code, alt_qty_unit_abbr FROM stg_comtrade_ext)
    WHERE  REGEXP_LIKE(code, '^[0-9]+$');

    -- Partners only; the World (0) is not a partner (rule 2). Continent is set later.
    INSERT INTO countries (country_code, iso3, country_name)
    SELECT DISTINCT TO_NUMBER(partner_code), partner_iso, partner_desc
    FROM   stg_comtrade_ext
    WHERE  REGEXP_LIKE(partner_code, '^[0-9]+$')
    AND    partner_code <> '0'
    AND    partner_iso IS NOT NULL;
  END load_lookups;

  ----------------------------------------------------------------------------
  -- Step B: partner rows -> TRADE_RECORDS, bad rows -> REJECTED_ROWS
  -- Uses BULK COLLECT (fetch 5,000 rows at a time) and FORALL (insert them in one go)
  ----------------------------------------------------------------------------
  PROCEDURE load_trade_rows (p_batch_id IN NUMBER,
                             p_read     IN OUT NUMBER,
                             p_loaded   IN OUT NUMBER,
                             p_rejected IN OUT NUMBER) IS
    l_rows     t_partner_tab;
    l_good     t_trade_tab;
    l_src      DBMS_SQL.NUMBER_TABLE;   -- l_src(i) = which staging row l_good(i) came from
    l_bad      t_reject_tab;
    l_reason   VARCHAR2(400);
    l_err_idx  PLS_INTEGER;
    e_bulk_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_bulk_errors, -24381);
  BEGIN
    OPEN c_partner_rows;
    LOOP
      FETCH c_partner_rows BULK COLLECT INTO l_rows LIMIT c_batch_size;
      EXIT WHEN l_rows.COUNT = 0;

      l_good.DELETE; l_src.DELETE; l_bad.DELETE;
      p_read := p_read + l_rows.COUNT;

      FOR j IN 1 .. l_rows.COUNT LOOP
        l_reason := check_row(l_rows(j).ref_year, l_rows(j).flow_code, l_rows(j).partner_code,
                              l_rows(j).cmd_code, l_rows(j).classification_code,
                              l_rows(j).primary_value, l_rows(j).net_wgt, l_rows(j).qty);
        IF l_reason IS NULL THEN
          DECLARE
            i PLS_INTEGER := l_good.COUNT + 1;
          BEGIN
            l_src(i)                       := j;
            l_good(i).period_year          := to_num(l_rows(j).ref_year);
            l_good(i).flow_code            := l_rows(j).flow_code;
            l_good(i).partner_code         := to_num(l_rows(j).partner_code);
            l_good(i).hs_code              := l_rows(j).cmd_code;
            l_good(i).classification_code  := l_rows(j).classification_code;
            l_good(i).qty_unit_code        := unit_or_null(l_rows(j).qty_unit_code);
            l_good(i).quantity             := CASE WHEN l_good(i).qty_unit_code IS NULL
                                                   THEN NULL ELSE to_num(l_rows(j).qty) END;
            l_good(i).qty_estimated        := yes_no(l_rows(j).is_qty_estimated);
            l_good(i).alt_qty_unit_code    := unit_or_null(l_rows(j).alt_qty_unit_code);
            l_good(i).alt_quantity         := CASE WHEN l_good(i).alt_qty_unit_code IS NULL
                                                   THEN NULL ELSE to_num(l_rows(j).alt_qty) END;
            l_good(i).net_weight_kg        := zero_to_null(to_num(l_rows(j).net_wgt));
            l_good(i).weight_estimated     := yes_no(l_rows(j).is_net_wgt_estimated);
            l_good(i).cif_value_usd        := zero_to_null(to_num(l_rows(j).cif_value));
            l_good(i).fob_value_usd        := zero_to_null(to_num(l_rows(j).fob_value));
            l_good(i).trade_value_usd      := to_num(l_rows(j).primary_value);
          END;
        ELSE
          l_bad(l_bad.COUNT + 1).reason := l_reason;
          l_bad(l_bad.COUNT).raw_year    := SUBSTR(l_rows(j).ref_year, 1, 20);
          l_bad(l_bad.COUNT).raw_flow    := SUBSTR(l_rows(j).flow_code, 1, 20);
          l_bad(l_bad.COUNT).raw_partner := SUBSTR(l_rows(j).partner_code || ' ' || l_rows(j).partner_desc, 1, 100);
          l_bad(l_bad.COUNT).raw_product := SUBSTR(l_rows(j).cmd_code, 1, 20);
          l_bad(l_bad.COUNT).raw_value   := SUBSTR(l_rows(j).primary_value, 1, 50);
        END IF;
      END LOOP;

      -- Insert all good rows at once. SAVE EXCEPTIONS keeps going if a row breaks a
      -- constraint (e.g. unknown partner); those rows are moved to the rejected list.
      IF l_good.COUNT > 0 THEN
        BEGIN
          FORALL i IN 1 .. l_good.COUNT SAVE EXCEPTIONS
            INSERT INTO trade_records
              (period_year, flow_code, partner_code, hs_code, classification_code,
               qty_unit_code, quantity, qty_estimated, alt_qty_unit_code, alt_quantity,
               net_weight_kg, weight_estimated, cif_value_usd, fob_value_usd, trade_value_usd)
            VALUES
              (l_good(i).period_year, l_good(i).flow_code, l_good(i).partner_code,
               l_good(i).hs_code, l_good(i).classification_code, l_good(i).qty_unit_code,
               l_good(i).quantity, l_good(i).qty_estimated, l_good(i).alt_qty_unit_code,
               l_good(i).alt_quantity, l_good(i).net_weight_kg, l_good(i).weight_estimated,
               l_good(i).cif_value_usd, l_good(i).fob_value_usd, l_good(i).trade_value_usd);
          p_loaded := p_loaded + l_good.COUNT;
        EXCEPTION
          WHEN e_bulk_errors THEN
            p_loaded := p_loaded + l_good.COUNT - SQL%BULK_EXCEPTIONS.COUNT;
            FOR k IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
              l_err_idx := l_src(SQL%BULK_EXCEPTIONS(k).ERROR_INDEX);
              l_bad(l_bad.COUNT + 1).reason := SUBSTR('Database refused the row: ' ||
                                                SQLERRM(-SQL%BULK_EXCEPTIONS(k).ERROR_CODE), 1, 400);
              l_bad(l_bad.COUNT).raw_year    := SUBSTR(l_rows(l_err_idx).ref_year, 1, 20);
              l_bad(l_bad.COUNT).raw_flow    := SUBSTR(l_rows(l_err_idx).flow_code, 1, 20);
              l_bad(l_bad.COUNT).raw_partner := SUBSTR(l_rows(l_err_idx).partner_code || ' ' ||
                                                       l_rows(l_err_idx).partner_desc, 1, 100);
              l_bad(l_bad.COUNT).raw_product := SUBSTR(l_rows(l_err_idx).cmd_code, 1, 20);
              l_bad(l_bad.COUNT).raw_value   := SUBSTR(l_rows(l_err_idx).primary_value, 1, 50);
            END LOOP;
        END;
      END IF;

      -- Keep every bad row with its reason (bad rows must not be lost)
      IF l_bad.COUNT > 0 THEN
        FORALL i IN 1 .. l_bad.COUNT
          INSERT INTO rejected_rows
            (batch_id, raw_year, raw_flow, raw_partner, raw_product, raw_value, reason)
          VALUES
            (p_batch_id, l_bad(i).raw_year, l_bad(i).raw_flow, l_bad(i).raw_partner,
             l_bad(i).raw_product, l_bad(i).raw_value, l_bad(i).reason);
        p_rejected := p_rejected + l_bad.COUNT;
      END IF;
    END LOOP;
    CLOSE c_partner_rows;
  EXCEPTION
    WHEN OTHERS THEN
      IF c_partner_rows%ISOPEN THEN CLOSE c_partner_rows; END IF;
      RAISE;
  END load_trade_rows;

  ----------------------------------------------------------------------------
  -- Step C: World rows -> WORLD_TOTALS (same checks, BULK COLLECT + FORALL)
  ----------------------------------------------------------------------------
  PROCEDURE load_world_rows (p_batch_id IN NUMBER,
                             p_read     IN OUT NUMBER,
                             p_loaded   IN OUT NUMBER,
                             p_rejected IN OUT NUMBER) IS
    l_rows    t_world_tab;
    l_good    t_world_out_tab;
    l_bad     t_reject_tab;
    l_reason  VARCHAR2(400);
  BEGIN
    OPEN c_world_rows;
    LOOP
      FETCH c_world_rows BULK COLLECT INTO l_rows LIMIT c_batch_size;
      EXIT WHEN l_rows.COUNT = 0;

      l_good.DELETE; l_bad.DELETE;
      p_read := p_read + l_rows.COUNT;

      FOR j IN 1 .. l_rows.COUNT LOOP
        l_reason := check_row(l_rows(j).ref_year, l_rows(j).flow_code, '0', l_rows(j).cmd_code,
                              'H4', l_rows(j).primary_value, l_rows(j).net_wgt, NULL);
        IF l_reason IS NULL THEN
          l_good(l_good.COUNT + 1).period_year := to_num(l_rows(j).ref_year);
          l_good(l_good.COUNT).flow_code       := l_rows(j).flow_code;
          l_good(l_good.COUNT).hs_code         := l_rows(j).cmd_code;
          l_good(l_good.COUNT).trade_value_usd := to_num(l_rows(j).primary_value);
          l_good(l_good.COUNT).net_weight_kg   := zero_to_null(to_num(l_rows(j).net_wgt));
        ELSE
          l_bad(l_bad.COUNT + 1).reason  := 'World total: ' || l_reason;
          l_bad(l_bad.COUNT).raw_year    := SUBSTR(l_rows(j).ref_year, 1, 20);
          l_bad(l_bad.COUNT).raw_flow    := SUBSTR(l_rows(j).flow_code, 1, 20);
          l_bad(l_bad.COUNT).raw_partner := '0 World';
          l_bad(l_bad.COUNT).raw_product := SUBSTR(l_rows(j).cmd_code, 1, 20);
          l_bad(l_bad.COUNT).raw_value   := SUBSTR(l_rows(j).primary_value, 1, 50);
        END IF;
      END LOOP;

      IF l_good.COUNT > 0 THEN
        FORALL i IN 1 .. l_good.COUNT
          INSERT INTO world_totals (period_year, flow_code, hs_code, trade_value_usd, net_weight_kg)
          VALUES (l_good(i).period_year, l_good(i).flow_code, l_good(i).hs_code,
                  l_good(i).trade_value_usd, l_good(i).net_weight_kg);
        p_loaded := p_loaded + l_good.COUNT;
      END IF;

      IF l_bad.COUNT > 0 THEN
        FORALL i IN 1 .. l_bad.COUNT
          INSERT INTO rejected_rows
            (batch_id, raw_year, raw_flow, raw_partner, raw_product, raw_value, reason)
          VALUES
            (p_batch_id, l_bad(i).raw_year, l_bad(i).raw_flow, l_bad(i).raw_partner,
             l_bad(i).raw_product, l_bad(i).raw_value, l_bad(i).reason);
        p_rejected := p_rejected + l_bad.COUNT;
      END IF;
    END LOOP;
    CLOSE c_world_rows;
  EXCEPTION
    WHEN OTHERS THEN
      IF c_world_rows%ISOPEN THEN CLOSE c_world_rows; END IF;
      RAISE;
  END load_world_rows;

  ----------------------------------------------------------------------------
  -- Step D: rule 2, count year/flow totals that differ from the World total by more than 1 US$
  ----------------------------------------------------------------------------
  FUNCTION count_total_mismatches RETURN NUMBER IS
    l_count NUMBER;
  BEGIN
    SELECT COUNT(*)
    INTO   l_count
    FROM  (SELECT period_year, flow_code, SUM(trade_value_usd) AS world_total
           FROM   world_totals GROUP BY period_year, flow_code) w
    FULL OUTER JOIN
          (SELECT period_year, flow_code, SUM(trade_value_usd) AS partner_total
           FROM   trade_records GROUP BY period_year, flow_code) p
      ON  p.period_year = w.period_year AND p.flow_code = w.flow_code
    WHERE ABS(NVL(w.world_total, 0) - NVL(p.partner_total, 0)) > c_tolerance;
    RETURN l_count;
  END count_total_mismatches;

  ----------------------------------------------------------------------------
  -- The main procedure
  ----------------------------------------------------------------------------
  PROCEDURE run_full_load (p_username IN app_users.username%TYPE) IS
    l_user_id     app_users.user_id%TYPE;
    l_batch_id    load_batches.batch_id%TYPE;
    l_existing    NUMBER;
    l_read        NUMBER := 0;
    l_loaded      NUMBER := 0;
    l_rejected    NUMBER := 0;
    l_mismatches  NUMBER := 0;
  BEGIN
    -- Rules 5 and 6: only an active database manager may load data
    l_user_id := access_pkg.require_role(p_username, 'DATABASE_MANAGER');

    -- The data is loaded once only
    SELECT COUNT(*) INTO l_existing FROM trade_records;
    IF l_existing > 0 THEN
      RAISE_APPLICATION_ERROR(-20010,
        'The data is already loaded (' || l_existing || ' trade rows). It can only be loaded once.');
    END IF;

    -- Open the load report first and save it, so it survives even if the load fails
    INSERT INTO load_batches (source_file, loaded_by)
    VALUES ('comtrade_2014_2016.csv, comtrade_2017_2019.csv, comtrade_2020_2022.csv, comtrade_2023_2025.csv',
            l_user_id)
    RETURNING batch_id INTO l_batch_id;
    COMMIT;

    load_lookups;
    load_trade_rows(l_batch_id, l_read, l_loaded, l_rejected);
    load_world_rows(l_batch_id, l_read, l_loaded, l_rejected);
    l_mismatches := count_total_mismatches;

    UPDATE load_batches
    SET    finished_at       = SYSDATE,
           rows_read         = l_read,
           rows_loaded       = l_loaded,
           rows_rejected     = l_rejected,
           totals_mismatches = l_mismatches,
           status            = 'COMPLETED'
    WHERE  batch_id = l_batch_id;

    -- History: who loaded the data, and what came of it
    INSERT INTO change_history (user_id, table_name, action, record_key, new_value)
    VALUES (l_user_id, 'LOAD_BATCHES', 'INSERT', 'batch_id=' || l_batch_id,
            'Read ' || l_read || ', loaded ' || l_loaded || ', rejected ' || l_rejected ||
            ', rule 2 mismatches ' || l_mismatches);

    COMMIT;
    print_load_report(l_batch_id);

  EXCEPTION
    WHEN access_pkg.e_unknown_user OR access_pkg.e_inactive_user
      OR access_pkg.e_not_allowed OR e_already_loaded THEN
      RAISE;   -- nothing was changed; pass the clear message on
    WHEN OTHERS THEN
      ROLLBACK;   -- undo every partly loaded row
      IF l_batch_id IS NOT NULL THEN
        UPDATE load_batches
        SET    status = 'FAILED', finished_at = SYSDATE
        WHERE  batch_id = l_batch_id;
        COMMIT;
      END IF;
      RAISE;
  END run_full_load;

  ----------------------------------------------------------------------------
  -- Load report
  ----------------------------------------------------------------------------
  PROCEDURE print_load_report (p_batch_id IN load_batches.batch_id%TYPE) IS
    l_batch load_batches%ROWTYPE;
    l_user  app_users.username%TYPE;
  BEGIN
    SELECT * INTO l_batch FROM load_batches WHERE batch_id = p_batch_id;
    SELECT username INTO l_user FROM app_users WHERE user_id = l_batch.loaded_by;

    DBMS_OUTPUT.PUT_LINE('================ LOAD REPORT, batch ' || p_batch_id || ' ================');
    DBMS_OUTPUT.PUT_LINE('Loaded by     : ' || l_user);
    DBMS_OUTPUT.PUT_LINE('Started       : ' || TO_CHAR(l_batch.started_at,  'DD-MON-YYYY HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Finished      : ' || TO_CHAR(l_batch.finished_at, 'DD-MON-YYYY HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Status        : ' || l_batch.status);
    DBMS_OUTPUT.PUT_LINE('Rows read     : ' || l_batch.rows_read);
    DBMS_OUTPUT.PUT_LINE('Rows loaded   : ' || l_batch.rows_loaded);
    DBMS_OUTPUT.PUT_LINE('Rows rejected : ' || l_batch.rows_rejected);

    DBMS_OUTPUT.PUT_LINE('--- Rejected rows by reason ---');
    IF l_batch.rows_rejected = 0 THEN
      DBMS_OUTPUT.PUT_LINE('None.');
    END IF;
    FOR r IN (SELECT reason, COUNT(*) AS n FROM rejected_rows
              WHERE batch_id = p_batch_id GROUP BY reason ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.n, 8) || r.reason);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- Rule 2: partner rows vs World total (tolerance ' || c_tolerance || ' US$) ---');
    DBMS_OUTPUT.PUT_LINE('Mismatches    : ' || l_batch.totals_mismatches);
    FOR t IN (SELECT NVL(w.period_year, p.period_year) AS yr,
                     NVL(w.flow_code, p.flow_code)     AS flow,
                     ROUND(NVL(p.partner_total, 0) - NVL(w.world_total, 0), 2) AS diff
              FROM  (SELECT period_year, flow_code, SUM(trade_value_usd) AS world_total
                     FROM world_totals GROUP BY period_year, flow_code) w
              FULL OUTER JOIN
                    (SELECT period_year, flow_code, SUM(trade_value_usd) AS partner_total
                     FROM trade_records GROUP BY period_year, flow_code) p
                ON p.period_year = w.period_year AND p.flow_code = w.flow_code
              ORDER BY 1, 2) LOOP
      DBMS_OUTPUT.PUT_LINE(t.yr || '  ' || RPAD(t.flow, 3) || 'difference ' ||
                           TO_CHAR(t.diff, 'FM999999999990.00') || ' US$  ' ||
                           CASE WHEN ABS(t.diff) > c_tolerance THEN 'MISMATCH' ELSE 'ok' END);
    END LOOP;
  END print_load_report;

END load_pkg;
/

SHOW ERRORS PACKAGE access_pkg
SHOW ERRORS PACKAGE BODY access_pkg
SHOW ERRORS PACKAGE load_pkg
SHOW ERRORS PACKAGE BODY load_pkg
