column object_name format a25
column object_type format a20
column status format a10

select object_name, object_type, status
from user_objects
where object_name in ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')

order by object_name, object_type;

column name format a25
column type format a20

select name, type, count(*) as total_lines
from user_source
where name in ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')

group by name, type

order by name, type;

column name format a25
column type format a15
column referenced_name format a25
column referenced_type format a15

select name, type, referenced_name, referenced_type
from user_dependencies
where name in ('REG_CONSTANTS_PKG','REG_UTIL_PKG','REGISTRAR_PKG','REPORT_PKG')
and referenced_owner = user

order by name, referenced_name;