-- ============================================================
-- SCRIPT: 135_create_trip_recycle_package.sql
-- PURPOSE: Protected Operator actions for the recycle bin.
-- The caller controls COMMIT or ROLLBACK.
-- ============================================================

CREATE OR REPLACE PACKAGE pkg_taxi_trip_recycle
AUTHID DEFINER
AS
    FUNCTION require_operator RETURN NUMBER;

    PROCEDURE delete_trip (
        p_trip_id IN NUMBER
    );

    PROCEDURE restore_trip (
        p_recycle_id IN NUMBER
    );

    PROCEDURE get_recent (
        p_results OUT SYS_REFCURSOR
    );
END pkg_taxi_trip_recycle;
/

SHOW ERRORS PACKAGE pkg_taxi_trip_recycle


CREATE OR REPLACE PACKAGE BODY pkg_taxi_trip_recycle AS

    FUNCTION require_operator
    RETURN NUMBER
    IS
        v_user_id user_accounts.user_id%TYPE;
    BEGIN
        BEGIN
            SELECT user_id
            INTO v_user_id
            FROM taxi_login_map
            WHERE oracle_user_id =
                TO_NUMBER(
                    SYS_CONTEXT('USERENV', 'SESSION_USERID')
                );

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20074,
                    'Oracle login is not mapped to an application account.'
                );
        END;

        pkg_user_security.require_role(v_user_id, 'OPERATOR');

        RETURN v_user_id;
    END require_operator;


    PROCEDURE delete_trip (
        p_trip_id IN NUMBER
    )
    IS
        v_actor NUMBER;
    BEGIN
        v_actor := require_operator();

        IF p_trip_id IS NULL
           OR p_trip_id <= 0
           OR p_trip_id <> TRUNC(p_trip_id) THEN

            RAISE_APPLICATION_ERROR(
                -20210,
                'Enter a valid trip ID.'
            );
        END IF;

        DELETE FROM taxi_trips
        WHERE trip_id = p_trip_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20211,
                'The active trip was not found.'
            );
        END IF;
    END delete_trip;


    PROCEDURE restore_trip (
        p_recycle_id IN NUMBER
    )
    IS
        v_actor NUMBER;
        v_row   taxi_trip_recycle_bin%ROWTYPE;
    BEGIN
        v_actor := require_operator();

        SAVEPOINT taxi_restore_entry;

        BEGIN
            BEGIN
                SELECT *
                INTO v_row
                FROM taxi_trip_recycle_bin
                WHERE recycle_id = p_recycle_id
                FOR UPDATE;

            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    RAISE_APPLICATION_ERROR(
                        -20212,
                        'The recycle-bin record was not found.'
                    );
            END;

            IF v_row.expires_at <= SYSTIMESTAMP THEN
                RAISE_APPLICATION_ERROR(
                    -20213,
                    'The 30-day restore period has expired.'
                );
            END IF;

            BEGIN
                INSERT INTO taxi_trips (
                    trip_id,
                    staging_id,
                    vendor_id,
                    pickup_datetime,
                    dropoff_datetime,
                    passenger_count,
                    trip_distance,
                    ratecode_id,
                    store_and_fwd_flag,
                    pu_location_id,
                    do_location_id,
                    payment_type_id,
                    fare_amount,
                    extra,
                    mta_tax,
                    tip_amount,
                    tolls_amount,
                    improvement_surcharge,
                    total_amount,
                    congestion_surcharge,
                    airport_fee,
                    cbd_congestion_fee,
                    trip_duration_minutes
                )
                VALUES (
                    v_row.trip_id,
                    v_row.staging_id,
                    v_row.vendor_id,
                    v_row.pickup_datetime,
                    v_row.dropoff_datetime,
                    v_row.passenger_count,
                    v_row.trip_distance,
                    v_row.ratecode_id,
                    v_row.store_and_fwd_flag,
                    v_row.pu_location_id,
                    v_row.do_location_id,
                    v_row.payment_type_id,
                    v_row.fare_amount,
                    v_row.extra,
                    v_row.mta_tax,
                    v_row.tip_amount,
                    v_row.tolls_amount,
                    v_row.improvement_surcharge,
                    v_row.total_amount,
                    v_row.congestion_surcharge,
                    v_row.airport_fee,
                    v_row.cbd_congestion_fee,
                    v_row.trip_duration_minutes
                );

            EXCEPTION
                WHEN DUP_VAL_ON_INDEX THEN
                    RAISE_APPLICATION_ERROR(
                        -20214,
                        'The trip ID or its staging ID is already in use.'
                    );
            END;

            DELETE FROM taxi_trip_recycle_bin
            WHERE recycle_id = p_recycle_id;

            INSERT INTO audit_log (
                audit_id,
                user_id,
                db_username,
                action_type,
                table_name,
                record_id,
                old_values,
                new_values
            )
            VALUES (
                seq_audit_log.NEXTVAL,
                v_actor,
                SYS_CONTEXT('USERENV', 'SESSION_USER'),
                'TRIP_RESTORED',
                'TAXI_TRIPS',
                TO_CHAR(v_row.trip_id),
                TO_CLOB('RECYCLE_ID=' || TO_CHAR(p_recycle_id)),
                TO_CLOB('STAGING_ID=' || TO_CHAR(v_row.staging_id))
            );

        EXCEPTION
            WHEN OTHERS THEN
                ROLLBACK TO taxi_restore_entry;
                RAISE;
        END;
    END restore_trip;


    PROCEDURE get_recent (
        p_results OUT SYS_REFCURSOR
    )
    IS
        v_actor NUMBER;
    BEGIN
        v_actor := require_operator();

        OPEN p_results FOR
            SELECT
                recycle_id,
                trip_id,
                staging_id,
                pickup_datetime,
                trip_distance,
                fare_amount,
                deleted_at,
                expires_at,
                deleted_by_user_id,
                deleted_by_db_user,
                CASE
                    WHEN expires_at > SYSTIMESTAMP
                    THEN 'RESTORABLE'
                    ELSE 'EXPIRED'
                END AS restore_status
            FROM taxi_trip_recycle_bin
            ORDER BY deleted_at DESC, recycle_id DESC;
    END get_recent;

END pkg_taxi_trip_recycle;
/

SHOW ERRORS PACKAGE BODY pkg_taxi_trip_recycle