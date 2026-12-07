SET LINESIZE 180
SET PAGESIZE 150

COLUMN trigger_name FORMAT A35
COLUMN table_name FORMAT A25
COLUMN triggering_event FORMAT A45
COLUMN status FORMAT A10
COLUMN column_name FORMAT A30
COLUMN data_type FORMAT A20
COLUMN constraint_name FORMAT A35
COLUMN search_condition_vc FORMAT A85
COLUMN sequence_name FORMAT A35

PROMPT 1. EXISTING TRIGGERS

SELECT
    trigger_name,
    table_name,
    triggering_event,
    status
FROM user_triggers
ORDER BY table_name, trigger_name;

PROMPT 2. ALERT TABLE COLUMNS

SELECT
    table_name,
    column_id,
    column_name,
    data_type,
    nullable
FROM user_tab_columns
WHERE table_name IN ('ALERTS', 'ALERT_RULES')
ORDER BY table_name, column_id;

PROMPT 3. ALERT BUSINESS CONSTRAINTS

SELECT
    table_name,
    constraint_name,
    search_condition_vc
FROM user_constraints
WHERE table_name IN ('ALERTS', 'ALERT_RULES')
  AND constraint_type = 'C'
  AND constraint_name NOT LIKE 'SYS_%'
ORDER BY table_name, constraint_name;

PROMPT 4. ALERT SEQUENCES

SELECT sequence_name
FROM user_sequences
WHERE sequence_name LIKE '%ALERT%'
ORDER BY sequence_name;