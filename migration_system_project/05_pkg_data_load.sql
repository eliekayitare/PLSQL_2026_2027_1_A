-- 05: PKG_DATA_LOAD
-- Reads STG_MIGRANT_STOCK, checks every row, puts good rows in MIGRANT_STOCK
-- and bad rows in REJECTED_RECORDS.
-- Needs: tables from step 02, reference data, the CSV imported into STG_MIGRANT_STOCK, and PKG_SECURITY (06).
--   p_  = parameter (value given to a function)      v_  = variable
--   c_  = constant or cursor                         e_  = exception (named error)
--   t_  = type (a list type)                         r_  = record (one row held in memory)

-- =====================================================================
-- PACKAGE SPECIFICATION: what the outside world can use
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_data_load AS

    -- Custom exceptions (our own named errors)
    e_already_loaded EXCEPTION;
    e_staging_empty  EXCEPTION;
    PRAGMA EXCEPTION_INIT (e_already_loaded, -20010);
    PRAGMA EXCEPTION_INIT (e_staging_empty,  -20011);

    -- Functions
    FUNCTION to_number_safe (p_text IN VARCHAR2) RETURN NUMBER;
    FUNCTION count_rejected (p_code IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;

    -- Procedures
    PROCEDURE load_staging_to_clean;
    PROCEDURE show_reject_summary;

END pkg_data_load;
/

-- =====================================================================
-- PACKAGE BODY: the code
-- =====================================================================
CREATE OR REPLACE PACKAGE BODY pkg_data_load AS

    -- Error -24381 is what Oracle gives when some rows of a FORALL fail
    e_bulk_errors EXCEPTION;
    PRAGMA EXCEPTION_INIT (e_bulk_errors, -24381);

    ------------------------------------------------------------------
    -- PART A: the EXPLICIT CURSOR
    -- Reads every staging row and, with LEFT JOIN, looks up the matching
    -- id in each reference table. If nothing matches, that column is NULL.
    ------------------------------------------------------------------
    CURSOR c_stg IS
        SELECT s.stg_id, s.dest_code, s.dest_name, s.origin_code, s.origin_name,
               s.year_value, s.sex_name, s.value_raw, s.data_type, s.note_id,
               cd.country_id     AS dest_id,
               co.country_id     AS origin_id,
               y.year_value      AS year_ok,
               sx.sex_id         AS sex_id_ok,
               dt.data_type_code AS dtype_ok,
               nt.note_id        AS note_ok
          FROM stg_migrant_stock s
          LEFT JOIN country       cd ON TO_CHAR(cd.country_id) = TRIM(s.dest_code)
          LEFT JOIN country       co ON TO_CHAR(co.country_id) = TRIM(s.origin_code)
          LEFT JOIN year_ref      y  ON TO_CHAR(y.year_value)  = TRIM(s.year_value)
          LEFT JOIN sex_ref       sx ON sx.sex_name            = TRIM(s.sex_name)
          LEFT JOIN data_type_ref dt ON dt.data_type_code      = TRIM(s.data_type)
          LEFT JOIN migrant_note  nt ON TO_CHAR(nt.note_id)    = TRIM(s.note_id)
         ORDER BY s.stg_id;

    ------------------------------------------------------------------
    -- PART B: FUNCTION 1. Text to number. Not a number? Return NULL.
    ------------------------------------------------------------------
    FUNCTION to_number_safe (p_text IN VARCHAR2) RETURN NUMBER IS
    BEGIN
        RETURN TO_NUMBER(TRIM(p_text));
    EXCEPTION
        WHEN OTHERS THEN
            RETURN NULL;
    END to_number_safe;

    ------------------------------------------------------------------
    -- PART B: FUNCTION 2. Count rejected rows (all, or only one reject code)
    ------------------------------------------------------------------
    FUNCTION count_rejected (p_code IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
        v_total NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO v_total
          FROM rejected_records
         WHERE p_code IS NULL OR reject_code = p_code;
        RETURN v_total;
    END count_rejected;

    ------------------------------------------------------------------
    -- PART C: FUNCTION 3 (private). The cleaning rules.
    -- Gives back the reject code of the FIRST rule the row breaks,
    -- or NULL if the row is good.
    ------------------------------------------------------------------
    FUNCTION check_row (p_row   IN c_stg%ROWTYPE,
                        p_value IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_row.dest_id IS NULL OR p_row.origin_id IS NULL THEN
            RETURN 'R01_NOT_COUNTRY';
        ELSIF p_row.dest_id = p_row.origin_id THEN
            RETURN 'R02_SAME_COUNTRY';
        ELSIF p_row.year_ok IS NULL THEN
            RETURN 'R03_BAD_YEAR';
        ELSIF p_row.sex_id_ok IS NULL THEN
            RETURN 'R04_BAD_SEX';
        ELSIF p_row.dtype_ok IS NULL THEN
            RETURN 'R05_BAD_DATA_TYPE';
        ELSIF p_row.note_id IS NOT NULL AND p_row.note_ok IS NULL THEN
            RETURN 'R06_BAD_NOTE';
        ELSIF p_value IS NULL THEN
            RETURN 'R07_BAD_VALUE';
        ELSIF p_value < 0 THEN
            RETURN 'R08_NEGATIVE';
        END IF;
        RETURN NULL;                         -- no rule broken: the row is good
    END check_row;

    ------------------------------------------------------------------
    -- PART C: FUNCTION 4 (private). Reject code to a sentence.
    ------------------------------------------------------------------
    FUNCTION reason_of (p_code IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN CASE p_code
                   WHEN 'R01_NOT_COUNTRY'   THEN 'Origin or destination is not a country in COUNTRY'
                   WHEN 'R02_SAME_COUNTRY'  THEN 'Origin and destination are the same country'
                   WHEN 'R03_BAD_YEAR'      THEN 'Year is not in YEAR_REF'
                   WHEN 'R04_BAD_SEX'       THEN 'Sex is not in SEX_REF'
                   WHEN 'R05_BAD_DATA_TYPE' THEN 'Data type is missing or not in DATA_TYPE_REF'
                   WHEN 'R06_BAD_NOTE'      THEN 'Note number is not in MIGRANT_NOTE'
                   WHEN 'R07_BAD_VALUE'     THEN 'Number of migrants is missing or not a number'
                   WHEN 'R08_NEGATIVE'      THEN 'Number of migrants is negative'
                   ELSE 'Unknown reason'
               END;
    END reason_of;

    ------------------------------------------------------------------
    -- PART D: PROCEDURE 1. The main load.
    ------------------------------------------------------------------
    PROCEDURE load_staging_to_clean IS

        c_batch_size CONSTANT PLS_INTEGER := 5000;   -- rows read at one time

        -- Lists kept in memory (collections)
         -- rows from the cursor
        TYPE t_stg_rows  IS TABLE OF c_stg%ROWTYPE;
        -- good rows
        TYPE t_good_rows IS TABLE OF migrant_stock%ROWTYPE    INDEX BY PLS_INTEGER; 
        -- bad rows
        TYPE t_rej_rows  IS TABLE OF rejected_records%ROWTYPE INDEX BY PLS_INTEGER; 
        -- list of numbers
        TYPE t_id_list   IS TABLE OF NUMBER                   INDEX BY PLS_INTEGER;  

        v_rows     t_stg_rows;     -- the batch just read
        v_good     t_good_rows;    -- good rows of this batch
        v_good_stg t_id_list;      -- the stg_id of each good row (same position)
        v_rej      t_rej_rows;     -- bad rows of this batch

        r_good migrant_stock%ROWTYPE;        -- one good row being built
        r_rej  rejected_records%ROWTYPE;     -- one bad row being built

        v_value    NUMBER;                   -- the migrants number as a real number
        v_code     VARCHAR2(30);             -- the reject code (NULL = good row)
        v_count    NUMBER;
        v_read     NUMBER := 0;              -- total rows read
        v_loaded   NUMBER := 0;              -- total rows loaded
        v_rejected NUMBER := 0;              -- total rows rejected

        ----------------------------------------------------------------
        -- helper 1: put one GOOD row into the good list
        ----------------------------------------------------------------
        PROCEDURE add_good (p_row IN c_stg%ROWTYPE, p_value IN NUMBER) IS
        BEGIN
            r_good.destination_id := p_row.dest_id;
            r_good.origin_id      := p_row.origin_id;
            r_good.year_value     := p_row.year_ok;
            r_good.sex_id         := p_row.sex_id_ok;
            r_good.migrants       := p_value;
            r_good.data_type_code := p_row.dtype_ok;
            r_good.note_id        := p_row.note_ok;
            v_good(v_good.COUNT + 1) := r_good;
            v_good_stg(v_good.COUNT) := p_row.stg_id;
        END add_good;

        ----------------------------------------------------------------
        -- helper 2: put one BAD row into the bad list
        ----------------------------------------------------------------
        PROCEDURE add_reject (p_row IN c_stg%ROWTYPE, p_code IN VARCHAR2) IS
        BEGIN
            r_rej.stg_id        := p_row.stg_id;
            r_rej.dest_code     := p_row.dest_code;
            r_rej.dest_name     := p_row.dest_name;
            r_rej.origin_code   := p_row.origin_code;
            r_rej.origin_name   := p_row.origin_name;
            r_rej.year_value    := p_row.year_value;
            r_rej.sex_name      := p_row.sex_name;
            r_rej.value_raw     := p_row.value_raw;
            r_rej.reject_code   := p_code;
            r_rej.reject_reason := reason_of(p_code);
            v_rej(v_rej.COUNT + 1) := r_rej;
        END add_reject;

        ----------------------------------------------------------------
        -- helper 3: FORALL. Insert ALL good rows of the batch in one go.
        -- SAVE EXCEPTIONS
        ----------------------------------------------------------------
        PROCEDURE save_good_rows IS
            v_err_count PLS_INTEGER;
            v_pos       PLS_INTEGER;
        BEGIN
            IF v_good.COUNT = 0 THEN
                RETURN;
            END IF;

            FORALL i IN 1 .. v_good.COUNT SAVE EXCEPTIONS
                INSERT INTO migrant_stock
                       (destination_id, origin_id, year_value, sex_id,
                        migrants, data_type_code, note_id)
                VALUES (v_good(i).destination_id, v_good(i).origin_id,
                        v_good(i).year_value, v_good(i).sex_id,
                        v_good(i).migrants, v_good(i).data_type_code,
                        v_good(i).note_id);

            v_loaded := v_loaded + v_good.COUNT;     -- all rows worked

        EXCEPTION
            WHEN e_bulk_errors THEN
                -- some rows failed (for example a duplicate): move only those to the bad list
                v_err_count := SQL%BULK_EXCEPTIONS.COUNT;
                v_loaded    := v_loaded + v_good.COUNT - v_err_count;
                FOR j IN 1 .. v_err_count LOOP
                    v_pos := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;   -- position of the failed row
                    r_rej.stg_id        := v_good_stg(v_pos);
                    r_rej.dest_code     := TO_CHAR(v_good(v_pos).destination_id);
                    r_rej.dest_name     := NULL;
                    r_rej.origin_code   := TO_CHAR(v_good(v_pos).origin_id);
                    r_rej.origin_name   := NULL;
                    r_rej.year_value    := TO_CHAR(v_good(v_pos).year_value);
                    r_rej.sex_name      := NULL;
                    r_rej.value_raw     := TO_CHAR(v_good(v_pos).migrants);
                    r_rej.reject_code   := 'R09_DB_ERROR';
                    r_rej.reject_reason := SUBSTR(SQLERRM(-SQL%BULK_EXCEPTIONS(j).ERROR_CODE), 1, 200);
                    v_rej(v_rej.COUNT + 1) := r_rej;
                END LOOP;
        END save_good_rows;

        ----------------------------------------------------------------
        -- helper 4: FORALL. Insert ALL bad rows of the batch in one go.
        ----------------------------------------------------------------
        PROCEDURE save_rejected_rows IS
        BEGIN
            IF v_rej.COUNT = 0 THEN
                RETURN;
            END IF;

            FORALL i IN 1 .. v_rej.COUNT
                INSERT INTO rejected_records
                       (stg_id, dest_code, dest_name, origin_code, origin_name,
                        year_value, sex_name, value_raw, reject_code, reject_reason)
                VALUES (v_rej(i).stg_id, v_rej(i).dest_code, v_rej(i).dest_name,
                        v_rej(i).origin_code, v_rej(i).origin_name,
                        v_rej(i).year_value, v_rej(i).sex_name, v_rej(i).value_raw,
                        v_rej(i).reject_code, v_rej(i).reject_reason);
        END save_rejected_rows;

    BEGIN
        -- STEP 1: who is asking? (PKG_SECURITY stops people without permission)
        pkg_security.check_permission('LOAD');

        -- STEP 2: safety checks with our own custom errors
        SELECT COUNT(*) INTO v_count FROM stg_migrant_stock;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20011, 'Staging table is empty. Import the CSV first.');
        END IF;

        SELECT COUNT(*) INTO v_count FROM migrant_stock;
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20010,
                'MIGRANT_STOCK already has data. Run TRUNCATE TABLE migrant_stock and rejected_records first.');
        END IF;

        -- STEP 3: read in batches of 5000 rows
        OPEN c_stg;
        LOOP
            FETCH c_stg BULK COLLECT INTO v_rows LIMIT c_batch_size;   -- BULK COLLECT
            EXIT WHEN v_rows.COUNT = 0;                                -- no more rows

            v_good.DELETE;
            v_good_stg.DELETE;
            v_rej.DELETE;

            -- STEP 4: check each row of the batch, then sort it good or bad
            FOR i IN 1 .. v_rows.COUNT LOOP
                v_value := to_number_safe(v_rows(i).value_raw);
                v_code  := check_row(v_rows(i), v_value);

                IF v_code IS NULL THEN
                    add_good(v_rows(i), v_value);
                ELSE
                    add_reject(v_rows(i), v_code);
                END IF;
            END LOOP;

            -- STEP 5: save the batch with FORALL
            save_good_rows;
            save_rejected_rows;

            v_read     := v_read + v_rows.COUNT;
            v_rejected := v_rejected + v_rej.COUNT;
        END LOOP;
        CLOSE c_stg;

        -- STEP 6: confirm everything and print the result
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Rows read from staging : ' || v_read);
        DBMS_OUTPUT.PUT_LINE('Rows loaded            : ' || v_loaded);
        DBMS_OUTPUT.PUT_LINE('Rows rejected          : ' || v_rejected);

    EXCEPTION
        WHEN OTHERS THEN
            IF c_stg%ISOPEN THEN
                CLOSE c_stg;
            END IF;
            ROLLBACK;                -- undo everything of this load
            RAISE;                   -- show the real error to the user
    END load_staging_to_clean;

    ------------------------------------------------------------------
    -- PART E: PROCEDURE 2. Prints rejected rows per reason (CURSOR FOR LOOP)
    ------------------------------------------------------------------
    PROCEDURE show_reject_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD('Reject code', 22) || 'Rows');
        FOR r IN (SELECT reject_code, COUNT(*) AS total_rows
                    FROM rejected_records
                   GROUP BY reject_code
                   ORDER BY reject_code)
        LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.reject_code, 22) || r.total_rows);
        END LOOP;
        DBMS_OUTPUT.PUT_LINE(RPAD('TOTAL', 22) || count_rejected);
    END show_reject_summary;

END pkg_data_load;
/

-- =====================================================================
--to run this
-- =====================================================================
 SET SERVEROUTPUT ON
 BEGIN
    pkg_data_load.load_staging_to_clean;

     pkg_data_load.show_reject_summary;
 END;
 /
 commit;
 SELECT COUNT(*) FROM MIGRANT_STOCK;
 select count(*) from REJECTED_RECORDS;
 
 TRUNCATE TABLE migrant_stock;
TRUNCATE TABLE rejected_records;

begin 
pkg_data_load.show_reject_summary;
end;
/