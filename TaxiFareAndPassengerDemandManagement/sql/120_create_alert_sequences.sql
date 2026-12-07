-- Generate IDs for alert rules.
CREATE SEQUENCE seq_alert_rules
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

-- Generate IDs for alert records.
CREATE SEQUENCE seq_alerts
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

-- Verify both sequences.
SELECT
    sequence_name,
    increment_by,
    cache_size,
    last_number
FROM user_sequences
WHERE sequence_name IN ('SEQ_ALERT_RULES', 'SEQ_ALERTS')
ORDER BY sequence_name;