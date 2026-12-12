-- 02_reference_data.sql
-- fixed values. building types and change types are from the dataset paper
-- (Bachofer et al. 2019, tables 1 and 3).
-- districts/sectors are not here, they come from the data when loading.

-- roles
INSERT INTO roles VALUES (1, 'ADMIN',     'Manages users, roles, sectors and data loading');
INSERT INTO roles VALUES (2, 'PLANNER',   'City planner: reads all data, reports and forecasts');
INSERT INTO roles VALUES (3, 'INSPECTOR', 'Building inspector: updates buildings in own sector');

-- periods
INSERT INTO survey_periods VALUES (1, '2008-2009', 2009);
INSERT INTO survey_periods VALUES (2, '2015',      2015);

-- types: code, name, description, min/max area, min/max height
INSERT INTO building_types VALUES (1, 'Basic',        'Rudimentary, basic or unplanned buildings',      5,   150, 2.1, 6);
INSERT INTO building_types VALUES (2, 'Block',        'Block-structure or large-courtyard buildings',  5,  NULL, 2.1, 8);
INSERT INTO building_types VALUES (3, 'Bungalow',     'Bungalow-type buildings',                      40,   500, 3.1, 12);
INSERT INTO building_types VALUES (4, 'Villa',        'Villa-type buildings',                        150,   600, 3.2, 15);
INSERT INTO building_types VALUES (5, 'Mid-rise',     'Low to mid-rise multi-unit buildings',        100,  NULL, 3,   10);
INSERT INTO building_types VALUES (6, 'High-rise',    'High-rise buildings',                         200,  NULL, 8,   NULL);
INSERT INTO building_types VALUES (7, 'Hall',         'Halls',                                       100,  NULL, 3,   NULL);
INSERT INTO building_types VALUES (8, 'Special',      'Special structures',                            5,  NULL, NULL, NULL);
INSERT INTO building_types VALUES (9, 'Construction', 'Construction sites',                            5,  NULL, NULL, NULL);

-- change types
INSERT INTO change_types VALUES (1, 'No change');
INSERT INTO change_types VALUES (2, 'Newly built on previously unbuilt land');
INSERT INTO change_types VALUES (3, 'Renovated or rebuilt, same class and footprint');
INSERT INTO change_types VALUES (4, 'Renovated or upgraded with a change of building class');
INSERT INTO change_types VALUES (5, 'Replaced by one or more new buildings');
INSERT INTO change_types VALUES (6, 'Demolished');

-- first admin so i can load data and create the other users
INSERT INTO app_users (username, full_name, role_id, sector_id, is_active)
VALUES ('fred_admin', 'Karengera Fred', 1, NULL, 'Y');

COMMIT;
