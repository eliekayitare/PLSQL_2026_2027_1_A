
-- ============================================
-- RSHMS - ROAD AND ENVIRONMENTAL ANALYSIS
-- PACKAGE SPECIFICATION
-- ============================================

CREATE OR REPLACE PACKAGE RSHMS_ROAD_PKG AS

    -- ============================================
    -- QUESTION 10: COLLISIONS BY WEATHER CONDITION
    -- ============================================
    PROCEDURE pr_collisions_by_weather;

    -- ============================================
    -- QUESTION 11: COLLISIONS BY LIGHTING CONDITION
    -- ============================================
     PROCEDURE pr_collisions_by_lighting;

    -- ============================================
    -- QUESTION 12: COLLISIONS BY ROAD SURFACE CONDITION
    -- ============================================
     PROCEDURE pr_collisions_by_surface;

    -- ============================================
    -- QUESTION 13: COLLISIONS BY JUNCTION TYPE
    -- ============================================
    PROCEDURE pr_collisions_by_junction;

    -- ============================================
    -- COMPLETE ROAD AND ENVIRONMENTAL REPORT
    -- ============================================
     PROCEDURE pr_road_report;

END RSHMS_ROAD_PKG;
/


-- ============================================
-- RSHMS - ROAD AND ENVIRONMENTAL ANALYSIS
-- PACKAGE BODY
-- ============================================

CREATE OR REPLACE PACKAGE BODY RSHMS_ROAD_PKG AS

    -- ============================================
    -- QUESTION 10: COLLISIONS BY WEATHER CONDITION
    -- ============================================
    PROCEDURE pr_collisions_by_weather AS

        CURSOR c_weather IS
            SELECT
                WC.WEATHER_NAME,
                COUNT(*) AS TOTAL_COLLISIONS
            FROM COLLISIONS C
            JOIN WEATHER_CONDITIONS WC
                ON C.WEATHER_CODE = WC.WEATHER_CODE
            GROUP BY WC.WEATHER_NAME
            ORDER BY TOTAL_COLLISIONS DESC;

        v_weather_name WEATHER_CONDITIONS.WEATHER_NAME%TYPE;
        v_total NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('=============================================================');
        DBMS_OUTPUT.PUT_LINE('COLLISIONS BY WEATHER CONDITION');
        DBMS_OUTPUT.PUT_LINE('==============================================================');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('WEATHER CONDITION', 35) || '| TOTAL COLLISIONS'
        );

        DBMS_OUTPUT.PUT_LINE('-----------------------------------------------------------');

        OPEN c_weather;

        LOOP
            FETCH c_weather INTO v_weather_name, v_total;

            EXIT WHEN c_weather%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_weather_name, 35) || v_total
            );
        END LOOP;

        CLOSE c_weather;

    END pr_collisions_by_weather;


    -- ============================================
    -- QUESTION 11: COLLISIONS BY LIGHTING CONDITION
    -- ============================================
    PROCEDURE pr_collisions_by_lighting AS

        CURSOR c_lighting IS
            SELECT
                LC.LIGHT_NAME,
                COUNT(*) AS TOTAL_COLLISIONS
            FROM COLLISIONS C
            JOIN LIGHT_CONDITIONS LC
                ON C.LIGHT_CODE = LC.LIGHT_CODE
            GROUP BY LC.LIGHT_NAME
            ORDER BY TOTAL_COLLISIONS DESC;

        v_light_name LIGHT_CONDITIONS.LIGHT_NAME%TYPE;
        v_total NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10));
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('COLLISIONS BY LIGHTING CONDITION');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('LIGHTING CONDITION', 45) || 'TOTAL COLLISIONS'
        );

        DBMS_OUTPUT.PUT_LINE('-------------------------------------------------------------');

        OPEN c_lighting;

        LOOP
            FETCH c_lighting INTO v_light_name, v_total;

            EXIT WHEN c_lighting%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_light_name, 45) || v_total
            );
        END LOOP;

        CLOSE c_lighting;

    END pr_collisions_by_lighting;

    -- ============================================
    -- QUESTION 12: COLLISIONS BY ROAD SURFACE CONDITION
    -- ============================================
    PROCEDURE pr_collisions_by_surface AS

        CURSOR c_surface IS
            SELECT
                RSC.SURFACE_NAME,
                COUNT(*) AS TOTAL_COLLISIONS
            FROM COLLISIONS C
            JOIN ROAD_SURFACE_CONDITIONS RSC
                ON C.SURFACE_CODE = RSC.SURFACE_CODE
            GROUP BY RSC.SURFACE_NAME
            ORDER BY TOTAL_COLLISIONS DESC;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('COLLISIONS BY ROAD SURFACE CONDITION');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('ROAD SURFACE CONDITION', 40) || 'TOTAL COLLISIONS'
        );

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------');

        FOR surface IN c_surface LOOP

            DBMS_OUTPUT.PUT_LINE(
                RPAD(surface.SURFACE_NAME, 40) ||
                surface.TOTAL_COLLISIONS
            );

        END LOOP;

    END pr_collisions_by_surface;


    -- ============================================
    -- QUESTION 13: COLLISIONS BY JUNCTION TYPE
    -- ============================================
    PROCEDURE pr_collisions_by_junction AS

        CURSOR c_junction IS
            SELECT
                JD.JUNCTION_NAME,
                COUNT(*) AS TOTAL_COLLISIONS
            FROM COLLISIONS C
            JOIN JUNCTION_DETAILS JD
                ON C.JUNCTION_CODE = JD.JUNCTION_CODE
            GROUP BY JD.JUNCTION_NAME
            ORDER BY TOTAL_COLLISIONS DESC;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('COLLISIONS BY JUNCTION TYPE');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('JUNCTION TYPE', 45) || 'TOTAL COLLISIONS'
        );

        DBMS_OUTPUT.PUT_LINE('-------------------------------------------------------------');

        FOR junction IN c_junction LOOP

            DBMS_OUTPUT.PUT_LINE(
                RPAD(junction.JUNCTION_NAME, 50) ||
                junction.TOTAL_COLLISIONS
            );

        END LOOP;
        

    END pr_collisions_by_junction;


    
    -- ============================================
    -- COMPLETE ROAD AND ENVIRONMENTAL REPORT
    -- ============================================
    PROCEDURE pr_road_report AS

    BEGIN
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('RSHMS - ROAD AND ENVIRONMENTAL REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        pr_collisions_by_weather;

        DBMS_OUTPUT.PUT_LINE('');

        pr_collisions_by_lighting;

        DBMS_OUTPUT.PUT_LINE('');

        pr_collisions_by_surface;

        DBMS_OUTPUT.PUT_LINE('');

        pr_collisions_by_junction;

    END pr_road_report;



END RSHMS_ROAD_PKG;
/
