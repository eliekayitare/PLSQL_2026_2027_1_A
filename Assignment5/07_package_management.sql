-- =====================================================================
-- 07_package_management.sql  (Phase 5.2)
-- Purpose : DBA view of the registrar module: package status and
--           size, dependencies, a body recompile, and retiring the
--           old Assignment 4 standalone functions and procedures.
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- =====================================================================
set serveroutput on size unlimited

-- ---------------------------------------------------------------------
-- 1. The four packages (spec and body), status and source line counts
-- ---------------------------------------------------------------------
select o.object_name,
       o.object_type,
       o.status,
       o.last_ddl_time,
       (select count(*)
          from user_source s
         where s.name = o.object_name
           and s.type = o.object_type) as source_lines
  from user_objects o
 where o.object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG',
                         'REGISTRAR_PKG', 'REPORT_PKG')
   and o.object_type in ('PACKAGE', 'PACKAGE BODY')
 order by o.object_name, o.object_type;

-- ---------------------------------------------------------------------
-- 2. Who depends on reg_constants_pkg and reg_util_pkg
-- ---------------------------------------------------------------------
select referenced_name as used_package,
       name            as used_by,
       type            as used_by_type
  from user_dependencies
 where referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
   and referenced_type = 'PACKAGE'
 order by referenced_name, name, type;

-- ---------------------------------------------------------------------
-- 3. Recompile registrar_pkg's body and show it is still VALID
-- ---------------------------------------------------------------------
alter package registrar_pkg compile body;

select object_name, object_type, status, last_ddl_time
  from user_objects
 where object_name = 'REGISTRAR_PKG'
 order by object_type;

-- ---------------------------------------------------------------------
-- 4. Retire the Assignment 4 standalone objects
-- 4a. Which of them exist right now
-- ---------------------------------------------------------------------
select object_name, object_type, status
  from user_objects
 where object_type in ('FUNCTION', 'PROCEDURE')
 order by object_type, object_name;

-- 4b. Proof that no package uses them (expected: no rows)
select d.name            as package_name,
       d.type            as package_part,
       d.referenced_name as old_object,
       d.referenced_type as old_type
  from user_dependencies d
 where d.type in ('PACKAGE', 'PACKAGE BODY')
   and d.referenced_type in ('FUNCTION', 'PROCEDURE')
   and d.referenced_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                             'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'TEST_BOOLEAN',
                             'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                             'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                             'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

-- 4c. Drop them. Only objects that exist and that no package uses are
--     dropped, so the script also runs on a fresh database.
begin
  for r in (select o.object_name, o.object_type
              from user_objects o
             where o.object_type in ('FUNCTION', 'PROCEDURE')
               and o.object_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                                     'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'TEST_BOOLEAN',
                                     'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
                                     'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA',
                                     'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
               and not exists (select 1
                                 from user_dependencies d
                                where d.referenced_name = o.object_name
                                  and d.type in ('PACKAGE', 'PACKAGE BODY'))
             order by o.object_type, o.object_name) loop
    execute immediate 'drop ' || r.object_type || ' ' || r.object_name;
    dbms_output.put_line('Dropped ' || lower(r.object_type) || ' ' || r.object_name);
  end loop;
end;
/

-- 4d. USER_OBJECTS again: only the packages (and tables, sequences) remain
select object_name, object_type, status
  from user_objects
 where object_type in ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
 order by object_type, object_name;
