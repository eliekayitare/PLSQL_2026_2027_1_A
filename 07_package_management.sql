-- Name: NZIZA Ian | ID: 29188

SET SERVEROUTPUT ON

SELECT o.object_name,
       o.object_type,
       o.status,
       (SELECT COUNT(*)
        FROM user_source s
        WHERE s.name = o.object_name
          AND s.type = o.object_type) AS source_lines
FROM user_objects o
WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
  AND o.object_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
ORDER BY o.object_name, o.object_type;

SELECT name,
       type,
       referenced_name,
       referenced_type
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND referenced_name IN ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
ORDER BY referenced_name, name, type;

ALTER PACKAGE registrar_pkg COMPILE BODY;

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG'
ORDER BY object_type;

SELECT name,
       type,
       referenced_name
FROM user_dependencies
WHERE type IN ('PACKAGE', 'PACKAGE BODY')
  AND referenced_type IN ('FUNCTION', 'PROCEDURE')
  AND referenced_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                          'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                          'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
ORDER BY name, referenced_name;

BEGIN
    FOR r IN (SELECT object_name,
                     object_type
              FROM user_objects
              WHERE object_type IN ('FUNCTION', 'PROCEDURE')
                AND object_name IN ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
                                    'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                                    'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
              ORDER BY object_type, object_name)
    LOOP
        EXECUTE IMMEDIATE 'DROP ' || r.object_type || ' ' || r.object_name;
        DBMS_OUTPUT.PUT_LINE('Dropped ' || r.object_type || ' ' || r.object_name);
    END LOOP;
END;
/

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
ORDER BY object_type, object_name;
