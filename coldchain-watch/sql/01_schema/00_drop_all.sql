-- Phase 1: RE-RUN HELPER. Deletes all ColdChain tables so you can start the schema again.
-- Run as COLDCHAIN only. Careful: this deletes the data too.
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('PREDICTION_EVAL','WEATHER_PREDICTIONS','DISTRICT_WEATHER',
                                 'WEATHER_REJECTS','WEATHER_STAGING','LOAD_RUNS','AUDIT_LOG',
                                 'HANDLER_COMPLIANCE','ALERTS','TEMP_READINGS','BATCH_CUSTODY',
                                 'BATCHES','APP_USERS','PRODUCE_TYPES','DISTRICTS','ROLES'))
  LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/
