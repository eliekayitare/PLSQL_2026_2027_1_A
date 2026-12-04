SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

CREATE OR REPLACE PACKAGE pkg_stayguard_etl AS
    c_batch_limit CONSTANT PLS_INTEGER := 5000;

    PROCEDURE run_full_etl;
    PROCEDURE load_hosts_and_listings;
    PROCEDURE load_calendar;
    PROCEDURE load_reviews;
    PROCEDURE print_etl_audit_report;
END pkg_stayguard_etl;
/

CREATE OR REPLACE PACKAGE BODY pkg_stayguard_etl AS

    PROCEDURE log_rejection(
        p_source_table   IN VARCHAR2,
        p_record_key     IN VARCHAR2,
        p_reject_reason  IN VARCHAR2,
        p_raw_payload    IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO etl_rejected_rows (source_table, raw_record_key, reject_reason, raw_payload)
        VALUES (p_source_table, SUBSTR(p_record_key, 1, 200), SUBSTR(p_reject_reason, 1, 500), SUBSTR(p_raw_payload, 1, 2000));
    END log_rejection;

    PROCEDURE load_hosts_and_listings IS
        CURSOR c_stg IS
            SELECT
                id,
                host_id,
                TRIM(host_name) AS host_name,
                host_since,
                TRIM(host_location) AS host_location,
                TRIM(host_response_time) AS host_response_time,
                host_response_rate,
                host_acceptance_rate,
                host_is_superhost,
                host_identity_verified,
                NVL(calculated_host_listings_count, NVL(host_listings_count, 1)) AS total_listings,
                TRIM(NVL(neighbourhood_cleansed, neighbourhood)) AS nbhd_name,
                TRIM(name) AS listing_name,
                TRIM(property_type) AS property_type,
                TRIM(room_type) AS room_type,
                accommodates,
                bedrooms,
                beds,
                bathrooms,
                price,
                minimum_nights,
                maximum_nights,
                latitude,
                longitude,
                instant_bookable,
                TRIM(license) AS license_num,
                review_scores_rating,
                NVL(number_of_reviews, 0) AS num_reviews
            FROM stg_listings;

        TYPE t_stg_tab IS TABLE OF c_stg%ROWTYPE;
        v_batch t_stg_tab;

        TYPE t_host_tab IS TABLE OF dim_hosts%ROWTYPE INDEX BY PLS_INTEGER;
        v_hosts t_host_tab;
        v_h_idx PLS_INTEGER := 0;

        TYPE t_list_tab IS TABLE OF listings%ROWTYPE INDEX BY PLS_INTEGER;
        v_listings t_list_tab;
        v_l_idx PLS_INTEGER := 0;

        v_clean_price   NUMBER;
        v_resp_rate     NUMBER;
        v_acc_rate      NUMBER;
        v_host_since    DATE;
        v_nbhd_id       NUMBER;
        v_status        VARCHAR2(30);
        v_tier          VARCHAR2(30);
        v_reason        VARCHAR2(500);
    BEGIN
        DELETE FROM etl_rejected_rows WHERE source_table = 'STG_LISTINGS';

        OPEN c_stg;
        LOOP
            FETCH c_stg BULK COLLECT INTO v_batch LIMIT c_batch_limit;
            EXIT WHEN v_batch.COUNT = 0;

            v_hosts.DELETE;
            v_listings.DELETE;
            v_h_idx := 0;
            v_l_idx := 0;

            FOR i IN 1 .. v_batch.COUNT LOOP
                v_reason := NULL;

                BEGIN
                    v_clean_price := TO_NUMBER(REGEXP_REPLACE(v_batch(i).price, '[^0-9.]', ''));
                EXCEPTION
                    WHEN OTHERS THEN v_clean_price := NULL;
                END;

                IF v_batch(i).id IS NULL OR v_batch(i).host_id IS NULL THEN
                    v_reason := 'MISSING_PRIMARY_OR_HOST_ID';
                ELSIF v_batch(i).listing_name IS NULL THEN
                    v_reason := 'MISSING_LISTING_NAME';
                ELSIF v_clean_price IS NULL OR v_clean_price <= 0 THEN
                    v_reason := 'MISSING_OR_NON_POSITIVE_PRICE: raw=' || NVL(v_batch(i).price, 'NULL');
                ELSIF v_clean_price > 250000 THEN
                    v_reason := 'EXTREME_PRICE_OUTLIER_ZAR: ' || v_clean_price;
                ELSIF v_batch(i).latitude IS NULL OR v_batch(i).longitude IS NULL
                   OR v_batch(i).latitude NOT BETWEEN -34.5 AND -33.4
                   OR v_batch(i).longitude NOT BETWEEN 18.2 AND 19.1 THEN
                    v_reason := 'INVALID_CAPE_TOWN_COORDINATES: (' || v_batch(i).latitude || ', ' || v_batch(i).longitude || ')';
                ELSIF NVL(v_batch(i).accommodates, 0) <= 0 THEN
                    v_reason := 'INVALID_ACCOMMODATES_COUNT';
                END IF;

                IF v_reason IS NOT NULL THEN
                    log_rejection(
                        'STG_LISTINGS',
                        TO_CHAR(v_batch(i).id),
                        v_reason,
                        'host=' || v_batch(i).host_id || '|nbhd=' || v_batch(i).nbhd_name || '|price=' || v_batch(i).price
                    );
                ELSE
                    BEGIN
                        SELECT neighbourhood_id INTO v_nbhd_id
                        FROM dim_neighbourhoods
                        WHERE UPPER(neighbourhood_name) = UPPER(NVL(v_batch(i).nbhd_name, 'Unknown Ward'))
                        FETCH FIRST 1 ROWS ONLY;
                    EXCEPTION
                        WHEN NO_DATA_FOUND THEN
                            INSERT INTO dim_neighbourhoods (neighbourhood_name, neighbourhood_group, zoning_tier)
                            VALUES (NVL(v_batch(i).nbhd_name, 'Unknown Ward'), 'City of Cape Town', 'STANDARD')
                            RETURNING neighbourhood_id INTO v_nbhd_id;
                    END;

                    BEGIN
                        v_resp_rate := TO_NUMBER(REGEXP_REPLACE(v_batch(i).host_response_rate, '[^0-9.]', ''));
                    EXCEPTION WHEN OTHERS THEN v_resp_rate := NULL;
                    END;

                    BEGIN
                        v_acc_rate := TO_NUMBER(REGEXP_REPLACE(v_batch(i).host_acceptance_rate, '[^0-9.]', ''));
                    EXCEPTION WHEN OTHERS THEN v_acc_rate := NULL;
                    END;

                    BEGIN
                        v_host_since := TO_DATE(SUBSTR(v_batch(i).host_since, 1, 10), 'YYYY-MM-DD');
                    EXCEPTION WHEN OTHERS THEN v_host_since := NULL;
                    END;

                    v_tier := CASE
                        WHEN v_batch(i).total_listings >= 10 THEN 'COMMERCIAL_OPERATOR'
                        WHEN v_batch(i).total_listings >= 3  THEN 'MULTI_LISTING_HOST'
                        ELSE 'INDIVIDUAL'
                    END;

                    v_h_idx := v_h_idx + 1;
                    v_hosts(v_h_idx).host_id := v_batch(i).host_id;
                    v_hosts(v_h_idx).host_name := NVL(v_batch(i).host_name, 'Unknown Host');
                    v_hosts(v_h_idx).host_since := v_host_since;
                    v_hosts(v_h_idx).host_location := v_batch(i).host_location;
                    v_hosts(v_h_idx).host_response_time := v_batch(i).host_response_time;
                    v_hosts(v_h_idx).host_response_rate := LEAST(v_resp_rate, 100);
                    v_hosts(v_h_idx).host_acceptance_rate := LEAST(v_acc_rate, 100);
                    v_hosts(v_h_idx).is_superhost := CASE WHEN LOWER(v_batch(i).host_is_superhost) = 't' THEN 'Y' ELSE 'N' END;
                    v_hosts(v_h_idx).identity_verified := CASE WHEN LOWER(v_batch(i).host_identity_verified) = 't' THEN 'Y' ELSE 'N' END;
                    v_hosts(v_h_idx).total_listings_count := v_batch(i).total_listings;
                    v_hosts(v_h_idx).portfolio_tier := v_tier;

                    IF v_batch(i).total_listings > 5 THEN
                        v_status := 'OVER_CAP';
                    ELSIF v_batch(i).license_num IS NULL OR UPPER(v_batch(i).license_num) IN ('N/A', 'NONE', 'EXEMPT') THEN
                        v_status := 'UNLICENSED';
                    ELSE
                        v_status := 'COMPLIANT';
                    END IF;

                    v_l_idx := v_l_idx + 1;
                    v_listings(v_l_idx).listing_id := v_batch(i).id;
                    v_listings(v_l_idx).host_id := v_batch(i).host_id;
                    v_listings(v_l_idx).neighbourhood_id := v_nbhd_id;
                    v_listings(v_l_idx).listing_name := v_batch(i).listing_name;
                    v_listings(v_l_idx).property_type := v_batch(i).property_type;
                    v_listings(v_l_idx).room_type := NVL(v_batch(i).room_type, 'Entire home/apt');
                    v_listings(v_l_idx).accommodates := v_batch(i).accommodates;
                    v_listings(v_l_idx).bedrooms := v_batch(i).bedrooms;
                    v_listings(v_l_idx).beds := v_batch(i).beds;
                    v_listings(v_l_idx).bathrooms := v_batch(i).bathrooms;
                    v_listings(v_l_idx).base_nightly_price_zar := v_clean_price;
                    v_listings(v_l_idx).minimum_nights := GREATEST(NVL(v_batch(i).minimum_nights, 1), 1);
                    v_listings(v_l_idx).maximum_nights := v_batch(i).maximum_nights;
                    v_listings(v_l_idx).latitude := v_batch(i).latitude;
                    v_listings(v_l_idx).longitude := v_batch(i).longitude;
                    v_listings(v_l_idx).instant_bookable := CASE WHEN LOWER(v_batch(i).instant_bookable) = 't' THEN 'Y' ELSE 'N' END;
                    v_listings(v_l_idx).license_number := v_batch(i).license_num;
                    v_listings(v_l_idx).compliance_status := v_status;
                    v_listings(v_l_idx).review_scores_rating := v_batch(i).review_scores_rating;
                    v_listings(v_l_idx).number_of_reviews := v_batch(i).num_reviews;
                    v_listings(v_l_idx).created_at := SYSTIMESTAMP;
                END IF;
            END LOOP;

            IF v_hosts.COUNT > 0 THEN
                FORALL idx IN 1 .. v_hosts.COUNT SAVE EXCEPTIONS
                    MERGE INTO dim_hosts d
                    USING (SELECT v_hosts(idx).host_id AS host_id FROM dual) s
                    ON (d.host_id = s.host_id)
                    WHEN NOT MATCHED THEN
                        INSERT (host_id, host_name, host_since, host_location, host_response_time,
                                host_response_rate, host_acceptance_rate, is_superhost,
                                identity_verified, total_listings_count, portfolio_tier)
                        VALUES (v_hosts(idx).host_id, v_hosts(idx).host_name, v_hosts(idx).host_since,
                                v_hosts(idx).host_location, v_hosts(idx).host_response_time,
                                v_hosts(idx).host_response_rate, v_hosts(idx).host_acceptance_rate,
                                v_hosts(idx).is_superhost, v_hosts(idx).identity_verified,
                                v_hosts(idx).total_listings_count, v_hosts(idx).portfolio_tier);
            END IF;

            IF v_listings.COUNT > 0 THEN
                BEGIN
                    FORALL idx IN 1 .. v_listings.COUNT SAVE EXCEPTIONS
                        INSERT INTO listings VALUES v_listings(idx);
                EXCEPTION
                    WHEN OTHERS THEN
                        FOR e IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                            log_rejection(
                                'STG_LISTINGS',
                                TO_CHAR(v_listings(SQL%BULK_EXCEPTIONS(e).ERROR_INDEX).listing_id),
                                'BULK_INSERT_CONSTRAINT_ERROR: ORA-' || SQL%BULK_EXCEPTIONS(e).ERROR_CODE,
                                v_listings(SQL%BULK_EXCEPTIONS(e).ERROR_INDEX).listing_name
                            );
                        END LOOP;
                END;
            END IF;

            COMMIT;
        END LOOP;
        CLOSE c_stg;
    END load_hosts_and_listings;

    PROCEDURE load_calendar IS
        CURSOR c_cal IS
            SELECT listing_id, cal_date, available, minimum_nights, maximum_nights
            FROM stg_calendar;

        TYPE t_cal_stg IS TABLE OF c_cal%ROWTYPE;
        v_batch t_cal_stg;

        TYPE t_cal_out IS TABLE OF listing_calendar%ROWTYPE INDEX BY PLS_INTEGER;
        v_out t_cal_out;
        v_idx PLS_INTEGER;
        v_dt  DATE;
        v_exists NUMBER;
    BEGIN
        DELETE FROM etl_rejected_rows WHERE source_table = 'STG_CALENDAR';

        OPEN c_cal;
        LOOP
            FETCH c_cal BULK COLLECT INTO v_batch LIMIT c_batch_limit;
            EXIT WHEN v_batch.COUNT = 0;

            v_out.DELETE;
            v_idx := 0;

            FOR i IN 1 .. v_batch.COUNT LOOP
                BEGIN
                    v_dt := TO_DATE(SUBSTR(v_batch(i).cal_date, 1, 10), 'YYYY-MM-DD');
                EXCEPTION
                    WHEN OTHERS THEN v_dt := NULL;
                END;

                SELECT COUNT(*) INTO v_exists FROM listings WHERE listing_id = v_batch(i).listing_id;

                IF v_dt IS NULL THEN
                    log_rejection('STG_CALENDAR', v_batch(i).listing_id || '|' || v_batch(i).cal_date,
                                  'INVALID_CALENDAR_DATE', v_batch(i).cal_date);
                ELSIF v_exists = 0 THEN
                    log_rejection('STG_CALENDAR', v_batch(i).listing_id || '|' || v_batch(i).cal_date,
                                  'ORPHAN_OR_REJECTED_PARENT_LISTING', 'listing_id=' || v_batch(i).listing_id);
                ELSE
                    v_idx := v_idx + 1;
                    v_out(v_idx).listing_id := v_batch(i).listing_id;
                    v_out(v_idx).stay_date := v_dt;
                    v_out(v_idx).is_available := CASE WHEN LOWER(v_batch(i).available) = 't' THEN 'Y' ELSE 'N' END;
                    v_out(v_idx).nightly_price_zar := NULL;
                    v_out(v_idx).adjusted_price_zar := NULL;
                    v_out(v_idx).minimum_nights := GREATEST(NVL(v_batch(i).minimum_nights, 1), 1);
                END IF;
            END LOOP;

            IF v_out.COUNT > 0 THEN
                BEGIN
                    FORALL idx IN 1 .. v_out.COUNT SAVE EXCEPTIONS
                        INSERT INTO listing_calendar (listing_id, stay_date, is_available, nightly_price_zar, adjusted_price_zar, minimum_nights)
                        VALUES (v_out(idx).listing_id, v_out(idx).stay_date, v_out(idx).is_available,
                                v_out(idx).nightly_price_zar, v_out(idx).adjusted_price_zar, v_out(idx).minimum_nights);
                EXCEPTION
                    WHEN OTHERS THEN
                        FOR e IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                            log_rejection(
                                'STG_CALENDAR',
                                v_out(SQL%BULK_EXCEPTIONS(e).ERROR_INDEX).listing_id || '|' || TO_CHAR(v_out(SQL%BULK_EXCEPTIONS(e).ERROR_INDEX).stay_date, 'YYYY-MM-DD'),
                                'DUPLICATE_OR_CONSTRAINT_CALENDAR_ROW: ORA-' || SQL%BULK_EXCEPTIONS(e).ERROR_CODE,
                                NULL
                            );
                        END LOOP;
                END;
            END IF;

            COMMIT;
        END LOOP;
        CLOSE c_cal;
    END load_calendar;

    PROCEDURE load_reviews IS
        CURSOR c_rev IS
            SELECT id, listing_id, review_date, reviewer_id, TRIM(reviewer_name) AS reviewer_name, comments
            FROM stg_reviews;

        TYPE t_rev_stg IS TABLE OF c_rev%ROWTYPE;
        v_batch t_rev_stg;

        TYPE t_rev_out IS TABLE OF listing_reviews%ROWTYPE INDEX BY PLS_INTEGER;
        v_out t_rev_out;
        v_idx PLS_INTEGER;
        v_dt  DATE;
        v_exists NUMBER;
    BEGIN
        DELETE FROM etl_rejected_rows WHERE source_table = 'STG_REVIEWS';

        OPEN c_rev;
        LOOP
            FETCH c_rev BULK COLLECT INTO v_batch LIMIT c_batch_limit;
            EXIT WHEN v_batch.COUNT = 0;

            v_out.DELETE;
            v_idx := 0;

            FOR i IN 1 .. v_batch.COUNT LOOP
                BEGIN
                    v_dt := TO_DATE(SUBSTR(v_batch(i).review_date, 1, 10), 'YYYY-MM-DD');
                EXCEPTION
                    WHEN OTHERS THEN v_dt := NULL;
                END;

                SELECT COUNT(*) INTO v_exists FROM listings WHERE listing_id = v_batch(i).listing_id;

                IF v_batch(i).id IS NULL OR v_batch(i).reviewer_id IS NULL THEN
                    log_rejection('STG_REVIEWS', TO_CHAR(v_batch(i).id), 'MISSING_REVIEW_OR_REVIEWER_ID', NULL);
                ELSIF v_dt IS NULL THEN
                    log_rejection('STG_REVIEWS', TO_CHAR(v_batch(i).id), 'INVALID_REVIEW_DATE: ' || v_batch(i).review_date, NULL);
                ELSIF v_exists = 0 THEN
                    log_rejection('STG_REVIEWS', TO_CHAR(v_batch(i).id), 'ORPHAN_OR_REJECTED_PARENT_LISTING: ' || v_batch(i).listing_id, NULL);
                ELSE
                    MERGE INTO dim_reviewers r
                    USING (SELECT v_batch(i).reviewer_id AS reviewer_id FROM dual) s
                    ON (r.reviewer_id = s.reviewer_id)
                    WHEN NOT MATCHED THEN
                        INSERT (reviewer_id, reviewer_name)
                        VALUES (v_batch(i).reviewer_id, NVL(v_batch(i).reviewer_name, 'Anonymous Guest'));

                    v_idx := v_idx + 1;
                    v_out(v_idx).review_id := v_batch(i).id;
                    v_out(v_idx).listing_id := v_batch(i).listing_id;
                    v_out(v_idx).reviewer_id := v_batch(i).reviewer_id;
                    v_out(v_idx).review_date := v_dt;
                    v_out(v_idx).comments := v_batch(i).comments;
                    v_out(v_idx).sentiment_flag := CASE
                        WHEN REGEXP_LIKE(LOWER(DBMS_LOB.SUBSTR(v_batch(i).comments, 1000, 1)), '(scam|dirty|unsafe|noisy|broken|terrible|worst|illegal)') THEN 'RISK_FLAG'
                        WHEN REGEXP_LIKE(LOWER(DBMS_LOB.SUBSTR(v_batch(i).comments, 1000, 1)), '(amazing|clean|wonderful|great|recommend|perfect|beautiful)') THEN 'POSITIVE'
                        ELSE 'NEUTRAL'
                    END;
                END IF;
            END LOOP;

            IF v_out.COUNT > 0 THEN
                BEGIN
                    FORALL idx IN 1 .. v_out.COUNT SAVE EXCEPTIONS
                        INSERT INTO listing_reviews VALUES v_out(idx);
                EXCEPTION
                    WHEN OTHERS THEN
                        FOR e IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                            log_rejection(
                                'STG_REVIEWS',
                                TO_CHAR(v_out(SQL%BULK_EXCEPTIONS(e).ERROR_INDEX).review_id),
                                'DUPLICATE_OR_CONSTRAINT_REVIEW: ORA-' || SQL%BULK_EXCEPTIONS(e).ERROR_CODE,
                                NULL
                            );
                        END LOOP;
                END;
            END IF;

            COMMIT;
        END LOOP;
        CLOSE c_rev;
    END load_reviews;

    PROCEDURE print_etl_audit_report IS
        v_hosts_cnt     NUMBER;
        v_listings_cnt  NUMBER;
        v_cal_cnt       NUMBER;
        v_rev_cnt       NUMBER;
        v_rej_cnt       NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_hosts_cnt FROM dim_hosts;
        SELECT COUNT(*) INTO v_listings_cnt FROM listings;
        SELECT COUNT(*) INTO v_cal_cnt FROM listing_calendar;
        SELECT COUNT(*) INTO v_rev_cnt FROM listing_reviews;
        SELECT COUNT(*) INTO v_rej_cnt FROM etl_rejected_rows;

        DBMS_OUTPUT.PUT_LINE('=====================================================================');
        DBMS_OUTPUT.PUT_LINE(' STAYGUARD ETL DATA QUALITY AND QUARANTINE AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE('=====================================================================');
        DBMS_OUTPUT.PUT_LINE(' Clean Hosts Loaded          : ' || v_hosts_cnt);
        DBMS_OUTPUT.PUT_LINE(' Clean Listings Loaded       : ' || v_listings_cnt);
        DBMS_OUTPUT.PUT_LINE(' Clean Calendar Rows Loaded  : ' || v_cal_cnt);
        DBMS_OUTPUT.PUT_LINE(' Clean Reviews Loaded        : ' || v_rev_cnt);
        DBMS_OUTPUT.PUT_LINE(' Total Quarantined Bad Rows  : ' || v_rej_cnt);
        DBMS_OUTPUT.PUT_LINE('---------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(' Rejection Breakdown by Source and Reason:');

        FOR r IN (
            SELECT source_table,
                   REGEXP_SUBSTR(reject_reason, '^[^:]+') AS reason_code,
                   COUNT(*) AS cnt
            FROM etl_rejected_rows
            GROUP BY source_table, REGEXP_SUBSTR(reject_reason, '^[^:]+')
            ORDER BY source_table, cnt DESC
        ) LOOP
            DBMS_OUTPUT.PUT_LINE('   - ' || RPAD(r.source_table, 15) || ' | ' || RPAD(r.reason_code, 38) || ' : ' || r.cnt);
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('=====================================================================');
    END print_etl_audit_report;

    PROCEDURE run_full_etl IS
    BEGIN
        load_hosts_and_listings;
        load_calendar;
        load_reviews;
        print_etl_audit_report;
    END run_full_etl;

END pkg_stayguard_etl;
/

SHOW ERRORS PACKAGE pkg_stayguard_etl;
SHOW ERRORS PACKAGE BODY pkg_stayguard_etl;

EXEC pkg_stayguard_etl.run_full_etl;
EXIT;
