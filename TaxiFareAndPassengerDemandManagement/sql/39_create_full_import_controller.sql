
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 39_create_full_import_controller.sql
-- PURPOSE: Automate the remaining January 2025 taxi imports
-- ============================================================

CREATE OR REPLACE PROCEDURE PRC_IMPORT_ALL_REMAINING (
    p_batch_size   IN PLS_INTEGER DEFAULT 100000,
    p_max_batches  IN PLS_INTEGER DEFAULT 1
)
IS

    -- Number of records in the verified source CSV
    c_source_total CONSTANT NUMBER := 3475226;

    v_before_count NUMBER;
    v_before_min NUMBER;
    v_before_max NUMBER;
    v_before_distinct NUMBER;
    v_before_pending NUMBER;

    v_after_count NUMBER;
    v_after_max NUMBER;
    v_after_distinct NUMBER;
    v_after_pending NUMBER;

    v_running_batches NUMBER;
    v_other_batches NUMBER;

    v_batch_id NUMBER;
    v_batch_status VARCHAR2(20);

    v_batch_total NUMBER;
    v_batch_processed NUMBER;
    v_batch_accepted NUMBER;
    v_batch_rejected NUMBER;

    v_recovery_count NUMBER;
    v_recovery_distinct NUMBER;
    v_recovery_pending NUMBER;
    v_recovery_min NUMBER;
    v_recovery_max NUMBER;

    v_expected_increase NUMBER;
    v_completed_steps NUMBER := 0;
    v_work_type VARCHAR2(20);

BEGIN

    -- ========================================================
    -- 1. VALIDATE PARAMETERS
    -- ========================================================

    IF p_batch_size IS NULL
       OR p_batch_size < 1000
       OR p_batch_size > 100000 THEN

        RAISE_APPLICATION_ERROR(
            -20201,
            'Batch size must be between 1000 and 100000.'
        );

    END IF;

    IF p_max_batches IS NULL
       OR p_max_batches < 1
       OR p_max_batches > 100 THEN

        RAISE_APPLICATION_ERROR(
            -20202,
            'Maximum batches must be between 1 and 100.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'AUTOMATED TAXI DATA IMPORT CONTROLLER'
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Batch size: ' || p_batch_size
    );

    DBMS_OUTPUT.PUT_LINE(
        'Maximum steps: ' || p_max_batches
    );

    -- ========================================================
    -- 2. REPEAT IMPORT PROCESS
    -- ========================================================

    FOR step_number IN 1 .. p_max_batches LOOP

        -- Check current source-row coverage
        SELECT
            COUNT(*),
            NVL(MIN(SOURCE_ROW_NUMBER), 0),
            NVL(MAX(SOURCE_ROW_NUMBER), 0),
            COUNT(DISTINCT SOURCE_ROW_NUMBER),
            NVL(
                SUM(
                    CASE
                        WHEN PROCESS_STATUS = 'PENDING'
                        THEN 1 ELSE 0
                    END
                ), 0
            )
        INTO
            v_before_count,
            v_before_min,
            v_before_max,
            v_before_distinct,
            v_before_pending
        FROM STG_TAXI_TRIPS;

        -- Verify previous source rows have no gaps
        -- or duplicated source-row numbers.
        IF v_before_count <> v_before_distinct
           OR (
               v_before_count > 0
               AND (
                   v_before_min <> 1
                   OR v_before_max <> v_before_count
               )
           ) THEN

            RAISE_APPLICATION_ERROR(
                -20203,
                'Existing source-row coverage is inconsistent.'
            );

        END IF;

        IF v_before_count > c_source_total THEN

            RAISE_APPLICATION_ERROR(
                -20204,
                'Staged record count exceeds source dataset.'
            );

        END IF;

        -- ====================================================
        -- 3. CHECK UNFINISHED BATCHES
        -- ====================================================

        SELECT COUNT(*)
        INTO v_running_batches
        FROM IMPORT_BATCHES
        WHERE BATCH_STATUS = 'RUNNING';

        SELECT COUNT(*)
        INTO v_other_batches
        FROM IMPORT_BATCHES
        WHERE BATCH_STATUS NOT IN (
            'COMPLETED',
            'RUNNING'
        )
        OR BATCH_STATUS IS NULL;

        IF v_running_batches > 1 THEN

            RAISE_APPLICATION_ERROR(
                -20205,
                'Multiple unfinished batches found. ' ||
                'Manual investigation required.'
            );

        END IF;

        IF v_other_batches > 0 THEN

            RAISE_APPLICATION_ERROR(
                -20206,
                'Unexpected import batch status found.'
            );

        END IF;

        -- ====================================================
        -- 4. RECOVER A PREVIOUSLY STAGED BATCH
        -- ====================================================

        IF v_running_batches = 1 THEN

            SELECT
                BATCH_ID,
                TOTAL_RECORDS
            INTO
                v_batch_id,
                v_batch_total
            FROM IMPORT_BATCHES
            WHERE BATCH_STATUS = 'RUNNING';

            SELECT
                COUNT(*),
                COUNT(DISTINCT SOURCE_ROW_NUMBER),
                NVL(
                    SUM(
                        CASE
                            WHEN PROCESS_STATUS = 'PENDING'
                            THEN 1 ELSE 0
                        END
                    ), 0
                ),
                MIN(SOURCE_ROW_NUMBER),
                MAX(SOURCE_ROW_NUMBER)
            INTO
                v_recovery_count,
                v_recovery_distinct,
                v_recovery_pending,
                v_recovery_min,
                v_recovery_max
            FROM STG_TAXI_TRIPS
            WHERE BATCH_ID = v_batch_id;

            -- Only automatically recover a complete batch
            -- whose records are all still pending.
            IF v_recovery_count <> v_batch_total
               OR v_recovery_count <> v_recovery_distinct
               OR v_recovery_pending <> v_recovery_count
               OR v_before_pending <> v_recovery_count
               OR v_recovery_min IS NULL
               OR v_recovery_max - v_recovery_min + 1
                    <> v_recovery_count
               OR v_recovery_max <> v_before_max THEN

                RAISE_APPLICATION_ERROR(
                    -20207,
                    'Unfinished batch is not safe for ' ||
                    'automatic recovery.'
                );

            END IF;

            DBMS_OUTPUT.PUT_LINE(
                'Recovering unfinished batch: ' || v_batch_id
            );

            PKG_TAXI_PROCESSING.PROCESS_BATCH(v_batch_id);

            v_expected_increase := 0;
            v_work_type := 'RECOVERY';

        ELSE

            -- ================================================
            -- 5. CHECK WHETHER ALL RECORDS ARE PROCESSED
            -- ================================================

            IF v_before_pending > 0 THEN

                RAISE_APPLICATION_ERROR(
                    -20208,
                    'Pending records exist without a ' ||
                    'recoverable running batch.'
                );

            END IF;

            IF v_before_count = c_source_total THEN

                DBMS_OUTPUT.PUT_LINE(
                    'All source records have been staged.'
                );

                EXIT;

            END IF;

            -- ================================================
            -- 6. IMPORT AND CLEAN THE NEXT BATCH
            -- ================================================

            v_expected_increase := LEAST(
                p_batch_size,
                c_source_total - v_before_count
            );

            DBMS_OUTPUT.PUT_LINE(
                'Starting automated import step ' ||
                step_number
            );

            PRC_IMPORT_NEXT_TAXI_BATCH(p_batch_size);

            SELECT MAX(BATCH_ID)
            INTO v_batch_id
            FROM IMPORT_BATCHES;

            v_work_type := 'NEW IMPORT';

        END IF;

        -- ====================================================
        -- 7. VERIFY THE COMPLETED BATCH
        -- ====================================================

        SELECT
            BATCH_STATUS,
            TOTAL_RECORDS,
            PROCESSED_RECORDS,
            ACCEPTED_RECORDS,
            REJECTED_RECORDS
        INTO
            v_batch_status,
            v_batch_total,
            v_batch_processed,
            v_batch_accepted,
            v_batch_rejected
        FROM IMPORT_BATCHES
        WHERE BATCH_ID = v_batch_id;

        IF v_batch_status <> 'COMPLETED'
           OR v_batch_processed <> v_batch_total
           OR v_batch_accepted + v_batch_rejected
                <> v_batch_total THEN

            RAISE_APPLICATION_ERROR(
                -20209,
                'Batch verification failed after processing.'
            );

        END IF;

        -- ====================================================
        -- 8. VERIFY OVERALL DATASET PROGRESS
        -- ====================================================

        SELECT
            COUNT(*),
            NVL(MAX(SOURCE_ROW_NUMBER), 0),
            COUNT(DISTINCT SOURCE_ROW_NUMBER),
            NVL(
                SUM(
                    CASE
                        WHEN PROCESS_STATUS = 'PENDING'
                        THEN 1 ELSE 0
                    END
                ), 0
            )
        INTO
            v_after_count,
            v_after_max,
            v_after_distinct,
            v_after_pending
        FROM STG_TAXI_TRIPS;

        IF v_after_count <>
                v_before_count + v_expected_increase
           OR v_after_count <> v_after_distinct
           OR v_after_count <> v_after_max
           OR v_after_pending <> 0 THEN

            RAISE_APPLICATION_ERROR(
                -20210,
                'Overall data verification failed.'
            );

        END IF;

        v_completed_steps := v_completed_steps + 1;

        DBMS_OUTPUT.PUT_LINE(
            '----------------------------------------'
        );

        DBMS_OUTPUT.PUT_LINE(
            'AUTOMATED STEP COMPLETED'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Work type: ' || v_work_type
        );

        DBMS_OUTPUT.PUT_LINE(
            'Batch ID: ' || v_batch_id
        );

        DBMS_OUTPUT.PUT_LINE(
            'Accepted: ' || v_batch_accepted
        );

        DBMS_OUTPUT.PUT_LINE(
            'Rejected: ' || v_batch_rejected
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total staged: ' || v_after_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Remaining source records: ' ||
            (c_source_total - v_after_count)
        );

        DBMS_OUTPUT.PUT_LINE(
            '----------------------------------------'
        );

    END LOOP;

    -- ========================================================
    -- 9. DISPLAY CONTROLLER SUMMARY
    -- ========================================================

    SELECT COUNT(*)
    INTO v_after_count
    FROM STG_TAXI_TRIPS;

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

    DBMS_OUTPUT.PUT_LINE(
        'AUTOMATED CONTROLLER FINISHED'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Steps completed: ' || v_completed_steps
    );

    DBMS_OUTPUT.PUT_LINE(
        'Total staged: ' || v_after_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Remaining: ' ||
        (c_source_total - v_after_count)
    );

    DBMS_OUTPUT.PUT_LINE(
        '========================================'
    );

EXCEPTION

    WHEN OTHERS THEN

        DBMS_OUTPUT.PUT_LINE(
            'CONTROLLER STOPPED: ' || SQLERRM
        );

        DBMS_OUTPUT.PUT_LINE(
            'Previously committed batches remain saved.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Inspect database status before rerunning.'
        );

        RAISE;

END PRC_IMPORT_ALL_REMAINING;
/

-- ============================================================
-- 10. VERIFY PROCEDURE COMPILATION
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'PRC_IMPORT_ALL_REMAINING';

-- Check for compilation errors
SELECT
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'PRC_IMPORT_ALL_REMAINING'
ORDER BY SEQUENCE;
