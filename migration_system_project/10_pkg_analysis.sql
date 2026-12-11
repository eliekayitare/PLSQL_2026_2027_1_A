-- 10: PKG_ANALYSIS: the 3 findings and the prediction, calculated from your real data
--
-- Honest notes to say in the demo:
--  * Totals count only migrants whose origin is a real country. Rows with origin "Others"
--    were rejected by the cleaning step, so our totals are lower than the UN headline figure.
--  * The prediction is a simple trend line (linear regression), not a certainty.
--  * The data shows links, not causes.

-- =====================================================================
-- SPECIFICATION
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_analysis AS

    FUNCTION world_total   (p_year IN NUMBER) RETURN NUMBER;
    FUNCTION female_share  (p_year IN NUMBER) RETURN NUMBER;
    FUNCTION predict_total (p_year IN NUMBER, p_from_year IN NUMBER DEFAULT 1990) RETURN NUMBER;

    PROCEDURE show_findings;

END pkg_analysis;
/

-- =====================================================================
-- BODY
-- =====================================================================
CREATE OR REPLACE PACKAGE BODY pkg_analysis AS

    ------------------------------------------------------------------
    -- Total migrants of all countries in one year (Both sexes)
    ------------------------------------------------------------------
    FUNCTION world_total (p_year IN NUMBER) RETURN NUMBER IS
        v_total NUMBER;
    BEGIN
        SELECT SUM(m.migrants)
          INTO v_total
          FROM migrant_stock m
          JOIN sex_ref s ON s.sex_id = m.sex_id
         WHERE m.year_value = p_year
           AND s.sex_name   = 'Both sexes';
        RETURN v_total;
    END world_total;

    ------------------------------------------------------------------
    -- Percent of all migrants who are female in one year
    ------------------------------------------------------------------
    FUNCTION female_share (p_year IN NUMBER) RETURN NUMBER IS
        v_female NUMBER;
        v_all    NUMBER := world_total(p_year);
    BEGIN
        SELECT SUM(m.migrants)
          INTO v_female
          FROM migrant_stock m
          JOIN sex_ref s ON s.sex_id = m.sex_id
         WHERE m.year_value = p_year
           AND s.sex_name   = 'Female';
        IF v_all IS NULL OR v_all = 0 THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(v_female / v_all * 100, 1);
    END female_share;

    ------------------------------------------------------------------
    -- PREDICTION: draws the best straight line through the yearly world totals
    -- (REGR_SLOPE and REGR_INTERCEPT) and reads the value for the wanted year.
    -- p_from_year = first year used for the line (a later start follows the recent pace).
    ------------------------------------------------------------------
    FUNCTION predict_total (p_year IN NUMBER, p_from_year IN NUMBER DEFAULT 1990) RETURN NUMBER IS
        v_slope     NUMBER;
        v_intercept NUMBER;
    BEGIN
        SELECT REGR_SLOPE(total, year_value), REGR_INTERCEPT(total, year_value)
          INTO v_slope, v_intercept
          FROM (SELECT m.year_value, SUM(m.migrants) AS total
                  FROM migrant_stock m
                  JOIN sex_ref s ON s.sex_id = m.sex_id
                 WHERE s.sex_name = 'Both sexes'
                   AND m.year_value >= p_from_year
                 GROUP BY m.year_value);
        RETURN ROUND(v_intercept + v_slope * p_year);
    END predict_total;

    ------------------------------------------------------------------
    -- Prints the 3 findings and the prediction
    ------------------------------------------------------------------
    PROCEDURE show_findings IS
        v_1990 NUMBER := world_total(1990);
        v_2024 NUMBER := world_total(2024);
    BEGIN
        pkg_security.check_permission('VIEW');

        DBMS_OUTPUT.PUT_LINE('FINDING 1: the number of migrants doubled');
        DBMS_OUTPUT.PUT_LINE('  1990: ' || TO_CHAR(v_1990, '999,999,999,999'));
        DBMS_OUTPUT.PUT_LINE('  2024: ' || TO_CHAR(v_2024, '999,999,999,999'));
        DBMS_OUTPUT.PUT_LINE('  Growth: ' || ROUND((v_2024 - v_1990) / v_1990 * 100, 1) || ' %');
        DBMS_OUTPUT.PUT_LINE(' ');

        DBMS_OUTPUT.PUT_LINE('FINDING 2: the biggest migration route in 2024');
        FOR r IN (SELECT o.country_name AS origin, d.country_name AS destination,
                         m.migrants
                    FROM migrant_stock m
                    JOIN country  o ON o.country_id = m.origin_id
                    JOIN country  d ON d.country_id = m.destination_id
                    JOIN sex_ref  s ON s.sex_id     = m.sex_id
                   WHERE m.year_value = 2024
                     AND s.sex_name   = 'Both sexes'
                   ORDER BY m.migrants DESC
                   FETCH FIRST 1 ROW ONLY)
        LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || r.origin || ' -> ' || r.destination || ': ' ||
                                 TO_CHAR(r.migrants, '999,999,999'));
        END LOOP;
        DBMS_OUTPUT.PUT_LINE(' ');

        DBMS_OUTPUT.PUT_LINE('FINDING 3: the female share is slowly falling');
        DBMS_OUTPUT.PUT_LINE('  1990: ' || female_share(1990) || ' %');
        DBMS_OUTPUT.PUT_LINE('  2024: ' || female_share(2024) || ' %');
        DBMS_OUTPUT.PUT_LINE(' ');

        DBMS_OUTPUT.PUT_LINE('PREDICTION: migrants in 2030 if the trend continues');
        DBMS_OUTPUT.PUT_LINE('  Line through 1990-2024 (slower, long-term pace): ' ||
                             TO_CHAR(predict_total(2030, 1990), '999,999,999,999'));
        DBMS_OUTPUT.PUT_LINE('  Line through 2010-2024 (recent, faster pace)   : ' ||
                             TO_CHAR(predict_total(2030, 2010), '999,999,999,999'));
    END show_findings;

END pkg_analysis;
/

-- =====================================================================
-- RUN IT
-- =====================================================================
SET SERVEROUTPUT ON
 BEGIN pkg_analysis.show_findings; END;
 /
-- Also give the roles the right to run it:
GRANT EXECUTE ON pkg_analysis TO analyst_user;
GRANT EXECUTE ON pkg_analysis TO data_entry_user;
GRANT EXECUTE ON pkg_analysis TO migration_admin;


           
           set serveroutput on
           begin
          dbms_output.put_line( pkg_analysis.world_total(2024));
           end;
           /