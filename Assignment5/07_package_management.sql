-- ===========================================
-- SCRIPT  : 07_package_management.sql
-- Purpose : inspect the four packages (status, size, dependencies),
--           recompile registrar_pkg, and retire the standalone
--           functions and procedures from assignment 4.
-- Author  : Karengera Fred | ID: 28372
-- ===========================================

set serveroutput on;
set linesize 200;
column object_name format a25;
column name format a25;
column referenced_name format a25;
column type format a15;

-- 1. The four packages (spec and body), showing status and how many
--    source lines each one has.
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

-- 2. Which packages depend on reg_constants_pkg and reg_util_pkg.
select name, type, referenced_name
from user_dependencies
where referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
and type in ('PACKAGE', 'PACKAGE BODY')
order by referenced_name, name, type;

-- 3. Recompile the registrar_pkg body and confirm it's still VALID.
alter package registrar_pkg compile body;

select object_name, object_type, status
from user_objects
where object_name = 'REGISTRAR_PKG'
order by object_type;

-- 4. Retire the standalone objects from assignment 4.
-- 4a. First confirm no package still references them (expected: no rows).
select name, type, referenced_name, referenced_type
from user_dependencies
where referenced_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                          'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                          'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                          'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
and type in ('PACKAGE', 'PACKAGE BODY');

-- 4b. Drop any that still exist. A plain DROP fails with ORA-04043 on an
--     object that is already gone, so this helper checks user_objects
--     first, skips missing objects and prints a short note for each one.
-- Note: DROP is DDL, so Oracle commits implicitly here. This is a DBA
-- script, not a package procedure, so rule R9 (no commits inside the
-- module) isn't violated.
declare
  procedure drop_if_exists(p_name in varchar2, p_type in varchar2) is
    v_count number;
  begin
    select count(*) into v_count
    from user_objects
    where object_name = upper(p_name)
    and object_type = upper(p_type);

    if v_count = 0 then
      dbms_output.put_line('skip  ' || p_type || ' ' || p_name || ' (does not exist)');
    else
      execute immediate 'drop ' || p_type || ' ' || p_name;
      dbms_output.put_line('drop  ' || p_type || ' ' || p_name);
    end if;
  end;
begin
  -- Procedures first, then the functions they depend on.
  drop_if_exists('PR_RECALCULATE_ALL_GPAS', 'PROCEDURE');
  drop_if_exists('PR_COURSE_REPORT',         'PROCEDURE');
  drop_if_exists('PR_ENROLL_STUDENT',        'PROCEDURE');
  drop_if_exists('PR_RECORD_SCORE',          'PROCEDURE');
  drop_if_exists('PR_RECALCULATE_GPA',       'PROCEDURE');
  drop_if_exists('PR_ROUND_SCORE',           'PROCEDURE');
  drop_if_exists('PR_LOG_ACTION',            'PROCEDURE');
  drop_if_exists('FN_CAN_ENROLL',            'FUNCTION');
  drop_if_exists('FN_STUDENT_AVERAGE',       'FUNCTION');
  drop_if_exists('FN_SEATS_LEFT',            'FUNCTION');
  drop_if_exists('FN_STUDENT_NAME',          'FUNCTION');
  drop_if_exists('FN_LETTER_GRADE',          'FUNCTION');
end;
/

-- 4c. List functions and procedures again - none of the old ones should remain.
select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_type, object_name;

-- And confirm the packages are still valid after the drops.
select object_name, object_type, status
from user_objects
where object_type in ('PACKAGE', 'PACKAGE BODY')
order by object_name, object_type;
