-- =====================================================================
-- 07_triggers_business.sql  –  business-rule triggers
-- Run as AGRI (via install.sql).
-- =====================================================================

-- Rules 13–15: keep the crop's cultivated area (ha) in step with the plot area and
-- the crop's share of the plot. YIELD_KG_HA is a virtual column computed from it.
CREATE OR REPLACE TRIGGER TRG_PR_CULTIVATED_AREA
BEFORE INSERT OR UPDATE OF AREA_SHARE_PCT, PLOT_SEASON_ID ON PRODUCTION_RECORD
FOR EACH ROW
DECLARE
    v_area_sqm NUMBER;
BEGIN
    IF NOT (INSERTING AND :NEW.CULTIVATED_AREA_HA IS NOT NULL) THEN
        SELECT PLOT_AREA_SQM INTO v_area_sqm FROM PLOT_SEASON WHERE PLOT_SEASON_ID = :NEW.PLOT_SEASON_ID;
        :NEW.CULTIVATED_AREA_HA := AGRI_UTIL_PKG.SHARE_AREA_HA(v_area_sqm, :NEW.AREA_SHARE_PCT);
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;      -- the foreign key reports the missing plot-season
END TRG_PR_CULTIVATED_AREA;
/

-- When a plot's area changes, recompute the cultivated area of its crops
-- (only CULTIVATED_AREA_HA is updated, so the trigger above does not fire again).
CREATE OR REPLACE TRIGGER TRG_PS_AREA_CASCADE
AFTER UPDATE OF PLOT_AREA_SQM ON PLOT_SEASON
FOR EACH ROW
BEGIN
    IF :NEW.PLOT_AREA_SQM <> :OLD.PLOT_AREA_SQM THEN
        UPDATE PRODUCTION_RECORD
           SET CULTIVATED_AREA_HA = AGRI_UTIL_PKG.SHARE_AREA_HA(:NEW.PLOT_AREA_SQM, AREA_SHARE_PCT)
         WHERE PLOT_SEASON_ID = :NEW.PLOT_SEASON_ID;
    END IF;
END TRG_PS_AREA_CASCADE;
/

-- Usernames and e-mails are stored in lower case
CREATE OR REPLACE TRIGGER TRG_APP_USER_NORMALISE
BEFORE INSERT OR UPDATE OF USERNAME, EMAIL ON APP_USER
FOR EACH ROW
BEGIN
    :NEW.USERNAME := LOWER(TRIM(:NEW.USERNAME));
    :NEW.EMAIL    := LOWER(TRIM(:NEW.EMAIL));
END TRG_APP_USER_NORMALISE;
/

-- Rule 18: the prediction date is always the time of recording
CREATE OR REPLACE TRIGGER TRG_YP_DATE
BEFORE INSERT ON YIELD_PREDICTION
FOR EACH ROW
BEGIN
    :NEW.PREDICTION_DATE := SYSTIMESTAMP;
END TRG_YP_DATE;
/

-- Rule 16: a stored prediction is a record of what was estimated; it is never edited
CREATE OR REPLACE TRIGGER TRG_YP_NO_UPDATE
BEFORE UPDATE ON YIELD_PREDICTION
FOR EACH ROW
BEGIN
    RAISE_APPLICATION_ERROR(-20412, 'Stored predictions cannot be changed');
END TRG_YP_NO_UPDATE;
/

-- Rule 20: the audit trail itself cannot be altered or deleted
CREATE OR REPLACE TRIGGER TRG_AUDIT_LOG_PROTECT
BEFORE UPDATE OR DELETE ON AUDIT_LOG
FOR EACH ROW
BEGIN
    RAISE_APPLICATION_ERROR(-20110, 'The audit log cannot be modified or deleted');
END TRG_AUDIT_LOG_PROTECT;
/
