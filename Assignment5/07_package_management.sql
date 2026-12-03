-- INSY 8311 - Assignment 5: Registrar Module 2.0
-- Phase 5.2: Package management (script for the database administrator)
-- Author: Rugema Bill Gates | ID: 28293

set serveroutput on;
set linesize 200;
column object_name format a25;
column name format a25;
column referenced_name format a25;
column type format a15;

-- 1. the four packages (specification and body), status and number of source lines
select o.object_name,
       o.object_type,
       o.status,
       (select count(*)
        from user_source s
        where s.name = o.object_name
        and s.type = o.object_type) as source_lines
from user_objects o
where o.object_type in ('PACKAGE', 'PACKAGE BODY')
and o.object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
order by o.object_name, o.object_type;


-- 2. which packages depend on reg_constants_pkg and reg_util_pkg
select name, type, referenced_name
from user_dependencies
where referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
and type in ('PACKAGE', 'PACKAGE BODY')
order by referenced_name, name, type;


-- 3. recompile the body of registrar_pkg and show it is still VALID
alter package registrar_pkg compile body;

select object_name, object_type, status
from user_objects
where object_name = 'REGISTRAR_PKG'
order by object_type;


-- 4. retire the old standalone assignment 4 objects
-- 4a. first show that no package still uses them (expected: no rows)
select name, type, referenced_name, referenced_type
from user_dependencies
where referenced_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                          'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                          'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                          'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
and type in ('PACKAGE', 'PACKAGE BODY');

-- 4b. drop them (procedures first, then the functions they used)
-- note: DROP is DDL, so Oracle commits by itself here; this is the DBA script,
-- not a package, so rule R9 is not broken
drop procedure pr_recalculate_all_gpas;
drop procedure pr_course_report;
drop procedure pr_enroll_student;
drop procedure pr_record_score;
drop procedure pr_recalculate_gpa;
drop procedure pr_round_score;
drop procedure pr_log_action;
drop function fn_can_enroll;
drop function fn_student_average;
drop function fn_seats_left;
drop function fn_student_name;
drop function fn_letter_grade;

-- 4c. list the functions and procedures again (expected: none of the old ones)
select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;

-- and the packages are still valid after the drops
select object_name, object_type, status
from user_objects
where object_type in ('PACKAGE', 'PACKAGE BODY')
order by object_name, object_type;
