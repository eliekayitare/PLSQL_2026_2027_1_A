-- ===========================================
-- SCRIPT  : 07_package_management.sql
-- Purpose : Phase 5 - package management for the database administrator
-- Author  : Kelly Tuyisenge | ID: 28417
-- ===========================================
set serveroutput on size unlimited
set linesize 220
column object_name format a22
column object_type format a14
column name format a22
column type format a14
column referenced_name format a22
column referenced_type format a14

prompt 1. the four packages, status and source lines
select o.object_name, o.object_type, o.status,
       nvl(s.src_lines, 0) as source_lines
from user_objects o
left join (select name, type, count(*) as src_lines
           from user_source
           group by name, type) s
       on s.name = o.object_name
      and s.type = o.object_type
where o.object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                        'REGISTRAR_PKG', 'REPORT_PKG')
order by o.object_name, o.object_type;

prompt 2. packages that depend on reg_constants_pkg and reg_util_pkg
select name, type, referenced_name, referenced_type
from user_dependencies
where referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
  and name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
               'REGISTRAR_PKG', 'REPORT_PKG')
order by referenced_name, name, type;

prompt 3. recompile registrar_pkg body and check it is still valid
alter package registrar_pkg compile body;

select object_name, object_type, status
from user_objects
where object_name = 'REGISTRAR_PKG'
order by object_type;

prompt 4. do any packages still use the old standalone routines? (expect no rows)
select name, type, referenced_name, referenced_type
from user_dependencies
where name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
               'REGISTRAR_PKG', 'REPORT_PKG')
  and referenced_name in ('FN_CAN_ENROLL', 'FN_LETTER_GRADE', 'FN_SEATS_LEFT',
                          'FN_STUDENT_AVERAGE', 'FN_STUDENT_NAME',
                          'PR_COURSE_REPORT', 'PR_ENROLL_STUDENT',
                          'PR_LOG_ACTION', 'PR_RECALCULATE_ALL_GPAS',
                          'PR_RECALCULATE_GPA', 'PR_RECORD_SCORE',
                          'PR_ROUND_SCORE');

prompt 5. retire the old assignment 4 functions and procedures
begin
    for r in (select object_name, object_type
              from user_objects
              where object_name in ('FN_CAN_ENROLL', 'FN_LETTER_GRADE',
                                    'FN_SEATS_LEFT', 'FN_STUDENT_AVERAGE',
                                    'FN_STUDENT_NAME', 'PR_COURSE_REPORT',
                                    'PR_ENROLL_STUDENT', 'PR_LOG_ACTION',
                                    'PR_RECALCULATE_ALL_GPAS',
                                    'PR_RECALCULATE_GPA', 'PR_RECORD_SCORE',
                                    'PR_ROUND_SCORE')
                and object_type in ('FUNCTION', 'PROCEDURE'))
    loop
        execute immediate 'drop ' || r.object_type || ' ' || r.object_name;
        dbms_output.put_line('dropped ' || r.object_type || ' ' || r.object_name);
    end loop;
end;
/

prompt 6. objects in the schema after the cleanup
select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
order by object_type, object_name;
