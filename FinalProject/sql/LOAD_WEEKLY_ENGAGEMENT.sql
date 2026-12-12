--------------------------------------------------------
--  DDL for Procedure LOAD_WEEKLY_ENGAGEMENT
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."LOAD_WEEKLY_ENGAGEMENT" AS
  v_built    NUMBER;
  v_rejected NUMBER;
  v_headers  NUMBER;
BEGIN
  DELETE FROM weekly_engagement;
  DELETE FROM load_rejects WHERE source_table = 'STUDENT_VLE_RAW';

  INSERT INTO load_rejects (source_table, source_key, reason, raw_data)
  SELECT 'STUDENT_VLE_RAW', v.st || '/' || v.m || '/' || v.p,
         CASE WHEN v.m = 'code_module' THEN 'Header row inside data file'
              WHEN v.d IS NULL THEN 'Invalid activity date'
              WHEN v.c IS NULL THEN 'Invalid click count'
              ELSE 'No matching enrollment' END,
         v.m || ',' || v.p || ',' || v.st || ',' || v.raw_date || ',' || v.raw_click
  FROM (SELECT TRIM(id_student) AS st, TRIM(code_module) AS m,
               TRIM(code_presentation) AS p,
               TRIM(activity_date) AS raw_date, TRIM(sum_click) AS raw_click,
               CASE WHEN REGEXP_LIKE(TRIM(activity_date), '^-?[0-9]+$')
                    THEN TO_NUMBER(TRIM(activity_date)) END AS d,
               CASE WHEN REGEXP_LIKE(TRIM(sum_click), '^[0-9]+$')
                    THEN TO_NUMBER(TRIM(sum_click)) END AS c
        FROM student_vle_raw) v
  LEFT JOIN enrollments e ON TO_CHAR(e.student_id) = v.st
                         AND e.module_code = v.m AND e.presentation_code = v.p
  WHERE v.d IS NULL OR v.c IS NULL OR e.enrollment_id IS NULL;
  v_rejected := SQL%ROWCOUNT;

  INSERT INTO weekly_engagement (enrollment_id, week_no, total_clicks)
  SELECT e.enrollment_id, FLOOR(v.d / 7), SUM(v.c)
  FROM (SELECT TRIM(id_student) AS st, TRIM(code_module) AS m,
               TRIM(code_presentation) AS p,
               CASE WHEN REGEXP_LIKE(TRIM(activity_date), '^-?[0-9]+$')
                    THEN TO_NUMBER(TRIM(activity_date)) END AS d,
               CASE WHEN REGEXP_LIKE(TRIM(sum_click), '^[0-9]+$')
                    THEN TO_NUMBER(TRIM(sum_click)) END AS c
        FROM student_vle_raw) v
  JOIN enrollments e ON TO_CHAR(e.student_id) = v.st
                    AND e.module_code = v.m AND e.presentation_code = v.p
  WHERE v.d IS NOT NULL AND v.c IS NOT NULL
  GROUP BY e.enrollment_id, FLOOR(v.d / 7);
  v_built := SQL%ROWCOUNT;

  SELECT COUNT(*) INTO v_headers FROM load_rejects
  WHERE source_table = 'STUDENT_VLE_RAW' AND reason = 'Header row inside data file';

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('WEEKLY_ENGAGEMENT: enrollment-weeks built=' || v_built
    || ' | raw rows rejected=' || v_rejected || ' (header rows=' || v_headers || ')');
END load_weekly_engagement;
