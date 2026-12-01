-- ===========================================
-- script  : package_management
-- purpose : inspect package status, dependencies, source and legacy objects
-- rules   : package validation
-- public  : metadata queries and optional legacy cleanup
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

select object_name,object_type,status
from user_objects
where object_type in ('PACKAGE','PACKAGE BODY')
and object_name in ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
order by object_name,object_type;
select name,type,count(*) source_lines
from user_source
where name in ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
group by name,type
order by name,type;
select name,type,referenced_name,referenced_type
from user_dependencies
where referenced_name in ('REG_CONSTANTS_PKG','REG_UTIL_PKG')
order by name,referenced_name;
alter package registrar_pkg compile body;
select object_name,object_type,status
from user_objects
where object_name in ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG');



select name, type, referenced_name, referenced_type
from user_dependencies
where referenced_name in (
    'FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
    'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT', 'PR_LOG_ACTION',
    'PR_RECALCULATE_ALL_GPAS', 'PR_RECALCULATE_GPA',
    'PR_RECORD_SCORE', 'PR_ROUND_SCORE'
)
order by name, referenced_name;



select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;
