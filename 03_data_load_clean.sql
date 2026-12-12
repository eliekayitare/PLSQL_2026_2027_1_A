-- ============================================================
-- IVACMS - 03_data_load_clean.sql
-- RAW -> STAGING -> CLEAN -> FINAL TABLES, with reject tracking
-- ============================================================
SET SERVEROUTPUT ON

-- ---------- OPTION 1 (REAL DATA): external table over your Kaggle CSV ----------
-- As SYS:  CREATE DIRECTORY data_dir AS 'C:\ivacms_data';  GRANT READ,WRITE ON DIRECTORY data_dir TO ivacms;
-- Put the CSV there, adapt the columns to YOUR dataset (>= 10,000 rows), then:
/*
CREATE TABLE ext_visits_raw (
  full_name VARCHAR2(200), national_id VARCHAR2(50), phone VARCHAR2(50),
  host_name VARCHAR2(200), purpose VARCHAR2(200),
  visit_date_raw VARCHAR2(50), check_in_raw VARCHAR2(20), check_out_raw VARCHAR2(20)
) ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY data_dir
  ACCESS PARAMETERS (RECORDS DELIMITED BY NEWLINE SKIP 1 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' MISSING FIELD VALUES ARE NULL)
  LOCATION ('visitors.csv')) REJECT LIMIT UNLIMITED;

INSERT INTO stg_visits_raw (raw_id,full_name,national_id,phone,host_name,purpose,visit_date_raw,check_in_raw,check_out_raw)
SELECT ROWNUM, full_name,national_id,phone,host_name,purpose,visit_date_raw,check_in_raw,check_out_raw FROM ext_visits_raw;
COMMIT;
*/

-- ---------- OPTION 2 (TEST DATA): 12,000 generated dirty rows so the pipeline can be demonstrated ----------
-- Clearly SYNTHETIC. Replace with the real Kaggle load above for the final submission.
DECLARE
  TYPE t_stg IS TABLE OF stg_visits_raw%ROWTYPE;
  v   t_stg := t_stg();
  r   stg_visits_raw%ROWTYPE;
  d   DATE; cin DATE; cout DATE;
  purposes SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST('Family visit','Business meeting','Delivery','Legal consultation','Friend visit');
BEGIN
  FOR i IN 1..12000 LOOP
    d   := TRUNC(SYSDATE) - 1 - MOD(i*7,120);
    cin := d + (8 + MOD(i,10))/24 + MOD(i*13,60)/1440;
    cout:= cin + (20 + MOD(i*17,160))/1440;
    r := NULL;
    r.raw_id         := i;
    r.full_name      := 'visitor '||MOD(i,1500)||' test';
    r.national_id    := TO_CHAR(1199000000000000 + MOD(i,1500));
    r.phone          := '078-'||LPAD(MOD(i,1500),7,'0');
    r.host_name      := 'Host '||MOD(i,30);
    r.purpose        := purposes(MOD(i,5)+1);
    r.visit_date_raw := TO_CHAR(d,'YYYY-MM-DD');
    r.check_in_raw   := TO_CHAR(cin,'HH24:MI');
    r.check_out_raw  := TO_CHAR(cout,'HH24:MI');
    -- inject real-world problems
    IF MOD(i,97)=0  THEN r.full_name := NULL; END IF;                         -- missing value
    IF MOD(i,53)=0  THEN r.visit_date_raw := TO_CHAR(d,'DD/MM/YYYY'); END IF; -- different date format
    IF MOD(i,211)=0 THEN r.visit_date_raw := 'N/A'; END IF;                   -- unusable date
    IF MOD(i,131)=0 THEN r.national_id := SUBSTR(r.national_id,1,10); END IF; -- wrong ID format
    IF MOD(i,173)=0 THEN r.check_out_raw := TO_CHAR(cin-1/24,'HH24:MI'); END IF; -- checkout before checkin
    IF MOD(i,307)=0 THEN r.check_out_raw := '23:59'; r.check_in_raw := '07:00'; END IF; -- outlier (17h)
    v.EXTEND; v(v.COUNT) := r;
  END LOOP;
  FORALL i IN 1..v.COUNT INSERT INTO stg_visits_raw VALUES v(i);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Staging rows: '||v.COUNT);
END;
/

-- ---------- Cleaning + loading package ----------
CREATE OR REPLACE PACKAGE pkg_load AS
  FUNCTION safe_date(p VARCHAR2) RETURN DATE;
  FUNCTION safe_time(d DATE, t VARCHAR2) RETURN DATE;
  PROCEDURE clean_and_load;
END pkg_load;
/
CREATE OR REPLACE PACKAGE BODY pkg_load AS
  FUNCTION safe_date(p VARCHAR2) RETURN DATE IS
  BEGIN
    BEGIN RETURN TO_DATE(TRIM(p),'YYYY-MM-DD'); EXCEPTION WHEN OTHERS THEN NULL; END;
    BEGIN RETURN TO_DATE(TRIM(p),'DD/MM/YYYY'); EXCEPTION WHEN OTHERS THEN NULL; END;
    RETURN NULL;
  END;

  FUNCTION safe_time(d DATE, t VARCHAR2) RETURN DATE IS
  BEGIN
    IF d IS NULL OR t IS NULL THEN RETURN NULL; END IF;
    RETURN TO_DATE(TO_CHAR(d,'YYYY-MM-DD')||' '||TRIM(t),'YYYY-MM-DD HH24:MI');
  EXCEPTION WHEN OTHERS THEN RETURN NULL;
  END;

  PROCEDURE clean_and_load IS
    CURSOR c IS
      SELECT s.*, ROW_NUMBER() OVER (PARTITION BY TRIM(national_id), TRIM(visit_date_raw), TRIM(check_in_raw)
                                     ORDER BY raw_id) rn
        FROM stg_visits_raw s WHERE load_status IS NULL;
    TYPE t_rows IS TABLE OF c%ROWTYPE;
    TYPE t_ids  IS TABLE OF NUMBER;
    TYPE t_txt  IS TABLE OF VARCHAR2(200);
    v_rows t_rows; v_ok t_ids := t_ids(); v_bad t_ids := t_ids(); v_why t_txt := t_txt();
    v_reason VARCHAR2(200); d DATE; tin DATE; tout DATE;
    v_read NUMBER := 0; v_loaded NUMBER; v_rejected NUMBER;
    v_recep NUMBER; v_appr NUMBER; v_guard NUMBER;
  BEGIN
    pkg_ivacms.g_bulk := TRUE;
    OPEN c;
    LOOP
      FETCH c BULK COLLECT INTO v_rows LIMIT 2000;
      EXIT WHEN v_rows.COUNT = 0;
      v_ok := t_ids(); v_bad := t_ids(); v_why := t_txt();
      FOR i IN 1..v_rows.COUNT LOOP
        v_read := v_read + 1;
        d := safe_date(v_rows(i).visit_date_raw);
        tin := safe_time(d, v_rows(i).check_in_raw);
        tout := safe_time(d, v_rows(i).check_out_raw);
        v_reason := NULL;
        IF TRIM(v_rows(i).full_name) IS NULL THEN v_reason := 'Missing visitor name';
        ELSIF NOT REGEXP_LIKE(TRIM(v_rows(i).national_id),'^[0-9]{16}$') THEN v_reason := 'Invalid national ID format';
        ELSIF d IS NULL THEN v_reason := 'Unparseable visit date';
        ELSIF tin IS NULL OR tout IS NULL THEN v_reason := 'Invalid check-in/check-out time';
        ELSIF tout < tin THEN v_reason := 'Check-out before check-in';
        ELSIF (tout - tin)*24 > 12 THEN v_reason := 'Outlier: visit longer than 12 hours';
        ELSIF v_rows(i).rn > 1 THEN v_reason := 'Duplicate of an earlier row';
        ELSIF TRIM(v_rows(i).host_name) IS NULL THEN v_reason := 'Missing host name';
        END IF;
        IF v_reason IS NULL THEN v_ok.EXTEND; v_ok(v_ok.COUNT) := v_rows(i).raw_id;
        ELSE v_bad.EXTEND; v_bad(v_bad.COUNT) := v_rows(i).raw_id;
             v_why.EXTEND; v_why(v_why.COUNT) := v_reason;
        END IF;
      END LOOP;
      FORALL i IN 1..v_ok.COUNT  UPDATE stg_visits_raw SET load_status='OK' WHERE raw_id = v_ok(i);
      FORALL i IN 1..v_bad.COUNT UPDATE stg_visits_raw SET load_status='REJECTED', reject_reason=v_why(i) WHERE raw_id = v_bad(i);
    END LOOP;
    CLOSE c;

    -- keep rejected rows with the reason
    INSERT INTO rejected_rows(reject_id,raw_id,raw_line,reject_reason)
    SELECT seq_reject.NEXTVAL, raw_id,
           SUBSTR(full_name||'|'||national_id||'|'||phone||'|'||host_name||'|'||visit_date_raw||'|'||check_in_raw||'|'||check_out_raw,1,600),
           reject_reason
      FROM stg_visits_raw WHERE load_status='REJECTED';

    SELECT user_id INTO v_recep FROM app_users WHERE username='reception1';
    SELECT user_id INTO v_appr  FROM app_users WHERE username='approver1';
    SELECT user_id INTO v_guard FROM app_users WHERE username='guard1';

    -- visitors (set-based; unique per national ID)
    INSERT INTO visitors(visitor_id,full_name,national_id,phone)
    SELECT seq_visitor.NEXTVAL, nm, nid, ph FROM (
      SELECT TRIM(national_id) nid, MAX(INITCAP(TRIM(full_name))) nm,
             MAX(SUBSTR(REGEXP_REPLACE(phone,'[^0-9]',''),1,15)) ph
        FROM stg_visits_raw WHERE load_status='OK' GROUP BY TRIM(national_id)) x
     WHERE NOT EXISTS (SELECT 1 FROM visitors v WHERE v.national_id = x.nid);

    -- hosts (type follows the facility: hotel->guest, compound->resident, prison->inmate)
    INSERT INTO hosts(host_id,full_name,host_type,location_id)
    SELECT seq_host.NEXTVAL, hn, DECODE(loc,1,'GUEST',2,'RESIDENT','INMATE'), loc FROM (
      SELECT hn, MOD(ORA_HASH(hn),3)+1 loc FROM (
        SELECT DISTINCT TRIM(host_name) hn FROM stg_visits_raw WHERE load_status='OK')) x
     WHERE NOT EXISTS (SELECT 1 FROM hosts h WHERE h.full_name = x.hn);

    -- historical visits (already completed)
    INSERT INTO visits(visit_id,visitor_id,host_id,location_id,purpose,visit_date,valid_from,valid_until,
                       status,requested_by,decided_by,decided_at,source_raw_id)
    SELECT seq_visit.NEXTVAL, vi.visitor_id, h.host_id, h.location_id, s.purpose,
           pkg_load.safe_date(s.visit_date_raw),
           pkg_load.safe_time(pkg_load.safe_date(s.visit_date_raw), s.check_in_raw) - 1/24,
           pkg_load.safe_time(pkg_load.safe_date(s.visit_date_raw), s.check_out_raw) + 1/24,
           'COMPLETED', v_recep, v_appr,
           pkg_load.safe_time(pkg_load.safe_date(s.visit_date_raw), s.check_in_raw) - 2/24, s.raw_id
      FROM stg_visits_raw s
      JOIN visitors vi ON vi.national_id = TRIM(s.national_id)
      JOIN hosts h     ON h.full_name   = TRIM(s.host_name)
     WHERE s.load_status = 'OK';

    -- historical access logs
    INSERT INTO access_logs(log_id,visit_id,visitor_id,point_id,guard_id,entry_time,exit_time,exit_guard_id,duration_min)
    SELECT seq_log.NEXTVAL, vs.visit_id, vs.visitor_id,
           (SELECT MIN(point_id) FROM access_points ap WHERE ap.location_id = vs.location_id),
           v_guard,
           pkg_load.safe_time(vs.visit_date, s.check_in_raw),
           pkg_load.safe_time(vs.visit_date, s.check_out_raw), v_guard,
           ROUND((pkg_load.safe_time(vs.visit_date, s.check_out_raw) - pkg_load.safe_time(vs.visit_date, s.check_in_raw))*1440,1)
      FROM visits vs JOIN stg_visits_raw s ON s.raw_id = vs.source_raw_id
     WHERE s.load_status = 'OK';

    UPDATE stg_visits_raw SET load_status='LOADED' WHERE load_status='OK';
    v_loaded := SQL%ROWCOUNT;
    SELECT COUNT(*) INTO v_rejected FROM stg_visits_raw WHERE load_status='REJECTED';
    INSERT INTO load_report(rows_read,rows_loaded,rows_rejected,notes)
    VALUES (v_read,v_loaded,v_rejected,'Names INITCAPed, phones digits-only, dates unified to DATE, duplicates/outliers rejected');
    COMMIT;
    pkg_ivacms.g_bulk := FALSE;
    DBMS_OUTPUT.PUT_LINE('LOAD REPORT: read='||v_read||' loaded='||v_loaded||' rejected='||v_rejected);
  EXCEPTION WHEN OTHERS THEN
    pkg_ivacms.g_bulk := FALSE; ROLLBACK; RAISE;
  END;
END pkg_load;
/
EXEC pkg_load.clean_and_load;

-- Reject breakdown for the report
SELECT reject_reason, COUNT(*) AS n FROM rejected_rows GROUP BY reject_reason ORDER BY n DESC;
