
-- =====================================================
-- RWANDA HOUSEHOLD POVERTY AND SOCIAL SUPPORT SYSTEM
-- FILE: _04_functions.sql
-- PURPOSE: Standalone analytical functions
-- =====================================================


-- =====================================================
-- FUNCTION 1: POOR HOUSEHOLD COUNT BY DISTRICT
-- Proposal Question 1
-- Counts severely poor and moderately poor households
-- =====================================================

CREATE OR REPLACE FUNCTION FN_POOR_HH_COUNT_DISTRICT (
    p_district_id IN NUMBER,
    p_user_id     IN VARCHAR2
)
RETURN NUMBER
IS
    v_count  NUMBER;
    v_exists NUMBER;
BEGIN

    -- Check Data Analyst access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_data_analyst
    );

    IF p_district_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20060,
            'District ID is required.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_exists
    FROM PM_DISTRICTS
    WHERE DISTRICT_ID = p_district_id;

    IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20061,
            'District does not exist.'
        );
    END IF;

    SELECT COUNT(DISTINCT hh.HHID)
    INTO v_count
    FROM PM_HOUSEHOLDS hh
    JOIN PM_POVERTY p
        ON hh.HHID = p.HHID
    WHERE hh.DISTRICT_ID = p_district_id
      AND p.POVERTY_CATEGORY IN (1, 2);

    RETURN v_count;

END FN_POOR_HH_COUNT_DISTRICT;
/
-- =====================================================


-- =====================================================
-- FUNCTION 2: POVERTY CATEGORY COUNT
-- Proposal Question 2
-- 1 = Severely Poor
-- 2 = Moderately Poor
-- 3 = Non-Poor
-- =====================================================

CREATE OR REPLACE FUNCTION FN_POV_CAT_COUNT (
    p_category_code IN NUMBER,
    p_user_id       IN VARCHAR2
)
RETURN NUMBER
IS
    v_count NUMBER;
BEGIN

    -- Check Data Analyst access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_data_analyst
    );

    IF p_category_code IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20062,
            'Poverty category is required.'
        );
    END IF;

    IF p_category_code NOT IN (1, 2, 3) THEN
        RAISE_APPLICATION_ERROR(
            -20063,
            'Invalid poverty category. Use 1, 2 or 3.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM PM_POVERTY
    WHERE POVERTY_CATEGORY = p_category_code;

    RETURN v_count;

END FN_POV_CAT_COUNT;
/
-- =====================================================


-- =====================================================
-- FUNCTION 3: SERVICE ACCESS BARRIER PERCENTAGE
-- Supports Proposal Question 3
--
-- Proxy measure:
-- Households reporting at least one serious basic-service
-- access barrier in a district.
--
-- Reason codes:
-- 1 = Too far
-- 2 = Too expensive
-- 3 = Poor quality
-- 4 = Too few staff
-- 5 = Not enough equipment
-- =====================================================

CREATE OR REPLACE FUNCTION FN_SERVICE_BARRIER_PCT (
    p_district_id IN NUMBER,
    p_user_id     IN VARCHAR2
)
RETURN NUMBER
IS
    v_total_households NUMBER;
    v_affected         NUMBER;
    v_exists           NUMBER;
BEGIN

    -- Check Data Analyst access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_data_analyst
    );

    IF p_district_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20064,
            'District ID is required.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_exists
    FROM PM_DISTRICTS
    WHERE DISTRICT_ID = p_district_id;

    IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20065,
            'District does not exist.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_total_households
    FROM PM_HOUSEHOLDS
    WHERE DISTRICT_ID = p_district_id;

    IF v_total_households = 0 THEN
        RETURN 0;
    END IF;

    -- Count each affected household only once
    SELECT COUNT(DISTINCT a.HHID)
    INTO v_affected
    FROM PM_ACCESS_SERVICES a
    JOIN PM_HOUSEHOLDS hh
        ON a.HHID = hh.HHID
    WHERE hh.DISTRICT_ID = p_district_id
      AND a.REASON_NOT_USED IN (1, 2, 3, 4, 5);

    RETURN ROUND(
        (v_affected / v_total_households) * 100,
        2
    );

END FN_SERVICE_BARRIER_PCT;
/
-- =====================================================


-- =====================================================
-- FUNCTION 4: SOCIAL ASSISTANCE HOUSEHOLD COUNT
-- Proposal Question 4
--
-- Counts distinct households recorded as beneficiaries
-- in the EICV7 social-support dataset.
--
-- Optional district ID:
-- NULL = all districts
-- =====================================================

CREATE OR REPLACE FUNCTION FN_SOC_ASSIST_HH_COUNT (
    p_user_id     IN VARCHAR2,
    p_district_id IN NUMBER DEFAULT NULL
)
RETURN NUMBER
IS
    v_count  NUMBER;
    v_exists NUMBER;
BEGIN

    -- Check Data Analyst access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_data_analyst
    );

    IF p_district_id IS NOT NULL THEN

        SELECT COUNT(*)
        INTO v_exists
        FROM PM_DISTRICTS
        WHERE DISTRICT_ID = p_district_id;

        IF v_exists = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20066,
                'District does not exist.'
            );
        END IF;

    END IF;

    SELECT COUNT(DISTINCT ss.HHID)
    INTO v_count
    FROM PM_SOCIAL_SUPPORT ss
    JOIN PM_HOUSEHOLDS hh
        ON ss.HHID = hh.HHID
    WHERE ss.BENEFICIARY_FLAG = 1
      AND (
          p_district_id IS NULL
          OR hh.DISTRICT_ID = p_district_id
      );

    RETURN v_count;

END FN_SOC_ASSIST_HH_COUNT;
/
-- =====================================================


-- =====================================================
-- FUNCTION 5: POVERTY FACTOR CORRELATION
-- Proposal Question 5
--
-- Calculates the Pearson correlation between poverty
-- status (poor = 1, non-poor = 0) and a selected factor.
--
-- Supported factors:
-- HOUSEHOLD_SIZE
-- SERVICE_BARRIERS
-- REPORTED_INCOME
--
-- Correlation shows association, not causation.
-- =====================================================

CREATE OR REPLACE FUNCTION FN_POVERTY_FACTOR_CORR (
    p_factor_code IN VARCHAR2,
    p_user_id     IN VARCHAR2
)
RETURN NUMBER
IS
    v_correlation NUMBER;
    v_factor      VARCHAR2(30);
BEGIN

    -- Check Data Analyst access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_data_analyst
    );

    IF p_factor_code IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20067,
            'Factor code is required.'
        );
    END IF;

    v_factor := UPPER(TRIM(p_factor_code));

    IF v_factor = 'HOUSEHOLD_SIZE' THEN

        SELECT CORR(
            CASE
                WHEN p.POVERTY_CATEGORY IN (1, 2) THEN 1
                ELSE 0
            END,
            NVL(pc.HOUSEHOLD_SIZE, 0)
        )
        INTO v_correlation
        FROM PM_HOUSEHOLDS hh
        JOIN PM_POVERTY p
            ON hh.HHID = p.HHID
        LEFT JOIN (
            SELECT HHID, COUNT(*) AS HOUSEHOLD_SIZE
            FROM PM_PERSONS
            GROUP BY HHID
        ) pc
            ON hh.HHID = pc.HHID
        WHERE p.POVERTY_CATEGORY IN (1, 2, 3);

    ELSIF v_factor = 'SERVICE_BARRIERS' THEN

        SELECT CORR(
            CASE
                WHEN p.POVERTY_CATEGORY IN (1, 2) THEN 1
                ELSE 0
            END,
            NVL(sb.BARRIER_COUNT, 0)
        )
        INTO v_correlation
        FROM PM_HOUSEHOLDS hh
        JOIN PM_POVERTY p
            ON hh.HHID = p.HHID
        LEFT JOIN (
            SELECT
                HHID,
                SUM(
                    CASE
                        WHEN REASON_NOT_USED IN (1, 2, 3, 4, 5)
                        THEN 1
                        ELSE 0
                    END
                ) AS BARRIER_COUNT
            FROM PM_ACCESS_SERVICES
            GROUP BY HHID
        ) sb
            ON hh.HHID = sb.HHID
        WHERE p.POVERTY_CATEGORY IN (1, 2, 3);

    ELSIF v_factor = 'REPORTED_INCOME' THEN

        SELECT CORR(
            CASE
                WHEN p.POVERTY_CATEGORY IN (1, 2) THEN 1
                ELSE 0
            END,
            NVL(i.TOTAL_INCOME, 0)
        )
        INTO v_correlation
        FROM PM_HOUSEHOLDS hh
        JOIN PM_POVERTY p
            ON hh.HHID = p.HHID
        LEFT JOIN (
            SELECT
                HHID,
                SUM(NVL(AMOUNT_LAST_12_MONTHS, 0))
                    AS TOTAL_INCOME
            FROM PM_INCOME
            GROUP BY HHID
        ) i
            ON hh.HHID = i.HHID
        WHERE p.POVERTY_CATEGORY IN (1, 2, 3);

    ELSE

        RAISE_APPLICATION_ERROR(
            -20068,
            'Unsupported factor. Use HOUSEHOLD_SIZE, ' ||
            'SERVICE_BARRIERS or REPORTED_INCOME.'
        );

    END IF;

    RETURN ROUND(v_correlation, 4);

END FN_POVERTY_FACTOR_CORR;
/
-- =====================================================


-- =====================================================
-- FUNCTION 6: DISTRICT PRIORITY SCORE
-- Proposal Question 6
--
-- Project-defined score from 0 to 100.
--
-- 50% = Poverty percentage in the district
-- 30% = Service access barrier percentage
-- 20% = Percentage of poor households without recorded
--       EICV7 social-support beneficiary status
--
-- Higher score means higher proposed priority.
-- This is a project indicator, not an official NISR score.
-- =====================================================

CREATE OR REPLACE FUNCTION FN_DISTRICT_PRIORITY_SCORE (
    p_district_id IN NUMBER,
    p_user_id     IN VARCHAR2
)
RETURN NUMBER
IS
    v_exists             NUMBER;
    v_total_households   NUMBER;
    v_poor_households    NUMBER;
    v_barrier_households NUMBER;
    v_uncovered_poor     NUMBER;

    v_poverty_pct        NUMBER;
    v_barrier_pct        NUMBER;
    v_support_gap_pct    NUMBER;
    v_priority_score    NUMBER;
BEGIN

    -- Check Data Analyst access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_data_analyst
    );

    IF p_district_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20069,
            'District ID is required.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_exists
    FROM PM_DISTRICTS
    WHERE DISTRICT_ID = p_district_id;

    IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20070,
            'District does not exist.'
        );
    END IF;

    -- Total households in the district
    SELECT COUNT(*)
    INTO v_total_households
    FROM PM_HOUSEHOLDS
    WHERE DISTRICT_ID = p_district_id;

    IF v_total_households = 0 THEN
        RETURN 0;
    END IF;

    -- Count poor households
    SELECT COUNT(DISTINCT hh.HHID)
    INTO v_poor_households
    FROM PM_HOUSEHOLDS hh
    JOIN PM_POVERTY p
        ON hh.HHID = p.HHID
    WHERE hh.DISTRICT_ID = p_district_id
      AND p.POVERTY_CATEGORY IN (1, 2);

    -- Count households reporting service-access barriers
    SELECT COUNT(DISTINCT a.HHID)
    INTO v_barrier_households
    FROM PM_ACCESS_SERVICES a
    JOIN PM_HOUSEHOLDS hh
        ON a.HHID = hh.HHID
    WHERE hh.DISTRICT_ID = p_district_id
      AND a.REASON_NOT_USED IN (1, 2, 3, 4, 5);

    -- Count poor households without recorded survey support
    SELECT COUNT(DISTINCT hh.HHID)
    INTO v_uncovered_poor
    FROM PM_HOUSEHOLDS hh
    JOIN PM_POVERTY p
        ON hh.HHID = p.HHID
    WHERE hh.DISTRICT_ID = p_district_id
      AND p.POVERTY_CATEGORY IN (1, 2)
      AND NOT EXISTS (
          SELECT 1
          FROM PM_SOCIAL_SUPPORT ss
          WHERE ss.HHID = hh.HHID
            AND ss.BENEFICIARY_FLAG = 1
      );

    -- Calculate the three percentages
    v_poverty_pct :=
        (v_poor_households / v_total_households) * 100;

    v_barrier_pct :=
        (v_barrier_households / v_total_households) * 100;

    IF v_poor_households = 0 THEN
        v_support_gap_pct := 0;
    ELSE
        v_support_gap_pct :=
            (v_uncovered_poor / v_poor_households) * 100;
    END IF;

    -- Weighted priority score
    v_priority_score :=
          (v_poverty_pct * 0.50)
        + (v_barrier_pct * 0.30)
        + (v_support_gap_pct * 0.20);

    RETURN ROUND(v_priority_score, 2);

END FN_DISTRICT_PRIORITY_SCORE;
/
-- =====================================================


-- =====================================================
-- CHECK FUNCTION COMPILATION STATUS
-- =====================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE = 'FUNCTION'
  AND OBJECT_NAME IN (
      'FN_POOR_HH_COUNT_DISTRICT',
      'FN_POV_CAT_COUNT',
      'FN_SERVICE_BARRIER_PCT',
      'FN_SOC_ASSIST_HH_COUNT',
      'FN_POVERTY_FACTOR_CORR',
      'FN_DISTRICT_PRIORITY_SCORE'
  )
ORDER BY OBJECT_NAME;

--==================================================
--Testing Functions
--==================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_district_id NUMBER;
BEGIN

    SELECT MIN(DISTRICT_ID)
    INTO v_district_id
    FROM PM_DISTRICTS;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('TESTING ANALYTICAL FUNCTIONS');
    DBMS_OUTPUT.PUT_LINE('District ID: ' || v_district_id);
    DBMS_OUTPUT.PUT_LINE('================================');

    -- Function 1: Poor households by district
    DBMS_OUTPUT.PUT_LINE(
        'Q1 Poor households: ' ||
        FN_POOR_HH_COUNT_DISTRICT(v_district_id, 'USR003')
    );

    -- Function 2: Poverty categories
    DBMS_OUTPUT.PUT_LINE(
        'Q2 Severely poor: ' ||
        FN_POV_CAT_COUNT(1, 'USR003')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Q2 Moderately poor: ' ||
        FN_POV_CAT_COUNT(2, 'USR003')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Q2 Non-poor: ' ||
        FN_POV_CAT_COUNT(3, 'USR003')
    );

    -- Function 3: Service barrier percentage
    DBMS_OUTPUT.PUT_LINE(
        'Q3 Service barrier percentage: ' ||
        FN_SERVICE_BARRIER_PCT(v_district_id, 'USR003') || '%'
    );

    -- Function 4: Social support households
    DBMS_OUTPUT.PUT_LINE(
        'Q4 Social support households: ' ||
        FN_SOC_ASSIST_HH_COUNT('USR003')
    );

    -- Function 5: Poverty factor correlations
    DBMS_OUTPUT.PUT_LINE(
        'Q5 Household size correlation: ' ||
        FN_POVERTY_FACTOR_CORR('HOUSEHOLD_SIZE', 'USR003')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Q5 Service barrier correlation: ' ||
        FN_POVERTY_FACTOR_CORR('SERVICE_BARRIERS', 'USR003')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Q5 Reported income correlation: ' ||
        FN_POVERTY_FACTOR_CORR('REPORTED_INCOME', 'USR003')
    );

    -- Function 6: District priority score
    DBMS_OUTPUT.PUT_LINE(
        'Q6 District priority score: ' ||
        FN_DISTRICT_PRIORITY_SCORE(v_district_id, 'USR003')
    );

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('ALL FUNCTION TESTS COMPLETED');

END;
/
