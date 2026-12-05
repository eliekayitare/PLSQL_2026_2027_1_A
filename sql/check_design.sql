-- Shows each table's keys and checks, which table links to which, and every trigger with its event and table.

SET LINESIZE 200 PAGESIZE 100
COLUMN table_name      FORMAT A20
COLUMN child_table     FORMAT A20
COLUMN parent_table    FORMAT A20
COLUMN constraint_name FORMAT A25

SELECT t.table_name,
       COUNT(CASE WHEN c.constraint_type = 'P' THEN 1 END) AS primary_keys,
       COUNT(CASE WHEN c.constraint_type = 'R' THEN 1 END) AS foreign_keys,
       COUNT(CASE WHEN c.constraint_type = 'C'
                   AND c.search_condition_vc NOT LIKE '%IS NOT NULL' THEN 1 END) AS check_constraints,
       COUNT(CASE WHEN c.constraint_type = 'U' THEN 1 END) AS unique_keys
FROM   user_tables t
LEFT JOIN user_constraints c ON c.table_name = t.table_name
WHERE  t.table_name NOT LIKE 'STG%'
GROUP BY t.table_name
ORDER BY t.table_name;

SELECT c.table_name  AS child_table,
       c.constraint_name,
       p.table_name  AS parent_table
FROM   user_constraints c
JOIN   user_constraints p ON p.constraint_name = c.r_constraint_name
WHERE  c.constraint_type = 'R'
ORDER BY c.table_name, p.table_name;

COLUMN trigger_name     FORMAT A22
COLUMN trigger_type     FORMAT A16
COLUMN triggering_event FORMAT A26

SELECT trigger_name, trigger_type, triggering_event, table_name, status
FROM   user_triggers
ORDER BY table_name, trigger_name;
