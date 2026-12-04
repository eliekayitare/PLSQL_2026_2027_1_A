
-- ============================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT
-- PURPOSE: CREATE DATABASE SEQUENCES
-- ============================================

-- Sequence for generating import batch IDs

CREATE SEQUENCE SEQ_IMPORT_BATCHES
START WITH 1
INCREMENT BY 1
NOCACHE
NOCYCLE;




-- ============================================
-- SEQUENCE: STAGING TAXI TRIPS
-- PURPOSE: GENERATE UNIQUE STAGING RECORD IDS
-- ============================================

CREATE SEQUENCE SEQ_STG_TAXI_TRIPS
START WITH 1
INCREMENT BY 1
CACHE 1000
NOCYCLE;




-- ============================================================
-- SEQUENCE 3: SEQ_DATA_REJECTION_LOG
-- PURPOSE: Generate unique rejection record IDs
-- ============================================================

CREATE SEQUENCE SEQ_DATA_REJECTION_LOG
START WITH 1
INCREMENT BY 1
NOCACHE;
