-- Creates run_load, which checks every staging row and sends it to production_records, other_measures or rejected_records, logging the run in load_runs.

CREATE OR REPLACE PROCEDURE run_load (p_user_id IN NUMBER) IS

  e_no_permission EXCEPTION;
  e_staging_empty EXCEPTION;
  e_counts_wrong  EXCEPTION;
  e_bulk_errors   EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_bulk_errors, -24381);

  c_batch_size CONSTANT PLS_INTEGER := 1000;

  CURSOR c_staging IS
    SELECT s.area_code, s.area_name, s.item_code, s.item_name, s.element_code, s.element_name,
           s.year_text, s.unit, s.value_text, s.flag,
           i.item_id, i.item_type,
           e.element_id, e.unit AS expected_unit, e.target_column, e.to_standard_factor,
           TO_NUMBER(TRIM(s.value_text) DEFAULT NULL ON CONVERSION ERROR,
                     '999999999999999D9999999999', 'NLS_NUMERIC_CHARACTERS=''.,''') AS num_value,
           TO_NUMBER(TRIM(s.year_text) DEFAULT NULL ON CONVERSION ERROR, '9999') AS num_year,
           TO_NUMBER(MAX(CASE WHEN s.element_code = '5312' THEN TRIM(s.value_text) END)
                       OVER (PARTITION BY s.item_code, s.year_text)
                     DEFAULT NULL ON CONVERSION ERROR,
                     '999999999999999D9999999999', 'NLS_NUMERIC_CHARACTERS=''.,''') AS area_value,
           ROW_NUMBER() OVER (PARTITION BY s.item_code, s.element_code, s.year_text
                              ORDER BY CASE s.flag WHEN 'A' THEN 1 WHEN 'X' THEN 2 WHEN 'I' THEN 3
                                                   WHEN 'E' THEN 4 ELSE 5 END,
                                       s.stg_id) AS copy_no
    FROM   stg_fao_raw s
    LEFT JOIN items    i ON i.item_code    = s.item_code
    LEFT JOIN elements e ON e.element_code = s.element_code
    ORDER BY s.stg_id;

  TYPE t_staging_tab IS TABLE OF c_staging%ROWTYPE;

  TYPE t_good IS RECORD (
    item_id    NUMBER,
    element_id NUMBER,
    year       NUMBER,
    value      NUMBER,
    flag       CHAR(1),
    target     VARCHAR2(20),
    raw_pos    PLS_INTEGER
  );
  TYPE t_good_tab IS TABLE OF t_good;

  TYPE t_reject IS RECORD (
    reason_code      VARCHAR2(30),
    reason_text      VARCHAR2(400),
    raw_item_code    VARCHAR2(50),
    raw_item         VARCHAR2(200),
    raw_element_code VARCHAR2(50),
    raw_element      VARCHAR2(100),
    raw_year         VARCHAR2(20),
    raw_unit         VARCHAR2(30),
    raw_value        VARCHAR2(50),
    raw_flag         VARCHAR2(10)
  );
  TYPE t_reject_tab IS TABLE OF t_reject;

  l_rows     t_staging_tab;
  l_records  t_good_tab   := t_good_tab();
  l_measures t_good_tab   := t_good_tab();
  l_rejects  t_reject_tab := t_reject_tab();

  v_allowed  PLS_INTEGER;
  v_run_id   load_runs.run_id%TYPE;
  v_started  load_runs.started_at%TYPE;
  v_finished load_runs.finished_at%TYPE;
  v_read     PLS_INTEGER := 0;
  v_loaded   PLS_INTEGER := 0;
  v_rejected PLS_INTEGER := 0;
  v_reason   VARCHAR2(30);
  v_text     VARCHAR2(400);
  v_existing PLS_INTEGER;

  PROCEDURE add_reject (p_pos IN PLS_INTEGER, p_code IN VARCHAR2, p_text IN VARCHAR2) IS
  BEGIN
    l_rejects.EXTEND;
    l_rejects(l_rejects.LAST).reason_code      := p_code;
    l_rejects(l_rejects.LAST).reason_text      := SUBSTR(p_text, 1, 400);
    l_rejects(l_rejects.LAST).raw_item_code    := SUBSTR(l_rows(p_pos).item_code, 1, 50);
    l_rejects(l_rejects.LAST).raw_item         := SUBSTR(l_rows(p_pos).item_name, 1, 200);
    l_rejects(l_rejects.LAST).raw_element_code := SUBSTR(l_rows(p_pos).element_code, 1, 50);
    l_rejects(l_rejects.LAST).raw_element      := SUBSTR(l_rows(p_pos).element_name, 1, 100);
    l_rejects(l_rejects.LAST).raw_year         := SUBSTR(l_rows(p_pos).year_text, 1, 20);
    l_rejects(l_rejects.LAST).raw_unit         := SUBSTR(l_rows(p_pos).unit, 1, 30);
    l_rejects(l_rejects.LAST).raw_value        := SUBSTR(l_rows(p_pos).value_text, 1, 50);
    l_rejects(l_rejects.LAST).raw_flag         := SUBSTR(l_rows(p_pos).flag, 1, 10);
  END add_reject;

  PROCEDURE add_good (p_list IN OUT NOCOPY t_good_tab, p_pos IN PLS_INTEGER) IS
  BEGIN
    p_list.EXTEND;
    p_list(p_list.LAST).item_id    := l_rows(p_pos).item_id;
    p_list(p_list.LAST).element_id := l_rows(p_pos).element_id;
    p_list(p_list.LAST).year       := l_rows(p_pos).num_year;
    p_list(p_list.LAST).value      := l_rows(p_pos).num_value * l_rows(p_pos).to_standard_factor;
    p_list(p_list.LAST).flag       := l_rows(p_pos).flag;
    p_list(p_list.LAST).target     := l_rows(p_pos).target_column;
    p_list(p_list.LAST).raw_pos    := p_pos;
  END add_good;

  PROCEDURE save_bulk_errors (p_list IN t_good_tab) IS
    v_index PLS_INTEGER;
  BEGIN
    FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
      v_index := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
      add_reject(p_list(v_index).raw_pos, 'BAD_FORMAT',
                 'Refused by a table rule: ' || SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE));
      v_loaded := v_loaded - 1;
    END LOOP;
  END save_bulk_errors;

  FUNCTION already_loaded (p_pos IN PLS_INTEGER) RETURN BOOLEAN IS
  BEGIN
    IF l_rows(p_pos).target_column = 'OTHER' THEN
      SELECT COUNT(*) INTO v_existing
      FROM   other_measures
      WHERE  item_id = l_rows(p_pos).item_id
      AND    element_id = l_rows(p_pos).element_id
      AND    year = l_rows(p_pos).num_year;
    ELSE
      SELECT COUNT(*) INTO v_existing
      FROM   production_records
      WHERE  item_id = l_rows(p_pos).item_id
      AND    year = l_rows(p_pos).num_year
      AND    CASE l_rows(p_pos).target_column
               WHEN 'AREA'       THEN area_harvested
               WHEN 'PRODUCTION' THEN production
               WHEN 'STOCKS'     THEN stocks
             END IS NOT NULL;
    END IF;
    RETURN v_existing > 0;
  END already_loaded;

  PROCEDURE mark_failed IS
  BEGIN
    IF c_staging%ISOPEN THEN
      CLOSE c_staging;
    END IF;
    ROLLBACK;
    IF v_run_id IS NOT NULL THEN
      UPDATE load_runs
      SET    finished_at = SYSTIMESTAMP, status = 'FAILED'
      WHERE  run_id = v_run_id;
      COMMIT;
    END IF;
  END mark_failed;

BEGIN
  SELECT COUNT(*) INTO v_allowed
  FROM   users u
  JOIN   role_permissions rp ON rp.role_id = u.role_id
  WHERE  u.user_id = p_user_id
  AND    u.status = 'ACTIVE'
  AND    rp.action = 'RUN_LOAD';

  IF v_allowed = 0 THEN
    RAISE e_no_permission;
  END IF;

  SELECT COUNT(*) INTO v_read FROM stg_fao_raw;
  IF v_read = 0 THEN
    RAISE e_staging_empty;
  END IF;

  INSERT INTO load_runs (run_by, rows_read) VALUES (p_user_id, v_read)
  RETURNING run_id INTO v_run_id;
  COMMIT;

  OPEN c_staging;
  LOOP
    FETCH c_staging BULK COLLECT INTO l_rows LIMIT c_batch_size;
    EXIT WHEN l_rows.COUNT = 0;

    l_records.DELETE;
    l_measures.DELETE;
    l_rejects.DELETE;

    FOR i IN 1 .. l_rows.COUNT LOOP
      v_reason := NULL;

      IF NVL(l_rows(i).area_code, '-') <> '646' OR NVL(l_rows(i).area_name, '-') <> 'Rwanda' THEN
        v_reason := 'NOT_RWANDA';
        v_text   := 'Row is not for Rwanda (area ' || l_rows(i).area_name || ')';
      ELSIF l_rows(i).item_code IS NULL OR l_rows(i).element_code IS NULL OR l_rows(i).year_text IS NULL
            OR l_rows(i).item_id IS NULL THEN
        v_reason := 'MISSING_KEY';
        v_text   := 'Item, measure or year is missing';
      ELSIF l_rows(i).value_text IS NULL THEN
        v_reason := 'MISSING_VALUE';
        v_text   := 'No value given (flag ' || l_rows(i).flag || ')';
      ELSIF l_rows(i).num_value IS NULL OR l_rows(i).num_year IS NULL
            OR l_rows(i).num_year NOT BETWEEN 1961 AND 2100 THEN
        v_reason := 'BAD_FORMAT';
        v_text   := 'Value or year is not a valid number';
      ELSIF NVL(l_rows(i).flag, '-') NOT IN ('A', 'E', 'I', 'X') THEN
        v_reason := 'BAD_FORMAT';
        v_text   := 'Unknown quality flag ' || l_rows(i).flag;
      ELSIF l_rows(i).num_value < 0 THEN
        v_reason := 'NEGATIVE_VALUE';
        v_text   := 'Value cannot be negative (rule 1)';
      ELSIF l_rows(i).copy_no > 1 OR already_loaded(i) THEN
        v_reason := 'DUPLICATE_ROW';
        v_text   := 'This item, measure and year is already loaded';
      ELSIF l_rows(i).unit <> l_rows(i).expected_unit THEN
        v_reason := 'UNIT_MISMATCH';
        v_text   := 'Unit ' || l_rows(i).unit || ' does not match ' || l_rows(i).expected_unit;
      ELSIF l_rows(i).element_id IS NULL THEN
        v_reason := 'ELEMENT_NOT_USED';
        v_text   := 'Measure ' || l_rows(i).element_code || ' is not used by Almanac';
      ELSIF l_rows(i).target_column = 'PRODUCTION' AND l_rows(i).item_type = 'CROP'
            AND l_rows(i).area_value IS NULL THEN
        v_reason := 'NO_AREA';
        v_text   := 'Crop production has no harvested area for this year (rule 1)';
      ELSIF l_rows(i).target_column = 'PRODUCTION' AND l_rows(i).item_type = 'CROP'
            AND l_rows(i).area_value = 0 AND l_rows(i).num_value > 0 THEN
        v_reason := 'ZERO_AREA';
        v_text   := 'Crop production is above 0 but harvested area is 0 (rule 1)';
      END IF;

      IF v_reason IS NOT NULL THEN
        add_reject(i, v_reason, v_text);
      ELSIF l_rows(i).target_column = 'OTHER' THEN
        add_good(l_measures, i);
        v_loaded := v_loaded + 1;
      ELSE
        add_good(l_records, i);
        v_loaded := v_loaded + 1;
      END IF;
    END LOOP;

    BEGIN
      FORALL i IN 1 .. l_records.COUNT SAVE EXCEPTIONS
        MERGE INTO production_records p
        USING (SELECT l_records(i).item_id AS item_id, l_records(i).year AS year FROM dual) s
        ON (p.item_id = s.item_id AND p.year = s.year)
        WHEN MATCHED THEN UPDATE SET
          p.area_harvested  = CASE WHEN l_records(i).target = 'AREA'       THEN l_records(i).value ELSE p.area_harvested  END,
          p.area_flag       = CASE WHEN l_records(i).target = 'AREA'       THEN l_records(i).flag  ELSE p.area_flag       END,
          p.production      = CASE WHEN l_records(i).target = 'PRODUCTION' THEN l_records(i).value ELSE p.production      END,
          p.production_flag = CASE WHEN l_records(i).target = 'PRODUCTION' THEN l_records(i).flag  ELSE p.production_flag END,
          p.stocks          = CASE WHEN l_records(i).target = 'STOCKS'     THEN l_records(i).value ELSE p.stocks          END,
          p.stocks_flag     = CASE WHEN l_records(i).target = 'STOCKS'     THEN l_records(i).flag  ELSE p.stocks_flag     END
        WHEN NOT MATCHED THEN INSERT
          (item_id, year, area_harvested, area_flag, production, production_flag, stocks, stocks_flag, run_id, created_by)
        VALUES
          (l_records(i).item_id, l_records(i).year,
           CASE WHEN l_records(i).target = 'AREA'       THEN l_records(i).value END,
           CASE WHEN l_records(i).target = 'AREA'       THEN l_records(i).flag  END,
           CASE WHEN l_records(i).target = 'PRODUCTION' THEN l_records(i).value END,
           CASE WHEN l_records(i).target = 'PRODUCTION' THEN l_records(i).flag  END,
           CASE WHEN l_records(i).target = 'STOCKS'     THEN l_records(i).value END,
           CASE WHEN l_records(i).target = 'STOCKS'     THEN l_records(i).flag  END,
           v_run_id, p_user_id);
    EXCEPTION
      WHEN e_bulk_errors THEN
        save_bulk_errors(l_records);
    END;

    BEGIN
      FORALL i IN 1 .. l_measures.COUNT SAVE EXCEPTIONS
        INSERT INTO other_measures (item_id, element_id, year, measure_value, flag, run_id)
        VALUES (l_measures(i).item_id, l_measures(i).element_id, l_measures(i).year,
                l_measures(i).value, l_measures(i).flag, v_run_id);
    EXCEPTION
      WHEN e_bulk_errors THEN
        save_bulk_errors(l_measures);
    END;

    FORALL i IN 1 .. l_rejects.COUNT
      INSERT INTO rejected_records (run_id, reason_code, reason_text, raw_item_code, raw_item,
                                    raw_element_code, raw_element, raw_year, raw_unit, raw_value, raw_flag)
      VALUES (v_run_id, l_rejects(i).reason_code, l_rejects(i).reason_text, l_rejects(i).raw_item_code,
              l_rejects(i).raw_item, l_rejects(i).raw_element_code, l_rejects(i).raw_element,
              l_rejects(i).raw_year, l_rejects(i).raw_unit, l_rejects(i).raw_value, l_rejects(i).raw_flag);

    v_rejected := v_rejected + l_rejects.COUNT;
  END LOOP;
  CLOSE c_staging;

  UPDATE production_records
  SET    yield = ROUND(production / area_harvested, 4)
  WHERE  run_id = v_run_id
  AND    area_harvested > 0
  AND    production IS NOT NULL;

  IF v_loaded + v_rejected <> v_read THEN
    RAISE e_counts_wrong;
  END IF;

  UPDATE load_runs
  SET    finished_at   = SYSTIMESTAMP,
         rows_loaded   = v_loaded,
         rows_rejected = v_rejected,
         status        = 'DONE'
  WHERE  run_id = v_run_id;
  COMMIT;

  SELECT started_at, finished_at INTO v_started, v_finished FROM load_runs WHERE run_id = v_run_id;

  DBMS_OUTPUT.PUT_LINE('Load report');
  DBMS_OUTPUT.PUT_LINE('Run number:    ' || v_run_id);
  DBMS_OUTPUT.PUT_LINE('Started at:    ' || TO_CHAR(v_started, 'YYYY-MM-DD HH24:MI:SS'));
  DBMS_OUTPUT.PUT_LINE('Rows read:     ' || v_read);
  DBMS_OUTPUT.PUT_LINE('Rows loaded:   ' || v_loaded);
  DBMS_OUTPUT.PUT_LINE('Rows rejected: ' || v_rejected);
  FOR r IN (SELECT reason_code, COUNT(*) AS rows_rejected
            FROM   rejected_records
            WHERE  run_id = v_run_id
            GROUP BY reason_code
            ORDER BY rows_rejected DESC) LOOP
    DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.reason_code, 18) || r.rows_rejected);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Time taken:    '
    || ROUND(EXTRACT(MINUTE FROM (v_finished - v_started)) * 60
             + EXTRACT(SECOND FROM (v_finished - v_started)), 2) || ' seconds');

EXCEPTION
  WHEN e_no_permission THEN
    RAISE_APPLICATION_ERROR(-20010, 'User ' || p_user_id || ' is not active or is not allowed to run the load');
  WHEN e_staging_empty THEN
    RAISE_APPLICATION_ERROR(-20011, 'The staging table is empty: run 02_staging.sql first');
  WHEN e_counts_wrong THEN
    mark_failed;
    RAISE_APPLICATION_ERROR(-20012, 'Loaded (' || v_loaded || ') + rejected (' || v_rejected
                                    || ') does not equal rows read (' || v_read || ')');
  WHEN OTHERS THEN
    mark_failed;
    RAISE;
END run_load;
/

SHOW ERRORS
