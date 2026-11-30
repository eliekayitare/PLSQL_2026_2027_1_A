

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STOCK"."LOAD_RAW_INVENTORY"
IS
    v_batch_id NUMBER;
    v_total_rows NUMBER;
BEGIN
    -- Count raw inventory records
    SELECT COUNT(*)
    INTO v_total_rows
    FROM RAW_INVENTORY_IMPORT;

    -- Create an import batch
    INSERT INTO IMPORT_BATCHES (
        FILE_NAME,
        DATASET_TYPE,
        TOTAL_ROWS,
        ACCEPTED_ROWS,
        REJECTED_ROWS,
        IMPORT_DATE,
        IMPORT_STATUS
    )
    VALUES (
        'retail_inventory_ml_apl.csv',
        'INVENTORY',
        v_total_rows,
        0,
        0,
        SYSTIMESTAMP,
        'PROCESSING'
    )
    RETURNING BATCH_ID INTO v_batch_id;

    -- Transfer raw records into staging
    INSERT INTO STG_INVENTORY (
        BATCH_ID,
        SOURCE_ROW_NUMBER,
        START_DATE,
        END_DATE,
        STOCK_STATUS,
        SUPPLIER,
        PRODUCT_NO,
        PRODUCT_DESCRIPTION,
        PRODUCT_DIVISION,
        PRODUCT_CATEGORY,
        PRODUCT_SUBCATEGORY,
        PRODUCT_SEGMENT,
        STORE,
        STORE_TYPE,
        SALES_CHANNEL,
        QTY_ON_HAND,
        STOCKS_SELLING_AMOUNT,
        COST_OF_STOCKS,
        STOCK_UNIT_SELLING_PRICE,
        STOCK_UNIT_COST_PRICE,
        PROCESSING_STATUS,
        LOADED_AT
    )
    SELECT
        v_batch_id,
        ROW_NUMBER() OVER (ORDER BY ROWID),
        START_DATE,
        END_DATE,
        STOCK_STATUS,
        SUPPLIER,
        PRODUCT_NO,
        PRODUCT_DESCRIPTION,
        PRODUCT_DIVISION,
        PRODUCT_CATEGORY,
        PRODUCT_SUBCATEGORY,
        PRODUCT_SEGMENT,
        STORE,
        STORE_TYPE,
        SALES_CHANNEL,
        QTY_ON_HAND,
        STOCKS_SELLING_AMOUNT,
        COST_OF_STOCKS,
        STOCK_UNIT_SELLING_PRICE,
        STOCK_UNIT_COST_PRICE,
        'PENDING',
        SYSTIMESTAMP
    FROM RAW_INVENTORY_IMPORT;

    -- Mark batch as completed
    UPDATE IMPORT_BATCHES
    SET IMPORT_STATUS = 'COMPLETED'
    WHERE BATCH_ID = v_batch_id;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Inventory staging import completed.');
    DBMS_OUTPUT.PUT_LINE('Batch ID: ' || v_batch_id);
    DBMS_OUTPUT.PUT_LINE('Rows loaded: ' || v_total_rows);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;

/

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STOCK"."LOAD_RAW_SALES"
IS
    v_batch_id   NUMBER;
    v_total_rows NUMBER;
    v_existing   NUMBER;
BEGIN
    -- Prevent importing the same dataset twice
    SELECT COUNT(*)
    INTO v_existing
    FROM IMPORT_BATCHES
    WHERE FILE_NAME = 'retail_sales_ml_apl.csv'
      AND DATASET_TYPE = 'SALES'
      AND IMPORT_STATUS = 'COMPLETED';

    IF v_existing > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Sales dataset has already been imported.'
        );
    END IF;

    -- Count raw sales records
    SELECT COUNT(*)
    INTO v_total_rows
    FROM RAW_SALES_IMPORT;

    -- Create import batch
    INSERT INTO IMPORT_BATCHES (
        FILE_NAME,
        DATASET_TYPE,
        TOTAL_ROWS,
        ACCEPTED_ROWS,
        REJECTED_ROWS,
        IMPORT_DATE,
        IMPORT_STATUS
    )
    VALUES (
        'retail_sales_ml_apl.csv',
        'SALES',
        v_total_rows,
        0,
        0,
        SYSTIMESTAMP,
        'PROCESSING'
    )
    RETURNING BATCH_ID INTO v_batch_id;

    -- Transfer raw records into staging
    INSERT INTO STG_SALES (
        BATCH_ID,
        SOURCE_ROW_NUMBER,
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
        NUMBER_OF_TRANSACTIONS,
        PROCESSING_STATUS,
        LOADED_AT
    )
    SELECT
        v_batch_id,
        ROW_NUMBER() OVER (ORDER BY ROWID),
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
        NUMBER_OF_TRANSACTIONS,
        'PENDING',
        SYSTIMESTAMP
    FROM RAW_SALES_IMPORT;

    -- Complete batch
    UPDATE IMPORT_BATCHES
    SET IMPORT_STATUS = 'COMPLETED'
    WHERE BATCH_ID = v_batch_id;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Sales staging import completed.');
    DBMS_OUTPUT.PUT_LINE('Batch ID: ' || v_batch_id);
    DBMS_OUTPUT.PUT_LINE('Rows loaded: ' || v_total_rows);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;

/
