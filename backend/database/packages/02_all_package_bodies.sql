

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STOCK"."PKG_ACCESS_CONTROL" AS

    ---------------------------------------------------------
    -- PROCEDURE 1: CHECK USER ACTIVE
    ---------------------------------------------------------
    PROCEDURE CHECK_USER_ACTIVE(
        P_USER_ID IN APP_USERS.USER_ID%TYPE
    )
    IS
        L_IS_ACTIVE APP_USERS.IS_ACTIVE%TYPE;
    BEGIN

        IF P_USER_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20004,
                'Invalid access request: User ID is required.'
            );
        END IF;

        BEGIN
            SELECT IS_ACTIVE
            INTO L_IS_ACTIVE
            FROM APP_USERS
            WHERE USER_ID = P_USER_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20001,
                    'Access denied: User does not exist.'
                );
        END;

        IF L_IS_ACTIVE <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Access denied: This user account is inactive.'
            );
        END IF;

    END CHECK_USER_ACTIVE;


    ---------------------------------------------------------
    -- PROCEDURE 2: CHECK USER ROLE
    ---------------------------------------------------------
    PROCEDURE CHECK_ROLE(
        P_USER_ID IN APP_USERS.USER_ID%TYPE,
        P_REQUIRED_ROLE IN APP_ROLES.ROLE_NAME%TYPE
    )
    IS
        L_IS_ACTIVE APP_USERS.IS_ACTIVE%TYPE;
        L_ROLE_NAME APP_ROLES.ROLE_NAME%TYPE;
    BEGIN

        IF P_USER_ID IS NULL OR TRIM(P_REQUIRED_ROLE) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20004,
                'Invalid access request: User ID and required role are necessary.'
            );
        END IF;

        BEGIN
            SELECT
                U.IS_ACTIVE,
                R.ROLE_NAME
            INTO
                L_IS_ACTIVE,
                L_ROLE_NAME
            FROM APP_USERS U
            JOIN APP_ROLES R
                ON U.ROLE_ID = R.ROLE_ID
            WHERE U.USER_ID = P_USER_ID;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20001,
                    'Access denied: User does not exist.'
                );
        END;

        -- Reject inactive accounts
        IF L_IS_ACTIVE <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Access denied: This user account is inactive.'
            );
        END IF;

        -- Reject users without the required role
        IF L_ROLE_NAME <> UPPER(TRIM(P_REQUIRED_ROLE)) THEN
            RAISE_APPLICATION_ERROR(
                -20003,
                'Access denied: Required role is '
                || UPPER(TRIM(P_REQUIRED_ROLE))
                || ', but the user has role '
                || L_ROLE_NAME
                || '.'
            );
        END IF;

    END CHECK_ROLE;

END PKG_ACCESS_CONTROL;

/

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STOCK"."PKG_AUDIT_LOG" AS

    PROCEDURE LOG_ACTION(
        P_USER_ID        IN AUDIT_LOGS.USER_ID%TYPE,
        P_ACTION_TYPE    IN AUDIT_LOGS.ACTION_TYPE%TYPE,
        P_TABLE_NAME     IN AUDIT_LOGS.TABLE_NAME%TYPE,
        P_RECORD_ID      IN AUDIT_LOGS.RECORD_ID%TYPE DEFAULT NULL,
        P_ACTION_DETAILS IN AUDIT_LOGS.ACTION_DETAILS%TYPE DEFAULT NULL
    )
    IS
    BEGIN

        -- Validate required information
        IF TRIM(P_ACTION_TYPE) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20010,
                'Audit error: Action type is required.'
            );
        END IF;

        IF TRIM(P_TABLE_NAME) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20011,
                'Audit error: Table name is required.'
            );
        END IF;

        -- Insert audit record
        INSERT INTO AUDIT_LOGS (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            RECORD_ID,
            ACTION_DETAILS,
            ACTION_DATE
        )
        VALUES (
            P_USER_ID,
            UPPER(TRIM(P_ACTION_TYPE)),
            UPPER(TRIM(P_TABLE_NAME)),
            P_RECORD_ID,
            P_ACTION_DETAILS,
            SYSTIMESTAMP
        );

        -- No COMMIT here.
        -- The calling operation controls the transaction.

    END LOG_ACTION;

END PKG_AUDIT_LOG;

/

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STOCK"."PKG_DASHBOARD_ANALYTICS" AS

    PROCEDURE CHECK_REQUEST(
        P_USER_ID IN NUMBER,
        P_LIMIT IN NUMBER DEFAULT NULL
    ) AS
    BEGIN
        PKG_ACCESS_CONTROL.CHECK_USER_ACTIVE(P_USER_ID);

        IF P_LIMIT IS NOT NULL AND P_LIMIT < 1 THEN
            RAISE_APPLICATION_ERROR(-20601,
                'Result limit must be greater than zero.');
        END IF;
    END CHECK_REQUEST;


    PROCEDURE GET_KPI_SUMMARY(
        P_USER_ID IN NUMBER,
        P_RESULT OUT SYS_REFCURSOR
    ) AS
    BEGIN
        CHECK_REQUEST(P_USER_ID);

        OPEN P_RESULT FOR
            SELECT
                COUNT(*) AS SALES_RECORDS,
                NVL(SUM(CASE WHEN IS_RETURN = 0
                    THEN SALES_AMOUNT ELSE 0 END), 0) AS GROSS_SALES,
                NVL(SUM(CASE WHEN IS_RETURN = 1
                    THEN -SALES_AMOUNT ELSE 0 END), 0) AS RETURN_VALUE,
                NVL(SUM(SALES_AMOUNT), 0) AS NET_SALES,
                NVL(SUM(CASE WHEN IS_RETURN = 0
                    THEN QTY_SOLD ELSE 0 END), 0) AS GROSS_QUANTITY,
                NVL(SUM(CASE WHEN IS_RETURN = 1
                    THEN -QTY_SOLD ELSE 0 END), 0) AS RETURN_QUANTITY,
                NVL(SUM(QTY_SOLD), 0) AS NET_QUANTITY,
                NVL(SUM(NUMBER_OF_TRANSACTIONS), 0) AS TOTAL_TRANSACTIONS,
                ROUND(
                    SUM(CASE WHEN IS_RETURN = 1 THEN 1 ELSE 0 END)
                    / NULLIF(COUNT(*), 0) * 100, 2
                ) AS RETURN_RATE_PERCENT
            FROM SALES;
    END GET_KPI_SUMMARY;


    PROCEDURE GET_MONTHLY_SALES(
        P_USER_ID IN NUMBER,
        P_RESULT OUT SYS_REFCURSOR
    ) AS
    BEGIN
        CHECK_REQUEST(P_USER_ID);

        OPEN P_RESULT FOR
            SELECT
                TRUNC(TRANSACTION_DATE, 'MM') AS SALES_MONTH,
                COUNT(*) AS SALES_RECORDS,
                SUM(CASE WHEN IS_RETURN = 0
                    THEN SALES_AMOUNT ELSE 0 END) AS GROSS_SALES,
                SUM(CASE WHEN IS_RETURN = 1
                    THEN -SALES_AMOUNT ELSE 0 END) AS RETURN_VALUE,
                SUM(SALES_AMOUNT) AS NET_SALES,
                SUM(QTY_SOLD) AS NET_QUANTITY
            FROM SALES
            GROUP BY TRUNC(TRANSACTION_DATE, 'MM')
            ORDER BY SALES_MONTH;
    END GET_MONTHLY_SALES;


    PROCEDURE GET_TOP_PRODUCTS(
        P_USER_ID IN NUMBER,
        P_LIMIT IN NUMBER DEFAULT 10,
        P_RESULT OUT SYS_REFCURSOR
    ) AS
    BEGIN
        CHECK_REQUEST(P_USER_ID, P_LIMIT);

        OPEN P_RESULT FOR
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
                GROUP BY
                    P.PRODUCT_ID,
                    P.PRODUCT_NO,
                    P.PRODUCT_DESCRIPTION
                ORDER BY NET_SALES DESC, P.PRODUCT_ID
            )
            WHERE ROWNUM <= P_LIMIT;
    END GET_TOP_PRODUCTS;


    PROCEDURE GET_STORE_PERFORMANCE(
        P_USER_ID IN NUMBER,
        P_RESULT OUT SYS_REFCURSOR
    ) AS
    BEGIN
        CHECK_REQUEST(P_USER_ID);

        OPEN P_RESULT FOR
            SELECT
                ST.STORE_ID,
                ST.STORE_CODE,
                COUNT(S.SALE_ID) AS SALES_RECORDS,
                SUM(S.SALES_AMOUNT) AS NET_SALES,
                SUM(S.QTY_SOLD) AS NET_QUANTITY,
                SUM(S.NUMBER_OF_TRANSACTIONS) AS TOTAL_TRANSACTIONS
            FROM SALES S
            JOIN STORES ST ON ST.STORE_ID = S.STORE_ID
            GROUP BY ST.STORE_ID, ST.STORE_CODE
            ORDER BY NET_SALES DESC;
    END GET_STORE_PERFORMANCE;


    PROCEDURE GET_INVENTORY_SUMMARY(
        P_USER_ID IN NUMBER,
        P_AS_OF_DATE IN DATE DEFAULT NULL,
        P_RESULT OUT SYS_REFCURSOR
    ) AS
        V_AS_OF_DATE DATE;
    BEGIN
        CHECK_REQUEST(P_USER_ID);

        IF P_AS_OF_DATE IS NULL THEN
            SELECT MAX(START_DATE)
            INTO V_AS_OF_DATE
            FROM INVENTORY_SNAPSHOTS;
        ELSE
            V_AS_OF_DATE := P_AS_OF_DATE;
        END IF;

        IF V_AS_OF_DATE IS NULL THEN
            RAISE_APPLICATION_ERROR(-20602,
                'No inventory snapshot date is available.');
        END IF;

        OPEN P_RESULT FOR
            WITH ACTIVE_RAW AS (
                SELECT I.*
                FROM INVENTORY_SNAPSHOTS I
                WHERE I.START_DATE <= V_AS_OF_DATE
                  AND I.END_DATE >= V_AS_OF_DATE
            ),
            ACTIVE_RANKED AS (
                SELECT
                    I.*,
                    ROW_NUMBER() OVER (
                        PARTITION BY PRODUCT_ID, STORE_ID
                        ORDER BY START_DATE DESC, INVENTORY_ID DESC
                    ) AS RN
                FROM ACTIVE_RAW I
            ),
            OVERLAPPING_PAIRS AS (
                SELECT COUNT(*) AS PAIR_COUNT
                FROM (
                    SELECT PRODUCT_ID, STORE_ID
                    FROM ACTIVE_RAW
                    GROUP BY PRODUCT_ID, STORE_ID
                    HAVING COUNT(*) > 1
                )
            ),
            INVENTORY_TOTALS AS (
                SELECT
                    COUNT(*) AS PRODUCT_STORE_RECORDS,
                    SUM(CASE WHEN QTY_ON_HAND > 0
                        THEN 1 ELSE 0 END) AS POSITIVE_STOCK_RECORDS,
                    SUM(CASE WHEN QTY_ON_HAND = 0
                        THEN 1 ELSE 0 END) AS ZERO_STOCK_RECORDS,
                    SUM(CASE WHEN QTY_ON_HAND < 0
                        THEN 1 ELSE 0 END) AS NEGATIVE_STOCK_RECORDS,
                    SUM(QTY_ON_HAND) AS TOTAL_QUANTITY
                FROM ACTIVE_RANKED
                WHERE RN = 1
            )
            SELECT
                V_AS_OF_DATE AS AS_OF_DATE,
                T.PRODUCT_STORE_RECORDS,
                T.POSITIVE_STOCK_RECORDS,
                T.ZERO_STOCK_RECORDS,
                T.NEGATIVE_STOCK_RECORDS,
                T.TOTAL_QUANTITY,
                O.PAIR_COUNT AS OVERLAPPING_PRODUCT_STORE_PAIRS
            FROM INVENTORY_TOTALS T
            CROSS JOIN OVERLAPPING_PAIRS O;

    END GET_INVENTORY_SUMMARY;


    PROCEDURE GET_LOWEST_STOCK(
        P_USER_ID IN NUMBER,
        P_LIMIT IN NUMBER DEFAULT 20,
        P_AS_OF_DATE IN DATE DEFAULT NULL,
        P_RESULT OUT SYS_REFCURSOR
    ) AS
        V_AS_OF_DATE DATE;
    BEGIN
        CHECK_REQUEST(P_USER_ID, P_LIMIT);

        IF P_AS_OF_DATE IS NULL THEN
            SELECT MAX(START_DATE)
            INTO V_AS_OF_DATE
            FROM INVENTORY_SNAPSHOTS;
        ELSE
            V_AS_OF_DATE := P_AS_OF_DATE;
        END IF;

        IF V_AS_OF_DATE IS NULL THEN
            RAISE_APPLICATION_ERROR(-20603,
                'No inventory snapshot date is available.');
        END IF;

        OPEN P_RESULT FOR
            WITH ACTIVE_RANKED AS (
                SELECT
                    I.*,
                    ROW_NUMBER() OVER (
                        PARTITION BY PRODUCT_ID, STORE_ID
                        ORDER BY START_DATE DESC, INVENTORY_ID DESC
                    ) AS RN
                FROM INVENTORY_SNAPSHOTS I
                WHERE START_DATE <= V_AS_OF_DATE
                  AND END_DATE >= V_AS_OF_DATE
            ),
            LOWEST_RANKED AS (
                SELECT
                    P.PRODUCT_ID,
                    P.PRODUCT_NO,
                    P.PRODUCT_DESCRIPTION,
                    ST.STORE_CODE,
                    I.QTY_ON_HAND,
                    I.START_DATE,
                    I.END_DATE,
                    I.STOCK_STATUS,
                    ROW_NUMBER() OVER (
                        ORDER BY I.QTY_ON_HAND,
                                 P.PRODUCT_ID,
                                 ST.STORE_ID
                    ) AS RESULT_RANK
                FROM ACTIVE_RANKED I
                JOIN PRODUCTS P ON P.PRODUCT_ID = I.PRODUCT_ID
                JOIN STORES ST ON ST.STORE_ID = I.STORE_ID
                WHERE I.RN = 1
            )
            SELECT
                PRODUCT_ID,
                PRODUCT_NO,
                PRODUCT_DESCRIPTION,
                STORE_CODE,
                QTY_ON_HAND,
                START_DATE,
                END_DATE,
                STOCK_STATUS
            FROM LOWEST_RANKED
            WHERE RESULT_RANK <= P_LIMIT
            ORDER BY RESULT_RANK;

    END GET_LOWEST_STOCK;

END PKG_DASHBOARD_ANALYTICS;

/

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STOCK"."PKG_INVENTORY_CLEANING" AS

    ----------------------------------------------------------------
    -- PROCEDURE 1: VALIDATE INVENTORY
    ----------------------------------------------------------------
    PROCEDURE VALIDATE_INVENTORY(
        P_BATCH_SIZE IN NUMBER DEFAULT 5000
    )
    IS
        -- Cursor retrieves pending inventory records and checks
        -- whether dates and numeric values can be converted.
        CURSOR C_PENDING IS
            SELECT
                S.STAGING_ID,
                S.START_DATE,
                S.END_DATE,
                S.STOCK_STATUS,
                S.SUPPLIER,
                S.PRODUCT_NO,
                S.PRODUCT_DESCRIPTION,
                S.PRODUCT_DIVISION,
                S.PRODUCT_CATEGORY,
                S.PRODUCT_SUBCATEGORY,
                S.PRODUCT_SEGMENT,
                S.STORE,
                S.STORE_TYPE,
                S.SALES_CHANNEL,
                S.QTY_ON_HAND,
                S.STOCKS_SELLING_AMOUNT,
                S.COST_OF_STOCKS,
                S.STOCK_UNIT_SELLING_PRICE,
                S.STOCK_UNIT_COST_PRICE,

                CASE
                    WHEN TRIM(S.START_DATE) IS NOT NULL
                     AND VALIDATE_CONVERSION(
                         TRIM(S.START_DATE) AS DATE,
                         'FXYYYY-MM-DD'
                     ) = 1
                    THEN 1 ELSE 0
                END AS VALID_START_DATE,

                CASE
                    WHEN TRIM(S.END_DATE) IS NOT NULL
                     AND VALIDATE_CONVERSION(
                         TRIM(S.END_DATE) AS DATE,
                         'FXYYYY-MM-DD'
                     ) = 1
                    THEN 1 ELSE 0
                END AS VALID_END_DATE,

                CASE
                    WHEN TRIM(S.QTY_ON_HAND) IS NOT NULL
                     AND VALIDATE_CONVERSION(
                         TRIM(S.QTY_ON_HAND) AS NUMBER
                     ) = 1
                    THEN 1 ELSE 0
                END AS VALID_QTY,

                CASE
                    WHEN TRIM(S.STOCKS_SELLING_AMOUNT) IS NOT NULL
                     AND VALIDATE_CONVERSION(
                         TRIM(S.STOCKS_SELLING_AMOUNT) AS NUMBER
                     ) = 1
                    THEN 1 ELSE 0
                END AS VALID_SELLING_AMOUNT,

                CASE
                    WHEN TRIM(S.COST_OF_STOCKS) IS NOT NULL
                     AND VALIDATE_CONVERSION(
                         TRIM(S.COST_OF_STOCKS) AS NUMBER
                     ) = 1
                    THEN 1 ELSE 0
                END AS VALID_STOCK_COST,

                CASE
                    WHEN TRIM(S.STOCK_UNIT_SELLING_PRICE) IS NOT NULL
                     AND VALIDATE_CONVERSION(
                         TRIM(S.STOCK_UNIT_SELLING_PRICE) AS NUMBER
                     ) = 1
                    THEN 1 ELSE 0
                END AS VALID_UNIT_SELLING_PRICE,

                CASE
                    WHEN TRIM(S.STOCK_UNIT_COST_PRICE) IS NOT NULL
                     AND VALIDATE_CONVERSION(
                         TRIM(S.STOCK_UNIT_COST_PRICE) AS NUMBER
                     ) = 1
                    THEN 1 ELSE 0
                END AS VALID_UNIT_COST

            FROM STG_INVENTORY S
            WHERE S.PROCESSING_STATUS = 'PENDING'
            ORDER BY S.STAGING_ID;

        TYPE T_PENDING_ROWS IS TABLE OF C_PENDING%ROWTYPE;
        L_ROWS T_PENDING_ROWS;

        TYPE T_STATUS_ARRAY IS TABLE OF VARCHAR2(20)
            INDEX BY PLS_INTEGER;

        TYPE T_REASON_ARRAY IS TABLE OF VARCHAR2(1000)
            INDEX BY PLS_INTEGER;

        L_STATUS T_STATUS_ARRAY;
        L_REJECTION T_REASON_ARRAY;
        L_WARNING T_REASON_ARRAY;

        L_LIMIT PLS_INTEGER;
        L_BATCH_NUMBER PLS_INTEGER := 0;
        L_TOTAL_PROCESSED NUMBER := 0;
        L_TOTAL_ACCEPTED NUMBER := 0;
        L_TOTAL_REJECTED NUMBER := 0;

        -- Adds multiple explanations without overwriting
        -- explanations already recorded.
        PROCEDURE ADD_MESSAGE(
            P_TARGET IN OUT NOCOPY VARCHAR2,
            P_MESSAGE IN VARCHAR2
        )
        IS
        BEGIN
            IF P_TARGET IS NULL THEN
                P_TARGET := P_MESSAGE;
            ELSE
                P_TARGET := P_TARGET || '; ' || P_MESSAGE;
            END IF;
        END ADD_MESSAGE;

    BEGIN
        ------------------------------------------------------------
        -- Validate the requested batch size.
        ------------------------------------------------------------
        IF P_BATCH_SIZE IS NULL
           OR P_BATCH_SIZE < 1
           OR P_BATCH_SIZE <> TRUNC(P_BATCH_SIZE)
           OR P_BATCH_SIZE > 50000
        THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'Batch size must be a whole number between 1 and 50000.'
            );
        END IF;

        L_LIMIT := TRUNC(P_BATCH_SIZE);

        DBMS_OUTPUT.PUT_LINE(
            'Starting inventory validation. Batch size: ' || L_LIMIT
        );

        OPEN C_PENDING;

        LOOP
            FETCH C_PENDING
            BULK COLLECT INTO L_ROWS
            LIMIT L_LIMIT;

            EXIT WHEN L_ROWS.COUNT = 0;

            L_BATCH_NUMBER := L_BATCH_NUMBER + 1;

            L_STATUS.DELETE;
            L_REJECTION.DELETE;
            L_WARNING.DELETE;

            --------------------------------------------------------
            -- Validate every record in the current batch.
            --------------------------------------------------------
            FOR I IN 1 .. L_ROWS.COUNT LOOP

    L_STATUS(I) := 'ACCEPTED';
    L_REJECTION(I) := NULL;
    L_WARNING(I) := NULL;
                ----------------------------------------------------
                -- A. Check required source fields.
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).START_DATE) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing start date'
                    );
                END IF;

                IF TRIM(L_ROWS(I).END_DATE) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing end date'
                    );
                END IF;

                IF TRIM(L_ROWS(I).STOCK_STATUS) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing stock status'
                    );
                END IF;

                IF TRIM(L_ROWS(I).SUPPLIER) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing supplier'
                    );
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_NO) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing product number'
                    );
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_DESCRIPTION) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing product description'
                    );
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_DIVISION) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing product division'
                    );
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_CATEGORY) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing product category'
                    );
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_SUBCATEGORY) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing product subcategory'
                    );
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_SEGMENT) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing product segment'
                    );
                END IF;

                IF TRIM(L_ROWS(I).STORE) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing store'
                    );
                END IF;

                IF TRIM(L_ROWS(I).STORE_TYPE) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing store type'
                    );
                END IF;

                IF TRIM(L_ROWS(I).SALES_CHANNEL) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing sales channel'
                    );
                END IF;

                IF TRIM(L_ROWS(I).QTY_ON_HAND) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing quantity'
                    );
                END IF;

                IF TRIM(L_ROWS(I).STOCKS_SELLING_AMOUNT) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing stocks selling amount'
                    );
                END IF;

                IF TRIM(L_ROWS(I).COST_OF_STOCKS) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing cost of stocks'
                    );
                END IF;

                IF TRIM(L_ROWS(I).STOCK_UNIT_SELLING_PRICE) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing unit selling price'
                    );
                END IF;

                IF TRIM(L_ROWS(I).STOCK_UNIT_COST_PRICE) IS NULL THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Missing unit cost price'
                    );
                END IF;

                ----------------------------------------------------
                -- B. Check date formats.
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).START_DATE) IS NOT NULL
                   AND L_ROWS(I).VALID_START_DATE = 0
                THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Invalid start date format'
                    );
                END IF;

                IF TRIM(L_ROWS(I).END_DATE) IS NOT NULL
                   AND L_ROWS(I).VALID_END_DATE = 0
                THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Invalid end date format'
                    );
                END IF;

                ----------------------------------------------------
                -- C. Check numeric formats.
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).QTY_ON_HAND) IS NOT NULL
                   AND L_ROWS(I).VALID_QTY = 0
                THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Invalid quantity format'
                    );
                END IF;

                IF TRIM(L_ROWS(I).STOCKS_SELLING_AMOUNT) IS NOT NULL
                   AND L_ROWS(I).VALID_SELLING_AMOUNT = 0
                THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Invalid selling amount format'
                    );
                END IF;

                IF TRIM(L_ROWS(I).COST_OF_STOCKS) IS NOT NULL
                   AND L_ROWS(I).VALID_STOCK_COST = 0
                THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Invalid stock cost format'
                    );
                END IF;

                IF TRIM(L_ROWS(I).STOCK_UNIT_SELLING_PRICE) IS NOT NULL
                   AND L_ROWS(I).VALID_UNIT_SELLING_PRICE = 0
                THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Invalid unit selling price format'
                    );
                END IF;

                IF TRIM(L_ROWS(I).STOCK_UNIT_COST_PRICE) IS NOT NULL
                   AND L_ROWS(I).VALID_UNIT_COST = 0
                THEN
                    ADD_MESSAGE(
                        L_REJECTION(I), 'Invalid unit cost format'
                    );
                END IF;

                ----------------------------------------------------
                -- D. Check date range.
                ----------------------------------------------------
                IF L_ROWS(I).VALID_START_DATE = 1
                   AND L_ROWS(I).VALID_END_DATE = 1
                THEN
                    IF TO_DATE(
                        TRIM(L_ROWS(I).START_DATE),
                        'FXYYYY-MM-DD'
                    ) >
                       TO_DATE(
                        TRIM(L_ROWS(I).END_DATE),
                        'FXYYYY-MM-DD'
                    )
                    THEN
                        ADD_MESSAGE(
                            L_REJECTION(I),
                            'Start date is after end date'
                        );
                    END IF;
                END IF;

                ----------------------------------------------------
                -- E. Add warnings for unusual but preserved values.
                ----------------------------------------------------
                IF L_ROWS(I).VALID_QTY = 1
                   AND TO_NUMBER(TRIM(L_ROWS(I).QTY_ON_HAND)) < 0
                THEN
                    ADD_MESSAGE(
                        L_WARNING(I), 'Negative stock quantity'
                    );
                END IF;

                IF L_ROWS(I).VALID_STOCK_COST = 1
                   AND TO_NUMBER(TRIM(L_ROWS(I).COST_OF_STOCKS)) < 0
                THEN
                    ADD_MESSAGE(
                        L_WARNING(I), 'Negative stock cost'
                    );
                END IF;

                IF L_ROWS(I).VALID_UNIT_COST = 1
                   AND TO_NUMBER(
                       TRIM(L_ROWS(I).STOCK_UNIT_COST_PRICE)
                   ) < 0
                THEN
                    ADD_MESSAGE(
                        L_WARNING(I), 'Negative unit cost'
                    );
                END IF;

                IF TRIM(L_ROWS(I).END_DATE) = '9999-12-31'
                THEN
                    ADD_MESSAGE(
                        L_WARNING(I), 'Open-ended inventory date'
                    );
                END IF;

                ----------------------------------------------------
                -- F. Check stock cost calculation consistency.
                -- Original values are never changed.
                ----------------------------------------------------
                IF L_ROWS(I).VALID_QTY = 1
                   AND L_ROWS(I).VALID_STOCK_COST = 1
                   AND L_ROWS(I).VALID_UNIT_COST = 1
                THEN
                    IF ABS(
                        TO_NUMBER(TRIM(L_ROWS(I).COST_OF_STOCKS))
                        -
                        (
                            TO_NUMBER(TRIM(L_ROWS(I).QTY_ON_HAND))
                            *
                            TO_NUMBER(
                                TRIM(L_ROWS(I).STOCK_UNIT_COST_PRICE)
                            )
                        )
                    ) > 0.01
                    THEN
                        ADD_MESSAGE(
                            L_WARNING(I),
                            'Stock cost differs from quantity multiplied by unit cost'
                        );
                    END IF;
                END IF;

                ----------------------------------------------------
-- G. Decide the final processing status.
----------------------------------------------------
IF L_REJECTION(I) IS NOT NULL THEN
    L_STATUS(I) := 'REJECTED';
ELSE
    L_STATUS(I) := 'ACCEPTED';
END IF;

IF L_STATUS(I) = 'ACCEPTED' THEN
    L_TOTAL_ACCEPTED := L_TOTAL_ACCEPTED + 1;
ELSE
    L_TOTAL_REJECTED := L_TOTAL_REJECTED + 1;
END IF;

            END LOOP;

            --------------------------------------------------------
            -- Update the entire batch using FORALL.
            --------------------------------------------------------
            FORALL I IN 1 .. L_ROWS.COUNT
                UPDATE STG_INVENTORY
                SET
                    PROCESSING_STATUS = L_STATUS(I),
                    REJECTION_REASON = L_REJECTION(I),
                    WARNING_REASON = L_WARNING(I)
                WHERE STAGING_ID = L_ROWS(I).STAGING_ID
                  AND PROCESSING_STATUS = 'PENDING';

            COMMIT;

            L_TOTAL_PROCESSED :=
                L_TOTAL_PROCESSED + L_ROWS.COUNT;

            DBMS_OUTPUT.PUT_LINE(
                'Batch ' || L_BATCH_NUMBER ||
                ' completed. Records: ' || L_ROWS.COUNT
            );

        END LOOP;

        CLOSE C_PENDING;

        ------------------------------------------------------------
        -- Synchronize cleaning results with the import batch.
        ------------------------------------------------------------
        UPDATE IMPORT_BATCHES B
        SET
            ACCEPTED_ROWS = (
                SELECT COUNT(*)
                FROM STG_INVENTORY S
                WHERE S.BATCH_ID = B.BATCH_ID
                  AND S.PROCESSING_STATUS = 'ACCEPTED'
            ),
            REJECTED_ROWS = (
                SELECT COUNT(*)
                FROM STG_INVENTORY S
                WHERE S.BATCH_ID = B.BATCH_ID
                  AND S.PROCESSING_STATUS = 'REJECTED'
            )
        WHERE B.DATASET_TYPE = 'INVENTORY'
          AND EXISTS (
              SELECT 1
              FROM STG_INVENTORY S
              WHERE S.BATCH_ID = B.BATCH_ID
          );

        COMMIT;

        ------------------------------------------------------------
        -- Display validation results.
        ------------------------------------------------------------
        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE('INVENTORY VALIDATION COMPLETED');

        DBMS_OUTPUT.PUT_LINE(
            'Total processed: ' || L_TOTAL_PROCESSED
        );

        DBMS_OUTPUT.PUT_LINE(
            'Accepted: ' || L_TOTAL_ACCEPTED
        );

        DBMS_OUTPUT.PUT_LINE(
            'Rejected: ' || L_TOTAL_REJECTED
        );

        DBMS_OUTPUT.PUT_LINE('--------------------------------');

    EXCEPTION
        WHEN OTHERS THEN
            IF C_PENDING%ISOPEN THEN
                CLOSE C_PENDING;
            END IF;

            ROLLBACK;

            DBMS_OUTPUT.PUT_LINE(
                'Inventory validation failed: ' || SQLERRM
            );

            RAISE;

    END VALIDATE_INVENTORY;


    ----------------------------------------------------------------
    -- PROCEDURE 2: GET INVENTORY CLEANING REPORT
    ----------------------------------------------------------------
    PROCEDURE GET_INVENTORY_REPORT
    IS
        L_TOTAL NUMBER;
        L_PENDING NUMBER;
        L_ACCEPTED NUMBER;
        L_REJECTED NUMBER;
        L_WITH_WARNINGS NUMBER;

    BEGIN
        SELECT
            COUNT(*),

            NVL(SUM(
                CASE
                    WHEN PROCESSING_STATUS = 'PENDING'
                    THEN 1 ELSE 0
                END
            ), 0),

            NVL(SUM(
                CASE
                    WHEN PROCESSING_STATUS = 'ACCEPTED'
                    THEN 1 ELSE 0
                END
            ), 0),

            NVL(SUM(
                CASE
                    WHEN PROCESSING_STATUS = 'REJECTED'
                    THEN 1 ELSE 0
                END
            ), 0),

            NVL(SUM(
                CASE
                    WHEN PROCESSING_STATUS = 'ACCEPTED'
                     AND WARNING_REASON IS NOT NULL
                    THEN 1 ELSE 0
                END
            ), 0)

        INTO
            L_TOTAL,
            L_PENDING,
            L_ACCEPTED,
            L_REJECTED,
            L_WITH_WARNINGS

        FROM STG_INVENTORY;

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('EVOLUA INVENTORY CLEANING REPORT');
        DBMS_OUTPUT.PUT_LINE('================================');

        DBMS_OUTPUT.PUT_LINE('Total records: ' || L_TOTAL);
        DBMS_OUTPUT.PUT_LINE('Pending: ' || L_PENDING);
        DBMS_OUTPUT.PUT_LINE('Accepted: ' || L_ACCEPTED);
        DBMS_OUTPUT.PUT_LINE('Rejected: ' || L_REJECTED);

        DBMS_OUTPUT.PUT_LINE(
            'Accepted with warnings: ' || L_WITH_WARNINGS
        );

        DBMS_OUTPUT.PUT_LINE('================================');

    END GET_INVENTORY_REPORT;

END PKG_INVENTORY_CLEANING;
/

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STOCK"."PKG_PURCHASE_ORDER" AS

    ------------------------------------------------------------------
    -- Check that the user is active and has an allowed role.
    ------------------------------------------------------------------
    PROCEDURE CHECK_ALLOWED_ROLE(
        P_USER_ID       IN NUMBER,
        P_ALLOW_CLERK   IN BOOLEAN DEFAULT FALSE
    )
    IS
        L_ROLE_NAME APP_ROLES.ROLE_NAME%TYPE;
    BEGIN
        PKG_ACCESS_CONTROL.CHECK_USER_ACTIVE(P_USER_ID);

        SELECT R.ROLE_NAME
        INTO L_ROLE_NAME
        FROM APP_USERS U
        JOIN APP_ROLES R
          ON R.ROLE_ID = U.ROLE_ID
        WHERE U.USER_ID = P_USER_ID;

        IF L_ROLE_NAME NOT IN ('ADMIN', 'STOCK_MANAGER')
           AND NOT (P_ALLOW_CLERK AND L_ROLE_NAME = 'STOCK_CLERK')
        THEN
            RAISE_APPLICATION_ERROR(
                -20201,
                'Access denied: your role cannot perform this purchase-order operation.'
            );
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20202,
                'User or assigned role was not found.'
            );
    END CHECK_ALLOWED_ROLE;


    ------------------------------------------------------------------
    -- 1. CREATE PURCHASE ORDER
    ------------------------------------------------------------------
    PROCEDURE CREATE_ORDER(
        P_USER_ID       IN NUMBER,
        P_SUPPLIER_ID   IN NUMBER,
        P_STORE_ID      IN NUMBER,
        P_ORDER_DATE    IN DATE,
        P_EXPECTED_DATE IN DATE,
        P_ORDER_ID      OUT NUMBER
    )
    IS
        L_COUNT NUMBER;
    BEGIN
        SAVEPOINT SP_CREATE_PO;

        CHECK_ALLOWED_ROLE(P_USER_ID);

        IF P_ORDER_DATE IS NULL THEN
            RAISE_APPLICATION_ERROR(-20203, 'Order date is required.');
        END IF;

        IF P_EXPECTED_DATE IS NOT NULL
           AND P_EXPECTED_DATE < P_ORDER_DATE
        THEN
            RAISE_APPLICATION_ERROR(
                -20204,
                'Expected delivery date cannot be before the order date.'
            );
        END IF;

        SELECT COUNT(*)
        INTO L_COUNT
        FROM SUPPLIERS
        WHERE SUPPLIER_ID = P_SUPPLIER_ID;

        IF L_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20205, 'Supplier does not exist.');
        END IF;

        SELECT COUNT(*)
        INTO L_COUNT
        FROM STORES
        WHERE STORE_ID = P_STORE_ID;

        IF L_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20206, 'Store does not exist.');
        END IF;

        INSERT INTO PURCHASE_ORDERS (
            SUPPLIER_ID,
            STORE_ID,
            ORDER_DATE,
            EXPECTED_DATE,
            ORDER_STATUS
        )
        VALUES (
            P_SUPPLIER_ID,
            P_STORE_ID,
            P_ORDER_DATE,
            P_EXPECTED_DATE,
            'PENDING'
        )
        RETURNING PURCHASE_ORDER_ID INTO P_ORDER_ID;

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID,
            'CREATE',
            'PURCHASE_ORDERS',
            P_ORDER_ID,
            'Created purchase order. Initial status: PENDING.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Purchase order created successfully. ID: ' || P_ORDER_ID
        );

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_CREATE_PO;
            RAISE;
    END CREATE_ORDER;


    ------------------------------------------------------------------
    -- 2. ADD PRODUCT TO PURCHASE ORDER
    ------------------------------------------------------------------
    PROCEDURE ADD_ORDER_ITEM(
        P_USER_ID       IN NUMBER,
        P_ORDER_ID      IN NUMBER,
        P_PRODUCT_ID    IN NUMBER,
        P_QUANTITY      IN NUMBER,
        P_UNIT_COST     IN NUMBER
    )
    IS
        L_STATUS PURCHASE_ORDERS.ORDER_STATUS%TYPE;
        L_COUNT  NUMBER;
    BEGIN
        SAVEPOINT SP_ADD_PO_ITEM;

        CHECK_ALLOWED_ROLE(P_USER_ID);

        IF P_QUANTITY IS NULL OR P_QUANTITY <= 0 THEN
            RAISE_APPLICATION_ERROR(
                -20207,
                'Ordered quantity must be greater than zero.'
            );
        END IF;

        IF P_UNIT_COST IS NULL OR P_UNIT_COST < 0 THEN
            RAISE_APPLICATION_ERROR(
                -20208,
                'Unit cost cannot be negative or null.'
            );
        END IF;

        SELECT ORDER_STATUS
        INTO L_STATUS
        FROM PURCHASE_ORDERS
        WHERE PURCHASE_ORDER_ID = P_ORDER_ID
        FOR UPDATE;

        IF L_STATUS <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(
                -20209,
                'Products can only be added to a PENDING purchase order.'
            );
        END IF;

        SELECT COUNT(*)
        INTO L_COUNT
        FROM PRODUCTS
        WHERE PRODUCT_ID = P_PRODUCT_ID;

        IF L_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20210, 'Product does not exist.');
        END IF;

        INSERT INTO PURCHASE_ORDER_ITEMS (
            PURCHASE_ORDER_ID,
            PRODUCT_ID,
            QUANTITY_ORDERED,
            QUANTITY_RECEIVED,
            UNIT_COST
        )
        VALUES (
            P_ORDER_ID,
            P_PRODUCT_ID,
            P_QUANTITY,
            0,
            P_UNIT_COST
        );

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID,
            'ADD_ITEM',
            'PURCHASE_ORDER_ITEMS',
            P_ORDER_ID,
            'Added product ' || P_PRODUCT_ID ||
            ', quantity ' || P_QUANTITY ||
            ', unit cost ' || P_UNIT_COST
        );

        DBMS_OUTPUT.PUT_LINE('Product added to purchase order.');

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK TO SP_ADD_PO_ITEM;
            RAISE_APPLICATION_ERROR(
                -20211,
                'This product may already exist in the purchase order.'
            );
        WHEN NO_DATA_FOUND THEN
            ROLLBACK TO SP_ADD_PO_ITEM;
            RAISE_APPLICATION_ERROR(
                -20212,
                'Purchase order does not exist.'
            );
        WHEN OTHERS THEN
            ROLLBACK TO SP_ADD_PO_ITEM;
            RAISE;
    END ADD_ORDER_ITEM;


    ------------------------------------------------------------------
    -- 3. APPROVE PURCHASE ORDER
    ------------------------------------------------------------------
    PROCEDURE APPROVE_ORDER(
        P_USER_ID  IN NUMBER,
        P_ORDER_ID IN NUMBER
    )
    IS
        L_STATUS PURCHASE_ORDERS.ORDER_STATUS%TYPE;
    BEGIN
        SAVEPOINT SP_APPROVE_PO;

        CHECK_ALLOWED_ROLE(P_USER_ID);

        SELECT ORDER_STATUS
        INTO L_STATUS
        FROM PURCHASE_ORDERS
        WHERE PURCHASE_ORDER_ID = P_ORDER_ID
        FOR UPDATE;

        IF L_STATUS <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(
                -20213,
                'Only PENDING purchase orders can be approved.'
            );
        END IF;

        UPDATE PURCHASE_ORDERS
        SET ORDER_STATUS = 'APPROVED'
        WHERE PURCHASE_ORDER_ID = P_ORDER_ID;

        -- TRG_PO_STATUS_GUARD checks that the order has items.

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID,
            'APPROVE',
            'PURCHASE_ORDERS',
            P_ORDER_ID,
            'Purchase order approved.'
        );

        DBMS_OUTPUT.PUT_LINE('Purchase order approved.');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK TO SP_APPROVE_PO;
            RAISE_APPLICATION_ERROR(
                -20214,
                'Purchase order does not exist.'
            );
        WHEN OTHERS THEN
            ROLLBACK TO SP_APPROVE_PO;
            RAISE;
    END APPROVE_ORDER;


    ------------------------------------------------------------------
    -- 4. RECEIVE STOCK
    ------------------------------------------------------------------
    PROCEDURE RECEIVE_STOCK(
        P_USER_ID       IN NUMBER,
        P_PO_ITEM_ID    IN NUMBER,
        P_QUANTITY      IN NUMBER
    )
    IS
        L_ORDER_ID       PURCHASE_ORDER_ITEMS.PURCHASE_ORDER_ID%TYPE;
        L_PRODUCT_ID     PURCHASE_ORDER_ITEMS.PRODUCT_ID%TYPE;
        L_ORDERED        PURCHASE_ORDER_ITEMS.QUANTITY_ORDERED%TYPE;
        L_RECEIVED       PURCHASE_ORDER_ITEMS.QUANTITY_RECEIVED%TYPE;
        L_STORE_ID       PURCHASE_ORDERS.STORE_ID%TYPE;
        L_STATUS         PURCHASE_ORDERS.ORDER_STATUS%TYPE;
        L_BALANCE_COUNT  NUMBER;
        L_OUTSTANDING    NUMBER;
    BEGIN
        SAVEPOINT SP_RECEIVE_STOCK;

        CHECK_ALLOWED_ROLE(P_USER_ID, TRUE);

        IF P_QUANTITY IS NULL OR P_QUANTITY <= 0 THEN
            RAISE_APPLICATION_ERROR(
                -20215,
                'Received quantity must be greater than zero.'
            );
        END IF;

        SELECT
            I.PURCHASE_ORDER_ID,
            I.PRODUCT_ID,
            I.QUANTITY_ORDERED,
            I.QUANTITY_RECEIVED,
            O.STORE_ID,
            O.ORDER_STATUS
        INTO
            L_ORDER_ID,
            L_PRODUCT_ID,
            L_ORDERED,
            L_RECEIVED,
            L_STORE_ID,
            L_STATUS
        FROM PURCHASE_ORDER_ITEMS I
        JOIN PURCHASE_ORDERS O
          ON O.PURCHASE_ORDER_ID = I.PURCHASE_ORDER_ID
        WHERE I.PO_ITEM_ID = P_PO_ITEM_ID
        FOR UPDATE OF I.QUANTITY_RECEIVED;

        IF L_STATUS NOT IN ('APPROVED', 'PARTIALLY_RECEIVED') THEN
            RAISE_APPLICATION_ERROR(
                -20216,
                'Stock can only be received for APPROVED or PARTIALLY_RECEIVED orders.'
            );
        END IF;

        L_OUTSTANDING := L_ORDERED - L_RECEIVED;

        IF P_QUANTITY > L_OUTSTANDING THEN
            RAISE_APPLICATION_ERROR(
                -20217,
                'Received quantity exceeds outstanding quantity. Outstanding: ' ||
                L_OUTSTANDING
            );
        END IF;

        -- A verified opening balance must already exist.
        SELECT COUNT(*)
        INTO L_BALANCE_COUNT
        FROM STOCK_BALANCES
        WHERE PRODUCT_ID = L_PRODUCT_ID
          AND STORE_ID = L_STORE_ID;

        IF L_BALANCE_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20218,
                'No verified stock balance exists for this product and store. ' ||
                'Set a verified opening balance before receiving stock.'
            );
        END IF;

        UPDATE PURCHASE_ORDER_ITEMS
        SET QUANTITY_RECEIVED = QUANTITY_RECEIVED + P_QUANTITY
        WHERE PO_ITEM_ID = P_PO_ITEM_ID;

        -- Record the actual stock movement.
        PKG_STOCK_MOVEMENT.RECORD_MOVEMENT(
            P_USER_ID             => P_USER_ID,
            P_PRODUCT_ID          => L_PRODUCT_ID,
            P_STORE_ID            => L_STORE_ID,
            P_MOVEMENT_TYPE       => 'STOCK_IN',
            P_QUANTITY            => P_QUANTITY,
            P_MOVEMENT_DATE       => SYSDATE,
            P_NOTES               => 'Stock received against purchase order ' ||
                                     L_ORDER_ID,
            P_REFERENCE_TYPE      => 'PURCHASE_ORDER',
            P_REFERENCE_ID        => L_ORDER_ID
        );

        -- TRG_PO_ITEM_STATUS_SYNC updates the parent order status.

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID,
            'RECEIVE_STOCK',
            'PURCHASE_ORDER_ITEMS',
            P_PO_ITEM_ID,
            'Received quantity ' || P_QUANTITY ||
            ' for purchase order ' || L_ORDER_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'Stock received successfully. Quantity: ' || P_QUANTITY
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK TO SP_RECEIVE_STOCK;
            RAISE_APPLICATION_ERROR(
                -20219,
                'Purchase order item does not exist.'
            );
        WHEN OTHERS THEN
            ROLLBACK TO SP_RECEIVE_STOCK;
            RAISE;
    END RECEIVE_STOCK;


    ------------------------------------------------------------------
    -- 5. CANCEL PURCHASE ORDER
    ------------------------------------------------------------------
    PROCEDURE CANCEL_ORDER(
        P_USER_ID  IN NUMBER,
        P_ORDER_ID IN NUMBER
    )
    IS
        L_STATUS PURCHASE_ORDERS.ORDER_STATUS%TYPE;
    BEGIN
        SAVEPOINT SP_CANCEL_PO;

        CHECK_ALLOWED_ROLE(P_USER_ID);

        SELECT ORDER_STATUS
        INTO L_STATUS
        FROM PURCHASE_ORDERS
        WHERE PURCHASE_ORDER_ID = P_ORDER_ID
        FOR UPDATE;

        IF L_STATUS NOT IN ('PENDING', 'APPROVED') THEN
            RAISE_APPLICATION_ERROR(
                -20220,
                'Only PENDING or APPROVED orders can be cancelled.'
            );
        END IF;

        UPDATE PURCHASE_ORDERS
        SET ORDER_STATUS = 'CANCELLED'
        WHERE PURCHASE_ORDER_ID = P_ORDER_ID;

        -- TRG_PO_STATUS_GUARD also prevents cancellation after receipt.

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID,
            'CANCEL',
            'PURCHASE_ORDERS',
            P_ORDER_ID,
            'Purchase order cancelled.'
        );

        DBMS_OUTPUT.PUT_LINE('Purchase order cancelled.');

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK TO SP_CANCEL_PO;
            RAISE_APPLICATION_ERROR(
                -20221,
                'Purchase order does not exist.'
            );
        WHEN OTHERS THEN
            ROLLBACK TO SP_CANCEL_PO;
            RAISE;
    END CANCEL_ORDER;

END PKG_PURCHASE_ORDER;

/

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STOCK"."PKG_SALES_CLEANING" AS

    E_INVALID_BATCH_SIZE EXCEPTION;

    ----------------------------------------------------------------
    -- Validate YYYY-MM-DD dates
    ----------------------------------------------------------------
    FUNCTION IS_VALID_DATE(
        P_VALUE IN VARCHAR2
    ) RETURN BOOLEAN
    IS
        L_DATE DATE;
    BEGIN
        L_DATE := TO_DATE(TRIM(P_VALUE), 'FXYYYY-MM-DD');
        RETURN TRUE;
    EXCEPTION
        WHEN OTHERS THEN
            RETURN FALSE;
    END IS_VALID_DATE;


    ----------------------------------------------------------------
    -- Corrected numeric conversion
    ----------------------------------------------------------------
    FUNCTION PARSE_NUMBER(
        P_VALUE  IN VARCHAR2,
        P_NUMBER OUT NUMBER
    ) RETURN BOOLEAN
    IS
    BEGIN
        P_NUMBER := TO_NUMBER(
            TRIM(P_VALUE),
            '999999999999999999999999999999D999999999999',
            'NLS_NUMERIC_CHARACTERS=''.,'''
        );

        RETURN TRUE;

    EXCEPTION
        WHEN OTHERS THEN
            P_NUMBER := NULL;
            RETURN FALSE;
    END PARSE_NUMBER;


    ----------------------------------------------------------------
    -- Add validation messages
    ----------------------------------------------------------------
    PROCEDURE ADD_MESSAGE(
        P_CURRENT IN OUT VARCHAR2,
        P_MESSAGE IN VARCHAR2
    )
    IS
    BEGIN
        IF P_CURRENT IS NULL THEN
            P_CURRENT := SUBSTR(P_MESSAGE, 1, 1000);
        ELSE
            P_CURRENT := SUBSTR(
                P_CURRENT || '; ' || P_MESSAGE,
                1,
                1000
            );
        END IF;
    END ADD_MESSAGE;


    ----------------------------------------------------------------
    -- MAIN SALES CLEANING PROCEDURE
    ----------------------------------------------------------------
    PROCEDURE VALIDATE_SALES(
        P_BATCH_SIZE IN NUMBER DEFAULT 5000
    )
    IS

        CURSOR C_PENDING IS
            SELECT
                STAGING_ID,
                BATCH_ID,
                TRANSACTION_DATE,
                SALES_TYPE,
                IS_RETURN,
                REASON_OF_RETURN,
                SUPPLIER,
                PRODUCT_NO,
                PRODUCT_DESCRIPTION,
                PRODUCT_DIVISION,
                PRODUCT_CATEGORY,
                PRODUCT_SUBCATEGORY,
                PRODUCT_SEGMENT,
                STORE,
                SALES_CHANNEL,
                QTY_SOLD,
                SALES_AMOUNT,
                COGS,
                NUMBER_OF_TRANSACTIONS
            FROM STG_SALES
            WHERE PROCESSING_STATUS = 'PENDING'
            ORDER BY STAGING_ID;


        TYPE T_ROWS IS TABLE OF C_PENDING%ROWTYPE
            INDEX BY PLS_INTEGER;

        TYPE T_STATUS IS TABLE OF VARCHAR2(20)
            INDEX BY PLS_INTEGER;

        TYPE T_MESSAGE IS TABLE OF VARCHAR2(1000)
            INDEX BY PLS_INTEGER;

        L_ROWS       T_ROWS;
        L_STATUS     T_STATUS;
        L_REJECTION  T_MESSAGE;
        L_WARNING    T_MESSAGE;

        L_QTY          NUMBER;
        L_AMOUNT       NUMBER;
        L_COGS         NUMBER;
        L_TRANSACTIONS NUMBER;

        L_ACCEPTED      NUMBER := 0;
        L_REJECTED      NUMBER := 0;
        L_WARNING_COUNT NUMBER := 0;

    BEGIN

        ------------------------------------------------------------
        -- Validate batch size
        ------------------------------------------------------------
        IF P_BATCH_SIZE IS NULL
           OR P_BATCH_SIZE <= 0
           OR P_BATCH_SIZE <> TRUNC(P_BATCH_SIZE)
        THEN
            RAISE E_INVALID_BATCH_SIZE;
        END IF;

        DBMS_OUTPUT.PUT_LINE('SALES CLEANING STARTED');

        OPEN C_PENDING;

        LOOP

            FETCH C_PENDING
            BULK COLLECT INTO L_ROWS
            LIMIT P_BATCH_SIZE;

            EXIT WHEN L_ROWS.COUNT = 0;


            --------------------------------------------------------
            -- Validate each fetched record
            --------------------------------------------------------
            FOR I IN 1 .. L_ROWS.COUNT LOOP

                L_STATUS(I) := 'ACCEPTED';
                L_REJECTION(I) := NULL;
                L_WARNING(I) := NULL;

                L_QTY := NULL;
                L_AMOUNT := NULL;
                L_COGS := NULL;
                L_TRANSACTIONS := NULL;


                ----------------------------------------------------
                -- 1. Required fields
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).TRANSACTION_DATE) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing transaction date');
                END IF;

                IF TRIM(L_ROWS(I).SALES_TYPE) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing sales type');
                END IF;

                IF TRIM(L_ROWS(I).IS_RETURN) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing return flag');
                END IF;

                IF TRIM(L_ROWS(I).SUPPLIER) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing supplier');
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_NO) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing product number');
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_DESCRIPTION) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing product description');
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_DIVISION) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing product division');
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_CATEGORY) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing product category');
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_SUBCATEGORY) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing product subcategory');
                END IF;

                IF TRIM(L_ROWS(I).PRODUCT_SEGMENT) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing product segment');
                END IF;

                IF TRIM(L_ROWS(I).STORE) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing store');
                END IF;

                IF TRIM(L_ROWS(I).SALES_CHANNEL) IS NULL THEN
                    ADD_MESSAGE(L_REJECTION(I), 'Missing sales channel');
                END IF;


                ----------------------------------------------------
                -- 2. Date validation
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).TRANSACTION_DATE) IS NOT NULL THEN

                    IF NOT IS_VALID_DATE(L_ROWS(I).TRANSACTION_DATE) THEN
                        ADD_MESSAGE(L_REJECTION(I), 'Invalid transaction date');
                    END IF;

                END IF;


                ----------------------------------------------------
                -- 3. Return flag validation
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).IS_RETURN) IS NOT NULL THEN

                    IF TRIM(L_ROWS(I).IS_RETURN) NOT IN ('0', '1') THEN
                        ADD_MESSAGE(
                            L_REJECTION(I),
                            'Invalid return flag: expected 0 or 1'
                        );
                    END IF;

                END IF;


                ----------------------------------------------------
                -- 4. Quantity validation
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).QTY_SOLD) IS NULL THEN

                    ADD_MESSAGE(L_REJECTION(I), 'Missing quantity sold');

                ELSIF NOT PARSE_NUMBER(L_ROWS(I).QTY_SOLD, L_QTY) THEN

                    ADD_MESSAGE(L_REJECTION(I), 'Invalid quantity sold');

                END IF;


                ----------------------------------------------------
                -- 5. Sales amount validation
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).SALES_AMOUNT) IS NULL THEN

                    ADD_MESSAGE(L_REJECTION(I), 'Missing sales amount');

                ELSIF NOT PARSE_NUMBER(L_ROWS(I).SALES_AMOUNT, L_AMOUNT) THEN

                    ADD_MESSAGE(L_REJECTION(I), 'Invalid sales amount');

                END IF;


                ----------------------------------------------------
                -- 6. COGS validation
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).COGS) IS NULL THEN

                    ADD_MESSAGE(L_REJECTION(I), 'Missing COGS');

                ELSIF NOT PARSE_NUMBER(L_ROWS(I).COGS, L_COGS) THEN

                    ADD_MESSAGE(L_REJECTION(I), 'Invalid COGS');

                END IF;


                ----------------------------------------------------
                -- 7. Number of transactions validation
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).NUMBER_OF_TRANSACTIONS) IS NULL THEN

                    ADD_MESSAGE(
                        L_REJECTION(I),
                        'Missing number of transactions'
                    );

                ELSIF NOT PARSE_NUMBER(
                    L_ROWS(I).NUMBER_OF_TRANSACTIONS,
                    L_TRANSACTIONS
                ) THEN

                    ADD_MESSAGE(
                        L_REJECTION(I),
                        'Invalid number of transactions'
                    );

                ELSE

                    IF L_TRANSACTIONS < 0 THEN

                        ADD_MESSAGE(
                            L_REJECTION(I),
                            'Negative number of transactions'
                        );

                    ELSIF L_TRANSACTIONS <> TRUNC(L_TRANSACTIONS) THEN

                        ADD_MESSAGE(
                            L_REJECTION(I),
                            'Number of transactions must be a whole number'
                        );

                    END IF;

                END IF;


                ----------------------------------------------------
                -- 8. Business rules for normal sales and returns
                ----------------------------------------------------
                IF TRIM(L_ROWS(I).IS_RETURN) IN ('0', '1') THEN

                    IF TRIM(L_ROWS(I).IS_RETURN) = '0' THEN

                        IF L_QTY < 0 THEN
                            ADD_MESSAGE(
                                L_REJECTION(I),
                                'Negative quantity on a normal sale'
                            );
                        END IF;

                        IF L_AMOUNT < 0 THEN
                            ADD_MESSAGE(
                                L_REJECTION(I),
                                'Negative sales amount on a normal sale'
                            );
                        END IF;

                        IF L_COGS < 0 THEN
                            ADD_MESSAGE(
                                L_REJECTION(I),
                                'Negative COGS on a normal sale'
                            );
                        END IF;

                        IF L_QTY = 0 THEN
                            ADD_MESSAGE(
                                L_WARNING(I),
                                'Zero quantity on a normal sale; review required'
                            );
                        END IF;

                    ELSE

                        IF TRIM(L_ROWS(I).REASON_OF_RETURN) IS NULL THEN
                            ADD_MESSAGE(
                                L_WARNING(I),
                                'Return transaction has no reason recorded'
                            );
                        END IF;

                    END IF;

                END IF;


                ----------------------------------------------------
                -- 9. Final decision
                ----------------------------------------------------
                IF L_REJECTION(I) IS NOT NULL THEN

                    L_STATUS(I) := 'REJECTED';
                    L_REJECTED := L_REJECTED + 1;

                ELSE

                    L_STATUS(I) := 'ACCEPTED';
                    L_ACCEPTED := L_ACCEPTED + 1;

                    IF L_WARNING(I) IS NOT NULL THEN
                        L_WARNING_COUNT := L_WARNING_COUNT + 1;
                    END IF;

                END IF;

            END LOOP;


            --------------------------------------------------------
            -- 10. Update staging rows using FORALL
            --------------------------------------------------------
            FORALL I IN 1 .. L_ROWS.COUNT

                UPDATE STG_SALES
                SET
                    PROCESSING_STATUS = L_STATUS(I),
                    REJECTION_REASON = L_REJECTION(I),
                    WARNING_REASON = L_WARNING(I)
                WHERE STAGING_ID = L_ROWS(I).STAGING_ID
                  AND PROCESSING_STATUS = 'PENDING';


            COMMIT;

            DBMS_OUTPUT.PUT_LINE(
                'Processed ' || L_ROWS.COUNT || ' records.'
            );

        END LOOP;

        CLOSE C_PENDING;


        ------------------------------------------------------------
        -- 11. Update import batch counters
        ------------------------------------------------------------
        UPDATE IMPORT_BATCHES IB
        SET
            ACCEPTED_ROWS = (
                SELECT COUNT(*)
                FROM STG_SALES S
                WHERE S.BATCH_ID = IB.BATCH_ID
                  AND S.PROCESSING_STATUS = 'ACCEPTED'
            ),
            REJECTED_ROWS = (
                SELECT COUNT(*)
                FROM STG_SALES S
                WHERE S.BATCH_ID = IB.BATCH_ID
                  AND S.PROCESSING_STATUS = 'REJECTED'
            )
        WHERE IB.DATASET_TYPE = 'SALES'
          AND EXISTS (
              SELECT 1
              FROM STG_SALES S
              WHERE S.BATCH_ID = IB.BATCH_ID
          );

        COMMIT;


        ------------------------------------------------------------
        -- 12. Final summary
        ------------------------------------------------------------
        DBMS_OUTPUT.PUT_LINE('----------------------------------');
        DBMS_OUTPUT.PUT_LINE('SALES CLEANING COMPLETED');
        DBMS_OUTPUT.PUT_LINE('Accepted: ' || L_ACCEPTED);
        DBMS_OUTPUT.PUT_LINE('Rejected: ' || L_REJECTED);
        DBMS_OUTPUT.PUT_LINE('Accepted with warnings: ' || L_WARNING_COUNT);
        DBMS_OUTPUT.PUT_LINE('----------------------------------');


    EXCEPTION

        WHEN E_INVALID_BATCH_SIZE THEN

            IF C_PENDING%ISOPEN THEN
                CLOSE C_PENDING;
            END IF;

            RAISE_APPLICATION_ERROR(
                -20001,
                'Batch size must be a positive whole number.'
            );

        WHEN OTHERS THEN

            IF C_PENDING%ISOPEN THEN
                CLOSE C_PENDING;
            END IF;

            ROLLBACK;
            RAISE;

    END VALIDATE_SALES;


    ----------------------------------------------------------------
    -- SALES CLEANING REPORT
    ----------------------------------------------------------------
    PROCEDURE GET_SALES_REPORT
    IS
    BEGIN

        DBMS_OUTPUT.PUT_LINE('========== SALES CLEANING REPORT ==========');

        FOR R IN (
            SELECT
                PROCESSING_STATUS,
                COUNT(*) AS TOTAL_RECORDS
            FROM STG_SALES
            GROUP BY PROCESSING_STATUS
            ORDER BY PROCESSING_STATUS
        )
        LOOP

            DBMS_OUTPUT.PUT_LINE(
                R.PROCESSING_STATUS || ': ' || R.TOTAL_RECORDS
            );

        END LOOP;


        FOR R IN (
            SELECT
                COUNT(*) AS TOTAL_ACCEPTED,

                SUM(
                    CASE
                        WHEN WARNING_REASON IS NOT NULL THEN 1
                        ELSE 0
                    END
                ) AS ACCEPTED_WITH_WARNINGS,

                SUM(
                    CASE
                        WHEN WARNING_REASON LIKE '%no reason recorded%'
                        THEN 1 ELSE 0
                    END
                ) AS RETURNS_WITHOUT_REASONS,

                SUM(
                    CASE
                        WHEN WARNING_REASON LIKE '%Zero quantity%'
                        THEN 1 ELSE 0
                    END
                ) AS ZERO_QUANTITY_SALES

            FROM STG_SALES
            WHERE PROCESSING_STATUS = 'ACCEPTED'
        )
        LOOP

            DBMS_OUTPUT.PUT_LINE(
                'Accepted records: ' || R.TOTAL_ACCEPTED
            );

            DBMS_OUTPUT.PUT_LINE(
                'Accepted with warnings: ' || R.ACCEPTED_WITH_WARNINGS
            );

            DBMS_OUTPUT.PUT_LINE(
                'Returns without reasons: ' || R.RETURNS_WITHOUT_REASONS
            );

            DBMS_OUTPUT.PUT_LINE(
                'Zero quantity sales: ' || R.ZERO_QUANTITY_SALES
            );

        END LOOP;

        DBMS_OUTPUT.PUT_LINE('============================================');

    END GET_SALES_REPORT;

END PKG_SALES_CLEANING;

/

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STOCK"."PKG_SALES_FORECASTING" AS

    PROCEDURE GENERATE_HORIZON_FORECAST(
        P_USER_ID IN NUMBER,
        P_HORIZON IN NUMBER,
        P_TARGET_NAME IN VARCHAR2,
        P_PRODUCT_ID IN NUMBER,
        P_STORE_ID IN NUMBER,
        P_RESULT OUT SYS_REFCURSOR
    );

    PROCEDURE GENERATE_FORECAST(
        P_USER_ID IN NUMBER,
        P_ALPHA   IN NUMBER DEFAULT 0.3,
        P_RESULT  OUT SYS_REFCURSOR
    )
    IS
        TYPE NUMBER_ARRAY IS TABLE OF NUMBER
            INDEX BY PLS_INTEGER;

        TYPE DATE_ARRAY IS TABLE OF DATE
            INDEX BY PLS_INTEGER;

        V_ACTUALS NUMBER_ARRAY;
        V_MONTHS  DATE_ARRAY;

        V_MA_PREDICTIONS  NUMBER_ARRAY;
        V_SES_PREDICTIONS NUMBER_ARRAY;

        V_COUNT NUMBER := 0;

        V_LEVEL NUMBER;
        V_MA_FORECAST NUMBER;
        V_SES_FORECAST NUMBER;

        V_MA_ABSOLUTE_ERROR NUMBER := 0;
        V_MA_SQUARED_ERROR  NUMBER := 0;

        V_SES_ABSOLUTE_ERROR NUMBER := 0;
        V_SES_SQUARED_ERROR  NUMBER := 0;

        V_MA_MAE  NUMBER;
        V_MA_RMSE NUMBER;

        V_SES_MAE  NUMBER;
        V_SES_RMSE NUMBER;

        V_TRAINING_END DATE := DATE '2026-03-01';

        CURSOR C_MONTHLY_SALES IS
            SELECT
                TRUNC(TRANSACTION_DATE, 'MM') AS SALES_MONTH,
                SUM(SALES_AMOUNT) AS NET_SALES
            FROM SALES
            WHERE TRANSACTION_DATE >= DATE '2025-06-01'
              AND TRANSACTION_DATE < DATE '2026-04-01'
            GROUP BY TRUNC(TRANSACTION_DATE, 'MM')
            ORDER BY TRUNC(TRANSACTION_DATE, 'MM');

        PROCEDURE SAVE_FORECAST(
            P_MODEL_NAME IN VARCHAR2,
            P_FORECAST_VALUE IN NUMBER,
            P_MAE IN NUMBER,
            P_RMSE IN NUMBER,
            P_ALPHA_VALUE IN NUMBER
        )
        IS
        BEGIN
            MERGE INTO EVOLUA_SALES_FORECAST T
            USING (
                SELECT
                    DATE '2026-05-01' AS FORECAST_MONTH,
                    P_MODEL_NAME AS MODEL_NAME
                FROM DUAL
            ) S
            ON (
                T.FORECAST_MONTH = S.FORECAST_MONTH
                AND T.MODEL_NAME = S.MODEL_NAME
                AND T.TARGET_NAME IS NULL
                AND T.FORECAST_HORIZON IS NULL
                AND T.PRODUCT_ID IS NULL
                AND T.STORE_ID IS NULL
            )
            WHEN MATCHED THEN
                UPDATE SET
                    T.FORECAST_VALUE = P_FORECAST_VALUE,
                    T.MAE = P_MAE,
                    T.RMSE = P_RMSE,
                    T.TRAINING_END_MONTH = V_TRAINING_END,
                    T.EVALUATION_PERIODS = 3,
                    T.SMOOTHING_ALPHA = P_ALPHA_VALUE,
                    T.CREATED_BY = P_USER_ID,
                    T.CREATED_AT = SYSTIMESTAMP
            WHEN NOT MATCHED THEN
                INSERT (
                    FORECAST_MONTH,
                    MODEL_NAME,
                    FORECAST_VALUE,
                    MAE,
                    RMSE,
                    TRAINING_END_MONTH,
                    EVALUATION_PERIODS,
                    SMOOTHING_ALPHA,
                    CREATED_BY
                )
                VALUES (
                    DATE '2026-05-01',
                    P_MODEL_NAME,
                    P_FORECAST_VALUE,
                    P_MAE,
                    P_RMSE,
                    V_TRAINING_END,
                    3,
                    P_ALPHA_VALUE,
                    P_USER_ID
                );
        END SAVE_FORECAST;

    BEGIN
        ------------------------------------------------
        -- 1. VALIDATE USER AND INPUT
        ------------------------------------------------

        PKG_ACCESS_CONTROL.CHECK_USER_ACTIVE(P_USER_ID);

        IF P_ALPHA <= 0 OR P_ALPHA > 1 THEN
            RAISE_APPLICATION_ERROR(
                -20530,
                'Alpha must be greater than 0 and not greater than 1.'
            );
        END IF;

        GENERATE_HORIZON_FORECAST(
            P_USER_ID, 1, 'SALES_AMOUNT', NULL, NULL, P_RESULT
        );
        RETURN;

        ------------------------------------------------
        -- 2. LOAD MONTHLY SALES DATA
        ------------------------------------------------

        FOR R IN C_MONTHLY_SALES LOOP

            V_COUNT := V_COUNT + 1;

            V_MONTHS(V_COUNT) := R.SALES_MONTH;
            V_ACTUALS(V_COUNT) := R.NET_SALES;

        END LOOP;

        IF V_COUNT <> 10 THEN
            RAISE_APPLICATION_ERROR(
                -20531,
                'Expected 10 complete monthly records from June 2025 to March 2026. Found: '
                || V_COUNT
            );
        END IF;

        FOR I IN 1..10 LOOP

            IF V_MONTHS(I) <> ADD_MONTHS(DATE '2025-06-01', I - 1) THEN
                RAISE_APPLICATION_ERROR(
                    -20532,
                    'Missing or unexpected sales month in the training data.'
                );
            END IF;

        END LOOP;

        ------------------------------------------------
        -- 3. THREE-MONTH MOVING AVERAGE BACKTEST
        ------------------------------------------------

        -- Test January, February and March 2026.
        -- Each prediction uses the previous three actual months.

        FOR I IN 8..10 LOOP

            V_MA_PREDICTIONS(I) :=
                (
                    V_ACTUALS(I - 1)
                    + V_ACTUALS(I - 2)
                    + V_ACTUALS(I - 3)
                ) / 3;

            V_MA_ABSOLUTE_ERROR :=
                V_MA_ABSOLUTE_ERROR
                + ABS(V_ACTUALS(I) - V_MA_PREDICTIONS(I));

            V_MA_SQUARED_ERROR :=
                V_MA_SQUARED_ERROR
                + POWER(
                    V_ACTUALS(I) - V_MA_PREDICTIONS(I),
                    2
                );

        END LOOP;

        V_MA_MAE := V_MA_ABSOLUTE_ERROR / 3;

        V_MA_RMSE := SQRT(V_MA_SQUARED_ERROR / 3);

        ------------------------------------------------
        -- 4. SIMPLE EXPONENTIAL SMOOTHING BACKTEST
        ------------------------------------------------

        -- Initial level is June 2025 actual sales.
        -- Each month's prediction uses the previous
        -- month's calculated smoothing level.

        V_LEVEL := V_ACTUALS(1);

        FOR I IN 2..10 LOOP

            V_SES_PREDICTIONS(I) := V_LEVEL;

            IF I >= 8 THEN

                V_SES_ABSOLUTE_ERROR :=
                    V_SES_ABSOLUTE_ERROR
                    + ABS(
                        V_ACTUALS(I) - V_SES_PREDICTIONS(I)
                    );

                V_SES_SQUARED_ERROR :=
                    V_SES_SQUARED_ERROR
                    + POWER(
                        V_ACTUALS(I) - V_SES_PREDICTIONS(I),
                        2
                    );

            END IF;

            -- Update smoothing level using actual sales.

            V_LEVEL :=
                P_ALPHA * V_ACTUALS(I)
                + (1 - P_ALPHA) * V_LEVEL;

        END LOOP;

        V_SES_MAE := V_SES_ABSOLUTE_ERROR / 3;

        V_SES_RMSE := SQRT(V_SES_SQUARED_ERROR / 3);

        ------------------------------------------------
        -- 5. GENERATE MAY 2026 MOVING AVERAGE
        ------------------------------------------------

        V_MA_FORECAST :=
            (
                V_ACTUALS(8)
                + V_ACTUALS(9)
                + V_ACTUALS(10)
            ) / 3;

        ------------------------------------------------
        -- 6. GENERATE MAY 2026 SES FORECAST
        ------------------------------------------------

        -- V_LEVEL now contains the updated smoothing
        -- level through March 2026.

        V_SES_FORECAST := V_LEVEL;

        ------------------------------------------------
        -- 7. SAVE BOTH FORECASTS
        ------------------------------------------------

        SAVE_FORECAST(
            'THREE_MONTH_MOVING_AVERAGE',
            V_MA_FORECAST,
            V_MA_MAE,
            V_MA_RMSE,
            NULL
        );

        SAVE_FORECAST(
            'SIMPLE_EXPONENTIAL_SMOOTHING',
            V_SES_FORECAST,
            V_SES_MAE,
            V_SES_RMSE,
            P_ALPHA
        );

        ------------------------------------------------
        -- 8. RETURN FORECAST RESULTS
        ------------------------------------------------

        OPEN P_RESULT FOR
            SELECT
                FORECAST_MONTH,
                MODEL_NAME,
                ROUND(FORECAST_VALUE, 2) AS FORECAST_VALUE,
                ROUND(MAE, 2) AS MAE,
                ROUND(RMSE, 2) AS RMSE,
                TRAINING_END_MONTH,
                EVALUATION_PERIODS,
                SMOOTHING_ALPHA,
                CREATED_AT
            FROM EVOLUA_SALES_FORECAST
            WHERE FORECAST_MONTH = DATE '2026-05-01'
            ORDER BY MAE, RMSE;

        DBMS_OUTPUT.PUT_LINE(
            'Forecasts generated successfully.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Backtest period: January to March 2026.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Training data: June 2025 to March 2026.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'SES alpha: ' || P_ALPHA
        );

    END GENERATE_FORECAST;

    PROCEDURE GENERATE_HORIZON_FORECAST(
        P_USER_ID IN NUMBER,
        P_HORIZON IN NUMBER,
        P_TARGET_NAME IN VARCHAR2,
        P_PRODUCT_ID IN NUMBER,
        P_STORE_ID IN NUMBER,
        P_RESULT OUT SYS_REFCURSOR
    )
    IS
        TYPE NUMBER_ARRAY IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
        TYPE DATE_ARRAY IS TABLE OF DATE INDEX BY PLS_INTEGER;

        V_ACTUALS NUMBER_ARRAY;
        V_WORKING NUMBER_ARRAY;
        V_MONTHS DATE_ARRAY;
        V_COUNT PLS_INTEGER := 0;
        V_START PLS_INTEGER;
        V_N PLS_INTEGER;
        V_TEST_START PLS_INTEGER;
        V_TEST_PERIODS PLS_INTEGER;
        V_TRAIN_COUNT PLS_INTEGER;
        V_I PLS_INTEGER;
        V_J PLS_INTEGER;
        V_K PLS_INTEGER;
        V_SUM_X NUMBER;
        V_SUM_Y NUMBER;
        V_SUM_XX NUMBER;
        V_SUM_XY NUMBER;
        V_DENOMINATOR NUMBER;
        V_SLOPE NUMBER;
        V_INTERCEPT NUMBER;
        V_PREDICTION NUMBER;
        V_MA_VALUE NUMBER;
        V_LR_VALUE NUMBER;
        V_MA_ABSOLUTE_ERROR NUMBER := 0;
        V_MA_SQUARED_ERROR NUMBER := 0;
        V_LR_ABSOLUTE_ERROR NUMBER := 0;
        V_LR_SQUARED_ERROR NUMBER := 0;
        V_MA_MAE NUMBER;
        V_MA_RMSE NUMBER;
        V_LR_MAE NUMBER;
        V_LR_RMSE NUMBER;
        V_SELECTED_MODEL VARCHAR2(50);
        V_TRAINING_START DATE;
        V_TRAINING_END DATE;
        V_EVALUATION_START DATE;
        V_TRAINING_MONTHS PLS_INTEGER;

        CURSOR C_MONTHLY_SALES IS
            SELECT TRUNC(TRANSACTION_DATE, 'MM') AS SALES_MONTH,
                   SUM(
                       CASE P_TARGET_NAME
                           WHEN 'SALES_AMOUNT' THEN NVL(SALES_AMOUNT, 0)
                           ELSE NVL(QTY_SOLD, 0)
                       END
                   ) AS TARGET_VALUE
              FROM SALES
             WHERE TRANSACTION_DATE < TRUNC(SYSDATE, 'MM')
               AND NVL(IS_RETURN, 0) = 0
               AND (P_PRODUCT_ID IS NULL OR PRODUCT_ID = P_PRODUCT_ID)
               AND (P_STORE_ID IS NULL OR STORE_ID = P_STORE_ID)
             GROUP BY TRUNC(TRANSACTION_DATE, 'MM')
             ORDER BY TRUNC(TRANSACTION_DATE, 'MM');

        PROCEDURE SAVE_PREDICTION(
            P_FORECAST_MONTH IN DATE,
            P_MODEL_NAME IN VARCHAR2,
            P_FORECAST_VALUE IN NUMBER,
            P_MAE IN NUMBER,
            P_RMSE IN NUMBER
        )
        IS
        BEGIN
            MERGE INTO EVOLUA_SALES_FORECAST T
            USING (
                SELECT P_FORECAST_MONTH AS FORECAST_MONTH,
                       P_MODEL_NAME AS MODEL_NAME,
                       P_TARGET_NAME AS TARGET_NAME,
                       P_HORIZON AS FORECAST_HORIZON,
                       P_PRODUCT_ID AS PRODUCT_ID,
                       P_STORE_ID AS STORE_ID
                  FROM DUAL
            ) S
               ON (T.FORECAST_MONTH = S.FORECAST_MONTH
                   AND T.MODEL_NAME = S.MODEL_NAME
                   AND T.TARGET_NAME = S.TARGET_NAME
                   AND T.FORECAST_HORIZON = S.FORECAST_HORIZON
                   AND (T.PRODUCT_ID = S.PRODUCT_ID OR
                        (T.PRODUCT_ID IS NULL AND S.PRODUCT_ID IS NULL))
                   AND (T.STORE_ID = S.STORE_ID OR
                        (T.STORE_ID IS NULL AND S.STORE_ID IS NULL)))
            WHEN MATCHED THEN UPDATE SET
                T.FORECAST_VALUE = P_FORECAST_VALUE,
                T.MAE = P_MAE,
                T.RMSE = P_RMSE,
                T.TRAINING_START_MONTH = V_TRAINING_START,
                T.TRAINING_END_MONTH = V_TRAINING_END,
                T.EVALUATION_START_MONTH = V_EVALUATION_START,
                T.EVALUATION_END_MONTH = V_TRAINING_END,
                T.EVALUATION_PERIODS = V_TEST_PERIODS,
                T.SMOOTHING_ALPHA = NULL,
                T.IS_SELECTED = CASE WHEN P_MODEL_NAME = V_SELECTED_MODEL THEN 'Y' ELSE 'N' END,
                T.CREATED_BY = P_USER_ID,
                T.CREATED_AT = SYSTIMESTAMP
            WHEN NOT MATCHED THEN INSERT (
                FORECAST_MONTH, MODEL_NAME, FORECAST_VALUE, MAE, RMSE,
                TRAINING_START_MONTH, TRAINING_END_MONTH, EVALUATION_START_MONTH,
                EVALUATION_END_MONTH, EVALUATION_PERIODS, TARGET_NAME,
                FORECAST_HORIZON, SMOOTHING_ALPHA, IS_SELECTED,
                PRODUCT_ID, STORE_ID, CREATED_BY
            ) VALUES (
                S.FORECAST_MONTH, S.MODEL_NAME, P_FORECAST_VALUE, P_MAE, P_RMSE,
                V_TRAINING_START, V_TRAINING_END, V_EVALUATION_START,
                V_TRAINING_END, V_TEST_PERIODS, S.TARGET_NAME,
                S.FORECAST_HORIZON, NULL,
                CASE WHEN P_MODEL_NAME = V_SELECTED_MODEL THEN 'Y' ELSE 'N' END,
                S.PRODUCT_ID, S.STORE_ID, P_USER_ID
            );
        END SAVE_PREDICTION;
    BEGIN
        PKG_ACCESS_CONTROL.CHECK_USER_ACTIVE(P_USER_ID);

        IF P_HORIZON IS NULL OR P_HORIZON NOT IN (1, 3, 6, 9, 12) THEN
            RAISE_APPLICATION_ERROR(-20533, 'Forecast horizon must be 1, 3, 6, 9, or 12 months.');
        END IF;
        IF P_TARGET_NAME NOT IN ('SALES_QUANTITY', 'SALES_AMOUNT') THEN
            RAISE_APPLICATION_ERROR(-20534, 'Forecast target must be SALES_QUANTITY or SALES_AMOUNT.');
        END IF;
        IF P_PRODUCT_ID IS NOT NULL AND P_PRODUCT_ID <= 0 THEN
            RAISE_APPLICATION_ERROR(-20535, 'Product ID must be a positive integer.');
        END IF;
        IF P_STORE_ID IS NOT NULL AND P_STORE_ID <= 0 THEN
            RAISE_APPLICATION_ERROR(-20536, 'Store ID must be a positive integer.');
        END IF;

        FOR R IN C_MONTHLY_SALES LOOP
            V_COUNT := V_COUNT + 1;
            V_MONTHS(V_COUNT) := R.SALES_MONTH;
            V_ACTUALS(V_COUNT) := R.TARGET_VALUE;
        END LOOP;

        V_START := V_COUNT;
        WHILE V_START > 1
          AND V_MONTHS(V_START - 1) = ADD_MONTHS(V_MONTHS(V_START), -1)
        LOOP
            V_START := V_START - 1;
        END LOOP;
        V_N := V_COUNT - V_START + 1;

        IF V_N < 4 THEN
            RAISE_APPLICATION_ERROR(
                -20537,
                'At least four consecutive completed sales months are required to train and evaluate both models.'
            );
        END IF;

        IF V_START > 1 THEN
            FOR V_I IN 1..V_N LOOP
                V_MONTHS(V_I) := V_MONTHS(V_START + V_I - 1);
                V_ACTUALS(V_I) := V_ACTUALS(V_START + V_I - 1);
            END LOOP;
        END IF;

        V_TRAINING_START := V_MONTHS(1);
        V_TRAINING_END := V_MONTHS(V_N);
        V_TEST_PERIODS := LEAST(12, V_N - 3);
        V_TEST_START := V_N - V_TEST_PERIODS + 1;
        V_EVALUATION_START := V_MONTHS(V_TEST_START);

        FOR V_I IN V_TEST_START..V_N LOOP
            V_TRAIN_COUNT := V_I - 1;
            V_MA_VALUE :=
                (V_ACTUALS(V_I - 1) + V_ACTUALS(V_I - 2) + V_ACTUALS(V_I - 3)) / 3;

            V_SUM_X := 0;
            V_SUM_Y := 0;
            V_SUM_XX := 0;
            V_SUM_XY := 0;
            FOR V_K IN 1..V_TRAIN_COUNT LOOP
                V_SUM_X := V_SUM_X + V_K - 1;
                V_SUM_Y := V_SUM_Y + V_ACTUALS(V_K);
                V_SUM_XX := V_SUM_XX + POWER(V_K - 1, 2);
                V_SUM_XY := V_SUM_XY + (V_K - 1) * V_ACTUALS(V_K);
            END LOOP;
            V_DENOMINATOR := V_TRAIN_COUNT * V_SUM_XX - POWER(V_SUM_X, 2);
            V_SLOPE := (V_TRAIN_COUNT * V_SUM_XY - V_SUM_X * V_SUM_Y) / V_DENOMINATOR;
            V_INTERCEPT := (V_SUM_Y - V_SLOPE * V_SUM_X) / V_TRAIN_COUNT;
            V_PREDICTION := V_INTERCEPT + V_SLOPE * V_TRAIN_COUNT;

            V_MA_ABSOLUTE_ERROR := V_MA_ABSOLUTE_ERROR + ABS(V_ACTUALS(V_I) - V_MA_VALUE);
            V_MA_SQUARED_ERROR := V_MA_SQUARED_ERROR + POWER(V_ACTUALS(V_I) - V_MA_VALUE, 2);
            V_LR_ABSOLUTE_ERROR := V_LR_ABSOLUTE_ERROR + ABS(V_ACTUALS(V_I) - V_PREDICTION);
            V_LR_SQUARED_ERROR := V_LR_SQUARED_ERROR + POWER(V_ACTUALS(V_I) - V_PREDICTION, 2);
        END LOOP;

        V_MA_MAE := V_MA_ABSOLUTE_ERROR / V_TEST_PERIODS;
        V_MA_RMSE := SQRT(V_MA_SQUARED_ERROR / V_TEST_PERIODS);
        V_LR_MAE := V_LR_ABSOLUTE_ERROR / V_TEST_PERIODS;
        V_LR_RMSE := SQRT(V_LR_SQUARED_ERROR / V_TEST_PERIODS);
        V_SELECTED_MODEL :=
            CASE
                WHEN V_MA_MAE < V_LR_MAE OR
                     (V_MA_MAE = V_LR_MAE AND V_MA_RMSE <= V_LR_RMSE)
                THEN 'THREE_MONTH_MOVING_AVERAGE'
                ELSE 'LINEAR_REGRESSION'
            END;

        FOR V_I IN 1..V_N LOOP
            V_WORKING(V_I) := V_ACTUALS(V_I);
        END LOOP;

        V_TRAIN_COUNT := V_N;
        V_SUM_X := 0;
        V_SUM_Y := 0;
        V_SUM_XX := 0;
        V_SUM_XY := 0;
        FOR V_K IN 1..V_TRAIN_COUNT LOOP
            V_SUM_X := V_SUM_X + V_K - 1;
            V_SUM_Y := V_SUM_Y + V_ACTUALS(V_K);
            V_SUM_XX := V_SUM_XX + POWER(V_K - 1, 2);
            V_SUM_XY := V_SUM_XY + (V_K - 1) * V_ACTUALS(V_K);
        END LOOP;
        V_DENOMINATOR := V_TRAIN_COUNT * V_SUM_XX - POWER(V_SUM_X, 2);
        V_SLOPE := (V_TRAIN_COUNT * V_SUM_XY - V_SUM_X * V_SUM_Y) / V_DENOMINATOR;
        V_INTERCEPT := (V_SUM_Y - V_SLOPE * V_SUM_X) / V_TRAIN_COUNT;

        FOR V_J IN 1..P_HORIZON LOOP
            V_MA_VALUE := GREATEST(
                0,
                (V_WORKING(V_N + V_J - 1) +
                 V_WORKING(V_N + V_J - 2) +
                 V_WORKING(V_N + V_J - 3)) / 3
            );
            V_WORKING(V_N + V_J) := V_MA_VALUE;
            V_LR_VALUE := GREATEST(0, V_INTERCEPT + V_SLOPE * (V_N + V_J - 1));

            SAVE_PREDICTION(
                ADD_MONTHS(V_TRAINING_END, V_J),
                'THREE_MONTH_MOVING_AVERAGE',
                ROUND(V_MA_VALUE, 2),
                V_MA_MAE,
                V_MA_RMSE
            );
            SAVE_PREDICTION(
                ADD_MONTHS(V_TRAINING_END, V_J),
                'LINEAR_REGRESSION',
                ROUND(V_LR_VALUE, 2),
                V_LR_MAE,
                V_LR_RMSE
            );
        END LOOP;

        OPEN P_RESULT FOR
            SELECT FORECAST_ID, FORECAST_MONTH, MODEL_NAME, FORECAST_VALUE,
                   MAE, RMSE, TRAINING_START_MONTH, TRAINING_END_MONTH,
                   EVALUATION_START_MONTH, EVALUATION_END_MONTH,
                   EVALUATION_PERIODS, TARGET_NAME, FORECAST_HORIZON,
                   PRODUCT_ID, STORE_ID, IS_SELECTED
              FROM EVOLUA_SALES_FORECAST
             WHERE TARGET_NAME = P_TARGET_NAME
               AND FORECAST_HORIZON = P_HORIZON
               AND (PRODUCT_ID = P_PRODUCT_ID OR
                    (PRODUCT_ID IS NULL AND P_PRODUCT_ID IS NULL))
               AND (STORE_ID = P_STORE_ID OR
                    (STORE_ID IS NULL AND P_STORE_ID IS NULL))
             ORDER BY FORECAST_MONTH, MODEL_NAME;

        DBMS_OUTPUT.PUT_LINE(
            'Generated ' || P_HORIZON || '-month ' || P_TARGET_NAME || ' forecasts for ' ||
            CASE WHEN V_TEST_PERIODS = 12 THEN
                'the required 12-month chronological evaluation.'
            ELSE
                V_TEST_PERIODS || '-month shorter chronological fallback; this is not the required 12-month evaluation.'
            END
        );
    END GENERATE_HORIZON_FORECAST;

END PKG_SALES_FORECASTING;

/

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STOCK"."PKG_STOCK_ALERT" AS

    ---------------------------------------------------------
    -- PRIVATE: CHECK USER ROLE
    ---------------------------------------------------------
    PROCEDURE CHECK_ALLOWED_ROLE (
        P_USER_ID IN NUMBER,
        P_ALLOWED_ROLES IN VARCHAR2
    ) IS
        V_ROLE_NAME APP_ROLES.ROLE_NAME%TYPE;
    BEGIN
        PKG_ACCESS_CONTROL.CHECK_USER_ACTIVE(P_USER_ID);

        SELECT R.ROLE_NAME
        INTO V_ROLE_NAME
        FROM APP_USERS U
        JOIN APP_ROLES R
            ON R.ROLE_ID = U.ROLE_ID
        WHERE U.USER_ID = P_USER_ID
          AND U.IS_ACTIVE = 'Y';

        IF INSTR(
            ',' || P_ALLOWED_ROLES || ',',
            ',' || V_ROLE_NAME || ','
        ) = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20301,
                'Access denied. Your role cannot perform this stock alert operation.'
            );
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20302,
                'User or user role was not found.'
            );
    END CHECK_ALLOWED_ROLE;


    ---------------------------------------------------------
    -- 1. CREATE OR UPDATE STOCK THRESHOLD
    ---------------------------------------------------------
    PROCEDURE SET_THRESHOLD (
        P_USER_ID          IN NUMBER,
        P_PRODUCT_ID       IN NUMBER,
        P_STORE_ID         IN NUMBER,
        P_MINIMUM_QUANTITY IN NUMBER,
        P_REORDER_QUANTITY IN NUMBER
    ) IS
        V_THRESHOLD_ID STOCK_THRESHOLDS.THRESHOLD_ID%TYPE;
        V_COUNT        NUMBER;
        V_ACTION       VARCHAR2(50);
    BEGIN
        SAVEPOINT SP_SET_THRESHOLD;

        CHECK_ALLOWED_ROLE(
            P_USER_ID,
            'ADMIN,STOCK_MANAGER'
        );

        IF P_PRODUCT_ID IS NULL
           OR P_STORE_ID IS NULL
           OR P_MINIMUM_QUANTITY IS NULL
           OR P_REORDER_QUANTITY IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20303,
                'All threshold values are required.'
            );
        END IF;

        IF P_MINIMUM_QUANTITY < 0
           OR P_REORDER_QUANTITY < P_MINIMUM_QUANTITY THEN
            RAISE_APPLICATION_ERROR(
                -20304,
                'Invalid quantities. Reorder quantity must be greater than or equal to minimum quantity.'
            );
        END IF;

        SELECT COUNT(*)
        INTO V_COUNT
        FROM PRODUCTS
        WHERE PRODUCT_ID = P_PRODUCT_ID;

        IF V_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20305,
                'Product does not exist.'
            );
        END IF;

        SELECT COUNT(*)
        INTO V_COUNT
        FROM STORES
        WHERE STORE_ID = P_STORE_ID;

        IF V_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20306,
                'Store does not exist.'
            );
        END IF;

        BEGIN
            SELECT THRESHOLD_ID
            INTO V_THRESHOLD_ID
            FROM STOCK_THRESHOLDS
            WHERE PRODUCT_ID = P_PRODUCT_ID
              AND STORE_ID = P_STORE_ID
            FOR UPDATE;

            UPDATE STOCK_THRESHOLDS
            SET MINIMUM_QUANTITY = P_MINIMUM_QUANTITY,
                REORDER_QUANTITY = P_REORDER_QUANTITY,
                IS_ACTIVE = 'Y',
                UPDATED_AT = SYSTIMESTAMP
            WHERE THRESHOLD_ID = V_THRESHOLD_ID;

            V_ACTION := 'UPDATE_THRESHOLD';

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                INSERT INTO STOCK_THRESHOLDS (
                    PRODUCT_ID,
                    STORE_ID,
                    MINIMUM_QUANTITY,
                    REORDER_QUANTITY,
                    IS_ACTIVE,
                    CREATED_BY
                )
                VALUES (
                    P_PRODUCT_ID,
                    P_STORE_ID,
                    P_MINIMUM_QUANTITY,
                    P_REORDER_QUANTITY,
                    'Y',
                    P_USER_ID
                )
                RETURNING THRESHOLD_ID
                INTO V_THRESHOLD_ID;

                V_ACTION := 'CREATE_THRESHOLD';
        END;

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID,
            V_ACTION,
            'STOCK_THRESHOLDS',
            V_THRESHOLD_ID,
            'Product=' || P_PRODUCT_ID ||
            ', Store=' || P_STORE_ID ||
            ', Minimum=' || P_MINIMUM_QUANTITY ||
            ', Reorder=' || P_REORDER_QUANTITY
        );

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_SET_THRESHOLD;
            RAISE;
    END SET_THRESHOLD;


    ---------------------------------------------------------
    -- 2. GENERATE STOCK ALERTS
    ---------------------------------------------------------
    PROCEDURE GENERATE_ALERTS (
        P_USER_ID       IN NUMBER,
        P_STORE_ID      IN NUMBER DEFAULT NULL,
        P_CREATED       OUT NUMBER,
        P_RESOLVED      OUT NUMBER
    ) IS
        V_EXPECTED_TYPE  STOCK_ALERTS.ALERT_TYPE%TYPE;
        V_MESSAGE        STOCK_ALERTS.ALERT_MESSAGE%TYPE;
        V_SEVERITY       STOCK_ALERTS.SEVERITY%TYPE;
        V_EXISTING_COUNT NUMBER;
        V_NEW_ALERT_ID   STOCK_ALERTS.ALERT_ID%TYPE;

    BEGIN
        SAVEPOINT SP_GENERATE_ALERTS;

        P_CREATED := 0;
        P_RESOLVED := 0;

        CHECK_ALLOWED_ROLE(
            P_USER_ID,
            'ADMIN,STOCK_MANAGER,STOCK_CLERK'
        );

        FOR R IN (
            SELECT
                T.PRODUCT_ID,
                T.STORE_ID,
                T.MINIMUM_QUANTITY,
                T.REORDER_QUANTITY,
                B.QUANTITY_ON_HAND
            FROM STOCK_THRESHOLDS T
            JOIN STOCK_BALANCES B
                ON B.PRODUCT_ID = T.PRODUCT_ID
               AND B.STORE_ID = T.STORE_ID
            WHERE T.IS_ACTIVE = 'Y'
              AND (
                    P_STORE_ID IS NULL
                    OR T.STORE_ID = P_STORE_ID
                  )
        ) LOOP

            V_EXPECTED_TYPE := NULL;
            V_MESSAGE := NULL;
            V_SEVERITY := NULL;

            -- Determine stock condition.
            IF R.QUANTITY_ON_HAND = 0 THEN

                V_EXPECTED_TYPE := 'OUT_OF_STOCK';
                V_MESSAGE := 'Product is out of stock.';
                V_SEVERITY := 'CRITICAL';

            ELSIF R.QUANTITY_ON_HAND <= R.MINIMUM_QUANTITY THEN

                V_EXPECTED_TYPE := 'LOW_STOCK';
                V_MESSAGE := 'Stock quantity is at or below the minimum threshold.';
                V_SEVERITY := 'HIGH';

            ELSIF R.QUANTITY_ON_HAND <= R.REORDER_QUANTITY THEN

                V_EXPECTED_TYPE := 'REORDER';
                V_MESSAGE := 'Stock quantity has reached the reorder threshold.';
                V_SEVERITY := 'MEDIUM';

            END IF;


            -- Resolve outdated active alerts.
            FOR A IN (
                SELECT ALERT_ID, ALERT_TYPE
                FROM STOCK_ALERTS
                WHERE PRODUCT_ID = R.PRODUCT_ID
                  AND STORE_ID = R.STORE_ID
                  AND ALERT_STATUS IN ('OPEN', 'ACKNOWLEDGED')
                  AND (
                        V_EXPECTED_TYPE IS NULL
                        OR ALERT_TYPE <> V_EXPECTED_TYPE
                      )
            ) LOOP

                UPDATE STOCK_ALERTS
                SET ALERT_STATUS = 'RESOLVED'
                WHERE ALERT_ID = A.ALERT_ID;

                PKG_AUDIT_LOG.LOG_ACTION(
                    P_USER_ID,
                    'RESOLVE_ALERT',
                    'STOCK_ALERTS',
                    A.ALERT_ID,
                    'Automatically resolved. Previous alert type=' ||
                    A.ALERT_TYPE ||
                    ', Product=' || R.PRODUCT_ID ||
                    ', Store=' || R.STORE_ID
                );

                P_RESOLVED := P_RESOLVED + 1;

            END LOOP;


            -- Create a new alert if necessary.
            IF V_EXPECTED_TYPE IS NOT NULL THEN

                SELECT COUNT(*)
                INTO V_EXISTING_COUNT
                FROM STOCK_ALERTS
                WHERE PRODUCT_ID = R.PRODUCT_ID
                  AND STORE_ID = R.STORE_ID
                  AND ALERT_TYPE = V_EXPECTED_TYPE
                  AND ALERT_STATUS IN ('OPEN', 'ACKNOWLEDGED');

                IF V_EXISTING_COUNT = 0 THEN

                    BEGIN
                        INSERT INTO STOCK_ALERTS (
                            PRODUCT_ID,
                            STORE_ID,
                            ALERT_TYPE,
                            ALERT_MESSAGE,
                            SEVERITY,
                            ALERT_STATUS
                        )
                        VALUES (
                            R.PRODUCT_ID,
                            R.STORE_ID,
                            V_EXPECTED_TYPE,
                            V_MESSAGE,
                            V_SEVERITY,
                            'OPEN'
                        )
                        RETURNING ALERT_ID
                        INTO V_NEW_ALERT_ID;

                        PKG_AUDIT_LOG.LOG_ACTION(
                            P_USER_ID,
                            'CREATE_ALERT',
                            'STOCK_ALERTS',
                            V_NEW_ALERT_ID,
                            'Type=' || V_EXPECTED_TYPE ||
                            ', Product=' || R.PRODUCT_ID ||
                            ', Store=' || R.STORE_ID ||
                            ', Quantity=' || R.QUANTITY_ON_HAND
                        );

                        P_CREATED := P_CREATED + 1;

                    EXCEPTION
                        WHEN DUP_VAL_ON_INDEX THEN
                            NULL;
                    END;

                END IF;

            END IF;

        END LOOP;

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_GENERATE_ALERTS;
            RAISE;
    END GENERATE_ALERTS;


    ---------------------------------------------------------
    -- 3. ACKNOWLEDGE AN ALERT
    ---------------------------------------------------------
    PROCEDURE ACKNOWLEDGE_ALERT (
        P_USER_ID  IN NUMBER,
        P_ALERT_ID IN NUMBER
    ) IS
        V_STATUS STOCK_ALERTS.ALERT_STATUS%TYPE;
    BEGIN
        SAVEPOINT SP_ACKNOWLEDGE_ALERT;

        CHECK_ALLOWED_ROLE(
            P_USER_ID,
            'ADMIN,STOCK_MANAGER,STOCK_CLERK'
        );

        IF P_ALERT_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20307,
                'Alert ID is required.'
            );
        END IF;

        SELECT ALERT_STATUS
        INTO V_STATUS
        FROM STOCK_ALERTS
        WHERE ALERT_ID = P_ALERT_ID
        FOR UPDATE;

        IF V_STATUS <> 'OPEN' THEN
            RAISE_APPLICATION_ERROR(
                -20308,
                'Only OPEN alerts can be acknowledged.'
            );
        END IF;

        UPDATE STOCK_ALERTS
        SET ALERT_STATUS = 'ACKNOWLEDGED'
        WHERE ALERT_ID = P_ALERT_ID;

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID,
            'ACKNOWLEDGE_ALERT',
            'STOCK_ALERTS',
            P_ALERT_ID,
            'Stock alert acknowledged.'
        );

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK TO SP_ACKNOWLEDGE_ALERT;
            RAISE_APPLICATION_ERROR(
                -20309,
                'Stock alert does not exist.'
            );

        WHEN OTHERS THEN
            ROLLBACK TO SP_ACKNOWLEDGE_ALERT;
            RAISE;
    END ACKNOWLEDGE_ALERT;

END PKG_STOCK_ALERT;

/

  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "STOCK"."PKG_STOCK_MOVEMENT" AS

    PROCEDURE CHECK_ALLOWED_ROLE(
        P_USER_ID IN NUMBER,
        P_ALLOW_CLERK IN BOOLEAN
    )
    IS
        L_ROLE_NAME APP_ROLES.ROLE_NAME%TYPE;
    BEGIN

        PKG_ACCESS_CONTROL.CHECK_USER_ACTIVE(P_USER_ID);

        SELECT R.ROLE_NAME
        INTO L_ROLE_NAME
        FROM APP_USERS U
        JOIN APP_ROLES R
            ON U.ROLE_ID = R.ROLE_ID
        WHERE U.USER_ID = P_USER_ID;

        IF L_ROLE_NAME IN ('ADMIN', 'STOCK_MANAGER') THEN
            RETURN;
        END IF;

        IF P_ALLOW_CLERK
           AND L_ROLE_NAME = 'STOCK_CLERK' THEN
            RETURN;
        END IF;

        RAISE_APPLICATION_ERROR(
            -20030,
            'Access denied: Your role cannot perform this stock operation.'
        );

    END CHECK_ALLOWED_ROLE;


    ------------------------------------------------------------
    -- SET OPENING BALANCE
    ------------------------------------------------------------

    PROCEDURE SET_OPENING_BALANCE(
        P_USER_ID             IN NUMBER,
        P_PRODUCT_ID          IN NUMBER,
        P_STORE_ID            IN NUMBER,
        P_QUANTITY            IN NUMBER,
        P_BASELINE_DATE       IN DATE,
        P_SOURCE_INVENTORY_ID IN NUMBER
    )
    IS
        L_BALANCE_ID NUMBER;
        L_SOURCE_COUNT NUMBER;
    BEGIN

        SAVEPOINT SP_SET_OPENING_BALANCE;
        CHECK_ALLOWED_ROLE(P_USER_ID, FALSE);

        IF P_PRODUCT_ID IS NULL OR P_STORE_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20031,
                'Product ID and Store ID are required.'
            );
        END IF;

        IF P_QUANTITY IS NULL OR P_QUANTITY < 0 THEN
            RAISE_APPLICATION_ERROR(
                -20032,
                'Opening quantity cannot be NULL or negative.'
            );
        END IF;

        IF P_BASELINE_DATE IS NULL
           OR P_BASELINE_DATE > SYSDATE THEN
            RAISE_APPLICATION_ERROR(
                -20033,
                'Baseline date must be valid and cannot be in the future.'
            );
        END IF;

        IF P_SOURCE_INVENTORY_ID IS NOT NULL THEN

            SELECT COUNT(*)
            INTO L_SOURCE_COUNT
            FROM INVENTORY_SNAPSHOTS
            WHERE INVENTORY_ID = P_SOURCE_INVENTORY_ID
              AND PRODUCT_ID = P_PRODUCT_ID
              AND STORE_ID = P_STORE_ID
              AND START_DATE <= P_BASELINE_DATE
              AND END_DATE >= P_BASELINE_DATE;

            IF L_SOURCE_COUNT = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20034,
                    'The supplied inventory snapshot does not match the product, store or baseline date.'
                );
            END IF;

        END IF;

        INSERT INTO STOCK_BALANCES (
            PRODUCT_ID,
            STORE_ID,
            QUANTITY_ON_HAND,
            BASELINE_DATE,
            VERIFIED_BY,
            SOURCE_INVENTORY_ID,
            LAST_UPDATED
        )
        VALUES (
            P_PRODUCT_ID,
            P_STORE_ID,
            P_QUANTITY,
            P_BASELINE_DATE,
            P_USER_ID,
            P_SOURCE_INVENTORY_ID,
            SYSTIMESTAMP
        )
        RETURNING BALANCE_ID INTO L_BALANCE_ID;

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID,
            'SET_OPENING_BALANCE',
            'STOCK_BALANCES',
            L_BALANCE_ID,
            'Verified opening quantity: '
            || P_QUANTITY
            || ', Product ID: '
            || P_PRODUCT_ID
            || ', Store ID: '
            || P_STORE_ID
        );

    DECLARE
    L_ALERTS_CREATED NUMBER;
    L_ALERTS_RESOLVED NUMBER;
BEGIN
    PKG_STOCK_ALERT.GENERATE_ALERTS(
        P_USER_ID,
        P_STORE_ID,
        L_ALERTS_CREATED,
        L_ALERTS_RESOLVED
    );
END;
        EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK TO SP_SET_OPENING_BALANCE;
        RAISE_APPLICATION_ERROR(
                -20035,
                'An opening balance already exists for this product and store.'
            );

    WHEN OTHERS THEN
    ROLLBACK TO SP_SET_OPENING_BALANCE;
    RAISE;
        END SET_OPENING_BALANCE;


    ------------------------------------------------------------
    -- RECORD STOCK MOVEMENT
    ------------------------------------------------------------

    PROCEDURE RECORD_MOVEMENT(
        P_USER_ID               IN NUMBER,
        P_PRODUCT_ID            IN NUMBER,
        P_STORE_ID              IN NUMBER,
        P_MOVEMENT_TYPE         IN VARCHAR2,
        P_QUANTITY              IN NUMBER,
        P_ADJUSTMENT_DIRECTION  IN VARCHAR2,
        P_NOTES                 IN VARCHAR2,
        P_REFERENCE_TYPE        IN VARCHAR2,
        P_REFERENCE_ID          IN NUMBER,
        P_MOVEMENT_DATE         IN TIMESTAMP,
        P_REQUEST_KEY           IN VARCHAR2
    )
    IS
        L_MOVEMENT_TYPE VARCHAR2(30);
        L_DIRECTION VARCHAR2(3);
        L_CURRENT_BALANCE NUMBER(12,2);
        L_NEW_BALANCE NUMBER(12,2);
        L_MOVEMENT_ID NUMBER;
        L_RECORD_COUNT NUMBER;
    BEGIN

        SAVEPOINT SP_RECORD_MOVEMENT;
        CHECK_ALLOWED_ROLE(P_USER_ID, TRUE);

        IF P_PRODUCT_ID IS NULL OR P_STORE_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20036,
                'Product ID and Store ID are required.'
            );
        END IF;

        SELECT COUNT(*)
        INTO L_RECORD_COUNT
        FROM PRODUCTS
        WHERE PRODUCT_ID = P_PRODUCT_ID;

        IF L_RECORD_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20045, 'Product does not exist.');
        END IF;

        SELECT COUNT(*)
        INTO L_RECORD_COUNT
        FROM STORES
        WHERE STORE_ID = P_STORE_ID;

        IF L_RECORD_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20046, 'Store does not exist.');
        END IF;

        IF P_REQUEST_KEY IS NOT NULL THEN
            IF LENGTH(TRIM(P_REQUEST_KEY)) <> 36 THEN
                RAISE_APPLICATION_ERROR(-20049, 'Request key is invalid.');
            END IF;

            SELECT COUNT(*)
            INTO L_RECORD_COUNT
            FROM STOCK_MOVEMENTS
            WHERE REQUEST_KEY = TRIM(P_REQUEST_KEY);

            IF L_RECORD_COUNT > 0 THEN
                RAISE_APPLICATION_ERROR(-20048, 'This movement request was already processed.');
            END IF;
        END IF;

        IF P_QUANTITY IS NULL OR P_QUANTITY <= 0 THEN
            RAISE_APPLICATION_ERROR(
                -20037,
                'Movement quantity must be greater than zero.'
            );
        END IF;

        IF P_MOVEMENT_DATE IS NULL
           OR P_MOVEMENT_DATE > SYSTIMESTAMP THEN
            RAISE_APPLICATION_ERROR(
                -20038,
                'Movement date is invalid or in the future.'
            );
        END IF;

        L_MOVEMENT_TYPE := UPPER(TRIM(P_MOVEMENT_TYPE));
        L_DIRECTION := UPPER(TRIM(P_ADJUSTMENT_DIRECTION));

        IF L_MOVEMENT_TYPE IS NULL
           OR L_MOVEMENT_TYPE NOT IN (
                'STOCK_IN',
                'STOCK_OUT',
                'ADJUSTMENT',
                'RETURN'
           ) THEN

            RAISE_APPLICATION_ERROR(
                -20040,
                'Invalid movement type.'
            );

        END IF;

        IF L_MOVEMENT_TYPE = 'STOCK_OUT'
           AND TRIM(P_NOTES) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20047,
                'A reason is required for stock-out movements.'
            );
        END IF;

        IF L_MOVEMENT_TYPE = 'ADJUSTMENT' THEN

            IF L_DIRECTION IS NULL
               OR L_DIRECTION NOT IN ('IN', 'OUT') THEN

                RAISE_APPLICATION_ERROR(
                    -20041,
                    'Adjustment direction must be IN or OUT.'
                );

            END IF;

        ELSE

            IF L_DIRECTION IS NOT NULL THEN
                RAISE_APPLICATION_ERROR(
                    -20042,
                    'Adjustment direction is only allowed for ADJUSTMENT.'
                );
            END IF;

        END IF;

        BEGIN

            SELECT QUANTITY_ON_HAND
            INTO L_CURRENT_BALANCE
            FROM STOCK_BALANCES
            WHERE PRODUCT_ID = P_PRODUCT_ID
              AND STORE_ID = P_STORE_ID
            FOR UPDATE;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20043,
                    'No verified opening balance exists for this product and store.'
                );
        END;

        IF L_MOVEMENT_TYPE IN ('STOCK_IN', 'RETURN')
           OR (
               L_MOVEMENT_TYPE = 'ADJUSTMENT'
               AND L_DIRECTION = 'IN'
           ) THEN

            L_NEW_BALANCE := L_CURRENT_BALANCE + P_QUANTITY;

        ELSE

            L_NEW_BALANCE := L_CURRENT_BALANCE - P_QUANTITY;

        END IF;

        IF L_NEW_BALANCE < 0 THEN
            RAISE_APPLICATION_ERROR(
                -20044,
                'Insufficient stock. Available quantity: '
                || L_CURRENT_BALANCE
                || ', Requested quantity: '
                || P_QUANTITY
            );
        END IF;

        INSERT INTO STOCK_MOVEMENTS (
            PRODUCT_ID,
            STORE_ID,
            MOVEMENT_TYPE,
            QUANTITY,
            MOVEMENT_DATE,
            REFERENCE_TYPE,
            REFERENCE_ID,
            NOTES,
            ADJUSTMENT_DIRECTION,
            REQUEST_KEY
        )
        VALUES (
            P_PRODUCT_ID,
            P_STORE_ID,
            L_MOVEMENT_TYPE,
            P_QUANTITY,
            P_MOVEMENT_DATE,
            P_REFERENCE_TYPE,
            P_REFERENCE_ID,
            P_NOTES,
            CASE
                WHEN L_MOVEMENT_TYPE = 'ADJUSTMENT'
                THEN L_DIRECTION
                ELSE NULL
            END,
            TRIM(P_REQUEST_KEY)
        )
        RETURNING MOVEMENT_ID INTO L_MOVEMENT_ID;

        UPDATE STOCK_BALANCES
        SET QUANTITY_ON_HAND = L_NEW_BALANCE,
            LAST_UPDATED = SYSTIMESTAMP
        WHERE PRODUCT_ID = P_PRODUCT_ID
          AND STORE_ID = P_STORE_ID;

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID,
            L_MOVEMENT_TYPE,
            'STOCK_MOVEMENTS',
            L_MOVEMENT_ID,
            'Product ID: '
            || P_PRODUCT_ID
            || ', Store ID: '
            || P_STORE_ID
            || ', Quantity: '
            || P_QUANTITY
            || ', Direction: '
            || NVL(L_DIRECTION, 'N/A')
            || ', Previous balance: '
            || L_CURRENT_BALANCE
            || ', New balance: '
            || L_NEW_BALANCE
        );

    DECLARE
    L_ALERTS_CREATED NUMBER;
    L_ALERTS_RESOLVED NUMBER;
BEGIN
    PKG_STOCK_ALERT.GENERATE_ALERTS(
        P_USER_ID,
        P_STORE_ID,
        L_ALERTS_CREATED,
        L_ALERTS_RESOLVED
    );
END;
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN
                ROLLBACK TO SP_RECORD_MOVEMENT;
                RAISE_APPLICATION_ERROR(
                    -20048,
                    'This movement request was already processed.'
                );
            WHEN OTHERS THEN
                ROLLBACK TO SP_RECORD_MOVEMENT;
                RAISE;
        END RECORD_MOVEMENT;

    PROCEDURE TRANSFER_STOCK(
        P_USER_ID               IN NUMBER,
        P_PRODUCT_ID            IN NUMBER,
        P_SOURCE_STORE_ID       IN NUMBER,
        P_DESTINATION_STORE_ID  IN NUMBER,
        P_QUANTITY              IN NUMBER,
        P_MOVEMENT_DATE         IN TIMESTAMP,
        P_NOTES                 IN VARCHAR2,
        P_REQUEST_KEY           IN VARCHAR2,
        P_TRANSFER_ID           OUT NUMBER
    )
    IS
        L_RECORD_COUNT NUMBER;
        L_SOURCE_BALANCE NUMBER(12,2);
        L_DESTINATION_BALANCE NUMBER(12,2);
        L_DESTINATION_MOVEMENT_ID NUMBER;
        L_ALERTS_CREATED NUMBER;
        L_ALERTS_RESOLVED NUMBER;
    BEGIN
        SAVEPOINT SP_TRANSFER_STOCK;
        CHECK_ALLOWED_ROLE(P_USER_ID, FALSE);
        P_TRANSFER_ID := NULL;

        IF P_PRODUCT_ID IS NULL
           OR P_SOURCE_STORE_ID IS NULL
           OR P_DESTINATION_STORE_ID IS NULL THEN
            RAISE_APPLICATION_ERROR(-20036, 'Product and both stores are required.');
        END IF;

        IF P_SOURCE_STORE_ID = P_DESTINATION_STORE_ID THEN
            RAISE_APPLICATION_ERROR(-20050, 'Source and destination stores must differ.');
        END IF;

        IF P_QUANTITY IS NULL OR P_QUANTITY <= 0 THEN
            RAISE_APPLICATION_ERROR(-20037, 'Movement quantity must be greater than zero.');
        END IF;

        IF P_MOVEMENT_DATE IS NULL OR P_MOVEMENT_DATE > SYSTIMESTAMP THEN
            RAISE_APPLICATION_ERROR(-20038, 'Movement date is invalid or in the future.');
        END IF;

        IF P_REQUEST_KEY IS NULL OR LENGTH(TRIM(P_REQUEST_KEY)) <> 36 THEN
            RAISE_APPLICATION_ERROR(-20049, 'Request key is invalid.');
        END IF;

        IF P_NOTES IS NOT NULL AND LENGTH(P_NOTES) > 500 THEN
            RAISE_APPLICATION_ERROR(-20051, 'Movement notes cannot exceed 500 characters.');
        END IF;

        SELECT COUNT(*) INTO L_RECORD_COUNT
        FROM PRODUCTS
        WHERE PRODUCT_ID = P_PRODUCT_ID;

        IF L_RECORD_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20045, 'Product does not exist.');
        END IF;

        SELECT COUNT(*) INTO L_RECORD_COUNT
        FROM STORES
        WHERE STORE_ID IN (P_SOURCE_STORE_ID, P_DESTINATION_STORE_ID);

        IF L_RECORD_COUNT <> 2 THEN
            RAISE_APPLICATION_ERROR(-20046, 'Source or destination store does not exist.');
        END IF;

        SELECT COUNT(*) INTO L_RECORD_COUNT
        FROM STOCK_MOVEMENTS
        WHERE REQUEST_KEY = TRIM(P_REQUEST_KEY);

        IF L_RECORD_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(-20048, 'This movement request was already processed.');
        END IF;

        IF P_SOURCE_STORE_ID < P_DESTINATION_STORE_ID THEN
            SELECT QUANTITY_ON_HAND INTO L_SOURCE_BALANCE
            FROM STOCK_BALANCES
            WHERE PRODUCT_ID = P_PRODUCT_ID
              AND STORE_ID = P_SOURCE_STORE_ID
            FOR UPDATE;

            SELECT QUANTITY_ON_HAND INTO L_DESTINATION_BALANCE
            FROM STOCK_BALANCES
            WHERE PRODUCT_ID = P_PRODUCT_ID
              AND STORE_ID = P_DESTINATION_STORE_ID
            FOR UPDATE;
        ELSE
            SELECT QUANTITY_ON_HAND INTO L_DESTINATION_BALANCE
            FROM STOCK_BALANCES
            WHERE PRODUCT_ID = P_PRODUCT_ID
              AND STORE_ID = P_DESTINATION_STORE_ID
            FOR UPDATE;

            SELECT QUANTITY_ON_HAND INTO L_SOURCE_BALANCE
            FROM STOCK_BALANCES
            WHERE PRODUCT_ID = P_PRODUCT_ID
              AND STORE_ID = P_SOURCE_STORE_ID
            FOR UPDATE;
        END IF;

        IF L_SOURCE_BALANCE < P_QUANTITY THEN
            RAISE_APPLICATION_ERROR(
                -20044,
                'Insufficient stock. Available quantity: '
                || L_SOURCE_BALANCE
                || ', Requested quantity: '
                || P_QUANTITY
            );
        END IF;

        INSERT INTO STOCK_MOVEMENTS (
            PRODUCT_ID, STORE_ID, MOVEMENT_TYPE, QUANTITY, MOVEMENT_DATE,
            REFERENCE_TYPE, NOTES, REQUEST_KEY
        )
        VALUES (
            P_PRODUCT_ID, P_SOURCE_STORE_ID, 'STOCK_OUT', P_QUANTITY, P_MOVEMENT_DATE,
            'TRANSFER', P_NOTES, TRIM(P_REQUEST_KEY)
        )
        RETURNING MOVEMENT_ID INTO P_TRANSFER_ID;

        UPDATE STOCK_MOVEMENTS
        SET REFERENCE_ID = P_TRANSFER_ID
        WHERE MOVEMENT_ID = P_TRANSFER_ID;

        INSERT INTO STOCK_MOVEMENTS (
            PRODUCT_ID, STORE_ID, MOVEMENT_TYPE, QUANTITY, MOVEMENT_DATE,
            REFERENCE_TYPE, REFERENCE_ID, NOTES
        )
        VALUES (
            P_PRODUCT_ID, P_DESTINATION_STORE_ID, 'STOCK_IN', P_QUANTITY, P_MOVEMENT_DATE,
            'TRANSFER', P_TRANSFER_ID, P_NOTES
        )
        RETURNING MOVEMENT_ID INTO L_DESTINATION_MOVEMENT_ID;

        UPDATE STOCK_BALANCES
        SET QUANTITY_ON_HAND = L_SOURCE_BALANCE - P_QUANTITY,
            LAST_UPDATED = SYSTIMESTAMP
        WHERE PRODUCT_ID = P_PRODUCT_ID
          AND STORE_ID = P_SOURCE_STORE_ID;

        UPDATE STOCK_BALANCES
        SET QUANTITY_ON_HAND = L_DESTINATION_BALANCE + P_QUANTITY,
            LAST_UPDATED = SYSTIMESTAMP
        WHERE PRODUCT_ID = P_PRODUCT_ID
          AND STORE_ID = P_DESTINATION_STORE_ID;

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID, 'STOCK_OUT', 'STOCK_MOVEMENTS', P_TRANSFER_ID,
            'Transfer to store ID: ' || P_DESTINATION_STORE_ID
            || ', Quantity: ' || P_QUANTITY
        );

        PKG_AUDIT_LOG.LOG_ACTION(
            P_USER_ID, 'STOCK_IN', 'STOCK_MOVEMENTS', L_DESTINATION_MOVEMENT_ID,
            'Transfer from store ID: ' || P_SOURCE_STORE_ID
            || ', Quantity: ' || P_QUANTITY
        );

        PKG_STOCK_ALERT.GENERATE_ALERTS(
            P_USER_ID, P_SOURCE_STORE_ID, L_ALERTS_CREATED, L_ALERTS_RESOLVED
        );

        PKG_STOCK_ALERT.GENERATE_ALERTS(
            P_USER_ID, P_DESTINATION_STORE_ID, L_ALERTS_CREATED, L_ALERTS_RESOLVED
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK TO SP_TRANSFER_STOCK;
            RAISE_APPLICATION_ERROR(
                -20043,
                'A verified opening balance is required at both stores for this product.'
            );
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK TO SP_TRANSFER_STOCK;
            RAISE_APPLICATION_ERROR(
                -20048,
                'This movement request was already processed.'
            );
        WHEN OTHERS THEN
            ROLLBACK TO SP_TRANSFER_STOCK;
            RAISE;
    END TRANSFER_STOCK;

END PKG_STOCK_MOVEMENT;

/
