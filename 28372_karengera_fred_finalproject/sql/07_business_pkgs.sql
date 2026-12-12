-- 07_business_pkgs.sql
-- kb_admin_pkg (users, roles) and kb_building_pkg (what inspectors do)
-- rules from my proposal and where they are checked:
--  R1 inactive user cant do anything  - kb_sec_pkg.check_access
--  R2 only admin manages users        - check_access MANAGE_USERS
--  R3 inspector only in his sector    - check_access EDIT_BUILDING + sector
--  R4 planner is read only            - no edit action for planner
--  R5 area >= 5, height > 0 and <= 120 - validate_area / validate_height
--  R6 type and sector must exist      - validate_type / find_sector_id
--  R7 no duplicate building           - add_building + PK
--  R8 history of changes              - triggers in 05

-- kb_admin_pkg
CREATE OR REPLACE PACKAGE kb_admin_pkg IS
  FUNCTION find_sector_id(p_sector_name IN VARCHAR2) RETURN NUMBER;

  PROCEDURE create_user(p_admin       IN VARCHAR2,
                        p_username    IN VARCHAR2,
                        p_full_name   IN VARCHAR2,
                        p_role_name   IN VARCHAR2,
                        p_sector_name IN VARCHAR2 DEFAULT NULL);

  PROCEDURE set_active(p_admin IN VARCHAR2, p_username IN VARCHAR2, p_active IN VARCHAR2);

  PROCEDURE change_role(p_admin       IN VARCHAR2,
                        p_username    IN VARCHAR2,
                        p_role_name   IN VARCHAR2,
                        p_sector_name IN VARCHAR2 DEFAULT NULL);
END kb_admin_pkg;
/

CREATE OR REPLACE PACKAGE BODY kb_admin_pkg IS

  FUNCTION find_sector_id(p_sector_name IN VARCHAR2) RETURN NUMBER IS
    v_id sectors.sector_id%TYPE;
  BEGIN
    SELECT sector_id INTO v_id
      FROM sectors
     WHERE UPPER(sector_name) = UPPER(TRIM(p_sector_name));
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_sector,
        'Sector "' || p_sector_name || '" does not exist. Check the list of sectors.');
    WHEN TOO_MANY_ROWS THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_sector,
        'Sector name "' || p_sector_name || '" exists in more than one district.');
  END find_sector_id;

  -- role name to id
  FUNCTION find_role_id(p_role_name IN VARCHAR2) RETURN NUMBER IS
    v_id roles.role_id%TYPE;
  BEGIN
    SELECT role_id INTO v_id FROM roles WHERE role_name = UPPER(TRIM(p_role_name));
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_value,
        'Role "' || p_role_name || '" does not exist. Use ADMIN, PLANNER or INSPECTOR.');
  END find_role_id;

  PROCEDURE check_user_exists(p_username IN VARCHAR2) IS
    v_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_n FROM app_users WHERE username = LOWER(TRIM(p_username));
    IF v_n = 0 THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_user_not_found,
        'User "' || p_username || '" does not exist.');
    END IF;
  END check_user_exists;

  PROCEDURE create_user(p_admin       IN VARCHAR2,
                        p_username    IN VARCHAR2,
                        p_full_name   IN VARCHAR2,
                        p_role_name   IN VARCHAR2,
                        p_sector_name IN VARCHAR2 DEFAULT NULL) IS
    v_role_id   roles.role_id%TYPE;
    v_sector_id sectors.sector_id%TYPE;
    v_n         NUMBER;
    v_username  app_users.username%TYPE := LOWER(TRIM(p_username));
  BEGIN
    kb_sec_pkg.check_access(p_admin, 'MANAGE_USERS');

    IF NOT REGEXP_LIKE(v_username, '^[a-z][a-z0-9_]{2,29}$') THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_value,
        'Username must be 3-30 characters: letters, numbers or _ , starting with a letter.');
    END IF;
    IF TRIM(p_full_name) IS NULL THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_value, 'Full name is required.');
    END IF;

    SELECT COUNT(*) INTO v_n FROM app_users WHERE username = v_username;
    IF v_n > 0 THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_duplicate,
        'Username "' || v_username || '" is already taken.');
    END IF;

    v_role_id := find_role_id(p_role_name);
    IF p_sector_name IS NOT NULL THEN
      v_sector_id := find_sector_id(p_sector_name);
    END IF;
    IF v_role_id = 3 AND v_sector_id IS NULL THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_sector,
        'An INSPECTOR must be assigned to a sector.');
    END IF;

    INSERT INTO app_users (username, full_name, role_id, sector_id)
    VALUES (v_username, TRIM(p_full_name), v_role_id, v_sector_id);
    COMMIT;
  END create_user;

  PROCEDURE set_active(p_admin IN VARCHAR2, p_username IN VARCHAR2, p_active IN VARCHAR2) IS
  BEGIN
    kb_sec_pkg.check_access(p_admin, 'MANAGE_USERS');
    check_user_exists(p_username);
    IF UPPER(p_active) NOT IN ('Y','N') THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_value, 'Active flag must be Y or N.');
    END IF;

    UPDATE app_users SET is_active = UPPER(p_active)
     WHERE username = LOWER(TRIM(p_username));
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END set_active;

  PROCEDURE change_role(p_admin       IN VARCHAR2,
                        p_username    IN VARCHAR2,
                        p_role_name   IN VARCHAR2,
                        p_sector_name IN VARCHAR2 DEFAULT NULL) IS
    v_role_id   roles.role_id%TYPE;
    v_sector_id sectors.sector_id%TYPE;
  BEGIN
    kb_sec_pkg.check_access(p_admin, 'MANAGE_USERS');
    check_user_exists(p_username);
    v_role_id := find_role_id(p_role_name);
    IF p_sector_name IS NOT NULL THEN
      v_sector_id := find_sector_id(p_sector_name);
    END IF;
    IF v_role_id = 3 AND v_sector_id IS NULL THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_sector,
        'An INSPECTOR must be assigned to a sector.');
    END IF;

    UPDATE app_users
       SET role_id = v_role_id, sector_id = v_sector_id
     WHERE username = LOWER(TRIM(p_username));
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END change_role;

END kb_admin_pkg;
/

-- kb_building_pkg
CREATE OR REPLACE PACKAGE kb_building_pkg IS
  c_latest_period CONSTANT NUMBER := 2;   -- 2015

  PROCEDURE validate_area(p_area IN NUMBER);
  PROCEDURE validate_height(p_height IN NUMBER);
  PROCEDURE validate_type(p_type_code IN NUMBER);
  FUNCTION  get_building_sector(p_building_id IN NUMBER) RETURN NUMBER;

  PROCEDURE add_building(p_username    IN VARCHAR2,
                         p_building_id IN NUMBER,
                         p_sector_name IN VARCHAR2,
                         p_type_code   IN NUMBER,
                         p_area_m2     IN NUMBER,
                         p_height_m    IN NUMBER,
                         p_perimeter_m IN NUMBER DEFAULT NULL);

  PROCEDURE update_building(p_username    IN VARCHAR2,
                            p_building_id IN NUMBER,
                            p_type_code   IN NUMBER,
                            p_height_m    IN NUMBER);

  PROCEDURE record_inspection(p_username    IN VARCHAR2,
                              p_building_id IN NUMBER,
                              p_result      IN VARCHAR2,
                              p_notes       IN VARCHAR2 DEFAULT NULL);
END kb_building_pkg;
/

CREATE OR REPLACE PACKAGE BODY kb_building_pkg IS

  PROCEDURE validate_area(p_area IN NUMBER) IS
  BEGIN
    IF p_area IS NULL OR p_area < 5 THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_area,
        'Invalid footprint: area must be at least 5 m2 (given: ' || NVL(TO_CHAR(p_area),'empty') || ').');
    END IF;
  END validate_area;

  PROCEDURE validate_height(p_height IN NUMBER) IS
  BEGIN
    IF p_height IS NULL OR p_height <= 0 OR p_height > 120 THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_height,
        'Invalid height: must be greater than 0 and at most 120 m (given: ' ||
        NVL(TO_CHAR(p_height),'empty') || ').');
    END IF;
  END validate_height;

  PROCEDURE validate_type(p_type_code IN NUMBER) IS
    v_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_n FROM building_types WHERE type_code = p_type_code;
    IF v_n = 0 THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_type,
        'Invalid building type ' || NVL(TO_CHAR(p_type_code),'empty') ||
        '. Use a code from 1 (Basic) to 9 (Construction).');
    END IF;
  END validate_type;

  FUNCTION get_building_sector(p_building_id IN NUMBER) RETURN NUMBER IS
    v_sector buildings.sector_id%TYPE;
  BEGIN
    SELECT sector_id INTO v_sector FROM buildings WHERE building_id = p_building_id;
    RETURN v_sector;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_not_found,
        'Building ' || p_building_id || ' does not exist.');
  END get_building_sector;

  PROCEDURE add_building(p_username    IN VARCHAR2,
                         p_building_id IN NUMBER,
                         p_sector_name IN VARCHAR2,
                         p_type_code   IN NUMBER,
                         p_area_m2     IN NUMBER,
                         p_height_m    IN NUMBER,
                         p_perimeter_m IN NUMBER DEFAULT NULL) IS
    v_sector sectors.sector_id%TYPE;
    v_n      NUMBER;
  BEGIN
    kb_sec_pkg.check_access(p_username, 'EDIT_BUILDING');
    v_sector := kb_admin_pkg.find_sector_id(p_sector_name);
    kb_sec_pkg.check_access(p_username, 'EDIT_BUILDING', v_sector);

    SELECT COUNT(*) INTO v_n FROM buildings WHERE building_id = p_building_id;
    IF v_n > 0 THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_duplicate,
        'Building ' || p_building_id || ' already exists. Use update_building instead.');
    END IF;
    validate_type(p_type_code);
    validate_area(p_area_m2);
    validate_height(p_height_m);

    INSERT INTO buildings (building_id, sector_id, change_code, area_m2, perimeter_m, status)
    VALUES (p_building_id, v_sector, 2, ROUND(p_area_m2,2), p_perimeter_m,
            CASE WHEN p_type_code = 9 THEN 'UNDER_CONSTRUCTION' ELSE 'ACTIVE' END);

    INSERT INTO building_observations (building_id, period_id, type_code, height_m, source)
    VALUES (p_building_id, c_latest_period, p_type_code, ROUND(p_height_m,2), 'INSPECTION');
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END add_building;

  PROCEDURE update_building(p_username    IN VARCHAR2,
                            p_building_id IN NUMBER,
                            p_type_code   IN NUMBER,
                            p_height_m    IN NUMBER) IS
    v_sector buildings.sector_id%TYPE;
  BEGIN
    kb_sec_pkg.check_access(p_username, 'EDIT_BUILDING');
    v_sector := get_building_sector(p_building_id);
    kb_sec_pkg.check_access(p_username, 'EDIT_BUILDING', v_sector);
    validate_type(p_type_code);
    validate_height(p_height_m);

    UPDATE building_observations
       SET type_code = p_type_code, height_m = ROUND(p_height_m,2), source = 'INSPECTION'
     WHERE building_id = p_building_id AND period_id = c_latest_period;

    IF SQL%ROWCOUNT = 0 THEN   -- no 2015 row yet
      INSERT INTO building_observations (building_id, period_id, type_code, height_m, source)
      VALUES (p_building_id, c_latest_period, p_type_code, ROUND(p_height_m,2), 'INSPECTION');
    END IF;

    UPDATE buildings
       SET status = CASE WHEN p_type_code = 9 THEN 'UNDER_CONSTRUCTION' ELSE 'ACTIVE' END
     WHERE building_id = p_building_id;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END update_building;

  PROCEDURE record_inspection(p_username    IN VARCHAR2,
                              p_building_id IN NUMBER,
                              p_result      IN VARCHAR2,
                              p_notes       IN VARCHAR2 DEFAULT NULL) IS
    v_sector buildings.sector_id%TYPE;
  BEGIN
    kb_sec_pkg.check_access(p_username, 'EDIT_BUILDING');
    v_sector := get_building_sector(p_building_id);
    kb_sec_pkg.check_access(p_username, 'EDIT_BUILDING', v_sector);

    IF UPPER(p_result) NOT IN ('CONFIRMED','DEMOLISHED','UNDER_CONSTRUCTION') THEN
      kb_err_pkg.raise_err(kb_err_pkg.c_bad_value,
        'Result must be CONFIRMED, DEMOLISHED or UNDER_CONSTRUCTION.');
    END IF;

    -- the trigger updates the status
    INSERT INTO inspections (building_id, inspector_id, result, notes)
    VALUES (p_building_id, kb_sec_pkg.get_user_id(p_username), UPPER(p_result), p_notes);
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END record_inspection;

END kb_building_pkg;
/
