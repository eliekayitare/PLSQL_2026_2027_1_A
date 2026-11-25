
-- ============================================
-- RSHMS - ROAD SAFETY AND ACCIDENT HOTSPOT
-- MANAGEMENT SYSTEM
-- Main Menu
-- ============================================

SET SERVEROUTPUT ON;

PROMPT
PROMPT ============================================
PROMPT       RSHMS - MAIN MENU
PROMPT ============================================
PROMPT
PROMPT GENERAL ACCIDENT STATISTICS
PROMPT --------------------------------------------
PROMPT 1. Total number of road collisions
PROMPT 2. Collisions by severity
PROMPT 3. Collisions by month
PROMPT 4. Collisions by day of the week
PROMPT 5. Collisions by time of day
PROMPT 6. Casualties by severity
PROMPT 101. General report
PROMPT
PROMPT ACCIDENT HOTSPOTS AND LOCATIONS
PROMPT --------------------------------------------
PROMPT 7. Locations with the most collisions
PROMPT 8. Areas with the most fatal and serious collisions
PROMPT 9. Collisions in urban and rural areas
PROMPT 102. General report

PROMPT
PROMPT ROAD AND ENVIRONMENTAL CONDITIONS
PROMPT --------------------------------------------
PROMPT 10. Collisions by weather condition
PROMPT 11. Collisions by lighting condition
PROMPT 14. Collisions by road surface condition
PROMPT 15. Collisions by junction type
PROMPT
PROMPT VEHICLES AND DRIVERS
PROMPT --------------------------------------------
PROMPT 16. Collisions by vehicle type
PROMPT 17. Vehicles by propulsion type
PROMPT 18. Driver age distribution
PROMPT 19. Collisions by driver journey purpose
PROMPT 20. Collisions involving electric scooters
PROMPT
PROMPT CASUALTIES AND PEDESTRIANS
PROMPT --------------------------------------------
PROMPT 21. Casualties by class
PROMPT 22. Casualty age distribution
PROMPT 23. Fatal and serious casualties
PROMPT 24. Number of pedestrian casualties
PROMPT 25. Pedestrian locations and movements
PROMPT
PROMPT 0. EXIT
PROMPT ============================================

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
            DBMS_OUTPUT.PUT_LINE('Question 11 is not connected yet.');

        WHEN 12 THEN
            DBMS_OUTPUT.PUT_LINE('Question 12 is not connected yet.');

        WHEN 13 THEN
            DBMS_OUTPUT.PUT_LINE('Question 13 is not connected yet.');

        WHEN 14 THEN
            DBMS_OUTPUT.PUT_LINE('Question 14 is not connected yet.');

        WHEN 15 THEN
            DBMS_OUTPUT.PUT_LINE('Question 15 is not connected yet.');

        WHEN 16 THEN
            DBMS_OUTPUT.PUT_LINE('Question 16 is not connected yet.');

        WHEN 17 THEN
            DBMS_OUTPUT.PUT_LINE('Question 17 is not connected yet.');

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
