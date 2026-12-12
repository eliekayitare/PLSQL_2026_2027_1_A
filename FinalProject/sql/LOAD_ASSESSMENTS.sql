--------------------------------------------------------
--  DDL for Procedure LOAD_ASSESSMENTS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."LOAD_ASSESSMENTS" AS
  TYPE t_raw IS RECORD (
    id_assessment VARCHAR2(100), module_code VARCHAR2(100), presentation_code VARCHAR2(100),
    assessment_type VARCHAR2(100), due_date VARCHAR2(100), weight VARCHAR2(100),
    len NUMBER);
  TYPE t_raw_tab IS TABLE OF t_raw;
  TYPE t_ass_tab IS TABLE OF assessments%ROWTYPE;
  v_raw      t_raw_tab;
  v_ok       t_ass_tab := t_ass_tab();
  v_reason   VARCHAR2(200);
  v_rejected NUMBER := 0;
  v_filled   NUMBER := 0;
  v_row      assessments%ROWTYPE;
BEGIN
  SELECT TRIM(a.id_assessment), TRIM(a.code_module), TRIM(a.code_presentation),
         TRIM(a.assessment_type), TRIM(a.due_date), TRIM(a.weight), mp.length_days
  BULK COLLECT INTO v_raw
  FROM assessments_raw a
  LEFT JOIN module_presentations mp
         ON mp.module_code = TRIM(a.code_module)
        AND mp.presentation_code = TRIM(a.code_presentation)
  LEFT JOIN assessments x ON TO_CHAR(x.assessment_id) = TRIM(a.id_assessment)
  WHERE x.assessment_id IS NULL;

  FOR i IN 1 .. v_raw.COUNT LOOP
    v_reason := NULL;
    IF NOT REGEXP_LIKE(v_raw(i).id_assessment, '^[0-9]+$') THEN
      v_reason := 'Invalid assessment id';
    ELSIF v_raw(i).len IS NULL THEN
      v_reason := 'Unknown module presentation';
    ELSIF v_raw(i).assessment_type IS NULL
          OR v_raw(i).assessment_type NOT IN ('TMA','CMA','Exam') THEN
      v_reason := 'Invalid assessment type';
    ELSIF NOT REGEXP_LIKE(v_raw(i).weight, '^[0-9]+(\.[0-9]+)?$') THEN
      v_reason := 'Invalid weight';
    ELSIF TO_NUMBER(v_raw(i).weight) > 100 THEN
      v_reason := 'Weight above 100';
    ELSIF v_raw(i).due_date IS NULL AND v_raw(i).assessment_type <> 'Exam' THEN
      v_reason := 'Missing due date on non-exam';
    ELSIF v_raw(i).due_date IS NOT NULL
          AND NOT REGEXP_LIKE(v_raw(i).due_date, '^-?[0-9]+$') THEN
      v_reason := 'Non-numeric due date';
    END IF;

    IF v_reason IS NOT NULL THEN
      INSERT INTO load_rejects (source_table, source_key, reason, raw_data)
      VALUES ('ASSESSMENTS_RAW', v_raw(i).id_assessment, v_reason,
              v_raw(i).id_assessment || ',' || v_raw(i).module_code || ','
              || v_raw(i).presentation_code || ',' || v_raw(i).assessment_type
              || ',' || v_raw(i).due_date || ',' || v_raw(i).weight);
      v_rejected := v_rejected + 1;
    ELSE
      v_row.assessment_id     := TO_NUMBER(v_raw(i).id_assessment);
      v_row.module_code       := v_raw(i).module_code;
      v_row.presentation_code := v_raw(i).presentation_code;
      v_row.assessment_type   := v_raw(i).assessment_type;
      v_row.weight            := TO_NUMBER(v_raw(i).weight);
      IF v_raw(i).due_date IS NULL THEN
        v_row.due_day := v_raw(i).len;
        v_filled := v_filled + 1;
      ELSE
        v_row.due_day := TO_NUMBER(v_raw(i).due_date);
      END IF;
      v_ok.EXTEND;
      v_ok(v_ok.LAST) := v_row;
    END IF;
  END LOOP;

  FORALL i IN 1 .. v_ok.COUNT
    INSERT INTO assessments VALUES v_ok(i);

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('ASSESSMENTS: loaded=' || v_ok.COUNT || ' rejected=' || v_rejected
                       || ' | exam due dates filled from module length=' || v_filled);
END load_assessments;
