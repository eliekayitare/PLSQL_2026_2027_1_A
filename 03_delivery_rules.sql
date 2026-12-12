-- 03_delivery_rules.sql
-- Late deliveries, SLA breaches, seller penalties, and review flags

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 180
SET LONG 10000
SET LONGCHUNKSIZE 10000

CREATE OR REPLACE PACKAGE pkg_delivery_rules AS
    FUNCTION delay_days(
        p_actual    IN TIMESTAMP,
        p_estimated IN TIMESTAMP
    ) RETURN NUMBER DETERMINISTIC;
END pkg_delivery_rules;
/

CREATE OR REPLACE PACKAGE BODY pkg_delivery_rules AS
    FUNCTION delay_days(
        p_actual    IN TIMESTAMP,
        p_estimated IN TIMESTAMP
    ) RETURN NUMBER DETERMINISTIC IS
        l_delay INTERVAL DAY(9) TO SECOND(6);
    BEGIN
        IF p_actual IS NULL OR p_estimated IS NULL THEN
            RETURN NULL;
        END IF;

        IF p_actual <= p_estimated THEN
            RETURN 0;
        END IF;

        l_delay := p_actual - p_estimated;

        RETURN CEIL(
            EXTRACT(DAY FROM l_delay)
            + EXTRACT(HOUR FROM l_delay) / 24
            + EXTRACT(MINUTE FROM l_delay) / 1440
            + EXTRACT(SECOND FROM l_delay) / 86400
        );
    END delay_days;
END pkg_delivery_rules;
/

SHOW ERRORS PACKAGE BODY pkg_delivery_rules

PROMPT === 3.1 Verify delivery rule boundaries ===

DECLARE
    l_estimated CONSTANT TIMESTAMP := TIMESTAMP '2018-06-01 00:00:00';

    PROCEDURE assert_delay(
        p_test     IN VARCHAR2,
        p_actual   IN TIMESTAMP,
        p_expected IN NUMBER
    ) IS
        l_result NUMBER;
    BEGIN
        l_result := pkg_delivery_rules.delay_days(p_actual, l_estimated);

        IF (l_result IS NULL AND p_expected IS NOT NULL)
           OR (l_result IS NOT NULL AND p_expected IS NULL)
           OR l_result <> p_expected THEN
            RAISE_APPLICATION_ERROR(-20030, 'Failed: ' || p_test);
        END IF;

        DBMS_OUTPUT.PUT_LINE('PASS: ' || p_test);
    END assert_delay;

BEGIN
    assert_delay('Early delivery returns 0',
                 TIMESTAMP '2018-05-31 23:59:59', 0);
    assert_delay('Exact deadline returns 0',
                 TIMESTAMP '2018-06-01 00:00:00', 0);
    assert_delay('One second late returns 1',
                 TIMESTAMP '2018-06-01 00:00:01', 1);
    assert_delay('Exactly 24 hours late returns 1',
                 TIMESTAMP '2018-06-02 00:00:00', 1);
    assert_delay('24 hours plus one second returns 2',
                 TIMESTAMP '2018-06-02 00:00:01', 2);
    assert_delay('Missing actual timestamp returns NULL', NULL, NULL);
END;
/

PROMPT === 3.2 Verify results on loaded Olist orders ===

WITH delivered_orders AS (
    SELECT pkg_delivery_rules.delay_days(
               order_delivered_customer_date,
               order_estimated_delivery_date
           ) AS delay_days
    FROM orders
    WHERE order_status = 'delivered'
)
SELECT COUNT(*) AS delivered_orders,
       COUNT(CASE WHEN delay_days = 0 THEN 1 END) AS on_time_orders,
       COUNT(CASE WHEN delay_days > 0 THEN 1 END) AS late_orders,
       COUNT(CASE WHEN delay_days IS NULL THEN 1 END) AS unclassifiable
FROM delivered_orders;

PROMPT === 3.3 Inspect the existing rule tables ===

SELECT table_name, column_name, data_type, nullable
FROM user_tab_columns
WHERE table_name IN (
    'DELIVERY_SLA_BREACHES',
    'SELLER_PENALTIES',
    'SELLER_REVIEW_FLAGS'
)
ORDER BY table_name, column_id;

PROMPT === 3.4 Preview seller SLA breaches ===

WITH seller_orders AS (
    SELECT order_id, seller_id, SUM(price) AS item_subtotal
    FROM order_items
    GROUP BY order_id, seller_id
),
late_deliveries AS (
    SELECT so.order_id,
           so.seller_id,
           so.item_subtotal,
           o.order_delivered_customer_date AS actual_delivery_date,
           pkg_delivery_rules.delay_days(
               o.order_delivered_customer_date,
               o.order_estimated_delivery_date
           ) AS delay_days
    FROM seller_orders so
    JOIN orders o ON o.order_id = so.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date > o.order_estimated_delivery_date
),
numbered_breaches AS (
    SELECT d.*,
           COUNT(*) OVER (
               PARTITION BY seller_id
               ORDER BY actual_delivery_date
               RANGE BETWEEN INTERVAL '30' DAY PRECEDING AND CURRENT ROW
           )
           - ROW_NUMBER() OVER (
               PARTITION BY seller_id, actual_delivery_date
               ORDER BY order_id DESC
           ) + 1 AS rolling_30d_breach_num
    FROM late_deliveries d
)
SELECT order_id,
       seller_id,
       actual_delivery_date,
       delay_days,
       item_subtotal,
       rolling_30d_breach_num
FROM numbered_breaches
ORDER BY actual_delivery_date, seller_id, order_id
FETCH FIRST 20 ROWS ONLY;

PROMPT === 3.5 Check SLA breach table setup ===

SELECT DBMS_METADATA.GET_DDL(
           'TABLE', 'DELIVERY_SLA_BREACHES', USER
       ) AS table_ddl
FROM dual;

SELECT sequence_name
FROM user_sequences
ORDER BY sequence_name;

SELECT trigger_name, triggering_event, status
FROM user_triggers
WHERE table_name = 'DELIVERY_SLA_BREACHES'
ORDER BY trigger_name;

PROMPT === 3.6 Record historical SLA breaches ===

BEGIN
    MERGE INTO delivery_sla_breaches target
    USING (
        WITH seller_orders AS (
            SELECT DISTINCT order_id, seller_id
            FROM order_items
        ),
        late_deliveries AS (
            SELECT so.order_id,
                   so.seller_id,
                   o.order_estimated_delivery_date AS estimated_delivery_date,
                   o.order_delivered_customer_date AS actual_delivery_date,
                   pkg_delivery_rules.delay_days(
                       o.order_delivered_customer_date,
                       o.order_estimated_delivery_date
                   ) AS delay_days
            FROM seller_orders so
            JOIN orders o ON o.order_id = so.order_id
            WHERE o.order_status = 'delivered'
              AND o.order_delivered_customer_date
                  > o.order_estimated_delivery_date
        )
        SELECT d.*,
               COUNT(*) OVER (
                   PARTITION BY seller_id
                   ORDER BY actual_delivery_date
                   RANGE BETWEEN INTERVAL '30' DAY PRECEDING AND CURRENT ROW
               )
               - ROW_NUMBER() OVER (
                   PARTITION BY seller_id, actual_delivery_date
                   ORDER BY order_id DESC
               ) + 1 AS rolling_30d_breach_num
        FROM late_deliveries d
    ) source
    ON (target.order_id = source.order_id
        AND target.seller_id = source.seller_id)
    WHEN NOT MATCHED THEN
        INSERT (
            order_id, seller_id, estimated_delivery_date,
            actual_delivery_date, delay_days, rolling_30d_breach_num
        )
        VALUES (
            source.order_id, source.seller_id, source.estimated_delivery_date,
            source.actual_delivery_date, source.delay_days,
            source.rolling_30d_breach_num
        );

    DBMS_OUTPUT.PUT_LINE('New SLA breaches recorded: ' || SQL%ROWCOUNT);
    COMMIT;
END;
/

SELECT COUNT(*) AS seller_breaches,
       COUNT(DISTINCT order_id) AS distinct_late_orders,
       COUNT(CASE WHEN rolling_30d_breach_num <= 2 THEN 1 END) AS warning_tier,
       COUNT(CASE WHEN rolling_30d_breach_num BETWEEN 3 AND 5 THEN 1 END)
           AS standard_tier,
       COUNT(CASE WHEN rolling_30d_breach_num >= 6 THEN 1 END) AS severe_tier
FROM delivery_sla_breaches;

PROMPT === 3.7 Preview seller penalties ===

WITH seller_subtotals AS (
    SELECT order_id, seller_id, SUM(price) AS item_subtotal
    FROM order_items
    GROUP BY order_id, seller_id
),
penalty_preview AS (
    SELECT CASE
               WHEN b.rolling_30d_breach_num <= 2 THEN 'WARNING'
               WHEN b.rolling_30d_breach_num <= 5 THEN 'STANDARD'
               ELSE 'SEVERE'
           END AS penalty_tier,
           CASE
               WHEN b.rolling_30d_breach_num <= 2 THEN 0
               WHEN b.rolling_30d_breach_num <= 5
                   THEN ROUND(s.item_subtotal * 0.05, 2)
               ELSE ROUND(s.item_subtotal * 0.10, 2)
           END AS base_charge,
           CASE
               WHEN b.rolling_30d_breach_num >= 6
                   THEN GREATEST(b.delay_days - 3, 0)
               ELSE 0
           END AS extra_fee_days
    FROM delivery_sla_breaches b
    JOIN seller_subtotals s
      ON s.order_id = b.order_id
     AND s.seller_id = b.seller_id
)
SELECT penalty_tier,
       COUNT(*) AS breach_count,
       SUM(base_charge) AS base_charge_brl,
       SUM(extra_fee_days) AS extra_fee_days
FROM penalty_preview
GROUP BY penalty_tier
ORDER BY MIN(
    CASE penalty_tier
        WHEN 'WARNING' THEN 1
        WHEN 'STANDARD' THEN 2
        ELSE 3
    END
);

SELECT DBMS_METADATA.GET_DDL(
           'TABLE', 'SELLER_PENALTIES', USER
       ) AS table_ddl
FROM dual;

PROMPT === 3.8 Record seller penalties ===

SET VERIFY OFF

ACCEPT daily_fee_brl NUMBER PROMPT 'Enter the flat fee per extra day in BRL: '

DECLARE
    l_daily_fee NUMBER := &daily_fee_brl;
    l_inserted  PLS_INTEGER;
BEGIN
    IF l_daily_fee IS NULL
       OR l_daily_fee <= 0
       OR l_daily_fee <> ROUND(l_daily_fee, 2) THEN
        RAISE_APPLICATION_ERROR(
            -20031, 'Enter a positive BRL daily fee with up to two decimal places.'
        );
    END IF;

    LOCK TABLE seller_penalties IN EXCLUSIVE MODE NOWAIT;

    MERGE INTO seller_penalties p
    USING (
        WITH seller_subtotals AS (
            SELECT order_id, seller_id, SUM(price) AS item_subtotal
            FROM order_items
            GROUP BY order_id, seller_id
        )
        SELECT b.breach_id,
               b.order_id,
               b.seller_id,
               s.item_subtotal,
               CASE
                   WHEN b.rolling_30d_breach_num <= 2 THEN 'WARNING_GRACE'
                   WHEN b.rolling_30d_breach_num <= 5 THEN 'STANDARD_5PCT'
                   ELSE 'SEVERE_10PCT'
               END AS penalty_tier,
               CASE
                   WHEN b.rolling_30d_breach_num <= 2 THEN 0
                   WHEN b.rolling_30d_breach_num <= 5
                       THEN ROUND(s.item_subtotal * 0.05, 2)
                   ELSE ROUND(s.item_subtotal * 0.10, 2)
                        + GREATEST(b.delay_days - 3, 0) * l_daily_fee
               END AS penalty_amount,
               CASE
                   WHEN b.rolling_30d_breach_num <= 2 THEN 'WAIVED_WARNING'
                   ELSE 'ASSESSED'
               END AS penalty_status
        FROM delivery_sla_breaches b
        JOIN seller_subtotals s
          ON s.order_id = b.order_id
         AND s.seller_id = b.seller_id
    ) src
    ON (p.breach_id = src.breach_id)
    WHEN NOT MATCHED THEN
        INSERT (
            breach_id, seller_id, order_id, penalty_tier,
            item_subtotal, penalty_amount, penalty_status
        )
        VALUES (
            src.breach_id, src.seller_id, src.order_id, src.penalty_tier,
            src.item_subtotal, src.penalty_amount, src.penalty_status
        );

    l_inserted := SQL%ROWCOUNT;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('New penalty records: ' || l_inserted);
END;
/

UNDEFINE daily_fee_brl

SELECT penalty_tier,
       penalty_status,
       COUNT(*) AS record_count,
       SUM(penalty_amount) AS total_brl
FROM seller_penalties
GROUP BY penalty_tier, penalty_status
ORDER BY penalty_tier, penalty_status;

PROMPT === 3.9 Preview seller review flags ===

WITH seller_orders AS (
    SELECT DISTINCT order_id, seller_id
    FROM order_items
),
seller_performance AS (
    SELECT so.seller_id,
           COUNT(*) AS total_orders,
           COUNT(
               CASE
                   WHEN o.order_delivered_customer_date
                        <= o.order_estimated_delivery_date THEN 1
               END
           ) AS on_time_orders
    FROM seller_orders so
    JOIN orders o ON o.order_id = so.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
      AND o.order_estimated_delivery_date IS NOT NULL
    GROUP BY so.seller_id
)
SELECT p.seller_id,
       s.account_status,
       p.total_orders,
       p.on_time_orders,
       ROUND(100 * p.on_time_orders / p.total_orders, 2) AS on_time_pct
FROM seller_performance p
JOIN sellers s ON s.seller_id = p.seller_id
WHERE p.total_orders >= 10
  AND 100 * p.on_time_orders < 85 * p.total_orders
ORDER BY on_time_pct, p.total_orders DESC, p.seller_id;

SELECT DBMS_METADATA.GET_DDL(
           'TABLE', 'SELLER_REVIEW_FLAGS', USER
       ) AS table_ddl
FROM dual;

PROMPT === 3.10 Record seller review flags ===

DECLARE
    l_inserted PLS_INTEGER;
BEGIN
    LOCK TABLE seller_review_flags IN EXCLUSIVE MODE NOWAIT;

    INSERT INTO seller_review_flags (
        seller_id, total_orders, on_time_orders, on_time_rate
    )
    WITH seller_orders AS (
        SELECT DISTINCT order_id, seller_id
        FROM order_items
    ),
    seller_performance AS (
        SELECT so.seller_id,
               COUNT(*) AS total_orders,
               COUNT(
                   CASE
                       WHEN o.order_delivered_customer_date
                            <= o.order_estimated_delivery_date THEN 1
                   END
               ) AS on_time_orders
        FROM seller_orders so
        JOIN orders o ON o.order_id = so.order_id
        WHERE o.order_status = 'delivered'
          AND o.order_delivered_customer_date IS NOT NULL
          AND o.order_estimated_delivery_date IS NOT NULL
        GROUP BY so.seller_id
    )
    SELECT p.seller_id,
           p.total_orders,
           p.on_time_orders,
           ROUND(100 * p.on_time_orders / p.total_orders, 2)
    FROM seller_performance p
    WHERE p.total_orders >= 10
      AND 100 * p.on_time_orders < 85 * p.total_orders
      AND NOT EXISTS (
          SELECT 1
          FROM seller_review_flags f
          WHERE f.seller_id = p.seller_id
            AND (
                f.flag_status = 'OPEN'
                OR (f.total_orders = p.total_orders
                    AND f.on_time_orders = p.on_time_orders)
            )
      );

    l_inserted := SQL%ROWCOUNT;
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('New seller review flags: ' || l_inserted);
END;
/

SELECT flag_status, COUNT(*) AS flag_count
FROM seller_review_flags
GROUP BY flag_status
ORDER BY flag_status;

PROMPT === Oracle object status ===

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'PKG_DELIVERY_RULES'
ORDER BY object_type;

SELECT name, type, line, position, text
FROM user_errors
WHERE name = 'PKG_DELIVERY_RULES'
  AND attribute = 'ERROR'
ORDER BY name, type, sequence;