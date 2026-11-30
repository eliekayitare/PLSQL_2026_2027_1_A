

  CREATE OR REPLACE EDITIONABLE TRIGGER "STOCK"."TRG_PO_ITEM_STATUS_SYNC"
FOR INSERT OR UPDATE OR DELETE ON PURCHASE_ORDER_ITEMS
COMPOUND TRIGGER

    TYPE T_PO_IDS IS TABLE OF NUMBER
        INDEX BY PLS_INTEGER;

    G_PO_IDS T_PO_IDS;
    G_COUNT PLS_INTEGER := 0;


    PROCEDURE ADD_PO_ID(P_ID NUMBER)
    IS
    BEGIN

        IF P_ID IS NOT NULL THEN
            G_COUNT := G_COUNT + 1;
            G_PO_IDS(G_COUNT) := P_ID;
        END IF;

    END ADD_PO_ID;


    AFTER EACH ROW IS
    BEGIN

        IF INSERTING OR UPDATING THEN
            ADD_PO_ID(:NEW.PURCHASE_ORDER_ID);
        END IF;

        IF DELETING OR UPDATING THEN
            ADD_PO_ID(:OLD.PURCHASE_ORDER_ID);
        END IF;

    END AFTER EACH ROW;


    AFTER STATEMENT IS

        V_ITEM_COUNT NUMBER;
        V_TOTAL_ORDERED NUMBER;
        V_TOTAL_RECEIVED NUMBER;
        V_CURRENT_STATUS VARCHAR2(20);
        V_NEW_STATUS VARCHAR2(20);

    BEGIN

        FOR I IN 1 .. G_COUNT LOOP

            SELECT
                COUNT(*),
                NVL(SUM(QUANTITY_ORDERED), 0),
                NVL(SUM(QUANTITY_RECEIVED), 0)
            INTO
                V_ITEM_COUNT,
                V_TOTAL_ORDERED,
                V_TOTAL_RECEIVED
            FROM PURCHASE_ORDER_ITEMS
            WHERE PURCHASE_ORDER_ID = G_PO_IDS(I);


            IF V_ITEM_COUNT > 0 THEN

                SELECT ORDER_STATUS
                INTO V_CURRENT_STATUS
                FROM PURCHASE_ORDERS
                WHERE PURCHASE_ORDER_ID = G_PO_IDS(I);


                -- Do not change pending or cancelled orders.

                IF V_CURRENT_STATUS IN (
                    'APPROVED',
                    'PARTIALLY_RECEIVED',
                    'RECEIVED'
                ) THEN

                    IF V_TOTAL_RECEIVED = 0 THEN

                        V_NEW_STATUS := 'APPROVED';

                    ELSIF V_TOTAL_RECEIVED < V_TOTAL_ORDERED THEN

                        V_NEW_STATUS := 'PARTIALLY_RECEIVED';

                    ELSE

                        V_NEW_STATUS := 'RECEIVED';

                    END IF;


                    IF V_NEW_STATUS <> V_CURRENT_STATUS THEN

                        UPDATE PURCHASE_ORDERS
                        SET ORDER_STATUS = V_NEW_STATUS
                        WHERE PURCHASE_ORDER_ID = G_PO_IDS(I);

                    END IF;

                END IF;

            END IF;

        END LOOP;

    END AFTER STATEMENT;

END TRG_PO_ITEM_STATUS_SYNC;

ALTER TRIGGER "STOCK"."TRG_PO_ITEM_STATUS_SYNC" ENABLE
/

  CREATE OR REPLACE EDITIONABLE TRIGGER "STOCK"."TRG_PO_STATUS_GUARD"
BEFORE UPDATE OF ORDER_STATUS ON PURCHASE_ORDERS
FOR EACH ROW

DECLARE
    V_ITEM_COUNT NUMBER;
    V_INCOMPLETE_COUNT NUMBER;
    V_RECEIVED_COUNT NUMBER;
    V_TOTAL_ORDERED NUMBER;
    V_TOTAL_RECEIVED NUMBER;

BEGIN

    :NEW.ORDER_STATUS := UPPER(TRIM(:NEW.ORDER_STATUS));

    -- An order must contain items before approval.
    IF :NEW.ORDER_STATUS = 'APPROVED'
       AND :OLD.ORDER_STATUS <> 'APPROVED' THEN

        SELECT COUNT(*)
        INTO V_ITEM_COUNT
        FROM PURCHASE_ORDER_ITEMS
        WHERE PURCHASE_ORDER_ID = :OLD.PURCHASE_ORDER_ID;

        IF V_ITEM_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20101,
                'Cannot approve a purchase order without items.'
            );
        END IF;

    END IF;


    -- An order can only be received when every item
    -- has been completely received.

    IF :NEW.ORDER_STATUS = 'RECEIVED'
       AND :OLD.ORDER_STATUS <> 'RECEIVED' THEN

        SELECT
            COUNT(*),
            NVL(SUM(
                CASE
                    WHEN QUANTITY_RECEIVED < QUANTITY_ORDERED
                    THEN 1
                    ELSE 0
                END
            ), 0)
        INTO
            V_ITEM_COUNT,
            V_INCOMPLETE_COUNT
        FROM PURCHASE_ORDER_ITEMS
        WHERE PURCHASE_ORDER_ID = :OLD.PURCHASE_ORDER_ID;

        IF V_ITEM_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20102,
                'Cannot receive an order without items.'
            );
        END IF;

        IF V_INCOMPLETE_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20103,
                'Cannot mark order RECEIVED while items are outstanding.'
            );
        END IF;

    END IF;


    -- An order cannot be cancelled after stock has
    -- already been received.

    IF :NEW.ORDER_STATUS = 'CANCELLED'
       AND :OLD.ORDER_STATUS <> 'CANCELLED' THEN

        SELECT NVL(SUM(QUANTITY_RECEIVED), 0)
        INTO V_RECEIVED_COUNT
        FROM PURCHASE_ORDER_ITEMS
        WHERE PURCHASE_ORDER_ID = :OLD.PURCHASE_ORDER_ID;

        IF V_RECEIVED_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20104,
                'Cannot cancel an order after stock has been received.'
            );
        END IF;

    END IF;


    -- A partially received order must have some
    -- received stock, but also some outstanding stock.

    IF :NEW.ORDER_STATUS = 'PARTIALLY_RECEIVED' THEN

        SELECT
            NVL(SUM(QUANTITY_ORDERED), 0),
            NVL(SUM(QUANTITY_RECEIVED), 0)
        INTO
            V_TOTAL_ORDERED,
            V_TOTAL_RECEIVED
        FROM PURCHASE_ORDER_ITEMS
        WHERE PURCHASE_ORDER_ID = :OLD.PURCHASE_ORDER_ID;

        IF V_TOTAL_RECEIVED <= 0
           OR V_TOTAL_RECEIVED >= V_TOTAL_ORDERED THEN

            RAISE_APPLICATION_ERROR(
                -20105,
                'PARTIALLY_RECEIVED requires both received and outstanding quantities.'
            );

        END IF;

    END IF;

END;

ALTER TRIGGER "STOCK"."TRG_PO_STATUS_GUARD" ENABLE
/

  CREATE OR REPLACE EDITIONABLE TRIGGER "STOCK"."TRG_STOCK_ALERT_LIFECYCLE"
BEFORE INSERT OR UPDATE ON STOCK_ALERTS
FOR EACH ROW

BEGIN

    IF INSERTING THEN

        :NEW.CREATED_AT := SYSTIMESTAMP;

        IF :NEW.ALERT_STATUS = 'RESOLVED' THEN

            :NEW.RESOLVED_AT := SYSTIMESTAMP;

        ELSE

            :NEW.RESOLVED_AT := NULL;

        END IF;


    ELSIF UPDATING THEN

        IF :NEW.ALERT_STATUS = 'RESOLVED' THEN

            IF :OLD.ALERT_STATUS <> 'RESOLVED' THEN

                :NEW.RESOLVED_AT := SYSTIMESTAMP;

            ELSE

                :NEW.RESOLVED_AT :=
                    NVL(:NEW.RESOLVED_AT, :OLD.RESOLVED_AT);

            END IF;

        ELSE

            :NEW.RESOLVED_AT := NULL;

        END IF;

    END IF;

END;

ALTER TRIGGER "STOCK"."TRG_STOCK_ALERT_LIFECYCLE" ENABLE
/

  CREATE OR REPLACE EDITIONABLE TRIGGER "STOCK"."TRG_STOCK_BALANCE_TIMESTAMP"
BEFORE UPDATE ON STOCK_BALANCES
FOR EACH ROW

BEGIN

    :NEW.LAST_UPDATED := SYSTIMESTAMP;

END;

ALTER TRIGGER "STOCK"."TRG_STOCK_BALANCE_TIMESTAMP" ENABLE
/

  CREATE OR REPLACE EDITIONABLE TRIGGER "STOCK"."TRG_STOCK_MOVEMENT_DATE"
BEFORE INSERT OR UPDATE OF MOVEMENT_DATE ON STOCK_MOVEMENTS
FOR EACH ROW

BEGIN

    IF :NEW.MOVEMENT_DATE > SYSTIMESTAMP THEN

        RAISE_APPLICATION_ERROR(
            -20106,
            'Stock movement date cannot be in the future.'
        );

    END IF;

END;

ALTER TRIGGER "STOCK"."TRG_STOCK_MOVEMENT_DATE" ENABLE
/
