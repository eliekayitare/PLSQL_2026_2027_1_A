
-- ============================================
-- RSHMS - ROAD SAFETY AND ACCIDENT HOTSPOT
-- MANAGEMENT SYSTEM
-- Package Specification: RSHMS_STATS_PKG
-- ============================================

CREATE OR REPLACE PACKAGE RSHMS_STATS_PKG AS

    -- ============================================
    -- QUESTION 1: TOTAL NUMBER OF ROAD COLLISIONS
    -- ============================================

    FUNCTION fn_total_collisions (
        p_start_date IN DATE,
        p_end_date   IN DATE
    ) RETURN NUMBER;

    PROCEDURE pr_total_collisions (
        p_start_date IN DATE,
        p_end_date   IN DATE
    );

    -- ============================================
    -- QUESTION 2: COLLISIONS BY SEVERITY
    -- ============================================

    PROCEDURE pr_severity_collision;
    
    -- ============================================
    -- QUESTION 3: COLLISIONS BY MONTH AND YEAR
    -- ============================================

    PROCEDURE pr_monthly_collisions_by_year;
    
    -- ============================================
    -- QUESTION 4: COLLISIONS BY DAY OF THE WEEK
    -- ============================================
    PROCEDURE pr_collisions_by_day;
    
    -- ============================================
    -- QUESTION 5: COLLISIONS BY TIME OF DAY
    -- ============================================
    PROCEDURE pr_collisions_by_time;
    -- ============================================
    -- QUESTION 6: CASUALTIES BY SEVERITY
    -- ============================================
    PROCEDURE pr_casualties_by_severity;
    
    -- ============================================
    -- CATEGORY 1: COMPLETE GENERAL STATISTICS REPORT
    -- ============================================
    PROCEDURE pr_general_statistics_report (
        p_start_date IN DATE,
        p_end_date   IN DATE
);

END RSHMS_STATS_PKG;
/

-- ============================================
-- RSHMS - ROAD SAFETY AND ACCIDENT HOTSPOT
-- MANAGEMENT SYSTEM
-- Package Body: RSHMS_STATS_PKG
-- ============================================

CREATE OR REPLACE PACKAGE BODY RSHMS_STATS_PKG AS

    -- ============================================
    -- QUESTION 1: TOTAL NUMBER OF ROAD COLLISIONS
    -- ============================================

    -- FUNCTION: Calculate total collisions

FUNCTION fn_total_collisions (
    p_start_date IN DATE,
    p_end_date   IN DATE
) RETURN NUMBER AS

    v_total NUMBER;

BEGIN
    SELECT COUNT(*)
    INTO v_total
    FROM COLLISIONS
    WHERE COLLISION_DATE >= TRUNC(p_start_date)
      AND COLLISION_DATE < TRUNC(p_end_date) + 1;

    RETURN v_total;

END fn_total_collisions;


    -- PROCEDURE: Display collision summary

PROCEDURE pr_total_collisions (
    p_start_date IN DATE,
    p_end_date   IN DATE
) AS

    v_total NUMBER;
    v_min_date DATE;
    v_max_date DATE;

BEGIN

    -- VALIDATE MISSING DATES

    IF p_start_date IS NULL OR p_end_date IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Please provide both starting and ending dates.');
        RETURN;
    END IF;

    -- VALIDATE DATE ORDER

    IF p_start_date > p_end_date THEN
        DBMS_OUTPUT.PUT_LINE('Invalid date range: Starting date cannot be after ending date.');
        RETURN;
    END IF;

    -- VALIDATE FUTURE DATES

    IF TRUNC(p_start_date) > TRUNC(SYSDATE)
       OR TRUNC(p_end_date) > TRUNC(SYSDATE) THEN

        DBMS_OUTPUT.PUT_LINE('Future dates are not allowed.');
        RETURN;
    END IF;

    -- GET AVAILABLE DATA PERIOD

    SELECT MIN(COLLISION_DATE), MAX(COLLISION_DATE)
    INTO v_min_date, v_max_date
    FROM COLLISIONS;

    IF v_min_date IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('No collision data is currently available.');
        RETURN;
    END IF;

    -- CHECK WHETHER THE SELECTED PERIOD OVERLAPS AVAILABLE DATA

    IF TRUNC(p_end_date) < TRUNC(v_min_date)
       OR TRUNC(p_start_date) > TRUNC(v_max_date) THEN

        DBMS_OUTPUT.PUT_LINE('No collision records exist in the selected period.');

        DBMS_OUTPUT.PUT_LINE(
            'Available data period: '
            || TO_CHAR(v_min_date, 'DD-MON-YYYY')
            || ' to '
            || TO_CHAR(v_max_date, 'DD-MON-YYYY')
        );

        RETURN;
    END IF;

    -- GET COLLISION COUNT

    v_total := fn_total_collisions(p_start_date, p_end_date);

    -- DISPLAY RESULTS

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('RSHMS - PERIOD COLLISION SUMMARY');
    DBMS_OUTPUT.PUT_LINE('================================');

    DBMS_OUTPUT.PUT_LINE(
        'Starting date: ' || TO_CHAR(p_start_date, 'DD-MON-YYYY')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Ending date: ' || TO_CHAR(p_end_date, 'DD-MON-YYYY')
    );

    IF v_total = 0 THEN
        DBMS_OUTPUT.PUT_LINE('No collision records found for the selected period.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Total collisions: ' || v_total);
    END IF;

    DBMS_OUTPUT.PUT_LINE('================================');

EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('An unexpected error occurred: ' || SQLERRM);

END pr_total_collisions;


    -- ============================================
    -- QUESTION 2: COLLISIONS BY SEVERITY
    -- ============================================

    PROCEDURE pr_severity_collision AS

        -- CURSOR: Retrieve collision counts by severity

        CURSOR c_collision_severities IS
            SELECT
                CS.SEVERITY_NAME,
                COUNT(*) AS TOTAL
            FROM COLLISIONS C
            JOIN COLLISION_SEVERITIES CS
                ON C.SEVERITY_CODE = CS.SEVERITY_CODE
            GROUP BY CS.SEVERITY_NAME;

        v_s_name VARCHAR2(50);
        v_total NUMBER;

    BEGIN

        OPEN c_collision_severities;

        DBMS_OUTPUT.PUT_LINE('============= COLLISION BY SEVERITY ================');

        LOOP

            FETCH c_collision_severities
            INTO v_s_name, v_total;

            EXIT WHEN c_collision_severities%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(RPAD(v_s_name, 8) || ': ' || v_total);

        END LOOP;

        CLOSE c_collision_severities;
        
    
    END pr_severity_collision;


    -- ============================================
    -- QUESTION 3: COLLISIONS BY MONTH AND YEAR
    -- ============================================

    PROCEDURE pr_monthly_collisions_by_year AS

        -- CURSOR 1: Retrieve available years

        CURSOR c_years IS
            SELECT DISTINCT
                EXTRACT(YEAR FROM COLLISION_DATE) AS COLLISION_YEAR
            FROM COLLISIONS
            ORDER BY COLLISION_YEAR;

        -- CURSOR 2: Retrieve monthly collision counts for a year

        CURSOR c_months (p_year NUMBER) IS
            SELECT
                EXTRACT(MONTH FROM COLLISION_DATE) AS MONTH_NUMBER,
                TO_CHAR(COLLISION_DATE, 'FMMonth') AS MONTH_NAME,
                COUNT(*) AS TOTAL
            FROM COLLISIONS
            WHERE EXTRACT(YEAR FROM COLLISION_DATE) = p_year
            GROUP BY
                EXTRACT(MONTH FROM COLLISION_DATE),
                TO_CHAR(COLLISION_DATE, 'FMMonth')
            ORDER BY MONTH_NUMBER;

        v_year NUMBER;
        v_month_number NUMBER;
        v_month_name VARCHAR2(20);
        v_total NUMBER;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('RSHMS - MONTHLY COLLISION STATISTICS');
        DBMS_OUTPUT.PUT_LINE('========================================');

        -- Open the years cursor

        OPEN c_years;

        LOOP

            FETCH c_years INTO v_year;
            EXIT WHEN c_years%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(CHR(10) || 'YEAR: ' || v_year);
            DBMS_OUTPUT.PUT_LINE('----------------------------------------');

            -- Open the months cursor for the current year

            OPEN c_months(v_year);

            LOOP

                FETCH c_months
                INTO v_month_number, v_month_name, v_total;

                EXIT WHEN c_months%NOTFOUND;

                DBMS_OUTPUT.PUT_LINE(
                    RPAD(v_month_name, 15) || ': ' || v_total
                );

            END LOOP;

            CLOSE c_months;

        END LOOP;

        CLOSE c_years;

    END pr_monthly_collisions_by_year;
    
    
    
    -- ============================================
    -- QUESTION 4: COLLISIONS BY DAY OF THE WEEK
    -- ============================================
    
    PROCEDURE pr_collisions_by_day AS
    
        CURSOR c_days IS
            SELECT
                TRUNC(COLLISION_DATE) - TRUNC(COLLISION_DATE, 'IW') AS DAY_NUMBER,
                TO_CHAR(COLLISION_DATE, 'FMDay',
                        'NLS_DATE_LANGUAGE=ENGLISH') AS DAY_NAME,
                COUNT(*) AS TOTAL
            FROM COLLISIONS
            GROUP BY
                TRUNC(COLLISION_DATE) - TRUNC(COLLISION_DATE, 'IW'),
                TO_CHAR(COLLISION_DATE, 'FMDay',
                        'NLS_DATE_LANGUAGE=ENGLISH')
            ORDER BY DAY_NUMBER;
    
        v_day_number NUMBER;
        v_day_name VARCHAR2(20);
        v_total NUMBER;
    
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('RSHMS - COLLISIONS BY DAY OF THE WEEK');
        DBMS_OUTPUT.PUT_LINE('========================================');
    
        OPEN c_days;
    
        LOOP
            FETCH c_days INTO v_day_number, v_day_name, v_total;
            EXIT WHEN c_days%NOTFOUND;
    
            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_day_name, 15) || ': ' || v_total
            );
        END LOOP;
    
        CLOSE c_days;
    
    END pr_collisions_by_day;
    
    
    -- ============================================
-- QUESTION 5: COLLISIONS BY TIME OF DAY
-- ============================================

PROCEDURE pr_collisions_by_time AS

    CURSOR c_time_periods IS
    SELECT
    TIME_PERIOD,
    COUNT(*) AS TOTAL
FROM (
    SELECT
        CASE
            WHEN SUBSTR(COLLISION_TIME, 1, 2) BETWEEN '00' AND '05'
                THEN 'Night'
            WHEN SUBSTR(COLLISION_TIME, 1, 2) BETWEEN '06' AND '11'
                THEN 'Morning'
            WHEN SUBSTR(COLLISION_TIME, 1, 2) BETWEEN '12' AND '17'
                THEN 'Afternoon'
            WHEN SUBSTR(COLLISION_TIME, 1, 2) BETWEEN '18' AND '23'
                THEN 'Evening'
        END AS TIME_PERIOD
    FROM COLLISIONS
    WHERE COLLISION_TIME IS NOT NULL
)
GROUP BY TIME_PERIOD
ORDER BY
    CASE TIME_PERIOD
        WHEN 'Night' THEN 1
        WHEN 'Morning' THEN 2
        WHEN 'Afternoon' THEN 3
        WHEN 'Evening' THEN 4
    END;

    v_period VARCHAR2(20);
    v_total NUMBER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('RSHMS - COLLISIONS BY TIME OF DAY');
    DBMS_OUTPUT.PUT_LINE('========================================');

    OPEN c_time_periods;

    LOOP
        FETCH c_time_periods INTO v_period, v_total;
        EXIT WHEN c_time_periods%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(
            RPAD(v_period, 15) || ': ' || v_total
        );
    END LOOP;

    CLOSE c_time_periods;
    

END pr_collisions_by_time;
-- ============================================
-- QUESTION 6: CASUALTIES BY SEVERITY
-- ============================================

PROCEDURE pr_casualties_by_severity AS

    CURSOR c_casualties IS
        SELECT
            CS.CASUALTY_SEVERITY_NAME,
            COUNT(*) AS TOTAL
        FROM CASUALTIES CA
        JOIN CASUALTY_SEVERITIES CS
            ON CA.CASUALTY_SEVERITY = CS.CASUALTY_SEVERITY_CODE
        GROUP BY CS.CASUALTY_SEVERITY_NAME;

    v_severity_name VARCHAR2(30);
    v_total NUMBER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('RSHMS - CASUALTIES BY SEVERITY');
    DBMS_OUTPUT.PUT_LINE('========================================');

    OPEN c_casualties;

    LOOP
        FETCH c_casualties INTO v_severity_name, v_total;
        EXIT WHEN c_casualties%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(
            RPAD(v_severity_name, 15) || ': ' || v_total
        );
    END LOOP;

    CLOSE c_casualties;

END pr_casualties_by_severity;


-- ============================================
-- CATEGORY 1: COMPLETE GENERAL STATISTICS REPORT
-- ============================================

PROCEDURE pr_general_statistics_report (
    p_start_date IN DATE,
    p_end_date   IN DATE
) AS

BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10));
    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('RSHMS - GENERAL STATISTICS REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================');

    -- QUESTION 1
    pr_total_collisions(p_start_date, p_end_date);

    -- QUESTION 2
    pr_severity_collision;

    -- QUESTION 3
    pr_monthly_collisions_by_year;

    -- QUESTION 4
    pr_collisions_by_day;

    -- QUESTION 5
    pr_collisions_by_time;

    -- QUESTION 6
    pr_casualties_by_severity;

    DBMS_OUTPUT.PUT_LINE(CHR(10));
    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('END OF GENERAL STATISTICS REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================');

END pr_general_statistics_report;

END RSHMS_STATS_PKG;
/
