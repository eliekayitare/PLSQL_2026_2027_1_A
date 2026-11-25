-- author: justine umutoniwase | id: 28782

set serveroutput on size unlimited
set linesize 200
set pagesize 100
column object_name format a25
column name format a25
column referenced_name format a25

select o.object_name,
       o.object_type,
       o.status,
       (select count(*)
        from user_source s
        where s.name = o.object_name
        and s.type = o.object_type) as source_lines
from user_objects o
where o.object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
order by o.object_name, o.object_type;

select name, type, referenced_name, referenced_type
from user_dependencies
where referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
order by referenced_name, name, type;

alter package registrar_pkg compile body;

select object_name, object_type, status
from user_objects
where object_name = 'REGISTRAR_PKG'
order by object_type;

select name, type, referenced_name, referenced_type
from user_dependencies
where referenced_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                          'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                          'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                          'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
order by referenced_name, name;

select count(*) as packages_using_old_objects
from user_dependencies
where type in ('PACKAGE', 'PACKAGE BODY')
and referenced_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                        'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                        'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                        'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT');

declare
    v_used number;
begin
    for r in (select object_name, object_type
              from user_objects
              where object_type in ('FUNCTION', 'PROCEDURE')
              and object_name in ('FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
                                  'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL', 'PR_LOG_ACTION',
                                  'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT', 'PR_RECORD_SCORE',
                                  'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS', 'PR_COURSE_REPORT')
              order by object_type, object_name) loop
        select count(*)
        into v_used
        from user_dependencies
        where referenced_name = r.object_name
        and type in ('PACKAGE', 'PACKAGE BODY');

        if v_used = 0 then
            execute immediate 'drop ' || r.object_type || ' ' || r.object_name;
            dbms_output.put_line('Dropped ' || lower(r.object_type) || ' ' || lower(r.object_name));
        else
            dbms_output.put_line('Kept ' || lower(r.object_name) || ', still used by a package');
        end if;
    end loop;
end;
/

select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
order by object_type, object_name;
