-- Website support procedures. Run as TAXI_PROJECT after the existing
-- security, report, forecast and alert packages have been installed.
CREATE OR REPLACE PACKAGE pkg_website_support AUTHID DEFINER AS
    PROCEDURE get_profile(p_results OUT SYS_REFCURSOR);
    PROCEDURE get_zone_demand(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR);
    PROCEDURE get_daily_zone_history(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR);
    PROCEDURE get_quality(p_results OUT SYS_REFCURSOR, p_reasons OUT SYS_REFCURSOR);
    PROCEDURE get_completed_runs(p_results OUT SYS_REFCURSOR);
    PROCEDURE get_users(p_results OUT SYS_REFCURSOR);
END pkg_website_support;
/
SHOW ERRORS PACKAGE pkg_website_support

CREATE OR REPLACE PACKAGE BODY pkg_website_support AS
    PROCEDURE require_website_role(p_role IN VARCHAR2) IS
        v_user_id user_accounts.user_id%TYPE;
    BEGIN
        BEGIN
            SELECT user_id INTO v_user_id FROM taxi_login_map
            WHERE oracle_user_id = TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));
        EXCEPTION WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20074, 'This Oracle login has no linked application account.');
        END;
        pkg_user_security.require_role(v_user_id, p_role);
    END;
    PROCEDURE check_period(p_start_day IN DATE, p_end_day IN DATE) IS
    BEGIN
        IF p_start_day IS NULL OR p_end_day IS NULL
           OR p_start_day <> TRUNC(p_start_day) OR p_end_day <> TRUNC(p_end_day)
           OR p_start_day >= p_end_day THEN
            RAISE_APPLICATION_ERROR(-20160, 'Enter valid start and end dates.');
        END IF;
    END;

    PROCEDURE get_profile(p_results OUT SYS_REFCURSOR) IS
        v_user_id user_accounts.user_id%TYPE;
    BEGIN
        BEGIN
            SELECT user_id INTO v_user_id FROM taxi_login_map
            WHERE oracle_user_id = TO_NUMBER(SYS_CONTEXT('USERENV','SESSION_USERID'));
        EXCEPTION WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20074, 'This Oracle login has no linked application account.');
        END;
        IF pkg_user_security.is_user_active(v_user_id) <> 1 THEN
            RAISE_APPLICATION_ERROR(-20031, 'Access denied: account is inactive.');
        END IF;
        OPEN p_results FOR
            SELECT u.user_id, u.username, u.full_name,
                pkg_user_security.has_active_role(u.user_id, 'ANALYST') AS "ANALYST",
                pkg_user_security.has_active_role(u.user_id, 'OPERATOR') AS "OPERATOR",
                pkg_user_security.has_active_role(u.user_id, 'ADMINISTRATOR') AS "ADMINISTRATOR"
            FROM user_accounts u WHERE u.user_id = v_user_id;
    END;

    PROCEDURE get_zone_demand(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR) IS
    BEGIN
        require_website_role('ANALYST');
        check_period(p_start_day, p_end_day);
        OPEN p_results FOR
            SELECT z.location_id, z.borough, z.zone_name, COUNT(t.trip_id) AS pickup_trips
            FROM taxi_zones z LEFT JOIN taxi_trips t
              ON t.pu_location_id = z.location_id
             AND t.pickup_datetime >= p_start_day AND t.pickup_datetime < p_end_day
            GROUP BY z.location_id, z.borough, z.zone_name
            ORDER BY pickup_trips DESC, z.location_id;
    END;

    PROCEDURE get_daily_zone_history(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR) IS
    BEGIN
        require_website_role('ANALYST');
        check_period(p_start_day, p_end_day);
        OPEN p_results FOR
            SELECT pu_location_id AS location_id, TRUNC(pickup_datetime) AS pickup_day, COUNT(*) AS pickup_trips
            FROM taxi_trips WHERE pickup_datetime >= p_start_day AND pickup_datetime < p_end_day
            GROUP BY pu_location_id, TRUNC(pickup_datetime)
            ORDER BY pickup_day, location_id;
    END;

    PROCEDURE get_quality(p_results OUT SYS_REFCURSOR, p_reasons OUT SYS_REFCURSOR) IS
    BEGIN
        require_website_role('OPERATOR');
        OPEN p_results FOR
            SELECT COUNT(*) AS total_rows,
              COUNT(CASE WHEN process_status = 'ACCEPTED' THEN 1 END) AS accepted,
              COUNT(CASE WHEN process_status = 'REJECTED' THEN 1 END) AS rejected,
              COUNT(CASE WHEN process_status = 'PENDING' THEN 1 END) AS pending
            FROM stg_taxi_trips;
        OPEN p_reasons FOR
            SELECT error_code, COUNT(*) AS occurrences FROM data_rejection_log
            GROUP BY error_code ORDER BY occurrences DESC, error_code;
    END;

    PROCEDURE get_completed_runs(p_results OUT SYS_REFCURSOR) IS
    BEGIN
        require_website_role('OPERATOR');
        OPEN p_results FOR SELECT run_id, model_name, test_start_date, test_end_date
        FROM prediction_runs WHERE run_status = 'COMPLETED' ORDER BY run_id DESC;
    END;

    PROCEDURE get_users(p_results OUT SYS_REFCURSOR) IS
    BEGIN
        require_website_role('ADMINISTRATOR');
        OPEN p_results FOR
            SELECT u.user_id, u.username, u.full_name, u.account_status,
              NVL(LISTAGG(CASE WHEN a.assignment_status='ACTIVE' AND r.is_active='Y' THEN r.role_name END, ', ')
                  WITHIN GROUP (ORDER BY r.role_name), '(none)') AS active_roles
            FROM user_accounts u LEFT JOIN user_role_assignments a ON a.user_id = u.user_id
            LEFT JOIN roles r ON r.role_id = a.role_id
            GROUP BY u.user_id, u.username, u.full_name, u.account_status ORDER BY u.user_id;
    END;
END pkg_website_support;
/
SHOW ERRORS PACKAGE BODY pkg_website_support
