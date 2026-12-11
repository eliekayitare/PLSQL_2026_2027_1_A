SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

CREATE OR REPLACE PACKAGE pkg_stayguard_core AS
    e_unauthorized_role     EXCEPTION;
    e_listing_not_found     EXCEPTION;
    e_invalid_threshold     EXCEPTION;
    e_inactive_user         EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_unauthorized_role, -20001);
    PRAGMA EXCEPTION_INIT(e_listing_not_found, -20002);
    PRAGMA EXCEPTION_INIT(e_invalid_threshold, -20003);
    PRAGMA EXCEPTION_INIT(e_inactive_user, -20004);

    g_current_user VARCHAR2(100) := 'admin_kelly';
    PROCEDURE set_active_user(p_username IN VARCHAR2);

    FUNCTION fn_role_rank(p_role IN VARCHAR2) RETURN NUMBER DETERMINISTIC;
    FUNCTION fn_is_user_active(p_username IN VARCHAR2) RETURN CHAR;
    FUNCTION fn_check_access(p_username IN VARCHAR2, p_required_role IN VARCHAR2) RETURN CHAR;
    PROCEDURE pr_assert_access(p_username IN VARCHAR2, p_required_role IN VARCHAR2);
    FUNCTION fn_calculate_risk_score(p_listing_id IN NUMBER) RETURN NUMBER;
    FUNCTION fn_ward_compliance_rate(p_neighbourhood_id IN NUMBER) RETURN NUMBER;

    PROCEDURE pr_run_compliance_scan;
    PROCEDURE pr_resolve_violation(p_violation_id IN NUMBER, p_resolution_note IN VARCHAR2);
    PROCEDURE pr_update_rule_cap(p_rule_code IN VARCHAR2, p_new_max_listings IN NUMBER);
    PROCEDURE pr_set_user_status(p_target_username IN VARCHAR2, p_is_active IN CHAR);
END pkg_stayguard_core;
/

CREATE OR REPLACE PACKAGE BODY pkg_stayguard_core AS

    PROCEDURE set_active_user(p_username IN VARCHAR2) IS
        v_cnt NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_cnt
        FROM app_users
        WHERE LOWER(username) = LOWER(TRIM(p_username));

        IF v_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20001, 'Unknown StayGuard user: ' || p_username);
        END IF;
        g_current_user := LOWER(TRIM(p_username));
    END set_active_user;

    FUNCTION fn_role_rank(p_role IN VARCHAR2) RETURN NUMBER DETERMINISTIC IS
    BEGIN
        RETURN CASE UPPER(TRIM(p_role))
            WHEN 'CITIZEN' THEN 1
            WHEN 'ANALYST' THEN 2
            WHEN 'OFFICER' THEN 3
            WHEN 'ADMIN'   THEN 4
            ELSE 0
        END;
    END fn_role_rank;

    FUNCTION fn_is_user_active(p_username IN VARCHAR2) RETURN CHAR IS
        v_active app_users.is_active%TYPE;
    BEGIN
        SELECT is_active INTO v_active
        FROM app_users
        WHERE LOWER(username) = LOWER(TRIM(p_username));

        RETURN CASE WHEN UPPER(TRIM(v_active)) = 'Y' THEN 'Y' ELSE 'N' END;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'N';
    END fn_is_user_active;

    FUNCTION fn_check_access(p_username IN VARCHAR2, p_required_role IN VARCHAR2) RETURN CHAR IS
        v_user_role VARCHAR2(30);
        v_is_active VARCHAR2(1);
    BEGIN
        SELECT role_name, UPPER(TRIM(is_active))
        INTO v_user_role, v_is_active
        FROM app_users
        WHERE LOWER(username) = LOWER(TRIM(p_username));

        IF v_is_active <> 'Y' THEN
            RETURN 'N';
        END IF;

        IF fn_role_rank(v_user_role) >= fn_role_rank(p_required_role) THEN
            RETURN 'Y';
        ELSE
            RETURN 'N';
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'N';
    END fn_check_access;

    PROCEDURE pr_assert_access(p_username IN VARCHAR2, p_required_role IN VARCHAR2) IS
        v_user_role VARCHAR2(30);
        v_is_active VARCHAR2(1);
    BEGIN
        SELECT role_name, UPPER(TRIM(is_active))
        INTO v_user_role, v_is_active
        FROM app_users
        WHERE LOWER(username) = LOWER(TRIM(p_username));

        IF v_is_active <> 'Y' THEN
            RAISE_APPLICATION_ERROR(-20004, 'Account Inactive: User [' || p_username || '] is deactivated and cannot perform actions.');
        END IF;

        IF fn_role_rank(v_user_role) < fn_role_rank(p_required_role) THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access Denied: [' || p_username || '] with role ' || v_user_role || ' requires ' || p_required_role || ' or higher.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access Denied: Unknown user [' || p_username || '].');
    END pr_assert_access;

    FUNCTION fn_calculate_risk_score(p_listing_id IN NUMBER) RETURN NUMBER IS
        v_status        listings.compliance_status%TYPE;
        v_price         listings.base_nightly_price_zar%TYPE;
        v_host_listings dim_hosts.total_listings_count%TYPE;
        v_risk_reviews  NUMBER := 0;
        v_score         NUMBER := 0;
    BEGIN
        pr_assert_access(g_current_user, 'CITIZEN');

        SELECT l.compliance_status, l.base_nightly_price_zar, h.total_listings_count
        INTO v_status, v_price, v_host_listings
        FROM listings l
        JOIN dim_hosts h ON l.host_id = h.host_id
        WHERE l.listing_id = p_listing_id;

        SELECT COUNT(*) INTO v_risk_reviews
        FROM listing_reviews
        WHERE listing_id = p_listing_id
          AND sentiment_flag = 'RISK_FLAG';

        IF v_status = 'UNLICENSED' THEN v_score := v_score + 40; END IF;
        IF v_host_listings > 5 THEN v_score := v_score + LEAST((v_host_listings - 5) * 4, 35); END IF;
        IF v_price > 15000 THEN v_score := v_score + 10; END IF;
        v_score := v_score + LEAST(v_risk_reviews * 10, 15);

        RETURN LEAST(v_score, 100);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20002, 'Listing ID not found: ' || p_listing_id);
    END fn_calculate_risk_score;

    FUNCTION fn_ward_compliance_rate(p_neighbourhood_id IN NUMBER) RETURN NUMBER IS
        v_total     NUMBER;
        v_compliant NUMBER;
    BEGIN
        pr_assert_access(g_current_user, 'CITIZEN');

        SELECT COUNT(*),
               SUM(CASE WHEN compliance_status = 'COMPLIANT' THEN 1 ELSE 0 END)
        INTO v_total, v_compliant
        FROM listings
        WHERE neighbourhood_id = p_neighbourhood_id;

        IF NVL(v_total, 0) = 0 THEN
            RETURN 0;
        END IF;
        RETURN ROUND((v_compliant / v_total) * 100, 2);
    END fn_ward_compliance_rate;

    PROCEDURE pr_run_compliance_scan IS
        CURSOR c_scan IS
            SELECT l.listing_id,
                   l.host_id,
                   l.compliance_status,
                   l.base_nightly_price_zar,
                   h.total_listings_count,
                   (SELECT COUNT(*) FROM listing_reviews r
                    WHERE r.listing_id = l.listing_id AND r.sentiment_flag = 'RISK_FLAG') AS risk_rev_cnt
            FROM listings l
            JOIN dim_hosts h ON l.host_id = h.host_id;

        TYPE t_scan_tab IS TABLE OF c_scan%ROWTYPE;
        v_batch t_scan_tab;

        TYPE t_viol_tab IS TABLE OF compliance_violations%ROWTYPE INDEX BY PLS_INTEGER;
        v_viols t_viol_tab;
        v_idx   PLS_INTEGER;
        v_cap   NUMBER := 5;
        v_total_inserted NUMBER := 0;
    BEGIN
        pr_assert_access(g_current_user, 'OFFICER');

        SELECT max_host_listings INTO v_cap
        FROM compliance_rules
        WHERE rule_code = 'R02_PORTFOLIO_CAP';

        DELETE FROM compliance_violations;

        OPEN c_scan;
        LOOP
            FETCH c_scan BULK COLLECT INTO v_batch LIMIT 5000;
            EXIT WHEN v_batch.COUNT = 0;

            v_viols.DELETE;
            v_idx := 0;

            FOR i IN 1 .. v_batch.COUNT LOOP
                IF v_batch(i).compliance_status = 'UNLICENSED' THEN
                    v_idx := v_idx + 1;
                    v_viols(v_idx).listing_id := v_batch(i).listing_id;
                    v_viols(v_idx).host_id := v_batch(i).host_id;
                    v_viols(v_idx).rule_code := 'R01_UNLICENSED';
                    v_viols(v_idx).severity := 'MEDIUM';
                    v_viols(v_idx).violation_details := 'Missing valid municipal short-term rental license';
                    v_viols(v_idx).resolved_flag := 'N';
                END IF;

                IF v_batch(i).total_listings_count > v_cap THEN
                    v_idx := v_idx + 1;
                    v_viols(v_idx).listing_id := v_batch(i).listing_id;
                    v_viols(v_idx).host_id := v_batch(i).host_id;
                    v_viols(v_idx).rule_code := 'R02_PORTFOLIO_CAP';
                    v_viols(v_idx).severity := CASE WHEN v_batch(i).total_listings_count >= 15 THEN 'CRITICAL' ELSE 'HIGH' END;
                    v_viols(v_idx).violation_details := 'Host operates ' || v_batch(i).total_listings_count || ' listings (cap=' || v_cap || ')';
                    v_viols(v_idx).resolved_flag := 'N';
                END IF;

                IF v_batch(i).risk_rev_cnt >= 2 THEN
                    v_idx := v_idx + 1;
                    v_viols(v_idx).listing_id := v_batch(i).listing_id;
                    v_viols(v_idx).host_id := v_batch(i).host_id;
                    v_viols(v_idx).rule_code := 'R04_SAFETY_RISK';
                    v_viols(v_idx).severity := 'HIGH';
                    v_viols(v_idx).violation_details := v_batch(i).risk_rev_cnt || ' guest reviews flagged safety/noise/scam risks';
                    v_viols(v_idx).resolved_flag := 'N';
                END IF;
            END LOOP;

            IF v_viols.COUNT > 0 THEN
                FORALL idx IN 1 .. v_viols.COUNT
                    INSERT INTO compliance_violations (listing_id, host_id, rule_code, severity, violation_details, resolved_flag)
                    VALUES (v_viols(idx).listing_id, v_viols(idx).host_id, v_viols(idx).rule_code,
                            v_viols(idx).severity, v_viols(idx).violation_details, v_viols(idx).resolved_flag);
                v_total_inserted := v_total_inserted + v_viols.COUNT;
            END IF;

            COMMIT;
        END LOOP;
        CLOSE c_scan;

        DBMS_OUTPUT.PUT_LINE('Compliance Scan Complete by ' || g_current_user || ': ' || v_total_inserted || ' violations logged.');
    END pr_run_compliance_scan;

    PROCEDURE pr_resolve_violation(p_violation_id IN NUMBER, p_resolution_note IN VARCHAR2) IS
        v_listing_id NUMBER;
    BEGIN
        pr_assert_access(g_current_user, 'OFFICER');

        UPDATE compliance_violations
        SET resolved_flag = 'Y',
            violation_details = SUBSTR(violation_details || ' | RESOLVED BY ' || g_current_user || ': ' || p_resolution_note, 1, 1000)
        WHERE violation_id = p_violation_id
        RETURNING listing_id INTO v_listing_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20002, 'Violation ID not found: ' || p_violation_id);
        END IF;

        UPDATE listings
        SET compliance_status = 'COMPLIANT'
        WHERE listing_id = v_listing_id;

        COMMIT;
    END pr_resolve_violation;

    PROCEDURE pr_update_rule_cap(p_rule_code IN VARCHAR2, p_new_max_listings IN NUMBER) IS
    BEGIN
        pr_assert_access(g_current_user, 'ADMIN');

        IF p_new_max_listings IS NULL OR p_new_max_listings < 1 OR p_new_max_listings > 50 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Invalid threshold: max_host_listings must be between 1 and 50.');
        END IF;

        UPDATE compliance_rules
        SET max_host_listings = p_new_max_listings,
            effective_date = SYSDATE
        WHERE rule_code = UPPER(TRIM(p_rule_code));

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20002, 'Rule code not found: ' || p_rule_code);
        END IF;

        COMMIT;
    END pr_update_rule_cap;

    PROCEDURE pr_set_user_status(p_target_username IN VARCHAR2, p_is_active IN CHAR) IS
        v_flag CHAR(1) := UPPER(TRIM(p_is_active));
    BEGIN
        pr_assert_access(g_current_user, 'ADMIN');

        IF v_flag NOT IN ('Y', 'N') THEN
            RAISE_APPLICATION_ERROR(-20003, 'Invalid status flag: use Y or N.');
        END IF;

        UPDATE app_users
        SET is_active = v_flag
        WHERE LOWER(username) = LOWER(TRIM(p_target_username));

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20002, 'Target user not found: ' || p_target_username);
        END IF;

        COMMIT;
    END pr_set_user_status;

END pkg_stayguard_core;
/

SHOW ERRORS PACKAGE pkg_stayguard_core;
SHOW ERRORS PACKAGE BODY pkg_stayguard_core;
EXIT;
