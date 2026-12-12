-- UNHCR staging -> production cleaning. Rule 8 + BULK COLLECT / FORALL (SAVE EXCEPTIONS).
CREATE OR REPLACE PACKAGE pkg_data_clean AS
  g_bulk_limit CONSTANT PLS_INTEGER := 5000;
  FUNCTION  register_batch(p_dataset IN VARCHAR2, p_source IN VARCHAR2, p_url IN VARCHAR2,
                           p_licence IN VARCHAR2, p_retrieved IN DATE, p_raw_file IN VARCHAR2) RETURN NUMBER;
  PROCEDURE run_cleaning(p_batch_id IN NUMBER);
  PROCEDURE print_report(p_batch_id IN NUMBER);
END pkg_data_clean;
/
CREATE OR REPLACE PACKAGE BODY pkg_data_clean AS

  TYPE t_num IS TABLE OF NUMBER       INDEX BY PLS_INTEGER;
  TYPE t_vc  IS TABLE OF VARCHAR2(400) INDEX BY PLS_INTEGER;
  TYPE t_stg IS TABLE OF stg_unhcr_population%ROWTYPE;
  TYPE t_cache IS TABLE OF NUMBER INDEX BY VARCHAR2(3);
  g_cache t_cache;

  FUNCTION register_batch(p_dataset IN VARCHAR2, p_source IN VARCHAR2, p_url IN VARCHAR2,
                          p_licence IN VARCHAR2, p_retrieved IN DATE, p_raw_file IN VARCHAR2) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    INSERT INTO data_batches (dataset_name, source_name, download_url, licence, retrieval_date, raw_file_name)
    VALUES (p_dataset, p_source, p_url, p_licence, p_retrieved, p_raw_file) RETURNING batch_id INTO l_id;
    RETURN l_id;
  END;

  FUNCTION get_country_id(p_iso IN VARCHAR2) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    IF g_cache.EXISTS(p_iso) THEN RETURN g_cache(p_iso); END IF;
    SELECT country_id INTO l_id FROM countries WHERE iso3_code = p_iso;
    g_cache(p_iso) := l_id;
    RETURN l_id;
  END;

  -- Validate one staging row; returns TRUE when valid, else sets reason code + detail.
  FUNCTION validate_row(r IN stg_unhcr_population%ROWTYPE, p_reason OUT VARCHAR2, p_detail OUT VARCHAR2) RETURN BOOLEAN IS
    l_vals  SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(r.refugees_raw, r.asylum_seekers_raw, r.returned_refugees_raw,
                 r.idps_raw, r.returned_idps_raw, r.stateless_raw, r.ooc_raw, r.oip_raw, r.hst_raw);
    l_any BOOLEAN := FALSE;
    l_year NUMBER;
  BEGIN
    IF r.year_raw IS NULL THEN p_reason := 'MISSING_YEAR'; p_detail := 'year is empty'; RETURN FALSE; END IF;
    IF NOT REGEXP_LIKE(r.year_raw, '^[0-9]{4}$') THEN
      p_reason := 'INVALID_YEAR_FORMAT'; p_detail := 'year=' || r.year_raw; RETURN FALSE;
    END IF;
    l_year := TO_NUMBER(r.year_raw);
    IF l_year < 1951 OR l_year > EXTRACT(YEAR FROM SYSDATE) THEN
      p_reason := 'IMPOSSIBLE_YEAR'; p_detail := 'year=' || l_year; RETURN FALSE;
    END IF;
    IF r.coa_iso_raw IS NULL THEN p_reason := 'MISSING_COUNTRY_ASYLUM'; p_detail := 'coa_iso empty'; RETURN FALSE; END IF;
    IF NOT REGEXP_LIKE(r.coa_iso_raw, '^[A-Z]{3}$') THEN
      p_reason := 'INVALID_COUNTRY_CODE'; p_detail := 'coa_iso=' || r.coa_iso_raw; RETURN FALSE;
    END IF;
    IF r.coo_iso_raw IS NULL THEN p_reason := 'MISSING_COUNTRY_ORIGIN'; p_detail := 'coo_iso empty'; RETURN FALSE; END IF;
    IF NOT REGEXP_LIKE(r.coo_iso_raw, '^[A-Z]{3}$') THEN
      p_reason := 'INVALID_COUNTRY_CODE'; p_detail := 'coo_iso=' || r.coo_iso_raw; RETURN FALSE;
    END IF;
    FOR i IN 1 .. l_vals.COUNT LOOP
      IF l_vals(i) IS NOT NULL AND l_vals(i) <> '-' THEN
        IF REGEXP_LIKE(l_vals(i), '^-[0-9]+$') THEN
          p_reason := 'NEGATIVE_POPULATION'; p_detail := 'value=' || l_vals(i); RETURN FALSE;
        ELSIF NOT REGEXP_LIKE(l_vals(i), '^[0-9]{1,14}$') THEN
          p_reason := 'NON_NUMERIC_VALUE'; p_detail := 'value=' || SUBSTR(l_vals(i), 1, 40); RETURN FALSE;
        END IF;
        l_any := TRUE;
      END IF;
    END LOOP;
    IF NOT l_any THEN p_reason := 'NO_POPULATION_FIGURES'; p_detail := 'all figures empty'; RETURN FALSE; END IF;
    RETURN TRUE;
  END;

  PROCEDURE run_cleaning(p_batch_id IN NUMBER) IS
    CURSOR c_stg IS
      SELECT * FROM stg_unhcr_population WHERE batch_id = p_batch_id AND load_status = 'NEW' ORDER BY stg_id;
    l_rows   t_stg;
    l_reason VARCHAR2(60); l_detail VARCHAR2(300);
    l_notes  VARCHAR2(1000);
    l_norm   PLS_INTEGER; l_dups PLS_INTEGER;
    -- production arrays (parallel collections -> FORALL)
    p_year t_num; p_coa t_vc; p_coo t_vc; p_type t_vc; p_val t_num; p_stg t_num; p_n PLS_INTEGER;
    p_coa_id t_num; p_coo_id t_num;
    -- country merge arrays
    k_iso t_vc; k_name t_vc; k_n PLS_INTEGER;
    -- reject arrays
    j_stg t_num; j_reason t_vc; j_detail t_vc; j_raw t_vc; j_n PLS_INTEGER;
    -- staging status arrays
    s_ok t_num; s_ok_n PLS_INTEGER; s_bad t_num; s_bad_n PLS_INTEGER;
    l_figs  SYS.ODCIVARCHAR2LIST;
    l_types SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST('REF','ASY','RET_REF','IDP','RET_IDP','STA','OOC','OIP','HST');
    l_bulk_errors PLS_INTEGER;
    e_bulk EXCEPTION; PRAGMA EXCEPTION_INIT(e_bulk, -24381);
    l_err_idx PLS_INTEGER;
    l_total_prod NUMBER;
  BEGIN
    pkg_security.begin_system_job('UNHCR_CLEANING');
    UPDATE data_batches SET started_on = SYSDATE,
           original_rows = (SELECT COUNT(*) FROM stg_unhcr_population WHERE batch_id = p_batch_id)
     WHERE batch_id = p_batch_id;

    -- 1. Normalise inconsistent formats (trim, upper-case ISO, strip thousands separators / blanks -> NULL)
    UPDATE stg_unhcr_population SET
        year_raw     = NULLIF(TRIM(year_raw), ''),
        coa_name_raw = NULLIF(TRIM(coa_name_raw), ''),
        coo_name_raw = NULLIF(TRIM(coo_name_raw), ''),
        coa_iso_raw  = NULLIF(UPPER(TRIM(coa_iso_raw)), ''),
        coo_iso_raw  = NULLIF(UPPER(TRIM(coo_iso_raw)), ''),
        refugees_raw          = NULLIF(REPLACE(REPLACE(TRIM(refugees_raw), ',', ''), ' ', ''), ''),
        asylum_seekers_raw    = NULLIF(REPLACE(REPLACE(TRIM(asylum_seekers_raw), ',', ''), ' ', ''), ''),
        returned_refugees_raw = NULLIF(REPLACE(REPLACE(TRIM(returned_refugees_raw), ',', ''), ' ', ''), ''),
        idps_raw              = NULLIF(REPLACE(REPLACE(TRIM(idps_raw), ',', ''), ' ', ''), ''),
        returned_idps_raw     = NULLIF(REPLACE(REPLACE(TRIM(returned_idps_raw), ',', ''), ' ', ''), ''),
        stateless_raw         = NULLIF(REPLACE(REPLACE(TRIM(stateless_raw), ',', ''), ' ', ''), ''),
        ooc_raw               = NULLIF(REPLACE(REPLACE(TRIM(ooc_raw), ',', ''), ' ', ''), ''),
        oip_raw               = NULLIF(REPLACE(REPLACE(TRIM(oip_raw), ',', ''), ' ', ''), ''),
        hst_raw               = NULLIF(REPLACE(REPLACE(TRIM(hst_raw), ',', ''), ' ', ''), '')
     WHERE batch_id = p_batch_id AND load_status = 'NEW';
    l_norm := SQL%ROWCOUNT;

    -- 2. Duplicate keys (year + country of asylum + country of origin): keep first, reject the rest
    INSERT INTO rejected_records (batch_id, source_table, source_row_id, raw_data, rejection_reason, rejection_detail)
    SELECT p_batch_id, 'STG_UNHCR_POPULATION', stg_id,
           SUBSTR(year_raw || '|' || coa_iso_raw || '|' || coo_iso_raw || '|' || refugees_raw || '|' || idps_raw, 1, 1000),
           'DUPLICATE_KEY', 'same year/coa/coo already present in this batch'
      FROM (SELECT stg_id, year_raw, coa_iso_raw, coo_iso_raw, refugees_raw, idps_raw,
                   ROW_NUMBER() OVER (PARTITION BY year_raw, coa_iso_raw, coo_iso_raw ORDER BY stg_id) rn
              FROM stg_unhcr_population
             WHERE batch_id = p_batch_id AND load_status = 'NEW'
               AND year_raw IS NOT NULL AND coa_iso_raw IS NOT NULL AND coo_iso_raw IS NOT NULL)
     WHERE rn > 1;
    l_dups := SQL%ROWCOUNT;
    UPDATE stg_unhcr_population SET load_status = 'REJECTED'
     WHERE stg_id IN (SELECT source_row_id FROM rejected_records
                       WHERE batch_id = p_batch_id AND rejection_reason = 'DUPLICATE_KEY')
       AND batch_id = p_batch_id;

    -- 3. Row validation with BULK COLLECT ... LIMIT, then FORALL loads
    OPEN c_stg;
    LOOP
      FETCH c_stg BULK COLLECT INTO l_rows LIMIT g_bulk_limit;
      EXIT WHEN l_rows.COUNT = 0;
      p_n := 0; k_n := 0; j_n := 0; s_ok_n := 0; s_bad_n := 0;
      p_year.DELETE; p_coa_id.DELETE; p_coo_id.DELETE; p_coa.DELETE; p_coo.DELETE; p_type.DELETE; p_val.DELETE; p_stg.DELETE;
      k_iso.DELETE; k_name.DELETE; j_stg.DELETE; j_reason.DELETE; j_detail.DELETE; j_raw.DELETE;
      s_ok.DELETE; s_bad.DELETE;

      FOR i IN 1 .. l_rows.COUNT LOOP
        IF validate_row(l_rows(i), l_reason, l_detail) THEN
          s_ok_n := s_ok_n + 1; s_ok(s_ok_n) := l_rows(i).stg_id;
          k_n := k_n + 1; k_iso(k_n) := l_rows(i).coa_iso_raw; k_name(k_n) := NVL(l_rows(i).coa_name_raw, l_rows(i).coa_iso_raw);
          k_n := k_n + 1; k_iso(k_n) := l_rows(i).coo_iso_raw; k_name(k_n) := NVL(l_rows(i).coo_name_raw, l_rows(i).coo_iso_raw);
          l_figs := SYS.ODCIVARCHAR2LIST(l_rows(i).refugees_raw, l_rows(i).asylum_seekers_raw, l_rows(i).returned_refugees_raw,
                      l_rows(i).idps_raw, l_rows(i).returned_idps_raw, l_rows(i).stateless_raw,
                      l_rows(i).ooc_raw, l_rows(i).oip_raw, l_rows(i).hst_raw);
          FOR t IN 1 .. 9 LOOP                                  -- unpivot: one production row per reported figure
            IF l_figs(t) IS NOT NULL AND l_figs(t) <> '-' THEN
              p_n := p_n + 1;
              p_year(p_n) := TO_NUMBER(l_rows(i).year_raw);
              p_coa(p_n)  := l_rows(i).coa_iso_raw;
              p_coo(p_n)  := l_rows(i).coo_iso_raw;
              p_type(p_n) := l_types(t);
              p_val(p_n)  := TO_NUMBER(l_figs(t));
              p_stg(p_n)  := l_rows(i).stg_id;
            END IF;
          END LOOP;
        ELSE
          s_bad_n := s_bad_n + 1; s_bad(s_bad_n) := l_rows(i).stg_id;
          j_n := j_n + 1;
          j_stg(j_n) := l_rows(i).stg_id; j_reason(j_n) := l_reason; j_detail(j_n) := l_detail;
          j_raw(j_n) := SUBSTR(l_rows(i).year_raw || '|' || l_rows(i).coa_iso_raw || '|' || l_rows(i).coo_iso_raw || '|' ||
                               l_rows(i).refugees_raw || '|' || l_rows(i).idps_raw, 1, 1000);
        END IF;
      END LOOP;

      -- 3a. New countries (FORALL MERGE) so FK values exist
      IF k_n > 0 THEN
        FORALL i IN 1 .. k_n
          MERGE INTO countries c USING (SELECT k_iso(i) AS iso, k_name(i) AS nm FROM dual) s
             ON (c.iso3_code = s.iso)
           WHEN NOT MATCHED THEN INSERT (iso3_code, country_name) VALUES (s.iso, SUBSTR(s.nm, 1, 120));
      END IF;

      -- 3b. Production rows (FORALL INSERT ... SAVE EXCEPTIONS); country ids resolved first
      IF p_n > 0 THEN
        FOR i IN 1 .. p_n LOOP
          p_coa_id(i) := get_country_id(p_coa(i));
          p_coo_id(i) := get_country_id(p_coo(i));
        END LOOP;
        BEGIN
          FORALL i IN 1 .. p_n SAVE EXCEPTIONS
            INSERT INTO unhcr_population (batch_id, data_year, coa_country_id, coo_country_id, population_type, population_value)
            VALUES (p_batch_id, p_year(i), p_coa_id(i), p_coo_id(i), p_type(i), p_val(i));
        EXCEPTION WHEN e_bulk THEN
          l_bulk_errors := SQL%BULK_EXCEPTIONS.COUNT;
          FOR e IN 1 .. l_bulk_errors LOOP
            l_err_idx := SQL%BULK_EXCEPTIONS(e).ERROR_INDEX;
            s_bad_n := s_bad_n + 1; s_bad(s_bad_n) := p_stg(l_err_idx);
            j_n := j_n + 1;
            j_stg(j_n) := p_stg(l_err_idx);
            j_reason(j_n) := 'LOAD_ERROR';
            j_detail(j_n) := SUBSTR(SQLERRM(-SQL%BULK_EXCEPTIONS(e).ERROR_CODE), 1, 300);
            j_raw(j_n) := p_year(l_err_idx) || '|' || p_coa(l_err_idx) || '|' || p_coo(l_err_idx) || '|' || p_type(l_err_idx) || '|' || p_val(l_err_idx);
          END LOOP;
        END;
      END IF;

      -- 3c. Rejected rows + staging status (FORALL)
      IF j_n > 0 THEN
        FORALL i IN 1 .. j_n
          INSERT INTO rejected_records (batch_id, source_table, source_row_id, raw_data, rejection_reason, rejection_detail)
          VALUES (p_batch_id, 'STG_UNHCR_POPULATION', j_stg(i), j_raw(i), j_reason(i), j_detail(i));
      END IF;
      IF s_ok_n > 0 THEN
        FORALL i IN 1 .. s_ok_n UPDATE stg_unhcr_population SET load_status = 'ACCEPTED' WHERE stg_id = s_ok(i);
      END IF;
      IF s_bad_n > 0 THEN
        FORALL i IN 1 .. s_bad_n UPDATE stg_unhcr_population SET load_status = 'REJECTED' WHERE stg_id = s_bad(i);
      END IF;
      COMMIT;
    END LOOP;
    CLOSE c_stg;

    -- 4. Batch statistics + cleaning notes
    SELECT COUNT(*) INTO l_total_prod FROM unhcr_population WHERE batch_id = p_batch_id;
    l_notes := 'Normalised formats on ' || l_norm || ' rows (trim, upper-case ISO3, remove separators, blank->NULL); ' ||
               l_dups || ' duplicate keys rejected; "-" figures treated as not reported; ' ||
               'UNHCR pseudo-codes (e.g. UKN, VAR, STA) accepted as reference entries; rows unpivoted into 9 population types.';
    UPDATE data_batches b SET
           accepted_rows   = (SELECT COUNT(*) FROM stg_unhcr_population WHERE batch_id = p_batch_id AND load_status = 'ACCEPTED'),
           rejected_rows   = (SELECT COUNT(*) FROM stg_unhcr_population WHERE batch_id = p_batch_id AND load_status = 'REJECTED'),
           production_rows = l_total_prod,
           cleaning_notes  = l_notes,
           finished_on     = SYSDATE
     WHERE batch_id = p_batch_id;
    COMMIT;
    pkg_security.end_system_job;
  EXCEPTION WHEN OTHERS THEN
    IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
    pkg_security.end_system_job;
    ROLLBACK;
    RAISE;
  END;

  PROCEDURE print_report(p_batch_id IN NUMBER) IS
    b data_batches%ROWTYPE;
  BEGIN
    SELECT * INTO b FROM data_batches WHERE batch_id = p_batch_id;
    DBMS_OUTPUT.PUT_LINE('=== DATA-CLEANING REPORT, batch ' || p_batch_id || ' ===');
    DBMS_OUTPUT.PUT_LINE('Dataset        : ' || b.dataset_name);
    DBMS_OUTPUT.PUT_LINE('Source         : ' || b.source_name);
    DBMS_OUTPUT.PUT_LINE('URL            : ' || b.download_url);
    DBMS_OUTPUT.PUT_LINE('Licence        : ' || b.licence);
    DBMS_OUTPUT.PUT_LINE('Retrieved      : ' || TO_CHAR(b.retrieval_date, 'YYYY-MM-DD'));
    DBMS_OUTPUT.PUT_LINE('Raw file       : ' || b.raw_file_name);
    DBMS_OUTPUT.PUT_LINE('Original rows  : ' || b.original_rows);
    DBMS_OUTPUT.PUT_LINE('Accepted rows  : ' || b.accepted_rows);
    DBMS_OUTPUT.PUT_LINE('Rejected rows  : ' || b.rejected_rows);
    DBMS_OUTPUT.PUT_LINE('Production rows: ' || b.production_rows || ' (after unpivot)');
    DBMS_OUTPUT.PUT_LINE('Operations     : ' || b.cleaning_notes);
    DBMS_OUTPUT.PUT_LINE('--- rejection reasons ---');
    FOR r IN (SELECT rejection_reason, COUNT(*) n FROM rejected_records
               WHERE batch_id = p_batch_id GROUP BY rejection_reason ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.rejection_reason, 28) || r.n);
    END LOOP;
  END;
END pkg_data_clean;
/
