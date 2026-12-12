-- ============================================
-- DATABASE INSTALLATION
-- Run while connected as STOCK
-- ============================================

SET SERVEROUTPUT ON;
SET DEFINE OFF;

PROMPT ========================================
PROMPT 1. CREATING TABLES
PROMPT ========================================
@tables/01_all_table_definitions.sql

PROMPT ========================================
PROMPT 2. APPLYING PRIMARY, UNIQUE AND CHECK CONSTRAINTS
PROMPT ========================================
@constraints/01_all_constraints.sql

PROMPT ========================================
PROMPT 3. APPLYING FOREIGN KEYS
PROMPT ========================================
@constraints/02_foreign_keys.sql

PROMPT ========================================
PROMPT 3A. APPLYING STOCK MOVEMENT IDEMPOTENCY MIGRATION
PROMPT ========================================
@migrations/001_stock_movement_request_key.sql

PROMPT ========================================
PROMPT 3B. APPLYING CASE-INSENSITIVE USER IDENTITY INDEXES
PROMPT ========================================
@migrations/002_case_insensitive_user_identity.sql

PROMPT ========================================
PROMPT 3C. APPLYING FORECAST AND ALERT EXTENSIONS
PROMPT ========================================
@migrations/20261211_forecasting_alert_extensions.sql

PROMPT ========================================
PROMPT 4. INSERTING REFERENCE AND ROLE DATA
PROMPT ========================================
@seed/01_reference_and_role_data.sql

PROMPT ========================================
PROMPT 5. CREATING PACKAGE SPECIFICATIONS
PROMPT ========================================
@packages/01_all_package_specifications.sql

PROMPT ========================================
PROMPT 6. CREATING PACKAGE BODIES
PROMPT ========================================
@packages/02_all_package_bodies.sql

PROMPT ========================================
PROMPT 7. CREATING CHATBOT PACKAGE
PROMPT ========================================
@packages/03_evolua_chatbot_package.sql

PROMPT ========================================
PROMPT 8. CREATING STANDALONE PROCEDURES
PROMPT ========================================
@procedures/01_loading_procedures.sql

PROMPT ========================================
PROMPT 9. CREATING TRIGGERS
PROMPT ========================================
@triggers/01_all_triggers.sql

PROMPT ========================================
PROMPT 10. CREATING ADDITIONAL INDEXES
PROMPT ========================================
@indexes/01_additional_indexes.sql