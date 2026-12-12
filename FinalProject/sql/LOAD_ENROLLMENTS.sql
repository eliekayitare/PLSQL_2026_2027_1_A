--------------------------------------------------------
--  DDL for Procedure LOAD_ENROLLMENTS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."LOAD_ENROLLMENTS" AS
  TYPE t_raw IS RECORD (
    id_student VARCHAR2(100), module_code VARCHAR2(100), presentation_code VARCHAR2(100),
    age_band VARCHAR2(100), prev VARCHAR2(100), credits VARCHAR2(100),
    final_result VARCHAR2(100), date_reg NUMBER, date_unreg NUMBER,
    student_ok VARCHAR2(1), pres_ok VARCHAR2(1));
  TYPE t_raw_tab IS TABLE OF t_raw;
  TYPE t_enr IS RECORD (
    student_id NUMBER, module_code VARCHAR2(10), presentation_code VARCHAR2(10),
    age_band VARCHAR2(10), prev NUMBER, credits NUMBER, final_result VARCHAR2(15),
    date_reg NUMBER, date_unreg NUMBER);
  TYPE t_enr_tab IS TABLE OF t_enr;
  v_raw      t_raw_tab;
  v_ok       t_enr_tab := t_enr_tab();
  v_reason   VARCHAR2(200);
  v_rejected NUMBER := 0;
  v_null_reg NUMBER := 0;
  v_orphans  NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_orphans
  FROM student_registration_raw r
  WHERE NOT EXISTS (SELECT 1 FROM student_info_raw i
                    WHERE TRIM(i.id_student) = TRIM(r.id_student)
                      AND TRIM(i.code_module) = TRIM(r.code_module)
                      AND TRIM(i.code_presentation) = TRIM(r.code_presentation));

  SELECT TRIM(i.id_student), TRIM(i.code_module), TRIM(i.code_presentation),
         TRIM(i.age_band), TRIM(i.num_of_prev_attempts), TRIM(i.studied_credits),
         TRIM(i.final_result), r.date_reg, r.date_unreg,
         CASE WHEN s.student_id IS NULL THEN 'N' ELSE 'Y' END,
         CASE WHEN mp.module_code IS NULL THEN 'N' ELSE 'Y' END
  BULK COLLECT INTO v_raw
  FROM student_info_raw i
  LEFT JOIN (SELECT TRIM(code_module) AS m, TRIM(code_presentation) AS p, TRIM(id_student) AS st,
                    MAX(CASE WHEN REGEXP_LIKE(TRIM(date_registration), '^-?[0-9]+$')
                             THEN TO_NUMBER(TRIM(date_registration)) END) AS date_reg,
                    MAX(CASE WHEN REGEXP_LIKE(TRIM(date_unregistration), '^-?[0-9]+$')
                             THEN TO_NUMBER(TRIM(date_unregistration)) END) AS date_unreg
             FROM student_registration_raw
             GROUP BY TRIM(code_module), TRIM(code_presentation), TRIM(id_student)) r
         ON r.m = TRIM(i.code_module) AND r.p = TRIM(i.code_presentation)
        AND r.st = TRIM(i.id_student)
  LEFT JOIN students s ON TO_CHAR(s.student_id) = TRIM(i.id_student)
  LEFT JOIN module_presentations mp ON mp.module_code = TRIM(i.code_module)
        AND mp.presentation_code = TRIM(i.code_presentation)
  LEFT JOIN enrollments e ON e.student_id = s.student_id
        AND e.module_code = mp.module_code
        AND e.presentation_code = mp.presentation_code
  WHERE e.enrollment_id IS NULL;

  FOR i IN 1 .. v_raw.COUNT LOOP
    v_reason := NULL;
    IF v_raw(i).student_ok = 'N' THEN
      v_reason := 'Student not found in students';
    ELSIF v_raw(i).pres_ok = 'N' THEN
      v_reason := 'Unknown module presentation';
    ELSIF v_raw(i).age_band IS NULL OR v_raw(i).age_band NOT IN ('0-35','35-55','55<=') THEN
      v_reason := 'Invalid or missing age band';
    ELSIF NOT REGEXP_LIKE(v_raw(i).prev, '^[0-9]+$') THEN
      v_reason := 'Non-numeric previous attempts';
    ELSIF NOT REGEXP_LIKE(v_raw(i).credits, '^[0-9]+$') THEN
      v_reason := 'Non-numeric studied credits';
    ELSIF v_raw(i).final_result IS NULL
          OR v_raw(i).final_result NOT IN ('Pass','Fail','Withdrawn','Distinction') THEN
      v_reason := 'Invalid or missing final result';
    END IF;

    IF v_reason IS NOT NULL THEN
      INSERT INTO load_rejects (source_table, source_key, reason, raw_data)
      VALUES ('STUDENT_INFO_RAW',
              v_raw(i).id_student || '/' || v_raw(i).module_code || '/' || v_raw(i).presentation_code,
              v_reason,
              v_raw(i).id_student || ',' || v_raw(i).module_code || ',' || v_raw(i).presentation_code
              || ',' || v_raw(i).age_band || ',' || v_raw(i).prev || ',' || v_raw(i).credits
              || ',' || v_raw(i).final_result);
      v_rejected := v_rejected + 1;
    ELSE
      v_ok.EXTEND;
      v_ok(v_ok.LAST).student_id        := TO_NUMBER(v_raw(i).id_student);
      v_ok(v_ok.LAST).module_code       := v_raw(i).module_code;
      v_ok(v_ok.LAST).presentation_code := v_raw(i).presentation_code;
      v_ok(v_ok.LAST).age_band          := v_raw(i).age_band;
      v_ok(v_ok.LAST).prev              := TO_NUMBER(v_raw(i).prev);
      v_ok(v_ok.LAST).credits           := TO_NUMBER(v_raw(i).credits);
      v_ok(v_ok.LAST).final_result      := v_raw(i).final_result;
      v_ok(v_ok.LAST).date_reg          := v_raw(i).date_reg;
      v_ok(v_ok.LAST).date_unreg        := v_raw(i).date_unreg;
      IF v_raw(i).date_reg IS NULL THEN v_null_reg := v_null_reg + 1; END IF;
    END IF;
  END LOOP;

  FORALL i IN 1 .. v_ok.COUNT
    INSERT INTO enrollments (student_id, module_code, presentation_code, age_band,
                             num_prev_attempts, studied_credits, final_result,
                             date_registration, date_unregistration)
    VALUES (v_ok(i).student_id, v_ok(i).module_code, v_ok(i).presentation_code,
            v_ok(i).age_band, v_ok(i).prev, v_ok(i).credits, v_ok(i).final_result,
            v_ok(i).date_reg, v_ok(i).date_unreg);

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('ENROLLMENTS: loaded=' || v_ok.COUNT || ' rejected=' || v_rejected
    || ' | null registration dates kept=' || v_null_reg
    || ' | registration rows with no student_info match=' || v_orphans);
END load_enrollments;
