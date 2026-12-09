-- =====================================================================
-- 01_control_tables.sql  –  load batches, file register, control package
-- Run as AHS_STG.
--
-- ETL_LOAD_BATCH  one row per load: label, status and timestamps
--                 (ETL run time from the manifest + Oracle load start/end)
-- ETL_ENTITY      the 14 staging files and their target tables
-- ETL_LOAD_FILE   per batch and file: expected rows (manifest), loaded rows,
--                 checksum and check result
-- AHS_STG_CTL     package to open, verify, fail and purge batches
-- =====================================================================

PROMPT Creating ETL_LOAD_BATCH
CREATE TABLE ETL_LOAD_BATCH (
    LOAD_ID              NUMBER(10) GENERATED ALWAYS AS IDENTITY,
    BATCH_LABEL          VARCHAR2(100 CHAR)   NOT NULL,
    STATUS               VARCHAR2(10 CHAR)    DEFAULT 'LOADING' NOT NULL,
    ETL_RUN_STARTED_UTC  TIMESTAMP WITH TIME ZONE,
    ETL_RUN_FINISHED_UTC TIMESTAMP WITH TIME ZONE,
    LOAD_STARTED_AT      TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    LOAD_FINISHED_AT     TIMESTAMP WITH TIME ZONE,
    LOADED_BY            VARCHAR2(128 CHAR)   DEFAULT USER NOT NULL,
    MANIFEST_JSON        CLOB,
    NOTES                VARCHAR2(4000 CHAR),
    CONSTRAINT PK_ETL_LOAD_BATCH PRIMARY KEY (LOAD_ID),
    CONSTRAINT CK_ETL_BATCH_STATUS CHECK (STATUS IN ('LOADING', 'LOADED', 'VERIFIED', 'FAILED')),
    CONSTRAINT CK_ETL_BATCH_JSON CHECK (MANIFEST_JSON IS JSON)
);
-- only one batch may be open (LOADING) at a time
CREATE UNIQUE INDEX UX_ETL_ONE_OPEN_BATCH
    ON ETL_LOAD_BATCH (CASE WHEN STATUS = 'LOADING' THEN 1 END);

COMMENT ON TABLE  ETL_LOAD_BATCH IS 'One row per load of the AHS 2024 staging CSVs into Oracle';
COMMENT ON COLUMN ETL_LOAD_BATCH.STATUS IS 'LOADING = open; LOADED = closed, counts not verifiable; VERIFIED = all row counts match the manifest; FAILED';
COMMENT ON COLUMN ETL_LOAD_BATCH.ETL_RUN_STARTED_UTC IS 'When the Python ETL produced the CSVs (from etl_manifest.json)';
COMMENT ON COLUMN ETL_LOAD_BATCH.LOAD_STARTED_AT IS 'When loading into Oracle started';
COMMENT ON COLUMN ETL_LOAD_BATCH.LOAD_FINISHED_AT IS 'When the batch was closed by END_BATCH or FAIL_BATCH';

PROMPT Creating ETL_ENTITY
CREATE TABLE ETL_ENTITY (
    ENTITY_NAME  VARCHAR2(40 CHAR)  NOT NULL,
    TABLE_NAME   VARCHAR2(128 CHAR) NOT NULL,
    FILE_NAME    VARCHAR2(200 CHAR) NOT NULL,
    LOAD_ORDER   NUMBER(3)          NOT NULL,
    IS_CORE      CHAR(1)            DEFAULT 'Y' NOT NULL,
    CONSTRAINT PK_ETL_ENTITY PRIMARY KEY (ENTITY_NAME),
    CONSTRAINT UQ_ETL_ENTITY_TABLE UNIQUE (TABLE_NAME),
    CONSTRAINT CK_ETL_ENTITY_CORE CHECK (IS_CORE IN ('Y', 'N'))
);
COMMENT ON COLUMN ETL_ENTITY.IS_CORE IS 'Y = one of the 10 design entities (must match the manifest for VERIFIED); N = reference/DQ file';

INSERT INTO ETL_ENTITY VALUES ('HOUSEHOLD',                 'STG_HOUSEHOLD',                 '01_household.csv',                  1, 'Y');
INSERT INTO ETL_ENTITY VALUES ('HOUSEHOLD_MEMBER',          'STG_HOUSEHOLD_MEMBER',          '02_household_member.csv',           2, 'Y');
INSERT INTO ETL_ENTITY VALUES ('SUSTAINABLE_AGRICULTURE',   'STG_SUSTAINABLE_AGRICULTURE',   '03_sustainable_agriculture.csv',    3, 'Y');
INSERT INTO ETL_ENTITY VALUES ('EXTENSION_PROGRAMME',       'STG_EXTENSION_PROGRAMME',       '04_extension_programme.csv',        4, 'Y');
INSERT INTO ETL_ENTITY VALUES ('AGRICULTURAL_TOOL',         'STG_AGRICULTURAL_TOOL',         '05_agricultural_tool.csv',          5, 'Y');
INSERT INTO ETL_ENTITY VALUES ('PLOT',                      'STG_PLOT',                      '06_plot.csv',                       6, 'Y');
INSERT INTO ETL_ENTITY VALUES ('PLOT_CROP',                 'STG_PLOT_CROP',                 '07_plot_crop.csv',                  7, 'Y');
INSERT INTO ETL_ENTITY VALUES ('PLOT_INPUT_PRACTICE',       'STG_PLOT_INPUT_PRACTICE',       '08_plot_input_practice.csv',        8, 'Y');
INSERT INTO ETL_ENTITY VALUES ('PLOT_INORGANIC_FERTILIZER', 'STG_PLOT_INORGANIC_FERTILIZER', '09_plot_inorganic_fertilizer.csv',  9, 'Y');
INSERT INTO ETL_ENTITY VALUES ('PLOT_PESTICIDE',            'STG_PLOT_PESTICIDE',            '10_plot_pesticide.csv',            10, 'Y');
INSERT INTO ETL_ENTITY VALUES ('CODEBOOK',                  'STG_CODEBOOK',                  'ref_codebook.csv',                 11, 'N');
INSERT INTO ETL_ENTITY VALUES ('DATA_DICTIONARY',           'STG_DATA_DICTIONARY',           'ref_data_dictionary.csv',          12, 'N');
INSERT INTO ETL_ENTITY VALUES ('DQ_EXCEPTION',              'STG_DQ_EXCEPTION',              'dq_exceptions.csv',                13, 'N');
INSERT INTO ETL_ENTITY VALUES ('PLOT_LINEAGE',              'STG_PLOT_LINEAGE',              'dq_plot_lineage.csv',              14, 'N');
COMMIT;

PROMPT Creating ETL_LOAD_FILE
CREATE TABLE ETL_LOAD_FILE (
    LOAD_ID        NUMBER(10)         NOT NULL,
    ENTITY_NAME    VARCHAR2(40 CHAR)  NOT NULL,
    TABLE_NAME     VARCHAR2(128 CHAR) NOT NULL,
    FILE_NAME      VARCHAR2(200 CHAR) NOT NULL,
    LOAD_ORDER     NUMBER(3)          NOT NULL,
    EXPECTED_ROWS  NUMBER(10),
    LOADED_ROWS    NUMBER(10),
    FILE_SHA256    VARCHAR2(64 CHAR),
    STATUS         VARCHAR2(10 CHAR)  DEFAULT 'PENDING' NOT NULL,
    CHECKED_AT     TIMESTAMP WITH TIME ZONE,
    CONSTRAINT PK_ETL_LOAD_FILE PRIMARY KEY (LOAD_ID, ENTITY_NAME),
    CONSTRAINT FK_ETL_FILE_BATCH FOREIGN KEY (LOAD_ID)
        REFERENCES ETL_LOAD_BATCH (LOAD_ID) ON DELETE CASCADE,
    CONSTRAINT FK_ETL_FILE_ENTITY FOREIGN KEY (ENTITY_NAME) REFERENCES ETL_ENTITY (ENTITY_NAME),
    CONSTRAINT CK_ETL_FILE_STATUS CHECK (STATUS IN ('PENDING', 'OK', 'LOADED', 'EMPTY', 'MISMATCH'))
);
COMMENT ON COLUMN ETL_LOAD_FILE.STATUS IS 'OK = loaded rows equal expected rows; MISMATCH = they differ; LOADED = rows loaded, nothing to compare with; EMPTY = no rows; PENDING = not checked yet';

PROMPT Creating package AHS_STG_CTL
CREATE OR REPLACE PACKAGE AHS_STG_CTL AS
    -- Open a new batch. p_manifest = contents of etl_manifest.json (optional but
    -- needed for VERIFIED status). Returns the new LOAD_ID.
    FUNCTION  NEW_BATCH (p_label IN VARCHAR2, p_manifest IN CLOB DEFAULT NULL) RETURN NUMBER;
    -- Same as NEW_BATCH, for use with EXEC in SQL Developer (prints the LOAD_ID).
    PROCEDURE BEGIN_BATCH (p_label IN VARCHAR2, p_manifest IN CLOB DEFAULT NULL);
    -- LOAD_ID of the open batch, or NULL. Used by the insert triggers.
    FUNCTION  CURRENT_LOAD_ID RETURN NUMBER;
    -- Record the expected row count / checksum of a file (used for reference files).
    PROCEDURE REGISTER_FILE (p_load_id IN NUMBER, p_entity IN VARCHAR2,
                             p_expected_rows IN NUMBER, p_sha256 IN VARCHAR2 DEFAULT NULL);
    -- Count rows per table, compare with expected counts and close the batch.
    PROCEDURE END_BATCH (p_load_id IN NUMBER DEFAULT NULL);
    -- Close the open batch as FAILED (rows are kept for inspection).
    PROCEDURE FAIL_BATCH (p_load_id IN NUMBER DEFAULT NULL, p_reason IN VARCHAR2 DEFAULT NULL);
    -- Delete a batch and ALL its staging rows (cascade).
    PROCEDURE PURGE_BATCH (p_load_id IN NUMBER);
    FUNCTION  BATCH_STATUS (p_load_id IN NUMBER) RETURN VARCHAR2;
END AHS_STG_CTL;
/

CREATE OR REPLACE PACKAGE BODY AHS_STG_CTL AS

    FUNCTION to_tstz (p_iso IN VARCHAR2) RETURN TIMESTAMP WITH TIME ZONE IS
    BEGIN
        IF p_iso IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN TO_TIMESTAMP_TZ(p_iso, 'YYYY-MM-DD"T"HH24:MI:SSTZH:TZM');
    EXCEPTION
        WHEN OTHERS THEN
            RETURN NULL;
    END to_tstz;

    FUNCTION CURRENT_LOAD_ID RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT MAX(LOAD_ID) INTO v_id FROM ETL_LOAD_BATCH WHERE STATUS = 'LOADING';
        RETURN v_id;
    END CURRENT_LOAD_ID;

    FUNCTION NEW_BATCH (p_label IN VARCHAR2, p_manifest IN CLOB DEFAULT NULL) RETURN NUMBER IS
        v_id      NUMBER;
        v_open    NUMBER := CURRENT_LOAD_ID;
        v_started VARCHAR2(40);
        v_ended   VARCHAR2(40);
    BEGIN
        IF v_open IS NOT NULL THEN
            RAISE_APPLICATION_ERROR(-20001, 'Batch ' || v_open ||
                ' is still LOADING. Close it with END_BATCH or FAIL_BATCH first.');
        END IF;
        IF p_manifest IS NOT NULL THEN
            v_started := JSON_VALUE(p_manifest, '$.run_started_utc');
            v_ended   := JSON_VALUE(p_manifest, '$.run_finished_utc');
        END IF;

        INSERT INTO ETL_LOAD_BATCH (BATCH_LABEL, MANIFEST_JSON, ETL_RUN_STARTED_UTC, ETL_RUN_FINISHED_UTC)
        VALUES (p_label, p_manifest, to_tstz(v_started), to_tstz(v_ended))
        RETURNING LOAD_ID INTO v_id;

        INSERT INTO ETL_LOAD_FILE (LOAD_ID, ENTITY_NAME, TABLE_NAME, FILE_NAME, LOAD_ORDER)
        SELECT v_id, ENTITY_NAME, TABLE_NAME, FILE_NAME, LOAD_ORDER FROM ETL_ENTITY;

        IF p_manifest IS NOT NULL THEN
            MERGE INTO ETL_LOAD_FILE f
            USING (SELECT jt.entity, jt.nrows, jt.sha
                   FROM JSON_TABLE(p_manifest, '$.outputs[*]'
                        COLUMNS (entity VARCHAR2(40) PATH '$.entity',
                                 nrows  NUMBER       PATH '$.rows',
                                 sha    VARCHAR2(64) PATH '$.sha256')) jt) m
            ON (f.LOAD_ID = v_id AND f.ENTITY_NAME = m.entity)
            WHEN MATCHED THEN UPDATE SET f.EXPECTED_ROWS = m.nrows, f.FILE_SHA256 = m.sha;
        END IF;

        COMMIT;
        RETURN v_id;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20001, 'Another batch is already LOADING.');
    END NEW_BATCH;

    PROCEDURE BEGIN_BATCH (p_label IN VARCHAR2, p_manifest IN CLOB DEFAULT NULL) IS
        v_id NUMBER;
    BEGIN
        v_id := NEW_BATCH(p_label, p_manifest);
        DBMS_OUTPUT.PUT_LINE('Opened batch LOAD_ID = ' || v_id || ' (' || p_label || ')');
    END BEGIN_BATCH;

    PROCEDURE REGISTER_FILE (p_load_id IN NUMBER, p_entity IN VARCHAR2,
                             p_expected_rows IN NUMBER, p_sha256 IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        UPDATE ETL_LOAD_FILE
           SET EXPECTED_ROWS = p_expected_rows,
               FILE_SHA256   = NVL(p_sha256, FILE_SHA256)
         WHERE LOAD_ID = p_load_id AND ENTITY_NAME = UPPER(p_entity);
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20002, 'Unknown batch/entity: ' || p_load_id || '/' || p_entity);
        END IF;
        COMMIT;
    END REGISTER_FILE;

    PROCEDURE END_BATCH (p_load_id IN NUMBER DEFAULT NULL) IS
        v_id        NUMBER := NVL(p_load_id, CURRENT_LOAD_ID);
        v_n         NUMBER;
        v_mismatch  NUMBER;
        v_core_ok   NUMBER;
        v_core_all  NUMBER;
        v_status    VARCHAR2(10);
    BEGIN
        IF v_id IS NULL THEN
            RAISE_APPLICATION_ERROR(-20003, 'No open batch to close.');
        END IF;
        FOR r IN (SELECT ENTITY_NAME, TABLE_NAME, EXPECTED_ROWS FROM ETL_LOAD_FILE WHERE LOAD_ID = v_id) LOOP
            EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || DBMS_ASSERT.SIMPLE_SQL_NAME(r.TABLE_NAME) ||
                              ' WHERE LOAD_ID = :1' INTO v_n USING v_id;
            UPDATE ETL_LOAD_FILE
               SET LOADED_ROWS = v_n,
                   CHECKED_AT  = SYSTIMESTAMP,
                   STATUS = CASE
                              WHEN r.EXPECTED_ROWS IS NULL THEN CASE WHEN v_n > 0 THEN 'LOADED' ELSE 'EMPTY' END
                              WHEN v_n = r.EXPECTED_ROWS THEN 'OK'
                              ELSE 'MISMATCH'
                            END
             WHERE LOAD_ID = v_id AND ENTITY_NAME = r.ENTITY_NAME;
        END LOOP;

        SELECT COUNT(CASE WHEN f.STATUS = 'MISMATCH' THEN 1 END),
               COUNT(CASE WHEN e.IS_CORE = 'Y' AND f.STATUS = 'OK' THEN 1 END),
               COUNT(CASE WHEN e.IS_CORE = 'Y' THEN 1 END)
          INTO v_mismatch, v_core_ok, v_core_all
          FROM ETL_LOAD_FILE f JOIN ETL_ENTITY e ON e.ENTITY_NAME = f.ENTITY_NAME
         WHERE f.LOAD_ID = v_id;

        v_status := CASE WHEN v_mismatch > 0 THEN 'FAILED'
                         WHEN v_core_ok = v_core_all THEN 'VERIFIED'
                         ELSE 'LOADED' END;

        UPDATE ETL_LOAD_BATCH
           SET STATUS = v_status,
               LOAD_FINISHED_AT = SYSTIMESTAMP,
               NOTES = CASE WHEN v_mismatch > 0 THEN v_mismatch || ' file(s) with row-count mismatch' ELSE NOTES END
         WHERE LOAD_ID = v_id;
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Batch ' || v_id || ' closed with status ' || v_status);
    END END_BATCH;

    PROCEDURE FAIL_BATCH (p_load_id IN NUMBER DEFAULT NULL, p_reason IN VARCHAR2 DEFAULT NULL) IS
        v_id NUMBER := NVL(p_load_id, CURRENT_LOAD_ID);
    BEGIN
        UPDATE ETL_LOAD_BATCH
           SET STATUS = 'FAILED', LOAD_FINISHED_AT = SYSTIMESTAMP, NOTES = SUBSTR(p_reason, 1, 4000)
         WHERE LOAD_ID = v_id;
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Batch ' || v_id || ' marked FAILED');
    END FAIL_BATCH;

    PROCEDURE PURGE_BATCH (p_load_id IN NUMBER) IS
    BEGIN
        DELETE FROM ETL_LOAD_BATCH WHERE LOAD_ID = p_load_id;   -- cascades to all staging tables
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20004, 'Batch ' || p_load_id || ' not found.');
        END IF;
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Batch ' || p_load_id || ' and all its rows deleted');
    END PURGE_BATCH;

    FUNCTION BATCH_STATUS (p_load_id IN NUMBER) RETURN VARCHAR2 IS
        v_s VARCHAR2(10);
    BEGIN
        SELECT STATUS INTO v_s FROM ETL_LOAD_BATCH WHERE LOAD_ID = p_load_id;
        RETURN v_s;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN NULL;
    END BATCH_STATUS;

END AHS_STG_CTL;
/
SHOW ERRORS PACKAGE BODY AHS_STG_CTL
