

# STAGE 4 – Database Tables and Constraints

SELECT
    CASE constraint_type
        WHEN 'P' THEN 'PRIMARY KEY'
        WHEN 'R' THEN 'FOREIGN KEY'
        WHEN 'C' THEN 'CHECK / NOT NULL'
        WHEN 'U' THEN 'UNIQUE'
    END AS constraint_description,
    COUNT(*) AS total_constraints
FROM user_constraints
WHERE constraint_type IN ('P', 'R', 'C', 'U')
GROUP BY constraint_type
ORDER BY constraint_type;


# STAGE 5 – Data Import, Staging and Data Quality


SELECT
    WARNING_REASON,
    COUNT(*) AS TOTAL_RECORDS
FROM STG_INVENTORY
WHERE WARNING_REASON IS NOT NULL
GROUP BY WARNING_REASON
ORDER BY TOTAL_RECORDS DESC;



## 6. Query: Identify sales warning reasons

SELECT
    WARNING_REASON,
    COUNT(*) AS TOTAL_RECORDS
FROM STG_SALES
WHERE WARNING_REASON IS NOT NULL
GROUP BY WARNING_REASON
ORDER BY TOTAL_RECORDS DESC;


# STAGE 6 – Business Rules and Validation


SET SERVEROUTPUT ON;

DECLARE
    V_QUANTITY NUMBER := 10;
BEGIN
    IF V_QUANTITY <= 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'BUSINESS RULE FAILED: Movement quantity must be greater than zero.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'BUSINESS RULE PASSED: Movement quantity is valid.'
    );

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/



# STAGE 7 – User Roles and Access Control

SELECT
    ROLE_ID,
    ROLE_NAME,
    DESCRIPTION
FROM APP_ROLES
ORDER BY ROLE_ID;




## 4. Query: Count users by role and account status


SELECT
    R.ROLE_NAME,
    COUNT(U.USER_ID) AS TOTAL_USERS,
    SUM(CASE WHEN U.IS_ACTIVE = 'Y' THEN 1 ELSE 0 END) AS ACTIVE_USERS,
    SUM(CASE WHEN U.IS_ACTIVE = 'N' THEN 1 ELSE 0 END) AS INACTIVE_USERS
FROM APP_ROLES R
LEFT JOIN APP_USERS U
    ON R.ROLE_ID = U.ROLE_ID
GROUP BY R.ROLE_NAME
ORDER BY R.ROLE_NAME;



# STAGE 8 – Database Triggers


SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    TRIGGERING_EVENT,
    TRIGGER_TYPE,
    STATUS
FROM USER_TRIGGERS
ORDER BY TRIGGER_NAME;





 1. TRG_PO_STATUS_GUARD

- Table: `PURCHASE_ORDERS`
- Event: BEFORE UPDATE

**Purpose:** Protects purchase order status changes.
It executes before an existing purchase order is updated.

 2. TRG_PO_ITEM_STATUS_SYNC

- Table: `PURCHASE_ORDER_ITEMS`
- Event: INSERT, UPDATE and DELETE
- Type: COMPOUND TRIGGER

**Purpose:** Keeps purchase order information synchronized when its items change.

A compound trigger can contain different timing sections within one trigger.

 3. TRG_STOCK_ALERT_LIFECYCLE

- Table: `STOCK_ALERTS`
- Event: BEFORE INSERT OR UPDATE

**Purpose:** Handles stock alert information when an alert is created or updated.

 4. TRG_STOCK_BALANCE_TIMESTAMP

- Table: `STOCK_BALANCES`
- Event: BEFORE UPDATE

**Purpose:** Maintains the timestamp when a stock balance record is updated.
 5. TRG_STOCK_MOVEMENT_DATE

- Table: `STOCK_MOVEMENTS`
- Event: BEFORE INSERT OR UPDATE

**Purpose:** Handles stock movement dates when movement records are created or modified.

# STAGE 9 – Audit Trail and Logging


SELECT
    AUDIT_ID,
    USER_ID,
    ACTION_TYPE,
    TABLE_NAME,
    RECORD_ID,
    ACTION_DETAILS,
    ACTION_DATE
FROM AUDIT_LOGS
ORDER BY ACTION_DATE DESC
FETCH FIRST 10 ROWS ONLY;


# STAGE 11 – Sales Forecasting


## Generate a horizon forecast


VARIABLE rc REFCURSOR;

BEGIN
    PKG_SALES_FORECASTING.GENERATE_HORIZON_FORECAST(
        P_USER_ID => 1,
        P_HORIZON => 3,
        P_TARGET_NAME => 'SALES_QUANTITY',
        P_PRODUCT_ID => NULL,
        P_STORE_ID => NULL,
        P_RESULT => :rc
    );
END;
/

PRINT rc;


