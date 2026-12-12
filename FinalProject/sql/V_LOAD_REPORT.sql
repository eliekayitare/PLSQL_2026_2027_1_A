--------------------------------------------------------
--  DDL for View V_LOAD_REPORT
--------------------------------------------------------

  CREATE OR REPLACE FORCE EDITIONABLE VIEW "STUDENT_SUPPORT"."V_LOAD_REPORT" ("SOURCE", "RAW_ROWS", "LOADED_ROWS", "REJECTED_ROWS", "NOTE") AS 
  SELECT 'courses' AS source,
       (SELECT COUNT(*) FROM courses_raw) AS raw_rows,
       (SELECT COUNT(*) FROM module_presentations) AS loaded_rows,
       (SELECT COUNT(*) FROM load_rejects WHERE source_table = 'COURSES_RAW') AS rejected_rows,
       'Loaded into modules and module_presentations' AS note
FROM dual
UNION ALL
SELECT 'student_info + registration',
       (SELECT COUNT(*) FROM student_info_raw),
       (SELECT COUNT(*) FROM enrollments),
       (SELECT COUNT(*) FROM load_rejects WHERE source_table = 'STUDENT_INFO_RAW'),
       'Split into ' || (SELECT COUNT(*) FROM students)
         || ' students and enrollments
;
