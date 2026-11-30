
-- ============================================
-- ADDITIONAL INDEXES
-- ============================================

-- 1. Index for active stock threshold lookups
CREATE INDEX IDX_THRESHOLD_ACTIVE
ON STOCK_THRESHOLDS (
    IS_ACTIVE,
    PRODUCT_ID,
    STORE_ID
);

-- 2. Prevent duplicate active or acknowledged alerts
CREATE UNIQUE INDEX UQ_ALERT_ACTIVE_KEY
ON STOCK_ALERTS (
    CASE ALERT_STATUS
        WHEN 'OPEN' THEN PRODUCT_ID
        WHEN 'ACKNOWLEDGED' THEN PRODUCT_ID
    END,
    CASE ALERT_STATUS
        WHEN 'OPEN' THEN STORE_ID
        WHEN 'ACKNOWLEDGED' THEN STORE_ID
    END,
    CASE ALERT_STATUS
        WHEN 'OPEN' THEN ALERT_TYPE
        WHEN 'ACKNOWLEDGED' THEN ALERT_TYPE
    END
);
