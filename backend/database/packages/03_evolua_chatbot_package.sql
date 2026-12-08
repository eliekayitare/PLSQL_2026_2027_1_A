CREATE OR REPLACE EDITIONABLE PACKAGE "STOCK"."PKG_EVOLUA_CHATBOT" AS
    PROCEDURE ASK_QUESTION(
        P_USER_ID      IN NUMBER,
        P_INTENT       IN VARCHAR2,
        P_PRODUCT_TERM IN VARCHAR2 DEFAULT NULL,
        P_STORE_CODE   IN VARCHAR2 DEFAULT NULL,
        P_COMPARE_STORE_CODE IN VARCHAR2 DEFAULT NULL,
        P_ALERT_STATUS IN VARCHAR2 DEFAULT NULL,
        P_SEVERITY     IN VARCHAR2 DEFAULT NULL,
        P_SUPPLIER_TERM IN VARCHAR2 DEFAULT NULL,
        P_CATEGORY_TERM IN VARCHAR2 DEFAULT NULL,
        P_PURCHASE_STATUS IN VARCHAR2 DEFAULT NULL,
        P_MOVEMENT_TYPE IN VARCHAR2 DEFAULT NULL,
        P_START_DATE   IN DATE DEFAULT NULL,
        P_END_DATE     IN DATE DEFAULT NULL,
        P_LIMIT        IN NUMBER DEFAULT 10,
        P_STATUS       OUT VARCHAR2,
        P_MESSAGE      OUT VARCHAR2,
        P_RECORDS      OUT SYS_REFCURSOR
    );
END PKG_EVOLUA_CHATBOT;
/

CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STOCK"."PKG_EVOLUA_CHATBOT" AS
    PROCEDURE ASK_QUESTION(
        P_USER_ID      IN NUMBER,
        P_INTENT       IN VARCHAR2,
        P_PRODUCT_TERM IN VARCHAR2 DEFAULT NULL,
        P_STORE_CODE   IN VARCHAR2 DEFAULT NULL,
        P_COMPARE_STORE_CODE IN VARCHAR2 DEFAULT NULL,
        P_ALERT_STATUS IN VARCHAR2 DEFAULT NULL,
        P_SEVERITY     IN VARCHAR2 DEFAULT NULL,
        P_SUPPLIER_TERM IN VARCHAR2 DEFAULT NULL,
        P_CATEGORY_TERM IN VARCHAR2 DEFAULT NULL,
        P_PURCHASE_STATUS IN VARCHAR2 DEFAULT NULL,
        P_MOVEMENT_TYPE IN VARCHAR2 DEFAULT NULL,
        P_START_DATE   IN DATE DEFAULT NULL,
        P_END_DATE     IN DATE DEFAULT NULL,
        P_LIMIT        IN NUMBER DEFAULT 10,
        P_STATUS       OUT VARCHAR2,
        P_MESSAGE      OUT VARCHAR2,
        P_RECORDS      OUT SYS_REFCURSOR
    ) IS
        V_COUNT NUMBER := 0;
        V_TOTAL_UNITS NUMBER := 0;
        V_SALES_VALUE NUMBER := 0;
        V_LABEL VARCHAR2(100);

        PROCEDURE SET_RESPONSE_MESSAGE(
            P_RECORD_LABEL IN VARCHAR2,
            P_RECORD_COUNT IN NUMBER
        ) IS
        BEGIN
            IF P_RECORD_COUNT = 0 THEN
                P_STATUS := 'NO_DATA';
                P_MESSAGE := 'No matching ' || P_RECORD_LABEL ||
                    ' records were found.';
            ELSE
                P_STATUS := 'OK';
                P_MESSAGE := 'Found ' || P_RECORD_COUNT ||
                    ' matching ' || P_RECORD_LABEL ||
                    ' record(s); returned ' ||
                    LEAST(P_RECORD_COUNT, P_LIMIT) || '.';
            END IF;
        END SET_RESPONSE_MESSAGE;
    BEGIN
        PKG_ACCESS_CONTROL.CHECK_USER_ACTIVE(P_USER_ID);

        IF P_LIMIT IS NULL
           OR P_LIMIT <> TRUNC(P_LIMIT)
           OR P_LIMIT < 1
           OR P_LIMIT > 50 THEN
            RAISE_APPLICATION_ERROR(
                -20701,
                'Chatbot result limit must be between 1 and 50.'
            );
        END IF;

        IF LENGTH(TRIM(P_PRODUCT_TERM)) > 100
           OR LENGTH(TRIM(P_STORE_CODE)) > 50
           OR LENGTH(TRIM(P_COMPARE_STORE_CODE)) > 50
           OR LENGTH(TRIM(P_SUPPLIER_TERM)) > 100
           OR LENGTH(TRIM(P_CATEGORY_TERM)) > 100
           OR LENGTH(TRIM(P_PURCHASE_STATUS)) > 20
           OR LENGTH(TRIM(P_MOVEMENT_TYPE)) > 20 THEN
            RAISE_APPLICATION_ERROR(-20703, 'Invalid chatbot search parameter.');
        END IF;

        IF P_ALERT_STATUS IS NOT NULL
           AND UPPER(TRIM(P_ALERT_STATUS)) NOT IN (
               'ALL', 'ACTIVE', 'OPEN', 'ACKNOWLEDGED', 'RESOLVED'
           ) THEN
            RAISE_APPLICATION_ERROR(-20704, 'Invalid chatbot alert status.');
        END IF;

        IF P_SEVERITY IS NOT NULL
           AND UPPER(TRIM(P_SEVERITY)) NOT IN (
               'LOW', 'MEDIUM', 'HIGH', 'CRITICAL'
           ) THEN
            RAISE_APPLICATION_ERROR(-20705, 'Invalid chatbot alert severity.');
        END IF;

        IF P_MOVEMENT_TYPE IS NOT NULL
           AND UPPER(TRIM(P_MOVEMENT_TYPE)) NOT IN (
               'STOCK_IN', 'STOCK_OUT', 'TRANSFER', 'ADJUSTMENT', 'RETURN'
           ) THEN
            RAISE_APPLICATION_ERROR(-20708, 'Invalid chatbot movement type.');
        END IF;
        IF P_MOVEMENT_TYPE IS NOT NULL
           AND UPPER(TRIM(P_INTENT)) NOT IN ('MOVEMENTS', 'MOVEMENT_COUNT') THEN
            RAISE_APPLICATION_ERROR(-20709, 'Movement type requires a movement query.');
        END IF;

        IF P_COMPARE_STORE_CODE IS NOT NULL
           AND UPPER(TRIM(P_INTENT)) <> 'STORE_COMPARISON' THEN
            RAISE_APPLICATION_ERROR(-20706, 'Invalid chatbot store comparison.');
        END IF;

        IF (P_ALERT_STATUS IS NOT NULL OR P_SEVERITY IS NOT NULL)
           AND UPPER(TRIM(P_INTENT)) NOT IN ('ALERTS', 'ALERT_COUNT') THEN
            RAISE_APPLICATION_ERROR(-20707, 'Alert filters require an alert query.');
        END IF;

        IF (P_START_DATE IS NULL AND P_END_DATE IS NOT NULL)
           OR (P_START_DATE IS NOT NULL AND P_END_DATE IS NULL)
           OR (P_START_DATE IS NOT NULL AND P_END_DATE < P_START_DATE) THEN
            RAISE_APPLICATION_ERROR(-20702, 'Invalid chatbot date range.');
        END IF;

        IF UPPER(TRIM(P_INTENT)) = 'STORE_LIST' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM STORES;

            OPEN P_RECORDS FOR
                SELECT STORE_ID, STORE_CODE, STORE_TYPE
                FROM STORES
                ORDER BY STORE_CODE;

            SET_RESPONSE_MESSAGE('store', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) = 'STORE_COMPARISON' THEN
            IF P_STORE_CODE IS NULL
               OR P_COMPARE_STORE_CODE IS NULL
               OR UPPER(TRIM(P_STORE_CODE)) = UPPER(TRIM(P_COMPARE_STORE_CODE)) THEN
                RAISE_APPLICATION_ERROR(-20708, 'Two different stores are required.');
            END IF;

            SELECT COUNT(*)
            INTO V_COUNT
            FROM STOCK_BALANCES B
            JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
            WHERE UPPER(ST.STORE_CODE) IN (
                UPPER(TRIM(P_STORE_CODE)),
                UPPER(TRIM(P_COMPARE_STORE_CODE))
            )
              AND (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0);

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        B.BALANCE_ID,
                        B.PRODUCT_ID,
                        P.PRODUCT_NO,
                        P.PRODUCT_DESCRIPTION,
                        B.STORE_ID,
                        ST.STORE_CODE,
                        ST.STORE_TYPE,
                        B.QUANTITY_ON_HAND,
                        B.BASELINE_DATE,
                        B.LAST_UPDATED
                    FROM STOCK_BALANCES B
                    JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
                    WHERE UPPER(ST.STORE_CODE) IN (
                        UPPER(TRIM(P_STORE_CODE)),
                        UPPER(TRIM(P_COMPARE_STORE_CODE))
                    )
                      AND (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                    ORDER BY P.PRODUCT_NO, ST.STORE_CODE
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE('store inventory comparison', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) IN ('STOCK', 'STORE_INVENTORY') THEN
            IF UPPER(TRIM(P_INTENT)) = 'STORE_INVENTORY' THEN
                V_LABEL := 'store inventory';
            ELSE
                V_LABEL := 'stock balance';
            END IF;

            SELECT COUNT(*)
            INTO V_COUNT
            FROM STOCK_BALANCES B
            JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
            WHERE (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE));

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        B.BALANCE_ID,
                        B.PRODUCT_ID,
                        P.PRODUCT_NO,
                        P.PRODUCT_DESCRIPTION,
                        B.STORE_ID,
                        ST.STORE_CODE,
                        B.QUANTITY_ON_HAND,
                        B.BASELINE_DATE,
                        B.LAST_UPDATED
                    FROM STOCK_BALANCES B
                    JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
                    WHERE (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                    ORDER BY P.PRODUCT_NO, ST.STORE_CODE
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE(V_LABEL, V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) = 'PRODUCT_COUNT' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM PRODUCTS P
            WHERE P_PRODUCT_TERM IS NULL
               OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
               OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0;

            OPEN P_RECORDS FOR
                SELECT V_COUNT AS PRODUCT_COUNT
                FROM DUAL;

            P_STATUS := 'OK';
            P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                ' registered product(s).';

        ELSIF UPPER(TRIM(P_INTENT)) = 'AVAILABLE_PRODUCT_COUNT' THEN
            SELECT COUNT(DISTINCT B.PRODUCT_ID)
            INTO V_COUNT
            FROM STOCK_BALANCES B
            JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
            WHERE B.QUANTITY_ON_HAND > 0
              AND (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE));

            OPEN P_RECORDS FOR
                SELECT V_COUNT AS AVAILABLE_PRODUCT_COUNT
                FROM DUAL;

            P_STATUS := 'OK';
            P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                ' distinct product(s) with available stock.';

        ELSIF UPPER(TRIM(P_INTENT)) = 'AVAILABLE_PRODUCTS' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM (
                SELECT B.PRODUCT_ID
                FROM STOCK_BALANCES B
                JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
                WHERE B.QUANTITY_ON_HAND > 0
                  AND (P_PRODUCT_TERM IS NULL
                       OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                       OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                  AND (P_STORE_CODE IS NULL
                       OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                GROUP BY B.PRODUCT_ID
            );

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        P.PRODUCT_ID,
                        P.PRODUCT_NO,
                        P.PRODUCT_DESCRIPTION,
                        SUM(B.QUANTITY_ON_HAND) AS AVAILABLE_QUANTITY
                    FROM STOCK_BALANCES B
                    JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
                    WHERE B.QUANTITY_ON_HAND > 0
                      AND (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                    GROUP BY P.PRODUCT_ID, P.PRODUCT_NO, P.PRODUCT_DESCRIPTION
                    ORDER BY P.PRODUCT_NO
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE('available product', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) = 'STOCK_UNITS' THEN
            SELECT NVL(SUM(B.QUANTITY_ON_HAND), 0)
            INTO V_TOTAL_UNITS
            FROM STOCK_BALANCES B
            JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
            WHERE B.QUANTITY_ON_HAND > 0
              AND (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE));

            OPEN P_RECORDS FOR
                SELECT V_TOTAL_UNITS AS AVAILABLE_UNITS
                FROM DUAL;

            P_STATUS := 'OK';
            P_MESSAGE := 'Found ' || TO_CHAR(V_TOTAL_UNITS) ||
                ' available stock unit(s).';

        ELSIF UPPER(TRIM(P_INTENT)) = 'OUT_OF_STOCK_COUNT' THEN
            SELECT COUNT(DISTINCT B.PRODUCT_ID)
            INTO V_COUNT
            FROM STOCK_BALANCES B
            JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
            WHERE B.QUANTITY_ON_HAND = 0
              AND (P_STORE_CODE IS NOT NULL
                   OR NOT EXISTS (
                       SELECT 1
                       FROM STOCK_BALANCES B_POSITIVE
                       WHERE B_POSITIVE.PRODUCT_ID = B.PRODUCT_ID
                         AND B_POSITIVE.QUANTITY_ON_HAND > 0
                   ))
              AND (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE));

            OPEN P_RECORDS FOR
                SELECT V_COUNT AS OUT_OF_STOCK_PRODUCT_COUNT
                FROM DUAL;

            P_STATUS := 'OK';
            IF P_STORE_CODE IS NULL THEN
                P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                    ' globally out-of-stock product(s) with zero quantity across all stores.';
            ELSE
                P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                    ' product(s) with zero quantity at store ' ||
                    UPPER(TRIM(P_STORE_CODE)) || '.';
            END IF;

        ELSIF UPPER(TRIM(P_INTENT)) = 'PRODUCT_INFO' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM PRODUCTS P
            LEFT JOIN PRODUCT_SEGMENTS PS ON PS.SEGMENT_ID = P.SEGMENT_ID
            LEFT JOIN PRODUCT_SUBCATEGORIES PSC
                ON PSC.SUBCATEGORY_ID = PS.SUBCATEGORY_ID
            LEFT JOIN PRODUCT_CATEGORIES PC
                ON PC.CATEGORY_ID = PSC.CATEGORY_ID
            LEFT JOIN PRODUCT_DIVISIONS PD
                ON PD.DIVISION_ID = PC.DIVISION_ID
            LEFT JOIN SUPPLIERS S ON S.SUPPLIER_ID = P.SUPPLIER_ID
            WHERE P_PRODUCT_TERM IS NULL
               OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
               OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0
               OR INSTR(LOWER(PC.CATEGORY_NAME), LOWER(P_PRODUCT_TERM)) > 0
               OR INSTR(LOWER(PSC.SUBCATEGORY_NAME), LOWER(P_PRODUCT_TERM)) > 0;

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        P.PRODUCT_ID,
                        P.PRODUCT_NO,
                        P.PRODUCT_DESCRIPTION,
                        PD.DIVISION_NAME,
                        PC.CATEGORY_NAME,
                        PSC.SUBCATEGORY_NAME,
                        PS.SEGMENT_CODE,
                        PS.SEGMENT_DESCRIPTION,
                        S.SUPPLIER_CODE
                    FROM PRODUCTS P
                    LEFT JOIN PRODUCT_SEGMENTS PS ON PS.SEGMENT_ID = P.SEGMENT_ID
                    LEFT JOIN PRODUCT_SUBCATEGORIES PSC
                        ON PSC.SUBCATEGORY_ID = PS.SUBCATEGORY_ID
                    LEFT JOIN PRODUCT_CATEGORIES PC
                        ON PC.CATEGORY_ID = PSC.CATEGORY_ID
                    LEFT JOIN PRODUCT_DIVISIONS PD
                        ON PD.DIVISION_ID = PC.DIVISION_ID
                    LEFT JOIN SUPPLIERS S ON S.SUPPLIER_ID = P.SUPPLIER_ID
                    WHERE P_PRODUCT_TERM IS NULL
                       OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                       OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0
                       OR INSTR(LOWER(PC.CATEGORY_NAME), LOWER(P_PRODUCT_TERM)) > 0
                       OR INSTR(LOWER(PSC.SUBCATEGORY_NAME), LOWER(P_PRODUCT_TERM)) > 0
                    ORDER BY P.PRODUCT_NO
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE('product', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) = 'LOW_STOCK' THEN
            SELECT COUNT(DISTINCT B.PRODUCT_ID)
            INTO V_COUNT
            FROM STOCK_BALANCES B
            JOIN STOCK_THRESHOLDS T
              ON T.PRODUCT_ID = B.PRODUCT_ID
             AND T.STORE_ID = B.STORE_ID
            JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
            WHERE T.IS_ACTIVE = 'Y'
              AND B.QUANTITY_ON_HAND <= T.MINIMUM_QUANTITY
              AND (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE));

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        P.PRODUCT_ID,
                        P.PRODUCT_NO,
                        P.PRODUCT_DESCRIPTION,
                        ST.STORE_ID,
                        ST.STORE_CODE,
                        B.QUANTITY_ON_HAND,
                        T.MINIMUM_QUANTITY,
                        T.REORDER_QUANTITY,
                        CASE
                            WHEN B.QUANTITY_ON_HAND = 0 THEN 'OUT_OF_STOCK'
                            ELSE 'LOW_STOCK'
                        END AS STOCK_CONDITION
                    FROM STOCK_BALANCES B
                    JOIN STOCK_THRESHOLDS T
                      ON T.PRODUCT_ID = B.PRODUCT_ID
                     AND T.STORE_ID = B.STORE_ID
                    JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
                    WHERE T.IS_ACTIVE = 'Y'
                      AND B.QUANTITY_ON_HAND <= T.MINIMUM_QUANTITY
                      AND (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                    ORDER BY B.QUANTITY_ON_HAND, P.PRODUCT_NO, ST.STORE_CODE
                )
                WHERE ROWNUM <= P_LIMIT;

            IF V_COUNT = 0 THEN
                P_STATUS := 'NO_DATA';
                P_MESSAGE := 'No matching low-stock products were found.';
            ELSE
                P_STATUS := 'OK';
                P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                    ' distinct low-stock product(s).';
            END IF;

        ELSIF UPPER(TRIM(P_INTENT)) = 'ZERO_STOCK_BALANCES' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM STOCK_BALANCES B
            JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
            WHERE B.QUANTITY_ON_HAND = 0
              AND (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE));

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        P.PRODUCT_ID,
                        P.PRODUCT_NO,
                        P.PRODUCT_DESCRIPTION,
                        ST.STORE_ID,
                        ST.STORE_CODE,
                        B.QUANTITY_ON_HAND
                    FROM STOCK_BALANCES B
                    JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
                    WHERE B.QUANTITY_ON_HAND = 0
                      AND (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                    ORDER BY P.PRODUCT_NO, ST.STORE_CODE
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE('zero-stock balance', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) = 'OUT_OF_STOCK' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM STOCK_BALANCES B
            JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
            WHERE B.QUANTITY_ON_HAND = 0
              AND (P_STORE_CODE IS NOT NULL
                   OR NOT EXISTS (
                       SELECT 1
                       FROM STOCK_BALANCES B_POSITIVE
                       WHERE B_POSITIVE.PRODUCT_ID = B.PRODUCT_ID
                         AND B_POSITIVE.QUANTITY_ON_HAND > 0
                   ))
              AND (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE));

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        P.PRODUCT_ID,
                        P.PRODUCT_NO,
                        P.PRODUCT_DESCRIPTION,
                        ST.STORE_ID,
                        ST.STORE_CODE,
                        B.QUANTITY_ON_HAND
                    FROM STOCK_BALANCES B
                    JOIN PRODUCTS P ON P.PRODUCT_ID = B.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = B.STORE_ID
                    WHERE B.QUANTITY_ON_HAND = 0
                      AND (P_STORE_CODE IS NOT NULL
                           OR NOT EXISTS (
                               SELECT 1
                               FROM STOCK_BALANCES B_POSITIVE
                               WHERE B_POSITIVE.PRODUCT_ID = B.PRODUCT_ID
                                 AND B_POSITIVE.QUANTITY_ON_HAND > 0
                           ))
                      AND (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                    ORDER BY P.PRODUCT_NO, ST.STORE_CODE
                )
                WHERE ROWNUM <= P_LIMIT;

            IF V_COUNT = 0 THEN
                P_STATUS := 'NO_DATA';
                IF P_STORE_CODE IS NULL THEN
                    P_MESSAGE := 'No globally out-of-stock product/store records with zero quantity across all stores were found.';
                ELSE
                    P_MESSAGE := 'No product/store records with zero quantity at store ' ||
                        UPPER(TRIM(P_STORE_CODE)) || ' were found.';
                END IF;
            ELSE
                P_STATUS := 'OK';
                IF P_STORE_CODE IS NULL THEN
                    P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                        ' globally out-of-stock product/store record(s); returned ' ||
                        LEAST(V_COUNT, P_LIMIT) || '.';
                ELSE
                    P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                        ' product/store record(s) with zero quantity at store ' ||
                        UPPER(TRIM(P_STORE_CODE)) || '; returned ' ||
                        LEAST(V_COUNT, P_LIMIT) || '.';
                END IF;
            END IF;

        ELSIF UPPER(TRIM(P_INTENT)) = 'MOVEMENTS' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM STOCK_MOVEMENTS M
            JOIN PRODUCTS P ON P.PRODUCT_ID = M.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = M.STORE_ID
            WHERE (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
              AND (P_MOVEMENT_TYPE IS NULL
                   OR (UPPER(TRIM(P_MOVEMENT_TYPE)) = 'TRANSFER'
                       AND UPPER(NVL(M.REFERENCE_TYPE, ' ')) = 'TRANSFER')
                   OR (UPPER(TRIM(P_MOVEMENT_TYPE)) <> 'TRANSFER'
                       AND UPPER(M.MOVEMENT_TYPE) = UPPER(TRIM(P_MOVEMENT_TYPE))))
              AND (P_START_DATE IS NULL OR M.MOVEMENT_DATE >= P_START_DATE)
              AND (P_END_DATE IS NULL OR M.MOVEMENT_DATE < P_END_DATE + 1);

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        M.MOVEMENT_ID,
                        M.PRODUCT_ID,
                        P.PRODUCT_NO,
                        P.PRODUCT_DESCRIPTION,
                        M.STORE_ID,
                        ST.STORE_CODE,
                        M.MOVEMENT_TYPE,
                        M.QUANTITY,
                        M.ADJUSTMENT_DIRECTION,
                        M.MOVEMENT_DATE,
                        M.REFERENCE_TYPE,
                        M.REFERENCE_ID,
                        M.NOTES
                    FROM STOCK_MOVEMENTS M
                    JOIN PRODUCTS P ON P.PRODUCT_ID = M.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = M.STORE_ID
                    WHERE (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                      AND (P_MOVEMENT_TYPE IS NULL
                           OR (UPPER(TRIM(P_MOVEMENT_TYPE)) = 'TRANSFER'
                               AND UPPER(NVL(M.REFERENCE_TYPE, ' ')) = 'TRANSFER')
                           OR (UPPER(TRIM(P_MOVEMENT_TYPE)) <> 'TRANSFER'
                               AND UPPER(M.MOVEMENT_TYPE) = UPPER(TRIM(P_MOVEMENT_TYPE))))
                      AND (P_START_DATE IS NULL OR M.MOVEMENT_DATE >= P_START_DATE)
                      AND (P_END_DATE IS NULL OR M.MOVEMENT_DATE < P_END_DATE + 1)
                    ORDER BY M.MOVEMENT_DATE DESC, M.MOVEMENT_ID DESC
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE('stock movement', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) IN (
            'NET_SALES_AMOUNT',
            'GROSS_SALES_AMOUNT',
            'RETURN_AMOUNT',
            'SALES_TRANSACTION_COUNT',
            'NET_QUANTITY_SOLD'
        ) THEN
            SELECT
                COUNT(*),
                CASE UPPER(TRIM(P_INTENT))
                    WHEN 'NET_SALES_AMOUNT'
                        THEN NVL(SUM(S.SALES_AMOUNT), 0)
                    WHEN 'GROSS_SALES_AMOUNT'
                        THEN NVL(SUM(CASE WHEN S.IS_RETURN = 0
                            THEN S.SALES_AMOUNT ELSE 0 END), 0)
                    WHEN 'RETURN_AMOUNT'
                        THEN NVL(SUM(CASE WHEN S.IS_RETURN = 1
                            THEN -S.SALES_AMOUNT ELSE 0 END), 0)
                    WHEN 'SALES_TRANSACTION_COUNT'
                        THEN NVL(SUM(S.NUMBER_OF_TRANSACTIONS), 0)
                    WHEN 'NET_QUANTITY_SOLD'
                        THEN NVL(SUM(S.QTY_SOLD), 0)
                END
            INTO V_COUNT, V_SALES_VALUE
            FROM SALES S
            JOIN PRODUCTS P ON P.PRODUCT_ID = S.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = S.STORE_ID
            WHERE (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
              AND (P_START_DATE IS NULL
                   OR S.TRANSACTION_DATE >= P_START_DATE)
              AND (P_END_DATE IS NULL
                   OR S.TRANSACTION_DATE < P_END_DATE + 1);

            V_LABEL := CASE UPPER(TRIM(P_INTENT))
                WHEN 'NET_SALES_AMOUNT' THEN 'net sales amount'
                WHEN 'GROSS_SALES_AMOUNT' THEN 'gross sales amount'
                WHEN 'RETURN_AMOUNT' THEN 'return amount'
                WHEN 'SALES_TRANSACTION_COUNT' THEN 'sales transaction count'
                WHEN 'NET_QUANTITY_SOLD' THEN 'net quantity sold'
            END;

            OPEN P_RECORDS FOR
                SELECT UPPER(TRIM(P_INTENT)) AS SALES_METRIC,
                       V_SALES_VALUE AS SALES_VALUE
                FROM DUAL;

            IF V_COUNT = 0 THEN
                P_STATUS := 'NO_DATA';
                P_MESSAGE := 'No matching sales records were found.';
            ELSE
                P_STATUS := 'OK';
                P_MESSAGE := 'Calculated ' || V_LABEL || ' from ' ||
                    TO_CHAR(V_COUNT) || ' matching sales record(s).';
            END IF;

        ELSIF UPPER(TRIM(P_INTENT)) = 'SALES_HISTORY' THEN
            IF P_PRODUCT_TERM IS NULL
               AND P_STORE_CODE IS NULL
               AND P_START_DATE IS NULL
               AND P_END_DATE IS NULL THEN
                SELECT COUNT(*)
                INTO V_COUNT
                FROM (
                    SELECT TRUNC(TRANSACTION_DATE, 'MM')
                    FROM SALES
                    GROUP BY TRUNC(TRANSACTION_DATE, 'MM')
                );

                IF V_COUNT <= P_LIMIT THEN
                    PKG_DASHBOARD_ANALYTICS.GET_MONTHLY_SALES(
                        P_USER_ID,
                        P_RECORDS
                    );
                ELSE
                    OPEN P_RECORDS FOR
                        SELECT *
                        FROM (
                            SELECT
                                TRUNC(S.TRANSACTION_DATE, 'MM') AS SALES_MONTH,
                                COUNT(*) AS SALES_RECORDS,
                                SUM(CASE WHEN S.IS_RETURN = 0
                                    THEN S.SALES_AMOUNT ELSE 0 END) AS GROSS_SALES,
                                SUM(CASE WHEN S.IS_RETURN = 1
                                    THEN -S.SALES_AMOUNT ELSE 0 END) AS RETURN_VALUE,
                                SUM(S.SALES_AMOUNT) AS NET_SALES,
                                SUM(S.QTY_SOLD) AS NET_QUANTITY
                            FROM SALES S
                            GROUP BY TRUNC(S.TRANSACTION_DATE, 'MM')
                            ORDER BY SALES_MONTH DESC
                        )
                        WHERE ROWNUM <= P_LIMIT
                        ORDER BY SALES_MONTH;
                END IF;
            ELSE
                SELECT COUNT(*)
                INTO V_COUNT
                FROM (
                    SELECT TRUNC(S.TRANSACTION_DATE, 'MM')
                    FROM SALES S
                    JOIN PRODUCTS P ON P.PRODUCT_ID = S.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = S.STORE_ID
                    WHERE (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                      AND (P_START_DATE IS NULL OR S.TRANSACTION_DATE >= P_START_DATE)
                      AND (P_END_DATE IS NULL OR S.TRANSACTION_DATE < P_END_DATE + 1)
                    GROUP BY TRUNC(S.TRANSACTION_DATE, 'MM')
                );

                OPEN P_RECORDS FOR
                    SELECT *
                    FROM (
                        SELECT
                            TRUNC(S.TRANSACTION_DATE, 'MM') AS SALES_MONTH,
                            COUNT(*) AS SALES_RECORDS,
                            SUM(CASE WHEN S.IS_RETURN = 0
                                THEN S.SALES_AMOUNT ELSE 0 END) AS GROSS_SALES,
                            SUM(CASE WHEN S.IS_RETURN = 1
                                THEN -S.SALES_AMOUNT ELSE 0 END) AS RETURN_VALUE,
                            SUM(S.SALES_AMOUNT) AS NET_SALES,
                            SUM(S.QTY_SOLD) AS NET_QUANTITY
                        FROM SALES S
                        JOIN PRODUCTS P ON P.PRODUCT_ID = S.PRODUCT_ID
                        JOIN STORES ST ON ST.STORE_ID = S.STORE_ID
                        WHERE (P_PRODUCT_TERM IS NULL
                               OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                               OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                          AND (P_STORE_CODE IS NULL
                               OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                          AND (P_START_DATE IS NULL OR S.TRANSACTION_DATE >= P_START_DATE)
                          AND (P_END_DATE IS NULL OR S.TRANSACTION_DATE < P_END_DATE + 1)
                        GROUP BY TRUNC(S.TRANSACTION_DATE, 'MM')
                        ORDER BY SALES_MONTH DESC
                    )
                    WHERE ROWNUM <= P_LIMIT
                    ORDER BY SALES_MONTH;
            END IF;

            SET_RESPONSE_MESSAGE('monthly sales', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) = 'TOP_PRODUCTS' THEN
            IF P_PRODUCT_TERM IS NULL
               AND P_STORE_CODE IS NULL
               AND P_START_DATE IS NULL
               AND P_END_DATE IS NULL THEN
                SELECT COUNT(*)
                INTO V_COUNT
                FROM (
                    SELECT P.PRODUCT_ID
                    FROM SALES S
                    JOIN PRODUCTS P ON P.PRODUCT_ID = S.PRODUCT_ID
                    GROUP BY P.PRODUCT_ID
                );

                PKG_DASHBOARD_ANALYTICS.GET_TOP_PRODUCTS(
                    P_USER_ID,
                    P_LIMIT,
                    P_RECORDS
                );
            ELSE
                SELECT COUNT(*)
                INTO V_COUNT
                FROM (
                    SELECT P.PRODUCT_ID
                    FROM SALES S
                    JOIN PRODUCTS P ON P.PRODUCT_ID = S.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = S.STORE_ID
                    WHERE (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                      AND (P_START_DATE IS NULL OR S.TRANSACTION_DATE >= P_START_DATE)
                      AND (P_END_DATE IS NULL OR S.TRANSACTION_DATE < P_END_DATE + 1)
                    GROUP BY P.PRODUCT_ID
                );

                OPEN P_RECORDS FOR
                    SELECT *
                    FROM (
                        SELECT
                            P.PRODUCT_ID,
                            P.PRODUCT_NO,
                            P.PRODUCT_DESCRIPTION,
                            SUM(S.SALES_AMOUNT) AS NET_SALES,
                            SUM(S.QTY_SOLD) AS NET_QUANTITY,
                            COUNT(*) AS SALES_RECORDS
                        FROM SALES S
                        JOIN PRODUCTS P ON P.PRODUCT_ID = S.PRODUCT_ID
                        JOIN STORES ST ON ST.STORE_ID = S.STORE_ID
                        WHERE (P_PRODUCT_TERM IS NULL
                               OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                               OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                          AND (P_STORE_CODE IS NULL
                               OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                          AND (P_START_DATE IS NULL OR S.TRANSACTION_DATE >= P_START_DATE)
                          AND (P_END_DATE IS NULL OR S.TRANSACTION_DATE < P_END_DATE + 1)
                        GROUP BY
                            P.PRODUCT_ID,
                            P.PRODUCT_NO,
                            P.PRODUCT_DESCRIPTION
                        ORDER BY NET_SALES DESC, P.PRODUCT_ID
                    )
                    WHERE ROWNUM <= P_LIMIT;
            END IF;

            SET_RESPONSE_MESSAGE('top-product', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) = 'ALERT_COUNT' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM STOCK_ALERTS A
            JOIN PRODUCTS P ON P.PRODUCT_ID = A.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = A.STORE_ID
            WHERE (
                    NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE') = 'ALL'
                    OR (
                        NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE') = 'ACTIVE'
                        AND A.ALERT_STATUS IN ('OPEN', 'ACKNOWLEDGED')
                    )
                    OR A.ALERT_STATUS =
                        NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE')
                  )
              AND (P_SEVERITY IS NULL
                   OR UPPER(A.SEVERITY) = UPPER(TRIM(P_SEVERITY)))
              AND (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
              AND (P_START_DATE IS NULL OR A.CREATED_AT >= P_START_DATE)
              AND (P_END_DATE IS NULL OR A.CREATED_AT < P_END_DATE + 1);

            OPEN P_RECORDS FOR
                SELECT V_COUNT AS ALERT_COUNT
                FROM DUAL;

            P_STATUS := 'OK';
            P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                ' stock alert(s) for status ' ||
                NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE') ||
                CASE
                    WHEN P_SEVERITY IS NOT NULL
                    THEN ' with severity ' || UPPER(TRIM(P_SEVERITY))
                    ELSE ''
                END || '.';

        ELSIF UPPER(TRIM(P_INTENT)) = 'ALERTS' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM STOCK_ALERTS A
            JOIN PRODUCTS P ON P.PRODUCT_ID = A.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = A.STORE_ID
            WHERE (
                    NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE') = 'ALL'
                    OR (
                        NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE') = 'ACTIVE'
                        AND A.ALERT_STATUS IN ('OPEN', 'ACKNOWLEDGED')
                    )
                    OR A.ALERT_STATUS =
                        NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE')
                  )
              AND (P_SEVERITY IS NULL
                   OR UPPER(A.SEVERITY) = UPPER(TRIM(P_SEVERITY)))
              AND (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
              AND (P_START_DATE IS NULL OR A.CREATED_AT >= P_START_DATE)
              AND (P_END_DATE IS NULL OR A.CREATED_AT < P_END_DATE + 1);

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        A.ALERT_ID,
                        A.PRODUCT_ID,
                        P.PRODUCT_NO,
                        P.PRODUCT_DESCRIPTION,
                        A.STORE_ID,
                        ST.STORE_CODE,
                        A.ALERT_TYPE,
                        A.ALERT_MESSAGE,
                        A.SEVERITY,
                        A.ALERT_STATUS,
                        A.CREATED_AT,
                        A.RESOLVED_AT
                    FROM STOCK_ALERTS A
                    JOIN PRODUCTS P ON P.PRODUCT_ID = A.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = A.STORE_ID
                    WHERE (
                            NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE') = 'ALL'
                            OR (
                                NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE') = 'ACTIVE'
                                AND A.ALERT_STATUS IN ('OPEN', 'ACKNOWLEDGED')
                            )
                            OR A.ALERT_STATUS =
                                NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE')
                          )
                      AND (P_SEVERITY IS NULL
                           OR UPPER(A.SEVERITY) = UPPER(TRIM(P_SEVERITY)))
                      AND (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                      AND (P_START_DATE IS NULL OR A.CREATED_AT >= P_START_DATE)
                      AND (P_END_DATE IS NULL OR A.CREATED_AT < P_END_DATE + 1)
                    ORDER BY A.CREATED_AT DESC, A.ALERT_ID DESC
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE(
                CASE
                    WHEN NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE') = 'ALL'
                        THEN 'historical'
                    WHEN NVL(UPPER(TRIM(P_ALERT_STATUS)), 'ACTIVE') = 'ACTIVE'
                        THEN 'active'
                    ELSE LOWER(TRIM(P_ALERT_STATUS))
                END || ' alert',
                V_COUNT
            );

        ELSIF UPPER(TRIM(P_INTENT)) = 'SUPPLIER_LIST' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM SUPPLIERS S
            WHERE P_SUPPLIER_TERM IS NULL
               OR INSTR(LOWER(S.SUPPLIER_CODE), LOWER(P_SUPPLIER_TERM)) > 0;

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        S.SUPPLIER_ID,
                        S.SUPPLIER_CODE,
                        COUNT(P.PRODUCT_ID) AS PRODUCT_COUNT
                    FROM SUPPLIERS S
                    LEFT JOIN PRODUCTS P ON P.SUPPLIER_ID = S.SUPPLIER_ID
                    WHERE P_SUPPLIER_TERM IS NULL
                       OR INSTR(LOWER(S.SUPPLIER_CODE), LOWER(P_SUPPLIER_TERM)) > 0
                    GROUP BY S.SUPPLIER_ID, S.SUPPLIER_CODE
                    ORDER BY S.SUPPLIER_CODE
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE('supplier', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) = 'SUPPLIER_COUNT' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM SUPPLIERS S
            WHERE P_SUPPLIER_TERM IS NULL
               OR INSTR(LOWER(S.SUPPLIER_CODE), LOWER(P_SUPPLIER_TERM)) > 0;

            OPEN P_RECORDS FOR
                SELECT V_COUNT AS SUPPLIER_COUNT
                FROM DUAL;

            P_STATUS := 'OK';
            P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                ' registered supplier(s).';

        ELSIF UPPER(TRIM(P_INTENT)) = 'PURCHASE_ORDER_LIST' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM PURCHASE_ORDERS PO
            JOIN SUPPLIERS S ON S.SUPPLIER_ID = PO.SUPPLIER_ID
            JOIN STORES ST ON ST.STORE_ID = PO.STORE_ID
            WHERE (P_SUPPLIER_TERM IS NULL
                   OR INSTR(LOWER(S.SUPPLIER_CODE), LOWER(P_SUPPLIER_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
              AND (P_PURCHASE_STATUS IS NULL
                   OR UPPER(PO.ORDER_STATUS) = UPPER(P_PURCHASE_STATUS))
              AND (P_START_DATE IS NULL OR PO.ORDER_DATE >= P_START_DATE)
              AND (P_END_DATE IS NULL OR PO.ORDER_DATE < P_END_DATE + 1);

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        PO.PURCHASE_ORDER_ID,
                        PO.SUPPLIER_ID,
                        S.SUPPLIER_CODE,
                        PO.STORE_ID,
                        ST.STORE_CODE,
                        PO.ORDER_DATE,
                        PO.EXPECTED_DATE,
                        PO.ORDER_STATUS
                    FROM PURCHASE_ORDERS PO
                    JOIN SUPPLIERS S ON S.SUPPLIER_ID = PO.SUPPLIER_ID
                    JOIN STORES ST ON ST.STORE_ID = PO.STORE_ID
                    WHERE (P_SUPPLIER_TERM IS NULL
                           OR INSTR(LOWER(S.SUPPLIER_CODE), LOWER(P_SUPPLIER_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                      AND (P_PURCHASE_STATUS IS NULL
                           OR UPPER(PO.ORDER_STATUS) = UPPER(P_PURCHASE_STATUS))
                      AND (P_START_DATE IS NULL OR PO.ORDER_DATE >= P_START_DATE)
                      AND (P_END_DATE IS NULL OR PO.ORDER_DATE < P_END_DATE + 1)
                    ORDER BY PO.ORDER_DATE DESC, PO.PURCHASE_ORDER_ID DESC
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE('purchase order', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) = 'PURCHASE_ORDER_COUNT' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM PURCHASE_ORDERS PO
            JOIN SUPPLIERS S ON S.SUPPLIER_ID = PO.SUPPLIER_ID
            JOIN STORES ST ON ST.STORE_ID = PO.STORE_ID
            WHERE (P_SUPPLIER_TERM IS NULL
                   OR INSTR(LOWER(S.SUPPLIER_CODE), LOWER(P_SUPPLIER_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
              AND (P_PURCHASE_STATUS IS NULL
                   OR UPPER(PO.ORDER_STATUS) = UPPER(P_PURCHASE_STATUS))
              AND (P_START_DATE IS NULL OR PO.ORDER_DATE >= P_START_DATE)
              AND (P_END_DATE IS NULL OR PO.ORDER_DATE < P_END_DATE + 1);

            OPEN P_RECORDS FOR
                SELECT V_COUNT AS PURCHASE_ORDER_COUNT
                FROM DUAL;

            P_STATUS := 'OK';
            P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                ' purchase order(s).';

        ELSIF UPPER(TRIM(P_INTENT)) = 'THRESHOLD_LIST' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM STOCK_THRESHOLDS T
            JOIN PRODUCTS P ON P.PRODUCT_ID = T.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = T.STORE_ID
            WHERE T.IS_ACTIVE = 'Y'
              AND (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE));

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        T.THRESHOLD_ID,
                        T.PRODUCT_ID,
                        P.PRODUCT_NO,
                        P.PRODUCT_DESCRIPTION,
                        T.STORE_ID,
                        ST.STORE_CODE,
                        T.MINIMUM_QUANTITY,
                        T.REORDER_QUANTITY,
                        T.IS_ACTIVE
                    FROM STOCK_THRESHOLDS T
                    JOIN PRODUCTS P ON P.PRODUCT_ID = T.PRODUCT_ID
                    JOIN STORES ST ON ST.STORE_ID = T.STORE_ID
                    WHERE T.IS_ACTIVE = 'Y'
                      AND (P_PRODUCT_TERM IS NULL
                           OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                           OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
                      AND (P_STORE_CODE IS NULL
                           OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
                    ORDER BY P.PRODUCT_NO, ST.STORE_CODE
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE('active stock threshold', V_COUNT);

        ELSIF UPPER(TRIM(P_INTENT)) = 'MOVEMENT_COUNT' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM STOCK_MOVEMENTS M
            JOIN PRODUCTS P ON P.PRODUCT_ID = M.PRODUCT_ID
            JOIN STORES ST ON ST.STORE_ID = M.STORE_ID
            WHERE (P_PRODUCT_TERM IS NULL
                   OR INSTR(LOWER(P.PRODUCT_NO), LOWER(P_PRODUCT_TERM)) > 0
                   OR INSTR(LOWER(P.PRODUCT_DESCRIPTION), LOWER(P_PRODUCT_TERM)) > 0)
              AND (P_STORE_CODE IS NULL
                   OR UPPER(ST.STORE_CODE) = UPPER(P_STORE_CODE))
              AND (P_MOVEMENT_TYPE IS NULL
                   OR (UPPER(TRIM(P_MOVEMENT_TYPE)) = 'TRANSFER'
                       AND UPPER(NVL(M.REFERENCE_TYPE, ' ')) = 'TRANSFER')
                   OR (UPPER(TRIM(P_MOVEMENT_TYPE)) <> 'TRANSFER'
                       AND UPPER(M.MOVEMENT_TYPE) = UPPER(TRIM(P_MOVEMENT_TYPE))))
              AND (P_START_DATE IS NULL OR M.MOVEMENT_DATE >= P_START_DATE)
              AND (P_END_DATE IS NULL OR M.MOVEMENT_DATE < P_END_DATE + 1);

            OPEN P_RECORDS FOR
                SELECT V_COUNT AS MOVEMENT_COUNT
                FROM DUAL;

            P_STATUS := 'OK';
            P_MESSAGE := 'Found ' || TO_CHAR(V_COUNT) ||
                ' stock movement record(s).';

        ELSIF UPPER(TRIM(P_INTENT)) = 'DASHBOARD_SUMMARY' THEN
            OPEN P_RECORDS FOR
                SELECT
                    (SELECT COUNT(*) FROM PRODUCTS) AS PRODUCT_COUNT,
                    (SELECT NVL(SUM(QUANTITY_ON_HAND), 0) FROM STOCK_BALANCES) AS STOCK_UNIT_COUNT,
                    (SELECT COUNT(*) FROM STOCK_ALERTS
                     WHERE ALERT_STATUS IN ('OPEN', 'ACKNOWLEDGED')) AS ACTIVE_ALERT_COUNT,
                    (SELECT COUNT(*) FROM PURCHASE_ORDERS
                     WHERE ORDER_STATUS = 'PENDING') AS PENDING_PURCHASE_ORDER_COUNT
                FROM DUAL;

            P_STATUS := 'OK';
            P_MESSAGE := 'EVOLUA database dashboard summary returned.';

        ELSIF UPPER(TRIM(P_INTENT)) = 'CURRENT_USER' THEN
            OPEN P_RECORDS FOR
                SELECT
                    U.USER_ID,
                    U.USERNAME,
                    U.FULL_NAME,
                    U.EMAIL,
                    U.IS_ACTIVE,
                    R.ROLE_NAME
                FROM APP_USERS U
                JOIN APP_ROLES R ON R.ROLE_ID = U.ROLE_ID
                WHERE U.USER_ID = P_USER_ID;

            P_STATUS := 'OK';
            P_MESSAGE := 'The active authenticated EVOLUA user record was returned.';

        ELSIF UPPER(TRIM(P_INTENT)) = 'FORECASTS' THEN
            SELECT COUNT(*)
            INTO V_COUNT
            FROM EVOLUA_SALES_FORECAST F
            WHERE F.MODEL_NAME IN (
                'THREE_MONTH_MOVING_AVERAGE_UNITS',
                'SIMPLE_EXPONENTIAL_SMOOTHING_UNITS'
            )
              AND (P_START_DATE IS NULL OR F.FORECAST_MONTH >= TRUNC(P_START_DATE, 'MM'))
              AND (P_END_DATE IS NULL OR F.FORECAST_MONTH < ADD_MONTHS(TRUNC(P_END_DATE, 'MM'), 1));

            OPEN P_RECORDS FOR
                SELECT *
                FROM (
                    SELECT
                        F.FORECAST_ID,
                        F.FORECAST_MONTH,
                        F.MODEL_NAME,
                        F.FORECAST_VALUE,
                        F.MAE,
                        F.RMSE,
                        F.TRAINING_END_MONTH,
                        F.EVALUATION_PERIODS,
                        F.SMOOTHING_ALPHA,
                        F.CREATED_AT
                    FROM EVOLUA_SALES_FORECAST F
                    WHERE F.MODEL_NAME IN (
                        'THREE_MONTH_MOVING_AVERAGE_UNITS',
                        'SIMPLE_EXPONENTIAL_SMOOTHING_UNITS'
                    )
                      AND (P_START_DATE IS NULL
                           OR F.FORECAST_MONTH >= TRUNC(P_START_DATE, 'MM'))
                      AND (P_END_DATE IS NULL
                           OR F.FORECAST_MONTH < ADD_MONTHS(TRUNC(P_END_DATE, 'MM'), 1))
                    ORDER BY F.FORECAST_MONTH DESC, F.MODEL_NAME
                )
                WHERE ROWNUM <= P_LIMIT;

            SET_RESPONSE_MESSAGE('saved demand forecast', V_COUNT);

        ELSE
            P_STATUS := 'UNSUPPORTED';
            P_MESSAGE := 'The requested EVOLUA data query is not supported.';
            OPEN P_RECORDS FOR
                SELECT 1 AS NO_RECORDS
                FROM DUAL
                WHERE 1 = 0;
        END IF;
    END ASK_QUESTION;
END PKG_EVOLUA_CHATBOT;
/
