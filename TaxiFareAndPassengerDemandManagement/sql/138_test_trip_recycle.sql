-- ============================================================
-- SCRIPT: 138_test_trip_recycle.sql
-- PURPOSE: Test role checks, delete, restore, expiry and purge.
--
-- The test temporarily uses one existing trip and rolls back
-- its changes. Oracle sequence numbers can still advance.
-- ============================================================

SET SERVEROUTPUT ON

SAVEPOINT taxi_recycle_test;

DECLARE
    v_actor       NUMBER;

    v_trip_id     taxi_trips.trip_id%TYPE;
    v_staging_id  taxi_trips.staging_id%TYPE;

    v_first_id    taxi_trip_recycle_bin.recycle_id%TYPE;
    v_second_id   taxi_trip_recycle_bin.recycle_id%TYPE;

    v_deleted_at  taxi_trip_recycle_bin.deleted_at%TYPE;
    v_expires_at  taxi_trip_recycle_bin.expires_at%TYPE;
    v_deleted_by  taxi_trip_recycle_bin.deleted_by_user_id%TYPE;

    v_original    taxi_trips%ROWTYPE;
    v_count       NUMBER;
    v_cursor      SYS_REFCURSOR;

    PROCEDURE expect_denied (
        p_action VARCHAR2,
        p_code   NUMBER
    )
    IS
    BEGIN
        IF p_action = 'DELETE' THEN
            pkg_taxi_trip_recycle.delete_trip(v_trip_id);

        ELSIF p_action = 'RESTORE' THEN
            pkg_taxi_trip_recycle.restore_trip(0);

        ELSE
            pkg_taxi_trip_recycle.get_recent(v_cursor);
            CLOSE v_cursor;
        END IF;

        RAISE_APPLICATION_ERROR(
            -20921,
            p_action || ' unexpectedly allowed.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE <> p_code THEN
                RAISE;
            END IF;
    END expect_denied;

BEGIN
    v_actor := pkg_taxi_trip_recycle.require_operator();

    SELECT *
    INTO v_original
    FROM taxi_trips
    WHERE ROWNUM = 1;

    v_trip_id := v_original.trip_id;
    v_staging_id := v_original.staging_id;

    SELECT COUNT(*)
    INTO v_count
    FROM taxi_trip_recycle_bin
    WHERE trip_id = v_trip_id;

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20922,
            'Selected trip already has a recycle-bin entry.'
        );
    END IF;

    -- Test an account without the Operator role.
    SAVEPOINT recycle_role_test;

    UPDATE user_role_assignments
    SET assignment_status = 'REVOKED'
    WHERE user_id = v_actor
      AND role_id = (
          SELECT role_id
          FROM roles
          WHERE role_name = 'OPERATOR'
      )
      AND assignment_status = 'ACTIVE';

    IF SQL%ROWCOUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20923,
            'Expected one active Operator assignment.'
        );
    END IF;

    expect_denied('DELETE', -20032);
    expect_denied('RESTORE', -20032);
    expect_denied('LIST', -20032);

    ROLLBACK TO recycle_role_test;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Account without Operator role denied all three actions'
    );

    -- Test an inactive account.
    SAVEPOINT recycle_inactive_test;

    UPDATE user_accounts
    SET account_status = 'INACTIVE'
    WHERE user_id = v_actor;

    expect_denied('DELETE', -20031);
    expect_denied('RESTORE', -20031);
    expect_denied('LIST', -20031);

    ROLLBACK TO recycle_inactive_test;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Inactive account denied all three actions'
    );

    -- Delete the test trip.
    pkg_taxi_trip_recycle.delete_trip(v_trip_id);

    SELECT
        recycle_id,
        deleted_at,
        expires_at,
        deleted_by_user_id
    INTO
        v_first_id,
        v_deleted_at,
        v_expires_at,
        v_deleted_by
    FROM taxi_trip_recycle_bin
    WHERE trip_id = v_trip_id;

    SELECT COUNT(*)
    INTO v_count
    FROM taxi_trips
    WHERE trip_id = v_trip_id;

    IF v_count <> 0
       OR NVL(v_deleted_by, -1) <> v_actor
       OR v_expires_at <>
          v_deleted_at + NUMTODSINTERVAL(30, 'DAY') THEN

        RAISE_APPLICATION_ERROR(
            -20910,
            'Archive, actor or 30-day expiry check failed.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM audit_log
    WHERE action_type = 'TRIP_RECYCLED'
      AND record_id = TO_CHAR(v_trip_id)
      AND user_id = v_actor
      AND DBMS_LOB.SUBSTR(new_values, 200, 1) =
          'RECYCLE_ID=' || TO_CHAR(v_first_id);

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20911,
            'Delete audit entry was not found.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Operator delete archived the trip for 30 days and recorded the actor'
    );

    -- Restore the trip and verify important values.
    pkg_taxi_trip_recycle.restore_trip(v_first_id);

    SELECT COUNT(*)
    INTO v_count
    FROM taxi_trips
    WHERE trip_id = v_trip_id
      AND staging_id = v_staging_id
      AND pickup_datetime = v_original.pickup_datetime
      AND dropoff_datetime = v_original.dropoff_datetime
      AND pu_location_id = v_original.pu_location_id
      AND do_location_id = v_original.do_location_id
      AND DECODE(
            trip_distance,
            v_original.trip_distance,
            1,
            0
          ) = 1
      AND DECODE(
            fare_amount,
            v_original.fare_amount,
            1,
            0
          ) = 1
      AND DECODE(
            total_amount,
            v_original.total_amount,
            1,
            0
          ) = 1;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20912,
            'The expected trip values were not restored.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM taxi_trip_recycle_bin
    WHERE recycle_id = v_first_id;

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20913,
            'Restored entry remains in the recycle bin.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM audit_log
    WHERE action_type = 'TRIP_RESTORED'
      AND record_id = TO_CHAR(v_trip_id)
      AND user_id = v_actor
      AND DBMS_LOB.SUBSTR(old_values, 200, 1) =
          'RECYCLE_ID=' || TO_CHAR(v_first_id);

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20914,
            'Restore audit entry was not found.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Restore verified IDs, times, zones, distance, fares and actor'
    );

    -- Create another temporary deletion and make it expired.
    pkg_taxi_trip_recycle.delete_trip(v_trip_id);

    SELECT recycle_id
    INTO v_second_id
    FROM taxi_trip_recycle_bin
    WHERE trip_id = v_trip_id;

    UPDATE taxi_trip_recycle_bin
    SET deleted_at = SYSTIMESTAMP - INTERVAL '31' DAY,
        expires_at = SYSTIMESTAMP - INTERVAL '1' DAY
    WHERE recycle_id = v_second_id;

    BEGIN
        pkg_taxi_trip_recycle.restore_trip(v_second_id);

        RAISE_APPLICATION_ERROR(
            -20915,
            'An expired record was unexpectedly restored.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE <> -20213 THEN
                RAISE;
            END IF;
    END;

    SELECT COUNT(*)
    INTO v_count
    FROM taxi_trip_recycle_bin
    WHERE recycle_id = v_second_id;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20916,
            'The expired entry was unexpectedly removed.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Expired trip cannot be restored'
    );

    -- Purge only the temporary expired entry.
    prc_purge_taxi_trip_recycle(v_second_id);

    SELECT COUNT(*)
    INTO v_count
    FROM taxi_trip_recycle_bin
    WHERE recycle_id = v_second_id;

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20917,
            'The expired entry was not purged.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM audit_log
    WHERE action_type = 'TRIP_BIN_PURGED'
      AND record_id = TO_CHAR(v_trip_id)
      AND DBMS_LOB.SUBSTR(old_values, 200, 1) =
          'RECYCLE_ID=' || TO_CHAR(v_second_id);

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20918,
            'Purge audit entry was not found.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Expired entry purged and recorded in audit'
    );

    -- Undo the test changes.
    ROLLBACK TO taxi_recycle_test;

    SELECT COUNT(*)
    INTO v_count
    FROM taxi_trips
    WHERE trip_id = v_trip_id
      AND staging_id = v_staging_id;

    IF v_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20919,
            'Original trip was not retained after rollback.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM taxi_trip_recycle_bin
    WHERE recycle_id IN (v_first_id, v_second_id);

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20920,
            'Test recycle-bin rows remain after rollback.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM audit_log
    WHERE record_id = TO_CHAR(v_trip_id)
      AND action_type IN (
          'TRIP_RECYCLED',
          'TRIP_RESTORED',
          'TRIP_BIN_PURGED'
      )
      AND (
          DBMS_LOB.SUBSTR(new_values, 200, 1) IN (
              'RECYCLE_ID=' || TO_CHAR(v_first_id),
              'RECYCLE_ID=' || TO_CHAR(v_second_id)
          )
          OR
          DBMS_LOB.SUBSTR(old_values, 200, 1) IN (
              'RECYCLE_ID=' || TO_CHAR(v_first_id),
              'RECYCLE_ID=' || TO_CHAR(v_second_id)
          )
      );

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20924,
            'Test audit rows remain after rollback.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Test changes rolled back; original trip retained'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO taxi_recycle_test;
        RAISE;
END;
/