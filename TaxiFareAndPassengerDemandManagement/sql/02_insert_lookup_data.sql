
-- ============================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT
-- SCRIPT: 02_INSERT_LOOKUP_DATA.SQL
-- PURPOSE: POPULATE LOOKUP TABLES
-- ============================================

-- TABLE 1: VENDORS

INSERT INTO VENDORS
(VENDOR_ID, VENDOR_NAME, DESCRIPTION)
VALUES
(1, 'Creative Mobile Technologies, LLC',
 'Technology provider that supplied taxi trip records');

INSERT INTO VENDORS
(VENDOR_ID, VENDOR_NAME, DESCRIPTION)
VALUES
(2, 'Curb Mobility, LLC',
 'Technology provider that supplied taxi trip records');

INSERT INTO VENDORS
(VENDOR_ID, VENDOR_NAME, DESCRIPTION)
VALUES
(6, 'Myle Technologies Inc',
 'Technology provider that supplied taxi trip records');

INSERT INTO VENDORS
(VENDOR_ID, VENDOR_NAME, DESCRIPTION)
VALUES
(7, 'Helix',
 'Technology provider that supplied taxi trip records');

-- SAVE THE INSERTED RECORDS

COMMIT;

-- TO VERIFY THE INSERTED VENDORS

SELECT *
FROM VENDORS
ORDER BY VENDOR_ID;



-- ============================================
-- TABLE 2: RATE_CODES
-- PURPOSE: INSERT TAXI FARE RATE CATEGORIES
-- ============================================

INSERT INTO RATE_CODES
(RATECODE_ID, RATECODE_NAME, DESCRIPTION)
VALUES
(1, 'Standard Rate', 'Standard taxi fare rate');

INSERT INTO RATE_CODES
(RATECODE_ID, RATECODE_NAME, DESCRIPTION)
VALUES
(2, 'JFK', 'JFK airport rate');

INSERT INTO RATE_CODES
(RATECODE_ID, RATECODE_NAME, DESCRIPTION)
VALUES
(3, 'Newark', 'Newark airport rate');

INSERT INTO RATE_CODES
(RATECODE_ID, RATECODE_NAME, DESCRIPTION)
VALUES
(4, 'Nassau or Westchester', 'Nassau or Westchester rate');

INSERT INTO RATE_CODES
(RATECODE_ID, RATECODE_NAME, DESCRIPTION)
VALUES
(5, 'Negotiated Fare', 'Negotiated taxi fare');

INSERT INTO RATE_CODES
(RATECODE_ID, RATECODE_NAME, DESCRIPTION)
VALUES
(6, 'Group Ride', 'Group ride rate');

INSERT INTO RATE_CODES
(RATECODE_ID, RATECODE_NAME, DESCRIPTION)
VALUES
(99, 'Null/Unknown', 'Unknown or unavailable rate code');


-- ============================================
-- TABLE 3: PAYMENT_TYPES
-- PURPOSE: INSERT TAXI PAYMENT METHODS
-- ============================================

INSERT INTO PAYMENT_TYPES
(PAYMENT_TYPE_ID, PAYMENT_NAME, DESCRIPTION)
VALUES
(0, 'Flex Fare', 'Flex Fare trip');

INSERT INTO PAYMENT_TYPES
(PAYMENT_TYPE_ID, PAYMENT_NAME, DESCRIPTION)
VALUES
(1, 'Credit Card', 'Passenger paid using a credit card');

INSERT INTO PAYMENT_TYPES
(PAYMENT_TYPE_ID, PAYMENT_NAME, DESCRIPTION)
VALUES
(2, 'Cash', 'Passenger paid using cash');

INSERT INTO PAYMENT_TYPES
(PAYMENT_TYPE_ID, PAYMENT_NAME, DESCRIPTION)
VALUES
(3, 'No Charge', 'Trip recorded without a passenger charge');

INSERT INTO PAYMENT_TYPES
(PAYMENT_TYPE_ID, PAYMENT_NAME, DESCRIPTION)
VALUES
(4, 'Dispute', 'Trip payment was disputed');

INSERT INTO PAYMENT_TYPES
(PAYMENT_TYPE_ID, PAYMENT_NAME, DESCRIPTION)
VALUES
(5, 'Unknown', 'Payment method is unknown');

INSERT INTO PAYMENT_TYPES
(PAYMENT_TYPE_ID, PAYMENT_NAME, DESCRIPTION)
VALUES
(6, 'Voided Trip', 'Trip payment was voided');


COMMIT;


SELECT *
FROM RATE_CODES
ORDER BY RATECODE_ID;


SELECT *
FROM PAYMENT_TYPES
ORDER BY PAYMENT_TYPE_ID;
