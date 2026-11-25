
-- ============================================
-- RSHMS - ROAD SAFETY AND ACCIDENT HOTSPOT
-- MANAGEMENT SYSTEM
-- Main Menu
-- ============================================

SET SERVEROUTPUT ON;

--
-- ============================================
--       RSHMS - MAIN MENU
-- ============================================
--
-- GENERAL ACCIDENT STATISTICS
-- --------------------------------------------
-- 1. Total number of road collisions
-- 2. Collisions by severity
-- 3. Collisions by month
-- 4. Collisions by day of the week
-- 5. Collisions by time of day
-- 6. Casualties by severity
-- 101. General report
--
-- ACCIDENT HOTSPOTS AND LOCATIONS
-- --------------------------------------------
-- 7. Locations with the most collisions
-- 8. Areas with the most fatal and serious collisions
-- 9. Collisions in urban and rural areas
-- 102. General report

--
-- ROAD AND ENVIRONMENTAL CONDITIONS
-- --------------------------------------------
-- 10. Collisions by weather condition
-- 11. Collisions by lighting condition
-- 12. Collisions by road surface condition
-- 13. Collisions by junction type
-- 103. General report
--
-- VEHICLES AND DRIVERS
-- --------------------------------------------
-- 14. Collisions by vehicle type
-- 15. Vehicles by propulsion type
-- 16. Collisions by driver journey purpose
-- 17. Collisions involving electric scooters
-- 104. Genral report
--
-- CASUALTIES AND PEDESTRIANS
-- --------------------------------------------
-- 21. Casualties by class
-- 22. Casualty age distribution
-- 23. Fatal and serious casualties
-- 24. Number of pedestrian casualties
-- 25. Pedestrian locations and movements
--
-- 0. EXIT
-- ============================================

ACCEPT choice NUMBER prompt 'Enter your choice: '

DECLARE
    v_choice NUMBER :=&choice;
BEGIN
    CASE v_choice
        WHEN 0 THEN
            DBMS_OUTPUT.PUT_LINE('Exiting RSHMS menu.');

        WHEN 1 THEN
    
         RSHMS_STATS_PKG.pr_total_collisions(
        DATE '2025-06-02',
        DATE '2025-09-01'
    );


        WHEN 2 THEN
            rshms_stats_pkg.pr_severity_collision;

        WHEN 3 THEN
            rshms_stats_pkg.pr_monthly_collisions_by_year;

        WHEN 4 THEN
            rshms_stats_pkg.pr_collisions_by_day;

        WHEN 5 THEN
             RSHMS_STATS_PKG.pr_collisions_by_time;


        WHEN 6 THEN
            RSHMS_STATS_PKG.pr_casualties_by_severity;
        WHEN 101 THEN
              RSHMS_STATS_PKG.pr_general_statistics_report(
        DATE '2025-06-02',
        DATE '2025-09-01'
    );  WHEN 7 THEN
            RSHMS_HOTSPOT_PKG.pr_geographical_hotspots;
        WHEN 8 THEN
            RSHMS_HOTSPOT_PKG.pr_severe_collision_hotspots;

        WHEN 9 THEN
            RSHMS_HOTSPOT_PKG.pr_urban_rural_hotspots;
        WHEN 102 THEN
            RSHMS_HOTSPOT_PKG.pr_hotspot_report;
        WHEN 10 THEN
            DBMS_OUTPUT.PUT_LINE('Question 10 is not connected yet.');

        WHEN 11 THEN
            RSHMS_ROAD_PKG.pr_collisions_by_lighting;

        WHEN 12 THEN
            RSHMS_ROAD_PKG.pr_collisions_by_surface;

        WHEN 13 THEN
            RSHMS_ROAD_PKG.pr_collisions_by_junction;
        WHEN 103 THEN
            RSHMS_ROAD_PKG.pr_road_report;

        WHEN 14 THEN
            RSHMS_VEHICLE_PKG.pr_collisions_by_vehicle_type;

        WHEN 15 THEN
            RSHMS_VEHICLE_PKG.pr_vehicles_by_propulsion_type;

        WHEN 16 THEN
            RSHMS_VEHICLE_PKG.pr_collisions_by_journey_purpose;

        WHEN 17 THEN
            RSHMS_VEHICLE_PKG.pr_electric_scooter_collisions;
         WHEN 104 THEN
            RSHMS_VEHICLE_PKG.pr_vehicle_report;


        WHEN 18 THEN
            DBMS_OUTPUT.PUT_LINE('Question 18 is not connected yet.');

        WHEN 19 THEN
            DBMS_OUTPUT.PUT_LINE('Question 19 is not connected yet.');

        WHEN 20 THEN
            DBMS_OUTPUT.PUT_LINE('Question 20 is not connected yet.');

        WHEN 21 THEN
            DBMS_OUTPUT.PUT_LINE('Question 21 is not connected yet.');

        WHEN 22 THEN
            DBMS_OUTPUT.PUT_LINE('Question 22 is not connected yet.');

        WHEN 23 THEN
            DBMS_OUTPUT.PUT_LINE('Question 23 is not connected yet.');

        WHEN 24 THEN
            DBMS_OUTPUT.PUT_LINE('Question 24 is not connected yet.');

        WHEN 25 THEN
            DBMS_OUTPUT.PUT_LINE('Question 25 is not connected yet.');

        ELSE
            DBMS_OUTPUT.PUT_LINE('Invalid choice. Please trya again.');
    END CASE;
END;
/
