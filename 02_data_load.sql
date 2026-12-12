SET SERVEROUTPUT ON SIZE UNLIMITED
SET PAGESIZE 100
SET LINESIZE 200

PROMPT === 2.1 Staging and final row counts ===

SELECT 'CUSTOMERS' AS dataset,
       (SELECT COUNT(*) FROM stg_customers) AS staging_rows,
       (SELECT COUNT(*) FROM customers) AS final_rows
FROM dual
UNION ALL
SELECT 'ORDERS',
       (SELECT COUNT(*) FROM stg_orders),
       (SELECT COUNT(*) FROM orders)
FROM dual
UNION ALL
SELECT 'ORDER_ITEMS',
       (SELECT COUNT(*) FROM stg_order_items),
       (SELECT COUNT(*) FROM order_items)
FROM dual
UNION ALL
SELECT 'ORDER_REVIEWS',
       (SELECT COUNT(*) FROM stg_order_reviews),
       (SELECT COUNT(*) FROM order_reviews)
FROM dual
UNION ALL
SELECT 'PRODUCTS',
       (SELECT COUNT(*) FROM stg_products),
       (SELECT COUNT(*) FROM products)
FROM dual
UNION ALL
SELECT 'SELLERS',
       (SELECT COUNT(*) FROM stg_sellers),
       (SELECT COUNT(*) FROM sellers)
FROM dual
ORDER BY 1;

PROMPT === 2.2 Loader status ===

SELECT object_type, status
FROM user_objects
WHERE object_name = 'PKG_LOAD'
  AND object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER BY object_type;

PROMPT === 2.3 Recorded load rejects ===

SELECT COUNT(*) AS recorded_rejects
FROM load_rejects;

PROMPT === 2.4 Rejected rows by run and reason ===

SELECT load_run_id,
       source_table,
       reject_reason,
       COUNT(*) AS rejected_rows
FROM load_rejects
GROUP BY load_run_id, source_table, reject_reason
ORDER BY load_run_id DESC, source_table, reject_reason;