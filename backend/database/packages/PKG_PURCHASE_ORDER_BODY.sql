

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

      
        -- An opening stock balance record must exist
        -- before additional stock can be received.
        SELECT COUNT(*)
        INTO L_BALANCE_COUNT
        FROM STOCK_BALANCES
        WHERE PRODUCT_ID = L_PRODUCT_ID
        AND STORE_ID = L_STORE_ID;

        IF L_BALANCE_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20218,
                'No opening stock balance record exists for this product and store. ' ||
                'Initialize the opening stock balance before receiving additional stock.'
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
