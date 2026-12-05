
SELECT
    TABLE_NAME,
    COUNT(CASE WHEN CONSTRAINT_TYPE = 'P' THEN 1 END) PK,
    COUNT(CASE WHEN CONSTRAINT_TYPE = 'R' THEN 1 END) FK,
    COUNT(CASE WHEN CONSTRAINT_TYPE = 'C' THEN 1 END) CHK
FROM ALL_CONSTRAINTS
WHERE OWNER = 'LILIANE_PROJECT_28838'
  AND TABLE_NAME IN (
      'DEPARTMENTS',
      'PROGRAMMES',
      'STUDENTS',
      'COURSES',
      'COURSE_OFFERINGS',
      'ENROLLMENTS',
      'EXAMS',
      'EXAM_ATTENDANCE',
      'EXAM_RESULTS',
      'ROLES',
      'USERS',
      'AUDIT_LOG'
  )
GROUP BY TABLE_NAME
ORDER BY TABLE_NAME;
output:


TABLE_NAME                                                                                                                               PK         FK        CHK
-------------------------------------------------------------------------------------------------------------------------------- ---------- ---------- ----------
AUDIT_LOG                                                                                                                                 1          1          4
COURSES                                                                                                                                   1          1          4
COURSE_OFFERINGS                                                                                                                          1          1          4
DEPARTMENTS                                                                                                                               1          0          3
ENROLLMENTS                                                                                                                               1          2          3
EXAMS                                                                                                                                     1          1          3
EXAM_ATTENDANCE                                                                                                                           1          2          4
EXAM_RESULTS                                                                                                                              1          2          5
PROGRAMMES                                                                                                                                1          1          4
ROLES                                                                                                                                     1          0          3
STUDENTS                                                                                                                                  1          1          6

TABLE_NAME                                                                                                                               PK         FK        CHK
-------------------------------------------------------------------------------------------------------------------------------- ---------- ---------- ----------
USERS                                                                                                                                     1          1          3

12 rows selected. 

