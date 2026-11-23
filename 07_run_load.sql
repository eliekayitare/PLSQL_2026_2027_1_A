-- 07_run_load.sql
-- Step 3.6b: test the role checks, run the one-time load, and check the results.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).
--
-- Note: the data can only be loaded once. If TRADE_RECORDS already has rows,
-- the real load stops with ORA-20010 "The data is already loaded".

SET SERVEROUTPUT ON SIZE UNLIMITED

-- Test 1 (rule 6): inactive account, must be refused with ORA-20002
EXEC load_pkg.run_full_load('maker2');

-- Test 2 (rule 5): wrong role, must be refused with ORA-20003
EXEC load_pkg.run_full_load('policy1');

-- Test 3: unknown user, must be refused with ORA-20001
EXEC load_pkg.run_full_load('nobody');

-- The real load, by the database manager (takes about 1-2 minutes, then prints the load report)
EXEC load_pkg.run_full_load('dbmanager');

-- Check: rows in each table after the load
-- Expected: 212,787 | 29,227 | 224 | 1,222 | 3,494 | 11 | 12 | 3 | 3
SELECT (SELECT COUNT(*) FROM trade_records)        AS trade_records,
       (SELECT COUNT(*) FROM world_totals)         AS world_totals,
       (SELECT COUNT(*) FROM countries)            AS countries,
       (SELECT COUNT(*) FROM products)             AS products,
       (SELECT COUNT(*) FROM product_descriptions) AS product_names,
       (SELECT COUNT(*) FROM quantity_units)       AS units,
       (SELECT COUNT(*) FROM periods)              AS periods,
       (SELECT COUNT(*) FROM flow_types)           AS flows,
       (SELECT COUNT(*) FROM classifications)      AS hs_versions
FROM   dual;

-- Reprint the load report at any time (batch 1 is the completed load)
EXEC load_pkg.print_load_report(1);
