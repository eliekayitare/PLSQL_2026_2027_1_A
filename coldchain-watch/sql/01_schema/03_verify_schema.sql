-- =====================================================================
-- ColdChain Watch - Phase 1: PROOF that the design exists in Oracle (demo step 4)
-- Run as COLDCHAIN. Use Ctrl+Enter on each query (one at a time).
-- =====================================================================

-- Query 1: constraints per table. Every table must have pk = 1.
SELECT table_name,
       COUNT(CASE WHEN constraint_type = 'P' THEN 1 END)                              AS pk,
       COUNT(CASE WHEN constraint_type = 'R' THEN 1 END)                              AS fk,
       COUNT(CASE WHEN constraint_type = 'U' THEN 1 END)                              AS uk,
       COUNT(CASE WHEN constraint_type = 'C' AND generated = 'USER NAME' THEN 1 END)  AS ck
FROM   user_constraints
GROUP  BY table_name
ORDER  BY table_name;

-- Query 2: how many tables do I have? (expected 16)
SELECT COUNT(*) AS total_tables FROM user_tables;

-- Query 3: show every foreign key and which table it points to
SELECT c.table_name, c.constraint_name, p.table_name AS points_to
FROM   user_constraints c
JOIN   user_constraints p ON p.constraint_name = c.r_constraint_name
WHERE  c.constraint_type = 'R'
ORDER  BY c.table_name, c.constraint_name;



