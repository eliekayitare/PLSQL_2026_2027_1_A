-- 04: loading the REAL data (Malaysia MOH, daily blood donations: date, blood_type, donations).
-- RAW staging -> validated in PL/SQL (BULK COLLECT LIMIT + FORALL) -> DAILY_DONATIONS.
-- Every problem is handled by a documented decision. Invalid rows are KEPT in load_rejects with the reason.
--
--  REJECTED (cannot be trusted or used), reason code in load_rejects:
--   MISSING_DATE / BAD_DATE_FORMAT / OUTLIER_DATE (future or before 1990)   -> no valid day
--   BAD_BLOOD_GROUP         -> not one of A, B, AB, O, ALL (text is trimmed and upper-cased first)
--   MISSING_DONATIONS / BAD_DONATIONS (not a whole number) / NEGATIVE_DONATIONS
--   DUPLICATE_ROW           -> same day + group seen earlier (first one wins)
--  KEPT BUT FLAGGED in daily_donations.quality_flag (real days that look unusual):
--   ZERO_DAY      donations = 0 (holiday or system outage): kept, counts as 0
--   HIGH_OUTLIER  above Q3 + 3 x IQR for its group: kept, but left out of monthly averages
--                 so one extreme day cannot distort the forecast
--  Each run is a full refresh (the source file is republished every day).

CREATE OR REPLACE PACKAGE pkg_load AS
  FUNCTION fn_parse_date(p_text IN VARCHAR2) RETURN DATE;
  FUNCTION fn_norm_group(p_text IN VARCHAR2) RETURN VARCHAR2;
  PROCEDURE run_load(p_user_id IN NUMBER);
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS
  c_batch CONSTANT PLS_INTEGER := 1000;

  FUNCTION fn_parse_date(p_text IN VARCHAR2) RETURN DATE IS
    TYPE t_fmt IS TABLE OF VARCHAR2(20);
    l_fmts t_fmt := t_fmt('YYYY-MM-DD','DD/MM/YYYY','DD-MON-YYYY','YYYY/MM/DD','DD-MM-YYYY');
    l_text VARCHAR2(200) := REGEXP_SUBSTR(TRIM(p_text), '[^ T]+');   -- drop a time part
  BEGIN
    IF l_text IS NULL THEN RETURN NULL; END IF;
    FOR i IN 1 .. l_fmts.COUNT LOOP
      BEGIN
        RETURN TO_DATE(l_text, l_fmts(i), 'NLS_DATE_LANGUAGE=ENGLISH');
      EXCEPTION WHEN OTHERS THEN NULL;
      END;
    END LOOP;
    RETURN NULL;
  END fn_parse_date;

  FUNCTION fn_norm_group(p_text IN VARCHAR2) RETURN VARCHAR2 IS
    l_t VARCHAR2(50) := UPPER(TRIM(p_text));
  BEGIN
    IF l_t IN ('A','B','AB','O','ALL') THEN RETURN l_t; END IF;
    RETURN NULL;
  END fn_norm_group;

  PROCEDURE run_load(p_user_id IN NUMBER) IS
    CURSOR c_raw IS
      SELECT r.*,
             ROW_NUMBER() OVER (PARTITION BY TRIM(r.raw_date), UPPER(TRIM(r.raw_blood_type))
                                ORDER BY r.stg_id) AS rn
        FROM stg_daily_raw r
       ORDER BY r.stg_id;
    TYPE t_raw   IS TABLE OF c_raw%ROWTYPE;
    TYPE t_clean IS TABLE OF daily_donations%ROWTYPE;
    TYPE t_rej   IS TABLE OF load_rejects%ROWTYPE;
    TYPE t_fence IS TABLE OF NUMBER INDEX BY VARCHAR2(3);
    l_raw   t_raw;
    l_clean t_clean;
    l_rej   t_rej;
    l_fence t_fence;
    l_c     daily_donations%ROWTYPE;
    l_r     load_rejects%ROWTYPE;
    l_run   NUMBER;
    l_start DATE := SYSDATE;
    l_read  NUMBER := 0;
    l_loaded NUMBER := 0;
    l_rejected NUMBER := 0;
    l_zero  NUMBER := 0;
    l_high  NUMBER := 0;
    l_reason VARCHAR2(40);
    l_day   DATE;
    l_grp   VARCHAR2(3);
    l_n     NUMBER;
  BEGIN
    pkg_security.require_role(p_user_id, 'ADMIN,BLOOD_OFFICER', 'run the data load');

    INSERT INTO load_runs (run_by) VALUES (p_user_id) RETURNING load_run_id INTO l_run;
    DELETE FROM daily_donations;                       -- full refresh
    COMMIT;

    -- Outlier fence per group: Q3 + 3 x IQR, computed on the valid whole numbers in the file
    FOR f IN (SELECT UPPER(TRIM(raw_blood_type)) AS grp,
                     PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY
                       CASE WHEN REGEXP_LIKE(TRIM(raw_donations), '^[0-9]+$') THEN TO_NUMBER(TRIM(raw_donations)) END) AS q1,
                     PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY
                       CASE WHEN REGEXP_LIKE(TRIM(raw_donations), '^[0-9]+$') THEN TO_NUMBER(TRIM(raw_donations)) END) AS q3
                FROM stg_daily_raw
               WHERE UPPER(TRIM(raw_blood_type)) IN ('A','B','AB','O','ALL')
               GROUP BY UPPER(TRIM(raw_blood_type))) LOOP
      l_fence(f.grp) := f.q3 + 3 * (f.q3 - f.q1);
    END LOOP;

    OPEN c_raw;
    LOOP
      FETCH c_raw BULK COLLECT INTO l_raw LIMIT c_batch;
      EXIT WHEN l_raw.COUNT = 0;
      l_clean := t_clean();
      l_rej   := t_rej();

      FOR i IN 1 .. l_raw.COUNT LOOP
        l_read := l_read + 1;
        l_reason := NULL;
        l_c := NULL;
        l_day := fn_parse_date(l_raw(i).raw_date);
        l_grp := fn_norm_group(l_raw(i).raw_blood_type);

        IF TRIM(l_raw(i).raw_date) IS NULL THEN l_reason := 'MISSING_DATE';
        ELSIF l_day IS NULL THEN l_reason := 'BAD_DATE_FORMAT';
        ELSIF l_day > TRUNC(SYSDATE) OR l_day < DATE '1990-01-01' THEN l_reason := 'OUTLIER_DATE';
        ELSIF l_grp IS NULL THEN l_reason := 'BAD_BLOOD_GROUP';
        ELSIF l_raw(i).rn > 1 THEN l_reason := 'DUPLICATE_ROW';
        ELSIF TRIM(l_raw(i).raw_donations) IS NULL THEN l_reason := 'MISSING_DONATIONS';
        ELSIF REGEXP_LIKE(TRIM(l_raw(i).raw_donations), '^-[0-9]+(\.[0-9]+)?$') THEN l_reason := 'NEGATIVE_DONATIONS';
        ELSIF NOT REGEXP_LIKE(TRIM(l_raw(i).raw_donations), '^[0-9]+$') THEN l_reason := 'BAD_DONATIONS';
        END IF;

        IF l_reason IS NULL THEN
          l_n := TO_NUMBER(TRIM(l_raw(i).raw_donations));
          l_c.donation_day := l_day;
          l_c.abo_group    := l_grp;
          l_c.donations    := l_n;
          l_c.load_run_id  := l_run;
          IF l_n = 0 THEN
            l_c.quality_flag := 'ZERO_DAY';
            l_zero := l_zero + 1;
          ELSIF l_fence.EXISTS(l_grp) AND l_n > l_fence(l_grp) THEN
            l_c.quality_flag := 'HIGH_OUTLIER';
            l_high := l_high + 1;
          ELSE
            l_c.quality_flag := 'OK';
          END IF;
          l_clean.EXTEND;
          l_clean(l_clean.LAST) := l_c;
        ELSE
          l_r := NULL;
          l_r.load_run_id    := l_run;
          l_r.stg_id         := l_raw(i).stg_id;
          l_r.reason         := l_reason;
          l_r.raw_date       := l_raw(i).raw_date;
          l_r.raw_blood_type := l_raw(i).raw_blood_type;
          l_r.raw_donations  := l_raw(i).raw_donations;
          l_rej.EXTEND;
          l_rej(l_rej.LAST) := l_r;
        END IF;
      END LOOP;

      IF l_clean.COUNT > 0 THEN
        FORALL i IN 1 .. l_clean.COUNT INSERT INTO daily_donations VALUES l_clean(i);
        l_loaded := l_loaded + l_clean.COUNT;
      END IF;
      IF l_rej.COUNT > 0 THEN
        FORALL i IN 1 .. l_rej.COUNT INSERT INTO load_rejects VALUES l_rej(i);
        l_rejected := l_rejected + l_rej.COUNT;
      END IF;
    END LOOP;
    CLOSE c_raw;

    UPDATE load_runs
       SET finished_at = SYSDATE, rows_read = l_read, rows_loaded = l_loaded, rows_rejected = l_rejected
     WHERE load_run_id = l_run;
    pkg_audit.log_event('LOAD', 'DAILY_DONATIONS', TO_CHAR(l_run),
                        'read=' || l_read || ' loaded=' || l_loaded || ' rejected=' || l_rejected);
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Load run ' || l_run || ' started ' || TO_CHAR(l_start, 'DD-MON-YYYY HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE('Rows read from staging ........... ' || l_read);
    DBMS_OUTPUT.PUT_LINE('Rows loaded into DAILY_DONATIONS .. ' || l_loaded);
    DBMS_OUTPUT.PUT_LINE('   of which flagged ZERO_DAY ...... ' || l_zero);
    DBMS_OUTPUT.PUT_LINE('   of which flagged HIGH_OUTLIER .. ' || l_high);
    DBMS_OUTPUT.PUT_LINE('Rows rejected .................... ' || l_rejected);
    FOR r IN (SELECT reason, COUNT(*) n FROM load_rejects WHERE load_run_id = l_run GROUP BY reason ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.reason, 24, '.') || ' ' || r.n);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Load finished in ' || ROUND((SYSDATE - l_start) * 86400) || ' s (BULK COLLECT LIMIT ' || c_batch || ', FORALL)');
  EXCEPTION
    WHEN OTHERS THEN
      IF c_raw%ISOPEN THEN CLOSE c_raw; END IF;
      ROLLBACK;
      RAISE;
  END run_load;
END pkg_load;
/
