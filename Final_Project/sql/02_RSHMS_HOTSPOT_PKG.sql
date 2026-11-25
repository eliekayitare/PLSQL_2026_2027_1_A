
-- ============================================
-- RSHMS - HOTSPOT ANALYSIS PACKAGE
-- ============================================
-- PACKAGE SPECIFICATION
-- ============================================

CREATE OR REPLACE PACKAGE RSHMS_HOTSPOT_PKG AS

    -- ============================================
    -- QUESTION 7: GEOGRAPHICAL COLLISION HOTSPOTS
    -- ============================================
    PROCEDURE pr_geographical_hotspots;

    -- ============================================
    -- QUESTION 8: FATAL AND SERIOUS COLLISION HOTSPOTS
    -- ============================================
    PROCEDURE pr_severe_collision_hotspots;

    -- ============================================
    -- QUESTION 9: URBAN AND RURAL HOTSPOTS
    -- ============================================
    PROCEDURE pr_urban_rural_hotspots;

    -- ============================================
    -- COMPLETE HOTSPOT REPORT
    -- ============================================
    PROCEDURE pr_hotspot_report;

END RSHMS_HOTSPOT_PKG;
/



CREATE OR REPLACE PACKAGE BODY RSHMS_HOTSPOT_PKG AS

    -- ============================================
    -- QUESTION 7: GEOGRAPHICAL COLLISION HOTSPOTS
    -- ============================================
    PROCEDURE pr_geographical_hotspots AS

        CURSOR c_hotspots IS
            SELECT
                LONGITUDE,
                LATITUDE,
                COUNT(*) AS TOTAL_COLLISIONS
            FROM COLLISIONS
            WHERE LONGITUDE IS NOT NULL
              AND LATITUDE IS NOT NULL
            GROUP BY
                LONGITUDE,
                LATITUDE
            ORDER BY
                TOTAL_COLLISIONS DESC
            FETCH FIRST 5 ROWS ONLY;

        v_longitude COLLISIONS.LONGITUDE%TYPE;
        v_latitude COLLISIONS.LATITUDE%TYPE;
        v_total NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('GEOGRAPHICAL COLLISION HOTSPOTS');
        DBMS_OUTPUT.PUT_LINE('========================================');

        OPEN c_hotspots;

        LOOP
            FETCH c_hotspots
            INTO v_longitude, v_latitude, v_total;

            EXIT WHEN c_hotspots%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Longitude: ' || rpad(v_longitude,8) ||
                ' | Latitude: ' || rpad(v_latitude,8) ||
                ' | Collisions: ' || rpad(v_total,8)
            );
        END LOOP;

        CLOSE c_hotspots;

    END pr_geographical_hotspots;
    
    
    -- ============================================
    -- QUESTION 8: FATAL AND SERIOUS COLLISION HOTSPOTS
    -- ============================================
    PROCEDURE pr_severe_collision_hotspots AS

        CURSOR c_severe_hotspots IS
            SELECT
                LONGITUDE,
                LATITUDE,
                SUM(CASE
                    WHEN SEVERITY_CODE = 1 THEN 1
                    ELSE 0
                END) AS FATAL_COLLISIONS,
                SUM(CASE
                    WHEN SEVERITY_CODE = 2 THEN 1
                    ELSE 0
                END) AS SERIOUS_COLLISIONS,
                COUNT(*) AS TOTAL_SEVERE_COLLISIONS
            FROM COLLISIONS
            WHERE SEVERITY_CODE IN (1, 2)
              AND LONGITUDE IS NOT NULL
              AND LATITUDE IS NOT NULL
            GROUP BY
                LONGITUDE,
                LATITUDE
            ORDER BY
                TOTAL_SEVERE_COLLISIONS DESC
            FETCH FIRST 5 ROWS ONLY;

        v_longitude COLLISIONS.LONGITUDE%TYPE;
        v_latitude COLLISIONS.LATITUDE%TYPE;
        v_fatal NUMBER;
        v_serious NUMBER;
        v_total NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('FATAL AND SERIOUS COLLISION HOTSPOTS');
        DBMS_OUTPUT.PUT_LINE('========================================');

        OPEN c_severe_hotspots;

        LOOP
            FETCH c_severe_hotspots
            INTO v_longitude, v_latitude, v_fatal, v_serious, v_total;

            EXIT WHEN c_severe_hotspots%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Longitude: ' || rpad(v_longitude,8) ||
                ' | Latitude: ' || rpad(v_latitude,8) ||
                ' | Fatal: ' ||rpad( v_fatal,3) ||
                ' | Serious: ' || rpad(v_serious,3) ||
                ' | Total: ' || rpad(v_total,3)
            );
        END LOOP;

        CLOSE c_severe_hotspots;

    END pr_severe_collision_hotspots;
    
    -- ============================================
    -- QUESTION 9: URBAN AND RURAL HOTSPOTS
    -- ============================================
    PROCEDURE pr_urban_rural_hotspots AS

        CURSOR c_area_hotspots IS
            SELECT
                AT.AREA_NAME,
                COUNT(*) AS TOTAL_HOTSPOTS,
                SUM(HOTSPOT_COLLISIONS) AS TOTAL_COLLISIONS
            FROM (
                SELECT
                    LONGITUDE,
                    LATITUDE,
                    AREA_CODE,
                    COUNT(*) AS HOTSPOT_COLLISIONS
                FROM COLLISIONS
                WHERE LONGITUDE IS NOT NULL
                  AND LATITUDE IS NOT NULL
                GROUP BY
                    LONGITUDE,
                    LATITUDE,
                    AREA_CODE
                HAVING COUNT(*) >= 2
            ) H
            JOIN AREA_TYPES AT
                ON H.AREA_CODE = AT.AREA_CODE
            WHERE H.AREA_CODE IN (1, 2)
            GROUP BY AT.AREA_NAME;

        v_area_name AREA_TYPES.AREA_NAME%TYPE;
        v_total_hotspots NUMBER;
        v_total_collisions NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('URBAN AND RURAL HOTSPOT DISTRIBUTION');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('AREA', 15) ||
            RPAD('HOTSPOTS', 15) ||
            'COLLISIONS'
        );

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        OPEN c_area_hotspots;

        LOOP
            FETCH c_area_hotspots
            INTO v_area_name, v_total_hotspots, v_total_collisions;

            EXIT WHEN c_area_hotspots%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_area_name, 15) ||
                RPAD(v_total_hotspots, 15) ||
                v_total_collisions
            );
        END LOOP;

        CLOSE c_area_hotspots;

    END pr_urban_rural_hotspots;


    -- ============================================
    -- COMPLETE HOTSPOT REPORT
    -- ============================================
    PROCEDURE pr_hotspot_report AS

    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10));
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('RSHMS - COMPLETE HOTSPOT REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        pr_geographical_hotspots;

        DBMS_OUTPUT.PUT_LINE(CHR(10));

        pr_severe_collision_hotspots;

        DBMS_OUTPUT.PUT_LINE(CHR(10));

        pr_urban_rural_hotspots;

    END pr_hotspot_report;

END RSHMS_HOTSPOT_PKG;
/