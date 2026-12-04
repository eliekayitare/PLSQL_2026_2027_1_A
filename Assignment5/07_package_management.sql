set serveroutput on;

select
    o.object_name,
    o.object_type,
    o.status,
    count(s.line) as source_lines
from user_objects o
left join user_source s
    on o.object_name = s.name
   and o.object_type = s.type
where o.object_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG', 'REGISTRAR_PKG', 'REPORT_PKG')
  and o.object_type in ('PACKAGE', 'PACKAGE BODY')
group by o.object_name, o.object_type, o.status
order by o.object_name, o.object_type;

select name, type, referenced_name, referenced_type, dependency_type
from user_dependencies
where referenced_name in ('REG_CONSTANTS_PKG', 'REG_UTIL_PKG')
order by referenced_name, name, type;

alter package registrar_pkg compile body;

select object_name, object_type, status
from user_objects
where object_name = 'REGISTRAR_PKG'
  and object_type = 'PACKAGE BODY';

select name, type, referenced_name, referenced_type
from user_dependencies
where referenced_name in (
    'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
    'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
    'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
    'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
order by referenced_name, name;

begin
    for r in (
        select object_name, object_type
        from user_objects
        where object_type in ('FUNCTION', 'PROCEDURE')
          and object_name in (
              'FN_LETTER_GRADE', 'FN_STUDENT_NAME', 'FN_SEATS_LEFT',
              'FN_STUDENT_AVERAGE', 'FN_CAN_ENROLL',
              'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
              'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA', 'PR_RECALCULATE_ALL_GPAS',
              'PR_COURSE_REPORT'
          )
    ) loop
        execute immediate 'drop ' || r.object_type || ' ' || r.object_name;
    end loop;
end;
/

select object_name, object_type, status
from user_objects
order by object_type, object_name;