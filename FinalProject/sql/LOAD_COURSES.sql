--------------------------------------------------------
--  DDL for Procedure LOAD_COURSES
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."LOAD_COURSES" AS
  v_loaded   NUMBER := 0;
  v_rejected NUMBER := 0;
BEGIN
  FOR r IN (SELECT TRIM(code_module) AS code_module,
                   TRIM(code_presentation) AS code_presentation,
                   TRIM(module_presentation_length) AS len
            FROM courses_raw) LOOP
    IF r.code_module IS NULL OR r.code_presentation IS NULL
       OR NOT REGEXP_LIKE(r.len, '^[0-9]+$') THEN
      INSERT INTO load_rejects (source_table, source_key, reason, raw_data)
      VALUES ('COURSES_RAW', r.code_module || '/' || r.code_presentation,
              'Missing code or non-numeric length',
              r.code_module || ',' || r.code_presentation || ',' || r.len);
      v_rejected := v_rejected + 1;
    ELSE
      MERGE INTO modules m
      USING (SELECT r.code_module AS c FROM dual) s
      ON (m.module_code = s.c)
      WHEN NOT MATCHED THEN INSERT (module_code) VALUES (s.c);

      MERGE INTO module_presentations p
      USING (SELECT r.code_module AS m, r.code_presentation AS pc FROM dual) s
      ON (p.module_code = s.m AND p.presentation_code = s.pc)
      WHEN MATCHED THEN UPDATE SET p.length_days = TO_NUMBER(r.len)
      WHEN NOT MATCHED THEN INSERT (module_code, presentation_code, length_days)
           VALUES (s.m, s.pc, TO_NUMBER(r.len));
      v_loaded := v_loaded + 1;
    END IF;
  END LOOP;
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('COURSES: loaded=' || v_loaded || ' rejected=' || v_rejected);
END load_courses;
