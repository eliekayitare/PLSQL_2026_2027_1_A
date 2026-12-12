--------------------------------------------------------
--  DDL for Procedure LOAD_STUDENTS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."LOAD_STUDENTS" AS
  TYPE t_raw IS RECORD (
    id_student VARCHAR2(100), gender VARCHAR2(100), region VARCHAR2(100),
    education  VARCHAR2(100), imd_band VARCHAR2(100), disability VARCHAR2(100));
  TYPE t_raw_tab IS TABLE OF t_raw;
  TYPE t_stu_tab IS TABLE OF students%ROWTYPE;
  v_raw      t_raw_tab;
  v_ok       t_stu_tab := t_stu_tab();
  v_reason   VARCHAR2(200);
  v_rejected NUMBER := 0;
  v_fixed    NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_fixed FROM student_info_raw WHERE TRIM(imd_band) = '10-20';

  SELECT id_student, gender, region, education, imd_band, disability
  BULK COLLECT INTO v_raw
  FROM (
    SELECT TRIM(id_student) AS id_student,
           MAX(TRIM(gender)) AS gender,
           MAX(TRIM(region)) AS region,
           MAX(TRIM(highest_education)) AS education,
           MAX(CASE WHEN TRIM(imd_band) = '10-20' THEN '10-20%'
                    ELSE TRIM(imd_band) END) AS imd_band,
           MAX(TRIM(disability)) AS disability
    FROM student_info_raw
    GROUP BY TRIM(id_student)
  ) r
  WHERE NOT REGEXP_LIKE(r.id_student, '^[0-9]+$')
     OR NOT EXISTS (SELECT 1 FROM students s WHERE TO_CHAR(s.student_id) = r.id_student);

  FOR i IN 1 .. v_raw.COUNT LOOP
    v_reason := NULL;
    IF NOT REGEXP_LIKE(v_raw(i).id_student, '^[0-9]+$') THEN
      v_reason := 'Invalid student id';
    ELSIF v_raw(i).gender IS NULL OR v_raw(i).gender NOT IN ('M','F') THEN
      v_reason := 'Invalid or missing gender';
    ELSIF v_raw(i).disability IS NULL OR v_raw(i).disability NOT IN ('Y','N') THEN
      v_reason := 'Invalid or missing disability flag';
    ELSIF v_raw(i).region IS NULL OR v_raw(i).education IS NULL THEN
      v_reason := 'Missing region or education';
    END IF;

    IF v_reason IS NOT NULL THEN
      INSERT INTO load_rejects (source_table, source_key, reason, raw_data)
      VALUES ('STUDENT_INFO_RAW', v_raw(i).id_student, v_reason,
              v_raw(i).id_student || ',' || v_raw(i).gender || ',' || v_raw(i).region
              || ',' || v_raw(i).education || ',' || v_raw(i).imd_band
              || ',' || v_raw(i).disability);
      v_rejected := v_rejected + 1;
    ELSE
      v_ok.EXTEND;
      v_ok(v_ok.LAST).student_id        := TO_NUMBER(v_raw(i).id_student);
      v_ok(v_ok.LAST).gender            := v_raw(i).gender;
      v_ok(v_ok.LAST).region            := v_raw(i).region;
      v_ok(v_ok.LAST).highest_education := v_raw(i).education;
      v_ok(v_ok.LAST).imd_band          := v_raw(i).imd_band;
      v_ok(v_ok.LAST).disability        := v_raw(i).disability;
    END IF;
  END LOOP;

  FORALL i IN 1 .. v_ok.COUNT
    INSERT INTO students VALUES v_ok(i);

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('STUDENTS: loaded=' || v_ok.COUNT || ' rejected=' || v_rejected
                       || ' | imd_band "10-20" corrected in ' || v_fixed || ' raw rows');
END load_students;
