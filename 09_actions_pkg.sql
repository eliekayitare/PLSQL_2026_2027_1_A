-- 09_actions_pkg.sql
-- Step 4.2: business rules, roles and access.
--   ACCESS_PKG (updated) : one function checks any list of allowed roles, one checks only that the
--                          user is active (for asking questions), and the package remembers who is
--                          acting so the history triggers (Step 5) can record it.
--   ACTIONS_PKG (new)    : every action a user can do through the chatbot. Each one checks the role
--                          first (rules 5 and 6), then the business rules, and stops with a clear
--                          message if something is not allowed.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).
--
-- Error codes
--   -20001 unknown user            -20002 inactive account          -20003 role not allowed
--   -20020 growth % not 5-500      -20021 start year not < end year -20022 year outside 2014-2025
--   -20023 threshold not yours / not found
--   -20030 product does not exist  -20031 decision note empty       -20032 priority not yours / not found
--   -20033 product already a priority
--   -20040 already in watchlist    -20041 not in your watchlist
--   -20050 username already exists -20051 unknown role              -20052 cannot deactivate yourself
--   -20053 target user not found   -20054 active flag must be Y or N
--   -20055 username format wrong   -20056 role cannot be self-chosen -20057 full name missing

------------------------------------------------------------------------------
-- 1. ACCESS_PKG, updated
------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE access_pkg AS

  e_unknown_user   EXCEPTION;
  e_inactive_user  EXCEPTION;
  e_not_allowed    EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_unknown_user,  -20001);
  PRAGMA EXCEPTION_INIT(e_inactive_user, -20002);
  PRAGMA EXCEPTION_INIT(e_not_allowed,   -20003);

  -- Rules 5 and 6: the user must exist, be active and have one of the allowed roles.
  -- p_allowed_roles is a comma-separated list, e.g. 'POLICYMAKER,DATABASE_MANAGER'.
  -- Returns the user's id.
  FUNCTION require_role (p_username      IN app_users.username%TYPE,
                         p_allowed_roles IN VARCHAR2) RETURN app_users.user_id%TYPE;

  -- Rule 6 only: any role, but the account must exist and be active (used for questions).
  FUNCTION require_active (p_username IN app_users.username%TYPE) RETURN app_users.user_id%TYPE;

  -- The user who passed the last check in this session (read by the history triggers).
  FUNCTION current_user_id RETURN app_users.user_id%TYPE;

  -- Forgets the acting user (used before self-registration, when nobody is signed in yet).
  PROCEDURE clear_current_user;

END access_pkg;
/

CREATE OR REPLACE PACKAGE BODY access_pkg AS

  g_user_id app_users.user_id%TYPE;   -- package variable: who is acting in this session

  -- Looks the user up and applies rule 6. Shared by both public functions.
  PROCEDURE find_active_user (p_username  IN  app_users.username%TYPE,
                              p_user_id   OUT app_users.user_id%TYPE,
                              p_role_name OUT roles.role_name%TYPE) IS
    l_is_active app_users.is_active%TYPE;
  BEGIN
    SELECT u.user_id, u.is_active, r.role_name
    INTO   p_user_id, l_is_active, p_role_name
    FROM   app_users u
    JOIN   roles r ON r.role_id = u.role_id
    WHERE  u.username = LOWER(TRIM(p_username));

    IF l_is_active = 'N' THEN
      RAISE_APPLICATION_ERROR(-20002,
        'Account "' || p_username || '" is inactive and cannot perform any action.');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001, 'Unknown user "' || p_username || '".');
  END find_active_user;

  FUNCTION require_role (p_username      IN app_users.username%TYPE,
                         p_allowed_roles IN VARCHAR2) RETURN app_users.user_id%TYPE IS
    l_user_id   app_users.user_id%TYPE;
    l_role_name roles.role_name%TYPE;
  BEGIN
    find_active_user(p_username, l_user_id, l_role_name);

    IF INSTR(',' || REPLACE(UPPER(p_allowed_roles), ' ') || ',', ',' || l_role_name || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20003,
        'Action not allowed: "' || p_username || '" is a ' || l_role_name ||
        '. Only ' || REPLACE(p_allowed_roles, ',', ' or ') || ' can do this.');
    END IF;

    g_user_id := l_user_id;
    RETURN l_user_id;
  END require_role;

  FUNCTION require_active (p_username IN app_users.username%TYPE) RETURN app_users.user_id%TYPE IS
    l_user_id   app_users.user_id%TYPE;
    l_role_name roles.role_name%TYPE;
  BEGIN
    find_active_user(p_username, l_user_id, l_role_name);
    g_user_id := l_user_id;
    RETURN l_user_id;
  END require_active;

  FUNCTION current_user_id RETURN app_users.user_id%TYPE IS
  BEGIN
    RETURN g_user_id;
  END current_user_id;

  PROCEDURE clear_current_user IS
  BEGIN
    g_user_id := NULL;
  END clear_current_user;

END access_pkg;
/

------------------------------------------------------------------------------
-- 2. ACTIONS_PKG specification
------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE actions_pkg AS

  c_min_growth CONSTANT NUMBER := 5;     -- rule 4
  c_max_growth CONSTANT NUMBER := 500;   -- rule 4

  -- Policymaker (and database manager) actions
  PROCEDURE set_threshold    (p_username     IN  VARCHAR2,
                              p_growth_pct   IN  NUMBER,
                              p_start_year   IN  NUMBER,
                              p_end_year     IN  NUMBER,
                              p_threshold_id OUT NUMBER);
  PROCEDURE remove_threshold (p_username     IN  VARCHAR2,
                              p_threshold_id IN  NUMBER);
  PROCEDURE mark_priority    (p_username     IN  VARCHAR2,
                              p_hs_code      IN  VARCHAR2,
                              p_note         IN  VARCHAR2);
  PROCEDURE remove_priority  (p_username     IN  VARCHAR2,
                              p_hs_code      IN  VARCHAR2);

  -- Local manufacturer (and database manager) actions
  PROCEDURE add_to_watchlist      (p_username IN VARCHAR2, p_hs_code IN VARCHAR2);
  PROCEDURE remove_from_watchlist (p_username IN VARCHAR2, p_hs_code IN VARCHAR2);

  -- Database manager actions
  PROCEDURE create_user     (p_username     IN VARCHAR2,
                             p_new_username IN VARCHAR2,
                             p_full_name    IN VARCHAR2,
                             p_role_name    IN VARCHAR2);
  PROCEDURE set_user_active (p_username        IN VARCHAR2,
                             p_target_username IN VARCHAR2,
                             p_active          IN VARCHAR2);

  -- Anyone: a new person creates their own account (active immediately).
  -- Only POLICYMAKER or LOCAL_MANUFACTURER can be chosen; a DATABASE_MANAGER is created only by a manager.
  PROCEDURE register_self   (p_new_username IN  VARCHAR2,
                             p_full_name    IN  VARCHAR2,
                             p_role_name    IN  VARCHAR2);

END actions_pkg;
/

------------------------------------------------------------------------------
-- 3. ACTIONS_PKG body
------------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY actions_pkg AS

  c_policy_roles CONSTANT VARCHAR2(50) := 'POLICYMAKER,DATABASE_MANAGER';
  c_maker_roles  CONSTANT VARCHAR2(50) := 'LOCAL_MANUFACTURER,DATABASE_MANAGER';
  c_admin_roles  CONSTANT VARCHAR2(50) := 'DATABASE_MANAGER';

  -- Stops with -20030 if the product code is not in PRODUCTS
  PROCEDURE check_product (p_hs_code IN VARCHAR2) IS
    l_count NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_count FROM products WHERE hs_code = TRIM(p_hs_code);
    IF l_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20030,
        'Product "' || p_hs_code || '" does not exist. Use a 4-digit HS code from the data, e.g. 0901 for coffee.');
    END IF;
  END check_product;

  ----------------------------------------------------------------------------
  -- Thresholds (rule 4)
  ----------------------------------------------------------------------------
  PROCEDURE set_threshold (p_username     IN  VARCHAR2,
                           p_growth_pct   IN  NUMBER,
                           p_start_year   IN  NUMBER,
                           p_end_year     IN  NUMBER,
                           p_threshold_id OUT NUMBER) IS
    l_user_id NUMBER;
  BEGIN
    l_user_id := access_pkg.require_role(p_username, c_policy_roles);

    IF p_growth_pct IS NULL OR p_growth_pct NOT BETWEEN c_min_growth AND c_max_growth THEN
      RAISE_APPLICATION_ERROR(-20020,
        'The growth threshold must be between ' || c_min_growth || '% and ' || c_max_growth ||
        '%. You entered ' || NVL(TO_CHAR(p_growth_pct), 'nothing') || '.');
    END IF;

    IF p_start_year IS NULL OR p_end_year IS NULL
       OR p_start_year NOT BETWEEN load_pkg.c_first_year AND load_pkg.c_last_year
       OR p_end_year   NOT BETWEEN load_pkg.c_first_year AND load_pkg.c_last_year THEN
      RAISE_APPLICATION_ERROR(-20022,
        'Both years must be between ' || load_pkg.c_first_year || ' and ' || load_pkg.c_last_year || '.');
    END IF;

    IF p_start_year >= p_end_year THEN
      RAISE_APPLICATION_ERROR(-20021,
        'The start year (' || p_start_year || ') must be earlier than the end year (' || p_end_year || ').');
    END IF;

    INSERT INTO alert_thresholds (user_id, growth_pct, start_year, end_year)
    VALUES (l_user_id, p_growth_pct, p_start_year, p_end_year)
    RETURNING threshold_id INTO p_threshold_id;

    COMMIT;
  END set_threshold;

  PROCEDURE remove_threshold (p_username IN VARCHAR2, p_threshold_id IN NUMBER) IS
    l_user_id NUMBER;
  BEGIN
    l_user_id := access_pkg.require_role(p_username, c_policy_roles);

    -- Own only: the threshold must belong to this user
    DELETE FROM alert_thresholds
    WHERE  threshold_id = p_threshold_id
    AND    user_id      = l_user_id;

    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20023,
        'Threshold ' || p_threshold_id || ' was not found among your thresholds. You can only remove your own.');
    END IF;

    COMMIT;
  END remove_threshold;

  ----------------------------------------------------------------------------
  -- Priorities
  ----------------------------------------------------------------------------
  PROCEDURE mark_priority (p_username IN VARCHAR2, p_hs_code IN VARCHAR2, p_note IN VARCHAR2) IS
    l_user_id  NUMBER;
    l_owner    app_users.username%TYPE;
  BEGIN
    l_user_id := access_pkg.require_role(p_username, c_policy_roles);
    check_product(p_hs_code);

    IF TRIM(p_note) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20031, 'A decision note is required when marking a priority product.');
    END IF;

    -- No duplicates: a product can be a priority only once
    BEGIN
      SELECT u.username INTO l_owner
      FROM   priority_products p
      JOIN   app_users u ON u.user_id = p.user_id
      WHERE  p.hs_code = TRIM(p_hs_code);

      RAISE_APPLICATION_ERROR(-20033,
        'Product ' || p_hs_code || ' is already a priority (marked by "' || l_owner || '").');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        NULL;   -- not marked yet, carry on
    END;

    INSERT INTO priority_products (hs_code, user_id, decision_note)
    VALUES (TRIM(p_hs_code), l_user_id, TRIM(p_note));

    COMMIT;
  END mark_priority;

  PROCEDURE remove_priority (p_username IN VARCHAR2, p_hs_code IN VARCHAR2) IS
    l_user_id NUMBER;
  BEGIN
    l_user_id := access_pkg.require_role(p_username, c_policy_roles);

    DELETE FROM priority_products
    WHERE  hs_code = TRIM(p_hs_code)
    AND    user_id = l_user_id;

    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20032,
        'Product ' || p_hs_code || ' is not one of your priorities. You can only remove your own.');
    END IF;

    COMMIT;
  END remove_priority;

  ----------------------------------------------------------------------------
  -- Watchlist
  ----------------------------------------------------------------------------
  PROCEDURE add_to_watchlist (p_username IN VARCHAR2, p_hs_code IN VARCHAR2) IS
    l_user_id NUMBER;
    l_count   NUMBER;
  BEGIN
    l_user_id := access_pkg.require_role(p_username, c_maker_roles);
    check_product(p_hs_code);

    -- No duplicates in one user's watchlist
    SELECT COUNT(*) INTO l_count
    FROM   watchlist
    WHERE  user_id = l_user_id AND hs_code = TRIM(p_hs_code);

    IF l_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20040, 'Product ' || p_hs_code || ' is already in your watchlist.');
    END IF;

    INSERT INTO watchlist (user_id, hs_code) VALUES (l_user_id, TRIM(p_hs_code));
    COMMIT;
  END add_to_watchlist;

  PROCEDURE remove_from_watchlist (p_username IN VARCHAR2, p_hs_code IN VARCHAR2) IS
    l_user_id NUMBER;
  BEGIN
    l_user_id := access_pkg.require_role(p_username, c_maker_roles);

    DELETE FROM watchlist
    WHERE  user_id = l_user_id AND hs_code = TRIM(p_hs_code);

    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20041, 'Product ' || p_hs_code || ' is not in your watchlist.');
    END IF;

    COMMIT;
  END remove_from_watchlist;

  ----------------------------------------------------------------------------
  -- Accounts (database manager)
  ----------------------------------------------------------------------------
  PROCEDURE create_user (p_username     IN VARCHAR2,
                         p_new_username IN VARCHAR2,
                         p_full_name    IN VARCHAR2,
                         p_role_name    IN VARCHAR2) IS
    l_admin_id NUMBER;
    l_role_id  roles.role_id%TYPE;
    l_count    NUMBER;
  BEGIN
    l_admin_id := access_pkg.require_role(p_username, c_admin_roles);

    SELECT COUNT(*) INTO l_count FROM app_users WHERE username = LOWER(TRIM(p_new_username));
    IF l_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20050, 'Username "' || p_new_username || '" already exists.');
    END IF;

    BEGIN
      SELECT role_id INTO l_role_id FROM roles WHERE role_name = UPPER(TRIM(p_role_name));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20051,
          'Unknown role "' || p_role_name || '". Use DATABASE_MANAGER, POLICYMAKER or LOCAL_MANUFACTURER.');
    END;

    INSERT INTO app_users (username, full_name, role_id)
    VALUES (LOWER(TRIM(p_new_username)), TRIM(p_full_name), l_role_id);

    COMMIT;
  END create_user;

  PROCEDURE set_user_active (p_username        IN VARCHAR2,
                             p_target_username IN VARCHAR2,
                             p_active          IN VARCHAR2) IS
    l_admin_id  NUMBER;
    l_target_id NUMBER;
  BEGIN
    l_admin_id := access_pkg.require_role(p_username, c_admin_roles);

    IF UPPER(p_active) NOT IN ('Y', 'N') OR p_active IS NULL THEN
      RAISE_APPLICATION_ERROR(-20054, 'The active flag must be Y or N.');
    END IF;

    BEGIN
      SELECT user_id INTO l_target_id FROM app_users WHERE username = LOWER(TRIM(p_target_username));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20053, 'User "' || p_target_username || '" does not exist.');
    END;

    -- Rule 6: the database manager cannot deactivate their own account
    IF l_target_id = l_admin_id AND UPPER(p_active) = 'N' THEN
      RAISE_APPLICATION_ERROR(-20052, 'You cannot deactivate your own account.');
    END IF;

    UPDATE app_users SET is_active = UPPER(p_active) WHERE user_id = l_target_id;
    COMMIT;
  END set_user_active;

  PROCEDURE register_self (p_new_username IN VARCHAR2,
                           p_full_name    IN VARCHAR2,
                           p_role_name    IN VARCHAR2) IS
    c_self_roles CONSTANT VARCHAR2(50) := 'POLICYMAKER,LOCAL_MANUFACTURER';
    l_username VARCHAR2(200) := LOWER(TRIM(SUBSTR(p_new_username, 1, 200)));
    l_role     VARCHAR2(200) := UPPER(TRIM(SUBSTR(p_role_name, 1, 200)));
    l_role_id  roles.role_id%TYPE;
    l_count    NUMBER;
  BEGIN
    -- Username: starts with a letter, then letters, digits or _, 3 to 20 characters in total
    IF l_username IS NULL OR NOT REGEXP_LIKE(l_username, '^[a-z][a-z0-9_]{2,19}$') THEN
      RAISE_APPLICATION_ERROR(-20055,
        'Username "' || p_new_username || '" is not valid. Use 3-20 characters: a letter first, then letters, '
        || 'digits or _ (for example "jmugisha").');
    END IF;

    IF TRIM(p_full_name) IS NULL OR LENGTH(TRIM(p_full_name)) NOT BETWEEN 3 AND 100 THEN
      RAISE_APPLICATION_ERROR(-20057, 'Please enter your full name (3 to 100 characters).');
    END IF;

    SELECT COUNT(*) INTO l_count FROM app_users WHERE username = l_username;
    IF l_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20050, 'Username "' || l_username || '" already exists. Choose another one.');
    END IF;

    -- A person may only choose policymaker or local manufacturer for themselves
    IF l_role IS NULL OR INSTR(',' || c_self_roles || ',', ',' || l_role || ',') = 0 THEN
      RAISE_APPLICATION_ERROR(-20056,
        'You cannot register yourself as "' || p_role_name || '". Choose POLICYMAKER or LOCAL_MANUFACTURER; '
        || 'a DATABASE_MANAGER account can only be created by an existing database manager.');
    END IF;
    SELECT role_id INTO l_role_id FROM roles WHERE role_name = l_role;

    -- Nobody is signed in yet, so the history trigger records the new user as the one who did it
    access_pkg.clear_current_user;
    INSERT INTO app_users (username, full_name, role_id, is_active)
    VALUES (l_username, TRIM(p_full_name), l_role_id, 'Y');
    COMMIT;
  END register_self;

END actions_pkg;
/

SHOW ERRORS PACKAGE access_pkg
SHOW ERRORS PACKAGE BODY access_pkg
SHOW ERRORS PACKAGE actions_pkg
SHOW ERRORS PACKAGE BODY actions_pkg

-- LOAD_PKG uses ACCESS_PKG, so recompile it to be sure it is still valid
ALTER PACKAGE load_pkg COMPILE;
ALTER PACKAGE load_pkg COMPILE BODY;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY')
ORDER  BY object_name, object_type;
