-- 11_demo_and_tests.sql
-- demo of everything + testing the rules. take screenshots from here.
-- the csv must already be in the folder.
-- if Nyarugenge or Kimironko are not in your sectors use another one:
--   select sector_name from sectors order by 1;
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

PROMPT --- admin loads the data
EXEC kb_ui_pkg.stage_data('fred_admin');
EXEC kb_ui_pkg.load_data('fred_admin');
EXEC kb_ui_pkg.show_rejected('fred_admin', NULL, 5);

PROMPT --- admin creates users
EXEC kb_ui_pkg.create_user('fred_admin', 'alice_planner', 'Alice Uwase',   'PLANNER');
EXEC kb_ui_pkg.create_user('fred_admin', 'jean_insp',     'Jean Habimana', 'INSPECTOR', 'Nyarugenge');
EXEC kb_ui_pkg.create_user('fred_admin', 'grace_insp',    'Grace Mukamana','INSPECTOR', 'Kimironko');
EXEC kb_ui_pkg.list_users('fred_admin');

PROMPT --- planner: my questions
EXEC kb_ui_pkg.show_city_summary('alice_planner');
EXEC kb_ui_pkg.show_sector_growth('alice_planner', 10);
EXEC kb_ui_pkg.show_type_mix('alice_planner');
EXEC kb_ui_pkg.show_type_mix('alice_planner', 'Nyarugenge');
EXEC kb_ui_pkg.show_footprint('alice_planner', 10);
EXEC kb_ui_pkg.show_multistorey('alice_planner', 10);

PROMPT --- planner: forecast
EXEC kb_ui_pkg.run_forecast('alice_planner', 2025);
EXEC kb_ui_pkg.show_forecast('alice_planner', 2025, 10);
EXEC kb_ui_pkg.show_alerts('alice_planner', 5);

PROMPT --- inspector
EXEC kb_ui_pkg.show_my_sector('jean_insp');
-- get one building from Nyarugenge to test with
VARIABLE b_id NUMBER
BEGIN
  SELECT MIN(b.building_id) INTO :b_id
    FROM buildings b JOIN sectors s ON s.sector_id = b.sector_id
   WHERE s.sector_name = 'Nyarugenge' AND b.status = 'ACTIVE';
END;
/
PRINT b_id
EXEC kb_ui_pkg.show_building('jean_insp', :b_id);
-- should create a high rise alert
EXEC kb_ui_pkg.update_building('jean_insp', :b_id, 6, 42);
EXEC kb_ui_pkg.record_inspection('jean_insp', :b_id, 'CONFIRMED', 'New storeys added');
EXEC kb_ui_pkg.add_building('jean_insp', 9900001, 'Nyarugenge', 5, 320, 14);
EXEC kb_ui_pkg.record_inspection('jean_insp', 9900001, 'DEMOLISHED', 'Removed for road works');
EXEC kb_ui_pkg.show_building('jean_insp', :b_id);

PROMPT --- testing the rules (all of these should give an error)
PROMPT planner trying to edit (R4)
EXEC kb_ui_pkg.update_building('alice_planner', :b_id, 3, 5);
PROMPT inspector in another sector (R3)
EXEC kb_ui_pkg.update_building('grace_insp', :b_id, 3, 5);
PROMPT area too small (R5)
EXEC kb_ui_pkg.add_building('jean_insp', 9900002, 'Nyarugenge', 1, 3, 3);
PROMPT height 0 (R5)
EXEC kb_ui_pkg.update_building('jean_insp', :b_id, 3, 0);
PROMPT wrong type (R6)
EXEC kb_ui_pkg.update_building('jean_insp', :b_id, 12, 6);
PROMPT sector doesnt exist (R6)
EXEC kb_ui_pkg.add_building('jean_insp', 9900003, 'Atlantis', 1, 40, 3);
PROMPT duplicate (R7)
EXEC kb_ui_pkg.add_building('jean_insp', 9900001, 'Nyarugenge', 1, 40, 3);
PROMPT inspector creating a user (R2)
EXEC kb_ui_pkg.create_user('jean_insp', 'hacker', 'Bad Actor', 'ADMIN');
PROMPT inactive user (R1)
EXEC kb_ui_pkg.deactivate_user('fred_admin', 'grace_insp');
EXEC kb_ui_pkg.show_city_summary('grace_insp');
EXEC kb_ui_pkg.activate_user('fred_admin', 'grace_insp');
PROMPT deactivate the only admin (trigger)
EXEC kb_ui_pkg.deactivate_user('fred_admin', 'fred_admin');
PROMPT user that doesnt exist
EXEC kb_ui_pkg.show_city_summary('nobody');

PROMPT --- history (R8)
EXEC kb_ui_pkg.show_history('fred_admin', 15);
EXEC kb_ui_pkg.show_alerts('fred_admin', 8);
