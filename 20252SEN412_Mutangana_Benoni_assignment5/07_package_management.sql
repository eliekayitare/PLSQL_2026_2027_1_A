SELECT o.object_name,o.object_type,o.status,(SELECT COUNT(*) FROM user_source s WHERE s.name=o.object_name AND s.type=o.object_type) source_lines FROM user_objects o WHERE o.object_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG') ORDER BY 1,2;
SELECT name,type,referenced_name FROM user_dependencies WHERE referenced_name IN ('REG_CONSTANTS_PKG','REG_UTIL_PKG') ORDER BY 1,2;
ALTER PACKAGE registrar_pkg COMPILE BODY;
SHOW ERRORS PACKAGE BODY registrar_pkg
SELECT object_name,object_type,status FROM user_objects WHERE object_name='REGISTRAR_PKG';
SELECT name,type,referenced_name,referenced_type FROM user_dependencies WHERE referenced_type IN ('FUNCTION','PROCEDURE');
-- Review the following candidates against Assignment 4 before executing any DROP.
SELECT 'DROP '||object_type||' "'||object_name||'";' AS review_drop_command FROM user_objects o WHERE object_type IN ('FUNCTION','PROCEDURE') AND object_name IN ('LETTER_GRADE','ROUND_SCORE','STUDENT_NAME','SEATS_LEFT','FORMAT_RWF','ENROLL_STUDENT','RECORD_SCORE','RECALCULATE_GPA','STUDENT_TRANSCRIPT','COURSE_REPORT','CAN_ENROLL','LOG_ACTION','TUITION_FOR_STUDENT','TUITION_FOR_CREDITS') AND NOT EXISTS (SELECT 1 FROM user_dependencies d WHERE d.referenced_name=o.object_name AND d.referenced_type=o.object_type AND d.referenced_owner=USER);
SELECT object_name,object_type,status FROM user_objects WHERE object_type IN ('FUNCTION','PROCEDURE','PACKAGE','PACKAGE BODY') ORDER BY 1,2;
