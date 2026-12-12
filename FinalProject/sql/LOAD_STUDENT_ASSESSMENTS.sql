--------------------------------------------------------
--  DDL for Procedure LOAD_STUDENT_ASSESSMENTS
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."LOAD_STUDENT_ASSESSMENTS" AS
  CURSOR c IS
    SELECT TRIM(r.id_assessment) AS id_assessment, TRIM(r.id_student) AS id_student,
           TRIM(r.date_submitted) AS date_submitted, TRIM(r.is_banked) AS is_banked,
           TRIM(r.score) AS score, a.assessment_id AS assess_id, s.student_id AS stud_id,
           ROW_NUMBER() OVER (PARTITION BY TRIM(r.id_assessment), TRIM(r.id_student)
                              ORDER BY TRIM(r.date_submitted)) AS rn
    FROM student_assessment_raw r
    LEFT JOIN assessments a ON TO_CHAR(a.assessment_id) = TRIM(r.id_assessment)
    LEFT JOIN students s ON TO_CHAR(s.student_id) = TRIM(r.id_student)
    LEFT JOIN student_assessments sa ON sa.assessment_id = a.assessment_id
                                    AND sa.student_id = s.student_id
    WHERE sa.submission_id IS NULL;

  TYPE t_raw_tab IS TABLE OF c%ROWTYPE;
  TYPE t_row IS RECORD (assessment_id NUMBER, student_id NUMBER, date_submitted NUMBER,
                        is_banked NUMBER, score NUMBER);
  TYPE t_row_tab IS TABLE OF t_row;
  v_raw        t_raw_tab;
  v_ok         t_row_tab;
  v_reason     VARCHAR2(200);
  v_loaded     NUMBER := 0;
  v_rejected   NUMBER := 0;
  v_null_score NUMBER := 0;
BEGIN
  OPEN c;
  LOOP
    FETCH c BULK COLLECT INTO v_raw LIMIT 20000;
    EXIT WHEN v_raw.COUNT = 0;
    v_ok := t_row_tab();

    FOR i IN 1 .. v_raw.COUNT LOOP
      v_reason := NULL;
      IF v_raw(i).assess_id IS NULL THEN
        v_reason := 'Assessment not found';
      ELSIF v_raw(i).stud_id IS NULL THEN
        v_reason := 'Student not found';
      ELSIF v_raw(i).rn > 1 THEN
        v_reason := 'Duplicate submission';
      ELSIF v_raw(i).date_submitted IS NULL
            OR NOT REGEXP_LIKE(v_raw(i).date_submitted, '^-?[0-9]+$') THEN
        v_reason := 'Invalid submission date';
      ELSIF v_raw(i).is_banked IS NULL OR v_raw(i).is_banked NOT IN ('0','1') THEN
        v_reason := 'Invalid banked flag';
      ELSIF v_raw(i).score IS NOT NULL
            AND NOT REGEXP_LIKE(v_raw(i).score, '^[0-9]+(\.[0-9]+)?$') THEN
        v_reason := 'Non-numeric score';
      ELSIF v_raw(i).score IS NOT NULL AND TO_NUMBER(v_raw(i).score) > 100 THEN
        v_reason := 'Score above 100';
      END IF;

      IF v_reason IS NOT NULL THEN
        INSERT INTO load_rejects (source_table, source_key, reason, raw_data)
        VALUES ('STUDENT_ASSESSMENT_RAW',
                v_raw(i).id_assessment || '/' || v_raw(i).id_student, v_reason,
                v_raw(i).id_assessment || ',' || v_raw(i).id_student || ','
                || v_raw(i).date_submitted || ',' || v_raw(i).is_banked
                || ',' || v_raw(i).score);
        v_rejected := v_rejected + 1;
      ELSE
        v_ok.EXTEND;
        v_ok(v_ok.LAST).assessment_id   := v_raw(i).assess_id;
        v_ok(v_ok.LAST).student_id      := v_raw(i).stud_id;
        v_ok(v_ok.LAST).date_submitted  := TO_NUMBER(v_raw(i).date_submitted);
        v_ok(v_ok.LAST).is_banked       := TO_NUMBER(v_raw(i).is_banked);
        v_ok(v_ok.LAST).score           := TO_NUMBER(v_raw(i).score);
        IF v_raw(i).score IS NULL THEN v_null_score := v_null_score + 1; END IF;
      END IF;
    END LOOP;

    FORALL i IN 1 .. v_ok.COUNT
      INSERT INTO student_assessments (assessment_id, student_id, date_submitted,
                                       is_banked, score)
      VALUES (v_ok(i).assessment_id, v_ok(i).student_id, v_ok(i).date_submitted,
              v_ok(i).is_banked, v_ok(i).score);
    v_loaded := v_loaded + v_ok.COUNT;
  END LOOP;
  CLOSE c;

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('STUDENT_ASSESSMENTS: loaded=' || v_loaded || ' rejected=' || v_rejected
                       || ' | blank scores kept as NULL=' || v_null_score);
END load_student_assessments;
