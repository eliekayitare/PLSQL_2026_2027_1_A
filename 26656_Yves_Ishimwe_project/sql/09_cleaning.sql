-- =====================================================================
-- MindCheck Rwanda - 09_cleaning.sql
-- Cleans the raw DASS data and loads it into the real tables.
-- Needs 01-03, 06 and 08. Bad rows are NOT lost: they go to REJECTED_ROWS
-- with the reason. Run the procedure at the bottom (takes a few minutes).
-- Decisions (explain these in your report):
--   * answers 1-4 in the file are stored as 0-3 (value - 1)
--   * country NONE/blank -> 'UNKNOWN' (kept, not rejected)
--   * gender 0 / education 0 (not stated) -> NULL (kept)
--   * rejected: age missing or outside 10-100, any answer missing/not 1-4,
--     total answering time under 60 s (speed-clicking) or over 3 h (idle)
-- =====================================================================
BEGIN
  FOR t IN (SELECT column_value AS n FROM TABLE(sys.odcivarchar2list('STG_DASS_CLEAN','DASS_MAP'))) LOOP
    BEGIN
      EXECUTE IMMEDIATE 'DROP TABLE ' || t.n || ' PURGE';
    EXCEPTION WHEN OTHERS THEN
      IF SQLCODE != -942 THEN RAISE; END IF;
    END;
  END LOOP;
END;
/
-- Cleaned copy of the file (one row per person, answers as columns a1..a42)
CREATE TABLE stg_dass_clean AS SELECT * FROM v_stg_clean WHERE 1 = 0;

-- Links each file row to the screening created for it
CREATE TABLE dass_map (
  rn           NUMBER NOT NULL,
  screening_id NUMBER NOT NULL,
  CONSTRAINT pk_dass_map PRIMARY KEY (rn),
  CONSTRAINT uq_dass_map UNIQUE (screening_id)
);

CREATE OR REPLACE PROCEDURE load_dass_dataset (p_batch IN PLS_INTEGER DEFAULT 2000) IS
  CURSOR c_good IS
    SELECT rn, country, age, gender_txt, edu_txt, total_seconds
      FROM stg_dass_clean WHERE reject_reason IS NULL ORDER BY rn;
  CURSOR c_bad IS
    SELECT rn, reject_reason, raw_summary
      FROM stg_dass_clean WHERE reject_reason IS NOT NULL ORDER BY rn;
  TYPE t_good IS TABLE OF c_good%ROWTYPE;
  TYPE t_bad  IS TABLE OF c_bad%ROWTYPE;
  TYPE t_num  IS TABLE OF NUMBER;
  v_good t_good;
  v_bad  t_bad;
  v_resp t_num;
  v_scr  t_num;
  v_read NUMBER;
  v_loaded NUMBER := 0;
  v_rejected NUMBER := 0;

  -- Dataset rows must not raise alerts/cases, so the automatic triggers are paused.
  PROCEDURE triggers_on (p_on BOOLEAN) IS
  BEGIN
    FOR t IN (SELECT column_value AS n FROM TABLE(sys.odcivarchar2list(
              'TRG_RESULTS_ALERT','TRG_RESULTS_CASE','TRG_ANSWERS_SAFETY','TRG_RESULTS_PREDICTION'))) LOOP
      BEGIN
        EXECUTE IMMEDIATE 'ALTER TRIGGER ' || t.n || CASE WHEN p_on THEN ' ENABLE' ELSE ' DISABLE' END;
      EXCEPTION WHEN OTHERS THEN
        IF SQLCODE != -4080 THEN RAISE; END IF;   -- ignore "trigger does not exist"
      END;
    END LOOP;
  END triggers_on;
BEGIN
  -- 1. stage: convert and validate every row of the file
  EXECUTE IMMEDIATE 'TRUNCATE TABLE dass_map';
  EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_dass_clean';
  INSERT INTO stg_dass_clean SELECT * FROM v_stg_clean;
  v_read := SQL%ROWCOUNT;
  COMMIT;

  triggers_on(FALSE);

  -- 2. reset any earlier dataset load (so the procedure can be re-run)
  DELETE FROM results WHERE screening_id IN
    (SELECT s.screening_id FROM screenings s JOIN respondents r ON r.respondent_id = s.respondent_id
      WHERE r.source = 'DATASET');
  DELETE FROM answers WHERE screening_id IN
    (SELECT s.screening_id FROM screenings s JOIN respondents r ON r.respondent_id = s.respondent_id
      WHERE r.source = 'DATASET');
  DELETE FROM screenings WHERE respondent_id IN
    (SELECT respondent_id FROM respondents WHERE source = 'DATASET');
  DELETE FROM respondents WHERE source = 'DATASET';
  DELETE FROM rejected_rows;
  COMMIT;

  -- 3. rejected rows -> REJECTED_ROWS with the reason (BULK COLLECT + FORALL)
  OPEN c_bad;
  LOOP
    FETCH c_bad BULK COLLECT INTO v_bad LIMIT p_batch;
    EXIT WHEN v_bad.COUNT = 0;
    FORALL i IN 1 .. v_bad.COUNT
      INSERT INTO rejected_rows (source_row_no, reject_reason, raw_data)
      VALUES (v_bad(i).rn, v_bad(i).reject_reason, v_bad(i).raw_summary);
    v_rejected := v_rejected + v_bad.COUNT;
    COMMIT;
  END LOOP;
  CLOSE c_bad;

  -- 4. good rows -> respondents, screenings, mapping (BULK COLLECT + FORALL)
  OPEN c_good;
  LOOP
    FETCH c_good BULK COLLECT INTO v_good LIMIT p_batch;
    EXIT WHEN v_good.COUNT = 0;

    FORALL i IN 1 .. v_good.COUNT
      INSERT INTO respondents (source, country, age, gender, education)
      VALUES ('DATASET', v_good(i).country, v_good(i).age, v_good(i).gender_txt, v_good(i).edu_txt)
      RETURNING respondent_id BULK COLLECT INTO v_resp;

    FORALL i IN 1 .. v_good.COUNT
      INSERT INTO screenings (respondent_id, status, started_at, completed_at, completion_seconds)
      VALUES (v_resp(i), 'COMPLETED', SYSTIMESTAMP, SYSTIMESTAMP, ROUND(v_good(i).total_seconds))
      RETURNING screening_id BULK COLLECT INTO v_scr;

    FORALL i IN 1 .. v_good.COUNT
      INSERT INTO dass_map (rn, screening_id) VALUES (v_good(i).rn, v_scr(i));

    v_loaded := v_loaded + v_good.COUNT;
    COMMIT;
  END LOOP;
  CLOSE c_good;

  -- 5. answers: unpivot a1..a42 into one row per question (value - 1 => 0..3)
  INSERT INTO answers (screening_id, question_no, answer_value)
  SELECT screening_id, q, val - 1
    FROM (SELECT m.screening_id, c.a1, c.a2, c.a3, c.a4, c.a5, c.a6, c.a7, c.a8, c.a9, c.a10, c.a11, c.a12, c.a13, c.a14, c.a15, c.a16, c.a17, c.a18, c.a19, c.a20, c.a21, c.a22, c.a23, c.a24, c.a25, c.a26, c.a27, c.a28, c.a29, c.a30, c.a31, c.a32, c.a33, c.a34, c.a35, c.a36, c.a37, c.a38, c.a39, c.a40, c.a41, c.a42
            FROM stg_dass_clean c JOIN dass_map m ON m.rn = c.rn)
  UNPIVOT (val FOR q IN (a1 AS 1, a2 AS 2, a3 AS 3, a4 AS 4, a5 AS 5, a6 AS 6, a7 AS 7, a8 AS 8, a9 AS 9, a10 AS 10, a11 AS 11, a12 AS 12, a13 AS 13, a14 AS 14, a15 AS 15, a16 AS 16, a17 AS 17, a18 AS 18, a19 AS 19, a20 AS 20, a21 AS 21, a22 AS 22, a23 AS 23, a24 AS 24, a25 AS 25, a26 AS 26, a27 AS 27, a28 AS 28, a29 AS 29, a30 AS 30, a31 AS 31, a32 AS 32, a33 AS 33, a34 AS 34, a35 AS 35, a36 AS 36, a37 AS 37, a38 AS 38, a39 AS 39, a40 AS 40, a41 AS 41, a42 AS 42));
  COMMIT;

  -- 6. results: scores and severity bands for every loaded person
  INSERT INTO results (screening_id, dep_score, anx_score, str_score,
                       dep_band_id, anx_band_id, str_band_id)
  SELECT t.screening_id, t.dep, t.anx, t.str, bd.band_id, ba.band_id, bs.band_id
    FROM (SELECT x.screening_id,
                 SUM(CASE WHEN q.subscale = 'D' THEN x.answer_value END) AS dep,
                 SUM(CASE WHEN q.subscale = 'A' THEN x.answer_value END) AS anx,
                 SUM(CASE WHEN q.subscale = 'S' THEN x.answer_value END) AS str
            FROM answers x
            JOIN questions q ON q.question_no = x.question_no
            JOIN dass_map m  ON m.screening_id = x.screening_id
           GROUP BY x.screening_id) t
    JOIN severity_bands bd ON bd.subscale = 'D' AND t.dep BETWEEN bd.min_score AND bd.max_score
    JOIN severity_bands ba ON ba.subscale = 'A' AND t.anx BETWEEN ba.min_score AND ba.max_score
    JOIN severity_bands bs ON bs.subscale = 'S' AND t.str BETWEEN bs.min_score AND bs.max_score;
  COMMIT;

  triggers_on(TRUE);
  DBMS_OUTPUT.PUT_LINE('Rows read    : ' || v_read);
  DBMS_OUTPUT.PUT_LINE('Rows loaded  : ' || v_loaded);
  DBMS_OUTPUT.PUT_LINE('Rows rejected: ' || v_rejected);
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    triggers_on(TRUE);
    RAISE;
END load_dass_dataset;
/
SHOW ERRORS

-- Load report: what was loaded and what was rejected, and why
CREATE OR REPLACE VIEW v_load_report AS
SELECT 'Rows read from file' AS item, COUNT(*) AS n FROM stg_dass_clean
UNION ALL SELECT 'Rows loaded', COUNT(*) FROM dass_map
UNION ALL SELECT 'Rows rejected', COUNT(*) FROM rejected_rows
UNION ALL SELECT 'Rejected: ' || reject_reason, COUNT(*) FROM rejected_rows GROUP BY reject_reason;

-- RUN IT (DBMS Output must be open in SQL Developer):
-- SET SERVEROUTPUT ON
-- EXEC load_dass_dataset;
-- SELECT * FROM v_load_report;
