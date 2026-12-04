SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

-- 1. Executive Ward Compliance & Pricing View (Joins + Aggregations + Window Functions)
CREATE OR REPLACE VIEW vw_ward_compliance_executive AS
WITH ward_stats AS (
    SELECT
        n.neighbourhood_id,
        n.neighbourhood_name AS ward_name,
        n.zoning_tier,
        COUNT(l.listing_id) AS total_listings,
        SUM(CASE WHEN l.compliance_status = 'COMPLIANT' THEN 1 ELSE 0 END) AS compliant_listings,
        SUM(CASE WHEN l.compliance_status = 'UNLICENSED' THEN 1 ELSE 0 END) AS unlicensed_listings,
        SUM(CASE WHEN l.compliance_status = 'OVER_CAP' THEN 1 ELSE 0 END) AS over_cap_listings,
        ROUND(AVG(l.base_nightly_price_zar), 2) AS avg_nightly_zar,
        ROUND(MEDIAN(l.base_nightly_price_zar), 2) AS median_nightly_zar,
        ROUND(AVG(l.review_scores_rating), 2) AS avg_rating,
        SUM(CASE WHEN h.portfolio_tier = 'COMMERCIAL_OPERATOR' THEN 1 ELSE 0 END) AS commercial_listings
    FROM dim_neighbourhoods n
    JOIN listings l ON n.neighbourhood_id = l.neighbourhood_id
    JOIN dim_hosts h ON l.host_id = h.host_id
    GROUP BY n.neighbourhood_id, n.neighbourhood_name, n.zoning_tier
)
SELECT
    neighbourhood_id,
    ward_name,
    zoning_tier,
    total_listings,
    compliant_listings,
    unlicensed_listings,
    over_cap_listings,
    commercial_listings,
    ROUND((compliant_listings / NULLIF(total_listings, 0)) * 100, 2) AS compliance_rate_pct,
    ROUND((total_listings / SUM(total_listings) OVER ()) * 100, 2) AS city_supply_share_pct,
    RANK() OVER (ORDER BY (unlicensed_listings + over_cap_listings) DESC) AS violation_hotspot_rank,
    avg_nightly_zar,
    median_nightly_zar,
    avg_rating
FROM ward_stats;

-- 2. Commercial Operator Leaderboard View (Subqueries + Window Ranking)
CREATE OR REPLACE VIEW vw_commercial_operator_leaderboard AS
SELECT
    h.host_id,
    h.host_name,
    h.portfolio_tier,
    h.is_superhost,
    h.identity_verified,
    COUNT(l.listing_id) AS cape_town_listings,
    ROUND(AVG(l.base_nightly_price_zar), 2) AS avg_nightly_zar,
    ROUND(SUM(l.base_nightly_price_zar * 180), 2) AS est_annual_gross_zar,
    (SELECT COUNT(*) FROM compliance_violations v
     WHERE v.host_id = h.host_id AND v.resolved_flag = 'N') AS open_violations,
    DENSE_RANK() OVER (ORDER BY COUNT(l.listing_id) DESC, SUM(l.base_nightly_price_zar) DESC) AS operator_rank
FROM dim_hosts h
JOIN listings l ON h.host_id = l.host_id
GROUP BY h.host_id, h.host_name, h.portfolio_tier, h.is_superhost, h.identity_verified
HAVING COUNT(l.listing_id) >= 3;

-- 3. Monthly Guest Review Sentiment & Risk Escalation View (Window LAG)
CREATE OR REPLACE VIEW vw_review_sentiment_trends AS
WITH monthly_rev AS (
    SELECT
        TRUNC(review_date, 'MM') AS review_month,
        COUNT(*) AS total_reviews,
        SUM(CASE WHEN sentiment_flag = 'POSITIVE' THEN 1 ELSE 0 END) AS positive_reviews,
        SUM(CASE WHEN sentiment_flag = 'NEUTRAL' THEN 1 ELSE 0 END) AS neutral_reviews,
        SUM(CASE WHEN sentiment_flag = 'RISK_FLAG' THEN 1 ELSE 0 END) AS risk_flag_reviews
    FROM listing_reviews
    WHERE review_date >= DATE '2023-01-01'
    GROUP BY TRUNC(review_date, 'MM')
)
SELECT
    TO_CHAR(review_month, 'YYYY-MM') AS year_month,
    total_reviews,
    positive_reviews,
    neutral_reviews,
    risk_flag_reviews,
    ROUND((risk_flag_reviews / NULLIF(total_reviews, 0)) * 100, 2) AS risk_rate_pct,
    LAG(risk_flag_reviews, 1, 0) OVER (ORDER BY review_month) AS prev_month_risk_reviews,
    risk_flag_reviews - LAG(risk_flag_reviews, 1, 0) OVER (ORDER BY review_month) AS mom_risk_delta
FROM monthly_rev;

-- 4. AI / NLP Oracle Package (JSON_OBJECT + CLOB Text Mining + Dynamic Enforcement Brief)
CREATE OR REPLACE PACKAGE pkg_stayguard_ai AS
    FUNCTION fn_analyze_listing_nlp_json(p_listing_id IN NUMBER) RETURN CLOB;
    FUNCTION fn_generate_enforcement_brief(p_listing_id IN NUMBER) RETURN VARCHAR2;
END pkg_stayguard_ai;
/

CREATE OR REPLACE PACKAGE BODY pkg_stayguard_ai AS

    FUNCTION fn_analyze_listing_nlp_json(p_listing_id IN NUMBER) RETURN CLOB IS
        v_total_rev   NUMBER := 0;
        v_pos_rev     NUMBER := 0;
        v_risk_rev    NUMBER := 0;
        v_noise_hits  NUMBER := 0;
        v_safety_hits NUMBER := 0;
        v_clean_hits  NUMBER := 0;
        v_risk_score  NUMBER := 0;
        v_json        CLOB;
    BEGIN
        v_risk_score := pkg_stayguard_core.fn_calculate_risk_score(p_listing_id);

        SELECT
            COUNT(*),
            NVL(SUM(CASE WHEN sentiment_flag = 'POSITIVE' THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN sentiment_flag = 'RISK_FLAG' THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN REGEXP_LIKE(LOWER(DBMS_LOB.SUBSTR(comments, 1500, 1)), '(noise|noisy|party|loud)') THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN REGEXP_LIKE(LOWER(DBMS_LOB.SUBSTR(comments, 1500, 1)), '(unsafe|scam|illegal|lock|security|theft)') THEN 1 ELSE 0 END), 0),
            NVL(SUM(CASE WHEN REGEXP_LIKE(LOWER(DBMS_LOB.SUBSTR(comments, 1500, 1)), '(dirty|broken|mold|smell|cockroach)') THEN 1 ELSE 0 END), 0)
        INTO v_total_rev, v_pos_rev, v_risk_rev, v_noise_hits, v_safety_hits, v_clean_hits
        FROM listing_reviews
        WHERE listing_id = p_listing_id;

        SELECT JSON_OBJECT(
            'listing_id'          VALUE p_listing_id,
            'composite_risk_score' VALUE v_risk_score,
            'risk_tier'           VALUE CASE WHEN v_risk_score >= 70 THEN 'CRITICAL' WHEN v_risk_score >= 40 THEN 'HIGH' ELSE 'LOW' END,
            'reviews_analyzed'    VALUE v_total_rev,
            'positive_reviews'    VALUE v_pos_rev,
            'risk_flagged_reviews' VALUE v_risk_rev,
            'nlp_theme_counts'    VALUE JSON_OBJECT(
                'noise_disturbance' VALUE v_noise_hits,
                'safety_or_illegal' VALUE v_safety_hits,
                'hygiene_maintenance' VALUE v_clean_hits
            ),
            'recommended_action'  VALUE CASE
                WHEN v_risk_score >= 70 THEN 'IMMEDIATE_FIELD_INSPECTION_AND_SUMMONS'
                WHEN v_risk_score >= 40 THEN 'ISSUE_14_DAY_PERMIT_COMPLIANCE_NOTICE'
                ELSE 'ROUTINE_AUTOMATED_MONITORING'
            END
            RETURNING CLOB
        )
        INTO v_json
        FROM dual;

        RETURN v_json;
    END fn_analyze_listing_nlp_json;

    FUNCTION fn_generate_enforcement_brief(p_listing_id IN NUMBER) RETURN VARCHAR2 IS
        v_name        listings.listing_name%TYPE;
        v_ward        dim_neighbourhoods.neighbourhood_name%TYPE;
        v_host        dim_hosts.host_name%TYPE;
        v_host_cnt    dim_hosts.total_listings_count%TYPE;
        v_price       listings.base_nightly_price_zar%TYPE;
        v_status      listings.compliance_status%TYPE;
        v_risk        NUMBER;
        v_open_viols  NUMBER;
    BEGIN
        SELECT l.listing_name, n.neighbourhood_name, h.host_name, h.total_listings_count,
               l.base_nightly_price_zar, l.compliance_status
        INTO v_name, v_ward, v_host, v_host_cnt, v_price, v_status
        FROM listings l
        JOIN dim_neighbourhoods n ON l.neighbourhood_id = n.neighbourhood_id
        JOIN dim_hosts h ON l.host_id = h.host_id
        WHERE l.listing_id = p_listing_id;

        v_risk := pkg_stayguard_core.fn_calculate_risk_score(p_listing_id);

        SELECT COUNT(*) INTO v_open_viols
        FROM compliance_violations
        WHERE listing_id = p_listing_id AND resolved_flag = 'N';

        RETURN 'STAYGUARD ENFORCEMENT BRIEF | Listing #' || p_listing_id || ' ("' || SUBSTR(v_name, 1, 60) || '") in '
            || v_ward || ': Operated by ' || v_host || ' (portfolio: ' || v_host_cnt || ' units) at R'
            || TO_CHAR(v_price, 'FM999,990.00') || '/night. Current status: ' || v_status
            || ' | Risk Score: ' || v_risk || '/100 | Open Violations: ' || v_open_viols || '. '
            || CASE
                WHEN v_risk >= 70 THEN 'PRIORITY ACTION: Dispatch municipal inspector and audit commercial zoning compliance.'
                WHEN v_risk >= 40 THEN 'ACTION: Issue automated licensing regularization notice within 14 days.'
                ELSE 'STATUS: Low regulatory risk; retain in standard quarterly monitoring.'
               END;
    END fn_generate_enforcement_brief;

END pkg_stayguard_ai;
/

SHOW ERRORS PACKAGE pkg_stayguard_ai;
SHOW ERRORS PACKAGE BODY pkg_stayguard_ai;

PROMPT === TOP 10 VIOLATION HOTSPOT WARDS IN CAPE TOWN ===
SET LINESIZE 180 PAGESIZE 30
COLUMN ward_name FORMAT A24
SELECT violation_hotspot_rank AS rnk, ward_name, total_listings, compliance_rate_pct,
       unlicensed_listings, over_cap_listings, median_nightly_zar
FROM vw_ward_compliance_executive
FETCH FIRST 10 ROWS ONLY;

PROMPT === AI/NLP JSON & ENFORCEMENT BRIEF SAMPLE ===
SET LONG 2000
SELECT pkg_stayguard_ai.fn_analyze_listing_nlp_json(listing_id) AS ai_nlp_json,
       pkg_stayguard_ai.fn_generate_enforcement_brief(listing_id) AS ai_brief
FROM listings
WHERE compliance_status = 'OVER_CAP'
FETCH FIRST 1 ROWS ONLY;

EXIT;
