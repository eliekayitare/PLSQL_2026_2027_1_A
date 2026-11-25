
-- ============================================================
-- PACKAGE SPECIFICATION: RSHMS_VEHICLE_PKG
-- Description : Vehicles and Drivers Reports
-- Author      : MUTANGANA Joseph | ID: 29061
-- ============================================================

CREATE OR REPLACE PACKAGE RSHMS_VEHICLE_PKG AS

    -- --------------------------------------------------------
    -- VEHICLES AND DRIVERS
    -- --------------------------------------------------------

    -- PROCEDURE 14: Collisions by vehicle type
    PROCEDURE pr_collisions_by_vehicle_type;

    -- PROCEDURE 15: Vehicles by propulsion type
    PROCEDURE pr_vehicles_by_propulsion_type;

    -- PROCEDURE 16: Collisions by driver journey purpose
    PROCEDURE pr_collisions_by_journey_purpose;

    -- PROCEDURE 17: Collisions involving electric scooters
    PROCEDURE pr_electric_scooter_collisions;

    -- --------------------------------------------------------
    -- GENERAL REPORT
    -- --------------------------------------------------------

    -- PROCEDURE 104: General vehicles and drivers report
    PROCEDURE pr_vehicle_report;

END RSHMS_VEHICLE_PKG;
/



-- ============================================================
-- PACKAGE BODY: RSHMS_VEHICLE_PKG
-- Description : Vehicles and Drivers Reports
-- Author      : MUTANGANA Joseph | ID: 29061
-- ============================================================

CREATE OR REPLACE PACKAGE BODY RSHMS_VEHICLE_PKG AS

    -- --------------------------------------------------------
    -- PROCEDURE 14: Collisions by vehicle type
    -- --------------------------------------------------------

    PROCEDURE pr_collisions_by_vehicle_type IS

    BEGIN

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('==============================================');
        DBMS_OUTPUT.PUT_LINE('       COLLISIONS BY VEHICLE TYPE');
        DBMS_OUTPUT.PUT_LINE('==============================================');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('VEHICLE TYPE', 55) ||
            RPAD('TOTAL COLLISIONS', 20)
        );

        DBMS_OUTPUT.PUT_LINE(
            RPAD('-', 55, '-') ||
            RPAD('-', 20, '-')
        );

        FOR rec IN (
            SELECT
                vt.vehicle_type_name,
                COUNT(DISTINCT v.collision_index) AS total_collisions
            FROM vehicles v
            JOIN vehicle_types vt
                ON v.vehicle_type_code = vt.vehicle_type_code
            GROUP BY
                vt.vehicle_type_code,
                vt.vehicle_type_name
            ORDER BY
                total_collisions DESC
        )
        LOOP

            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.vehicle_type_name, 55) ||
                RPAD(rec.total_collisions, 20)
            );

        END LOOP;

        DBMS_OUTPUT.PUT_LINE('==============================================');

    END pr_collisions_by_vehicle_type;


   
    -- --------------------------------------------------------
    -- PROCEDURE 15: Vehicles by propulsion type
    -- --------------------------------------------------------

    PROCEDURE pr_vehicles_by_propulsion_type IS

    BEGIN

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('==============================================');
        DBMS_OUTPUT.PUT_LINE('       VEHICLES BY PROPULSION TYPE');
        DBMS_OUTPUT.PUT_LINE('==============================================');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('PROPULSION TYPE', 45) ||
            RPAD('TOTAL VEHICLES', 20)
        );

        DBMS_OUTPUT.PUT_LINE(
            RPAD('-', 45, '-') ||
            RPAD('-', 20, '-')
        );

        FOR rec IN (
            SELECT
                pt.propulsion_name,
                COUNT(*) AS total_vehicles
            FROM vehicles v
            JOIN propulsion_types pt
                ON v.propulsion_code = pt.propulsion_code
            GROUP BY
                pt.propulsion_code,
                pt.propulsion_name
            ORDER BY
                total_vehicles DESC
        )
        LOOP

            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.propulsion_name, 45) ||
                RPAD(rec.total_vehicles, 20)
            );

        END LOOP;

        DBMS_OUTPUT.PUT_LINE('==============================================');

    END pr_vehicles_by_propulsion_type;


    
    -- --------------------------------------------------------
    -- PROCEDURE 16: Collisions by driver journey purpose
    -- --------------------------------------------------------

    PROCEDURE pr_collisions_by_journey_purpose IS

    BEGIN

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('==============================================================');
        DBMS_OUTPUT.PUT_LINE('          COLLISIONS BY DRIVER JOURNEY PURPOSE');
        DBMS_OUTPUT.PUT_LINE('==============================================================');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('JOURNEY PURPOSE', 50) ||
            RPAD('TOTAL COLLISIONS', 20)
        );

        DBMS_OUTPUT.PUT_LINE(
            RPAD('-', 50, '-') ||
            RPAD('-', 20, '-')
        );

        FOR rec IN (
            SELECT
                NVL(jp.journey_purpose_name, 'Not recorded')
                    AS journey_purpose,
                COUNT(DISTINCT v.collision_index) AS total_collisions
            FROM vehicles v
            LEFT JOIN journey_purposes jp
                ON v.journey_purpose_of_driver = jp.journey_purpose_code
            GROUP BY
                NVL(jp.journey_purpose_name, 'Not recorded')
            ORDER BY
                total_collisions DESC
        )
        LOOP

            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.journey_purpose, 50) ||
                RPAD(rec.total_collisions, 20)
            );

        END LOOP;

        DBMS_OUTPUT.PUT_LINE('==============================================================');

    END pr_collisions_by_journey_purpose;


    
    -- --------------------------------------------------------
    -- PROCEDURE 17: Collisions involving electric scooters
    -- --------------------------------------------------------

    PROCEDURE pr_electric_scooter_collisions IS

        v_total_collisions NUMBER;

    BEGIN

        SELECT
            COUNT(DISTINCT collision_index)
        INTO v_total_collisions
        FROM vehicles
        WHERE escooter_flag = 1;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('==============================================');
        DBMS_OUTPUT.PUT_LINE('     COLLISIONS INVOLVING ELECTRIC SCOOTERS');
        DBMS_OUTPUT.PUT_LINE('==============================================');

        DBMS_OUTPUT.PUT_LINE(
            RPAD('DESCRIPTION', 30) ||
            RPAD('TOTAL COLLISIONS', 20)
        );

        DBMS_OUTPUT.PUT_LINE(
            RPAD('-', 30, '-') ||
            RPAD('-', 20, '-')
        );

        DBMS_OUTPUT.PUT_LINE(
            RPAD('Electric scooter collisions', 30) ||
            RPAD(v_total_collisions, 20)
        );

        DBMS_OUTPUT.PUT_LINE('==============================================');

    END pr_electric_scooter_collisions;


   
    -- --------------------------------------------------------
    -- PROCEDURE 104: General vehicles and drivers report
    -- --------------------------------------------------------

    PROCEDURE pr_vehicle_report IS

    BEGIN

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('**************************************************');
        DBMS_OUTPUT.PUT_LINE('       VEHICLES AND DRIVERS GENERAL REPORT');
        DBMS_OUTPUT.PUT_LINE('**************************************************');

        -- Procedure 14
        pr_collisions_by_vehicle_type;

        DBMS_OUTPUT.PUT_LINE('');

        -- Procedure 15
        pr_vehicles_by_propulsion_type;

        DBMS_OUTPUT.PUT_LINE('');

        -- Procedure 16
        pr_collisions_by_journey_purpose;

        DBMS_OUTPUT.PUT_LINE('');

        -- Procedure 17
        pr_electric_scooter_collisions;

        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('**************************************************');
        DBMS_OUTPUT.PUT_LINE('       END OF VEHICLES AND DRIVERS REPORT');
        DBMS_OUTPUT.PUT_LINE('**************************************************');

    END pr_vehicle_report;


END RSHMS_VEHICLE_PKG;
/
