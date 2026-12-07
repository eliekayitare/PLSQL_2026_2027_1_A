-- Generate a unique ID for each prediction run.
CREATE SEQUENCE seq_prediction_runs
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

-- Generate a unique ID for each forecast row.
CREATE SEQUENCE seq_demand_forecasts
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

-- Verify both sequences were created.
SELECT
    sequence_name,
    increment_by,
    cache_size,
    last_number
FROM user_sequences
WHERE sequence_name IN (
    'SEQ_PREDICTION_RUNS',
    'SEQ_DEMAND_FORECASTS'
)
ORDER BY sequence_name;