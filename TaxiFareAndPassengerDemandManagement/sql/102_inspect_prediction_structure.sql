SET LINESIZE 180
SET PAGESIZE 150

COLUMN table_name FORMAT A25
COLUMN column_name FORMAT A30
COLUMN data_type FORMAT A20
COLUMN constraint_name FORMAT A35
COLUMN constraint_type FORMAT A5
COLUMN status FORMAT A10

PROMPT 1. PREDICTION TABLE COLUMNS

SELECT
    table_name,
    column_id,
    column_name,
    data_type,
    nullable
FROM user_tab_columns
WHERE table_name IN ('PREDICTION_RUNS', 'DEMAND_FORECASTS')
ORDER BY table_name, column_id;

PROMPT 2. PREDICTION TABLE CONSTRAINTS

SELECT
    table_name,
    constraint_name,
    constraint_type,
    status
FROM user_constraints
WHERE table_name IN ('PREDICTION_RUNS', 'DEMAND_FORECASTS')
ORDER BY table_name, constraint_type, constraint_name;

PROMPT 3. EXISTING PREDICTION OBJECTS

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name LIKE '%FORECAST%'
   OR object_name LIKE '%PREDICT%'
ORDER BY object_name, object_type;