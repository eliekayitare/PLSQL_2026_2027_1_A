-- Separate manually submitted form batches from source CSV batches.
-- Oracle DDL commits. Run after backing up the existing import procedures.
DECLARE
    v_column_count NUMBER;
    v_old_format NUMBER;
    v_conflicts NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_column_count FROM user_tab_columns
    WHERE table_name = 'IMPORT_BATCHES' AND column_name = 'SOURCE_KIND';
    SELECT COUNT(*) INTO v_old_format FROM user_constraints
    WHERE table_name = 'IMPORT_BATCHES' AND constraint_name = 'CK_BATCH_FORMAT'
      AND constraint_type = 'C' AND status = 'ENABLED';
    SELECT COUNT(*) INTO v_conflicts FROM user_constraints
    WHERE constraint_name IN ('CK_BATCH_SOURCE_KIND', 'CK_BATCH_FORMAT_V2');
    IF v_column_count <> 0 OR v_old_format <> 1 OR v_conflicts <> 0 THEN
        RAISE_APPLICATION_ERROR(-20300, 'Unexpected existing schema; inspect before applying this migration.');
    END IF;
    EXECUTE IMMEDIATE q'[ALTER TABLE import_batches ADD (source_kind VARCHAR2(10) DEFAULT 'FILE' NOT NULL)]';
    EXECUTE IMMEDIATE q'[ALTER TABLE import_batches ADD CONSTRAINT ck_batch_source_kind CHECK (source_kind IN ('FILE','FORM'))]';
    -- Add the wider constraint before dropping the old one, so failure stays restrictive.
    EXECUTE IMMEDIATE q'[ALTER TABLE import_batches ADD CONSTRAINT ck_batch_format_v2 CHECK (file_format IN ('CSV','PARQUET','FORM'))]';
    EXECUTE IMMEDIATE 'ALTER TABLE import_batches DROP CONSTRAINT ck_batch_format';
    EXECUTE IMMEDIATE 'ALTER TABLE import_batches RENAME CONSTRAINT ck_batch_format_v2 TO ck_batch_format';
    DBMS_OUTPUT.PUT_LINE('PASS - Form and file sources are distinguished.');
END;
/
