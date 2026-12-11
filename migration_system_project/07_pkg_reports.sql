-- 07: PKG_REPORTS: answers the 5 questions of the project
--   Q1 Which countries receive the most migrants?            -> top_destinations
--   Q2 Which countries do most migrants come from?           -> top_origins
--   Q3 How did migration to one country change over time?    -> country_trend (+ growth_pct)
--   Q4 What share of the migrants are female / male?         -> sex_report (+ female_share_pct)
--   Q5 Which rows were rejected and why?                     -> pkg_data_load.show_reject_summary
-- Needs: PKG_SECURITY (06) and the loaded MIGRANT_STOCK.
-- here we use "Both sexes" rows are used for totals. They already equal Male + Female,
--       so we never add all three sexes together.

-- =====================================================================
-- SPECIFICATION
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_reports AS

    -- Custom exception: the country name was not found
    e_country_not_found EXCEPTION;
    PRAGMA EXCEPTION_INIT (e_country_not_found, -20030);

    -- Functions
    FUNCTION get_country_id     (p_name IN VARCHAR2) RETURN NUMBER;
    FUNCTION get_total_migrants (p_country_id IN NUMBER, p_year IN NUMBER) RETURN NUMBER;
    FUNCTION growth_pct         (p_country_id IN NUMBER, p_year_from IN NUMBER, p_year_to IN NUMBER) RETURN NUMBER;
    FUNCTION female_share_pct   (p_country_id IN NUMBER, p_year IN NUMBER) RETURN NUMBER;

    -- Procedures (one for each question)
     -- Q1
    PROCEDURE top_destinations (p_year IN NUMBER, p_top IN NUMBER DEFAULT 10);
     -- Q2
    PROCEDURE top_origins      (p_year IN NUMBER, p_top IN NUMBER DEFAULT 10); 
     -- Q3
    PROCEDURE country_trend    (p_country_name IN VARCHAR2);
       -- Q4
    PROCEDURE sex_report       (p_country_name IN VARCHAR2, p_year IN NUMBER); 

END pkg_reports;
/

-- =====================================================================
-- BODY
-- =====================================================================
CREATE OR REPLACE PACKAGE BODY pkg_reports AS

    ------------------------------------------------------------------
    -- FUNCTION: country name -> country id. Our own error -20030 if not found.
    ------------------------------------------------------------------
    FUNCTION get_country_id (p_name IN VARCHAR2) RETURN NUMBER IS
        v_id country.country_id%TYPE;
    BEGIN
        SELECT country_id
          INTO v_id
          FROM country
         WHERE UPPER(country_name) = UPPER(TRIM(p_name));
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20030,
                'Country not found: ' || p_name || '. Check the spelling in table COUNTRY.');
    END get_country_id;

    ------------------------------------------------------------------
    --ANSWER:Question1
    -- FUNCTION: how many migrants live in this country in this year (all origins, both sexes)
    ------------------------------------------------------------------
    FUNCTION get_total_migrants (p_country_id IN NUMBER, p_year IN NUMBER) RETURN NUMBER IS
        v_total NUMBER;
    BEGIN
        SELECT SUM(m.migrants)
          INTO v_total
          FROM migrant_stock m
          JOIN sex_ref s ON s.sex_id = m.sex_id
         WHERE m.destination_id = p_country_id
           AND m.year_value     = p_year
           AND s.sex_name       = 'Both sexes';
        RETURN v_total;                    -- NULL when there is no data
    END get_total_migrants;

    ------------------------------------------------------------------
    -- FUNCTION: growth in percent between two years
    ------------------------------------------------------------------
    FUNCTION growth_pct (p_country_id IN NUMBER, p_year_from IN NUMBER, p_year_to IN NUMBER) RETURN NUMBER IS
        v_from NUMBER := get_total_migrants(p_country_id, p_year_from);
        v_to   NUMBER := get_total_migrants(p_country_id, p_year_to);
    BEGIN
        IF v_from IS NULL OR v_to IS NULL OR v_from = 0 THEN
            RETURN NULL;                   -- cannot calculate
        END IF;
        RETURN ROUND((v_to - v_from) / v_from * 100, 1);
    END growth_pct;

    ------------------------------------------------------------------
    -- FUNCTION: percent of the migrants in a country who are female
    ------------------------------------------------------------------
    FUNCTION female_share_pct (p_country_id IN NUMBER, p_year IN NUMBER) RETURN NUMBER IS
        v_female NUMBER;
        v_all    NUMBER := get_total_migrants(p_country_id, p_year);
    BEGIN
        SELECT SUM(m.migrants)
          INTO v_female
          FROM migrant_stock m
          JOIN sex_ref s ON s.sex_id = m.sex_id
         WHERE m.destination_id = p_country_id
           AND m.year_value     = p_year
           AND s.sex_name       = 'Female';
        IF v_all IS NULL OR v_all = 0 OR v_female IS NULL THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(v_female / v_all * 100, 1);
    END female_share_pct;

    ------------------------------------------------------------------
    -- Q1: top destination countries in one year  (CURSOR FOR LOOP)
    ------------------------------------------------------------------
    PROCEDURE top_destinations (p_year IN NUMBER, p_top IN NUMBER DEFAULT 10) IS
        v_rank PLS_INTEGER := 0;
    BEGIN
        pkg_security.check_permission('VIEW');
        DBMS_OUTPUT.PUT_LINE('TOP ' || p_top || ' DESTINATION COUNTRIES, ' || p_year);
        DBMS_OUTPUT.PUT_LINE(RPAD('No', 4) || RPAD('Country', 42) || 'Migrants');
        FOR r IN (SELECT c.country_name, SUM(m.migrants) AS total
                    FROM migrant_stock m
                    JOIN country  c ON c.country_id = m.destination_id
                    JOIN sex_ref  s ON s.sex_id     = m.sex_id
                   WHERE m.year_value = p_year
                     AND s.sex_name   = 'Both sexes'
                   GROUP BY c.country_name
                   ORDER BY total DESC
                   FETCH FIRST p_top ROWS ONLY)
        LOOP
            v_rank := v_rank + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(v_rank, 4) || RPAD(r.country_name, 42) ||
                                 TO_CHAR(r.total, '999,999,999'));
        END LOOP;
        IF v_rank = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No data for year ' || p_year);
        END IF;
    END top_destinations;

    ------------------------------------------------------------------
    -- Q2: top origin countries in one year  (CURSOR FOR LOOP)
    ------------------------------------------------------------------
    PROCEDURE top_origins (p_year IN NUMBER, p_top IN NUMBER DEFAULT 10) IS
        v_rank PLS_INTEGER := 0;
    BEGIN
        pkg_security.check_permission('VIEW');
        DBMS_OUTPUT.PUT_LINE('TOP ' || p_top || ' ORIGIN COUNTRIES, ' || p_year);
        DBMS_OUTPUT.PUT_LINE(RPAD('No', 4) || RPAD('Country', 42) || 'Migrants abroad');
        FOR r IN (SELECT c.country_name, SUM(m.migrants) AS total
                    FROM migrant_stock m
                    JOIN country  c ON c.country_id = m.origin_id
                    JOIN sex_ref  s ON s.sex_id     = m.sex_id
                   WHERE m.year_value = p_year
                     AND s.sex_name   = 'Both sexes'
                   GROUP BY c.country_name
                   ORDER BY total DESC
                   FETCH FIRST p_top ROWS ONLY)
        LOOP
            v_rank := v_rank + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(v_rank, 4) || RPAD(r.country_name, 42) ||
                                 TO_CHAR(r.total, '999,999,999'));
        END LOOP;
        IF v_rank = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No data for year ' || p_year);
        END IF;
    END top_origins;

    ------------------------------------------------------------------
    -- Q3: trend of one country over all years  (EXPLICIT CURSOR with a parameter)
    ------------------------------------------------------------------
    PROCEDURE country_trend (p_country_name IN VARCHAR2) IS
        v_id     country.country_id%TYPE := get_country_id(p_country_name);
        v_year   NUMBER;
        v_total  NUMBER;
        v_prev   NUMBER := NULL;
        v_change VARCHAR2(20);

        CURSOR c_trend (p_id NUMBER) IS
            SELECT m.year_value, SUM(m.migrants) AS total
              FROM migrant_stock m
              JOIN sex_ref s ON s.sex_id = m.sex_id
             WHERE m.destination_id = p_id
               AND s.sex_name = 'Both sexes'
             GROUP BY m.year_value
             ORDER BY m.year_value;
    BEGIN
        pkg_security.check_permission('VIEW');
        DBMS_OUTPUT.PUT_LINE('MIGRANTS LIVING IN ' || UPPER(p_country_name));
        DBMS_OUTPUT.PUT_LINE(RPAD('Year', 8) || RPAD('Migrants', 16) || 'Change from previous year in table');
        OPEN c_trend(v_id);
        LOOP
            FETCH c_trend INTO v_year, v_total;
            EXIT WHEN c_trend%NOTFOUND;
            IF v_prev IS NULL OR v_prev = 0 THEN
                v_change := '-';
            ELSE
                v_change := TO_CHAR(ROUND((v_total - v_prev) / v_prev * 100, 1)) || ' %';
            END IF;
            DBMS_OUTPUT.PUT_LINE(RPAD(v_year, 8) || RPAD(TO_CHAR(v_total, '999,999,999'), 16) || v_change);
            v_prev := v_total;
        END LOOP;
        CLOSE c_trend;
        DBMS_OUTPUT.PUT_LINE('Growth 1990 to 2024: ' || NVL(TO_CHAR(growth_pct(v_id, 1990, 2024)), 'n/a') || ' %');
    END country_trend;

    ------------------------------------------------------------------
    -- Q4: male and female migrants in one country and year
    ------------------------------------------------------------------
    PROCEDURE sex_report (p_country_name IN VARCHAR2, p_year IN NUMBER) IS
        v_id country.country_id%TYPE := get_country_id(p_country_name);
    BEGIN
        pkg_security.check_permission('VIEW');
        DBMS_OUTPUT.PUT_LINE('MIGRANTS IN ' || UPPER(p_country_name) || ', ' || p_year);
        FOR r IN (SELECT s.sex_name, SUM(m.migrants) AS total
                    FROM migrant_stock m
                    JOIN sex_ref s ON s.sex_id = m.sex_id
                   WHERE m.destination_id = v_id
                     AND m.year_value     = p_year
                   GROUP BY s.sex_name
                   ORDER BY s.sex_name)
        LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.sex_name, 14) || TO_CHAR(r.total, '999,999,999'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('Female share: ' || NVL(TO_CHAR(female_share_pct(v_id, p_year)), 'n/a') || ' %');
    END sex_report;

END pkg_reports;
/

-- =====================================================================
-- TEST IT  (run one at a time)
-- =====================================================================
 SET SERVEROUTPUT ON
 BEGIN pkg_reports.top_destinations(2024, 5);            END;
 /
 BEGIN pkg_reports.top_origins(2024, 5);                 END;
 /
 BEGIN pkg_reports.country_trend('Rwanda');              END;
 /
 BEGIN pkg_reports.sex_report('Rwanda', 2024);           END;
 /
 BEGIN pkg_data_load.show_reject_summary;                END;
 /
 BEGIN pkg_reports.country_trend('Narnia');              END;
 /