-- ===========================================
-- script  : 07_package_management.sql
-- phase   : 5.2 - package management for the database administrator
-- author  : [Alliance] | id: [28756]
-- ===========================================
set serveroutput on size unlimited
set linesize 200
column object_name format a22
column object_type format a14
column name        format a22
column type        format a14
column referenced_name format a22
column referenced_type format a14

-- 1. the four packages, specification and body, with status and source lines
select o.object_name,
       o.object_type,
       o.status,
       nvl(s.source_lines, 0) as source_lines
  from user_objects o
  left join (select name, type, count(*) as source_lines
               from user_source
              group by name, type) s
    on s.name = o.object_name
   and s.type = o.object_type
 where o.object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                         'REGISTRAR_PKG', 'REPORT_PKG')
   and o.object_type in ('PACKAGE', 'PACKAGE BODY')
 order by o.object_name, o.object_type;

-- 2. which packages depend on reg_constants_pkg and reg_util_pkg
select referenced_name, name as dependent_name, type as dependent_type
  from user_dependencies
 where referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
   and referenced_owner = user
 order by referenced_name, name, type;

-- 3. recompile the body of registrar_pkg and show that it is still valid
alter package registrar_pkg compile body;

select object_name, object_type, status, last_ddl_time
  from user_objects
 where object_name = 'REGISTRAR_PKG'
 order by object_type;

-- 4. retire the old standalone assignment 4 functions and procedures
-- 4a. what exists now
select object_name, object_type, status
  from user_objects
 where object_type in ('FUNCTION', 'PROCEDURE')
 order by object_type, object_name;

-- 4b. does any package still use a standalone function or procedure?
-- (no rows = safe to drop)
select d.name as package_name, d.type as package_type,
       d.referenced_name as standalone_object, d.referenced_type
  from user_dependencies d
 where d.type in ('PACKAGE', 'PACKAGE BODY')
   and d.referenced_owner = user
   and d.referenced_type in ('FUNCTION', 'PROCEDURE')
 order by d.name, d.referenced_name;

-- 4c. drop every standalone function and procedure that no package uses
-- (read the list in 4a first: only drop what belongs to assignment 4)
declare
  v_in_use number;
begin
  for o in (select object_name, object_type
              from user_objects
             where object_type in ('FUNCTION', 'PROCEDURE')
             order by object_type, object_name)
  loop
    select count(*)
      into v_in_use
      from user_dependencies
     where referenced_name  = o.object_name
       and referenced_owner = user
       and type in ('PACKAGE', 'PACKAGE BODY');

    if v_in_use = 0 then
      execute immediate 'drop ' || o.object_type || ' "' || o.object_name || '"';
      dbms_output.put_line('dropped ' || o.object_type || ' ' || o.object_name);
    else
      dbms_output.put_line('kept ' || o.object_type || ' ' || o.object_name
                           || ' (used by a package)');
    end if;
  end loop;
end;
/

-- 4d. list user_objects again
select object_name, object_type, status
  from user_objects
 where object_type in ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
 order by object_type, object_name;