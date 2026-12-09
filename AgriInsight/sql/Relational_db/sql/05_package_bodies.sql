-- =====================================================================
-- 05_package_bodies.sql  –  AgriInsight Rwanda package bodies
-- Run as AGRI (via install.sql), after 03_package_specs.sql and 04_views.sql.
-- Note for maintainers: any function used inside a SQL statement must be
-- declared in the package SPEC (private functions cannot be used in SQL,
-- PLS-00231). Private helpers below are only called from PL/SQL.
-- =====================================================================

-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY AGRI_UTIL_PKG AS

    FUNCTION YN (p_code IN NUMBER) RETURN VARCHAR2 DETERMINISTIC IS
    BEGIN
        RETURN CASE p_code WHEN 1 THEN 'Y' WHEN 2 THEN 'N' END;
    END YN;

    FUNCTION SQM_TO_HA (p_sqm IN NUMBER) RETURN NUMBER DETERMINISTIC IS
    BEGIN
        IF p_sqm IS NULL OR p_sqm < 0 THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_sqm / 10000, 6);
    END SQM_TO_HA;

    FUNCTION SHARE_AREA_HA (p_plot_area_sqm IN NUMBER, p_share_pct IN NUMBER) RETURN NUMBER DETERMINISTIC IS
    BEGIN
        IF p_plot_area_sqm IS NULL OR p_share_pct IS NULL OR p_plot_area_sqm <= 0
           OR p_share_pct < 0 OR p_share_pct > 100 THEN
            RETURN NULL;
        END IF;
        RETURN ROUND(p_plot_area_sqm * p_share_pct / 100 / 10000, 6);
    END SHARE_AREA_HA;

    FUNCTION CALC_YIELD_KG_HA (p_harvest_kg IN NUMBER, p_area_ha IN NUMBER) RETURN NUMBER DETERMINISTIC IS
    BEGIN
        IF p_harvest_kg IS NULL OR p_harvest_kg < 0 OR p_area_ha IS NULL OR p_area_ha <= 0 THEN
            RETURN NULL;                      -- rule 15
        END IF;
        RETURN ROUND(p_harvest_kg / p_area_ha, 2);   -- rule 13
    END CALC_YIELD_KG_HA;

    FUNCTION NON_NEGATIVE (p_value IN NUMBER) RETURN NUMBER DETERMINISTIC IS
    BEGIN
        RETURN CASE WHEN p_value < 0 THEN NULL ELSE p_value END;
    END NON_NEGATIVE;

    FUNCTION FARMER_CODE_FOR_HH (p_hhid IN NUMBER) RETURN VARCHAR2 DETERMINISTIC IS
    BEGIN
        RETURN 'FRM-' || TO_CHAR(p_hhid);
    END FARMER_CODE_FOR_HH;

    FUNCTION FARM_CODE_FOR_HH (p_hhid IN NUMBER) RETURN VARCHAR2 DETERMINISTIC IS
    BEGIN
        RETURN 'FARM-' || TO_CHAR(p_hhid);
    END FARM_CODE_FOR_HH;

    FUNCTION PLOT_CODE_FOR_HH (p_hhid IN NUMBER, p_plot_no IN NUMBER) RETURN VARCHAR2 DETERMINISTIC IS
    BEGIN
        RETURN 'PLT-' || TO_CHAR(p_hhid) || '-' || LPAD(TO_CHAR(p_plot_no), 3, '0');
    END PLOT_CODE_FOR_HH;

END AGRI_UTIL_PKG;
/

-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY AGRI_SEC_PKG AS

    g_username  VARCHAR2(60);
    g_user_id   NUMBER;
    g_role      VARCHAR2(20);
    g_level     NUMBER;
    g_system    VARCHAR2(128);
    g_audit     BOOLEAN := TRUE;

    FUNCTION is_owner_session RETURN BOOLEAN IS
    BEGIN
        RETURN SYS_CONTEXT('USERENV', 'SESSION_USER') = $$PLSQL_UNIT_OWNER;
    END is_owner_session;

    FUNCTION actor_level RETURN NUMBER IS
    BEGIN
        IF g_system IS NOT NULL THEN
            RETURN 99;
        ELSIF g_username IS NOT NULL THEN
            RETURN g_level;
        ELSIF is_owner_session THEN
            RETURN 99;                         -- schema owner in SQL Developer
        ELSE
            RETURN 0;                          -- application session without an actor
        END IF;
    END actor_level;

    FUNCTION role_level_of (p_role IN VARCHAR2) RETURN NUMBER IS
        v_level NUMBER;
    BEGIN
        SELECT ROLE_LEVEL INTO v_level FROM APP_ROLE WHERE ROLE_CODE = UPPER(TRIM(p_role));
        RETURN v_level;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20102, 'Unknown role: ' || p_role);
    END role_level_of;

    PROCEDURE CLEAR_ACTOR IS
    BEGIN
        g_username := NULL;
        g_user_id  := NULL;
        g_role     := NULL;
        g_level    := NULL;
        DBMS_SESSION.CLEAR_IDENTIFIER;
    END CLEAR_ACTOR;

    PROCEDURE SET_ACTOR (p_username IN VARCHAR2) IS
        v_name VARCHAR2(60) := LOWER(TRIM(p_username));
    BEGIN
        CLEAR_ACTOR;
        SELECT u.USER_ID, u.ROLE_CODE, r.ROLE_LEVEL
          INTO g_user_id, g_role, g_level
          FROM APP_USER u JOIN APP_ROLE r ON r.ROLE_CODE = u.ROLE_CODE
         WHERE u.USERNAME = v_name AND u.IS_ACTIVE = 'Y';
        g_username := v_name;
        DBMS_SESSION.SET_IDENTIFIER(v_name);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            CLEAR_ACTOR;
            RAISE_APPLICATION_ERROR(-20100, 'Unknown or inactive user: ' || v_name);
    END SET_ACTOR;

    PROCEDURE SET_SYSTEM_ACTOR (p_name IN VARCHAR2) IS
    BEGIN
        IF p_name IS NOT NULL AND actor_level < role_level_of(C_ADMINISTRATOR) THEN
            RAISE_APPLICATION_ERROR(-20101, 'Access denied: only an administrator can start a system job');
        END IF;
        g_system := p_name;
    END SET_SYSTEM_ACTOR;

    FUNCTION CURRENT_ACTOR RETURN VARCHAR2 IS
    BEGIN
        RETURN COALESCE(g_system, g_username, SYS_CONTEXT('USERENV', 'SESSION_USER'));
    END CURRENT_ACTOR;

    FUNCTION ACTOR_USER_ID RETURN NUMBER IS
    BEGIN
        RETURN g_user_id;
    END ACTOR_USER_ID;

    FUNCTION ACTOR_ROLE RETURN VARCHAR2 IS
    BEGIN
        IF g_system IS NOT NULL OR (g_username IS NULL AND is_owner_session) THEN
            RETURN 'SYSTEM';
        END IF;
        RETURN g_role;
    END ACTOR_ROLE;

    FUNCTION HAS_ROLE (p_min_role IN VARCHAR2) RETURN BOOLEAN IS
    BEGIN
        RETURN actor_level >= role_level_of(p_min_role);
    END HAS_ROLE;

    FUNCTION HAS_ROLE_YN (p_min_role IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        IF HAS_ROLE(p_min_role) THEN
            RETURN 'Y';
        END IF;
        RETURN 'N';
    END HAS_ROLE_YN;

    PROCEDURE ASSERT_ROLE (p_min_role IN VARCHAR2) IS
    BEGIN
        IF NOT HAS_ROLE(p_min_role) THEN
            RAISE_APPLICATION_ERROR(-20101, 'Access denied: ' || CURRENT_ACTOR ||
                                    ' needs the role ' || UPPER(p_min_role));
        END IF;
    END ASSERT_ROLE;

    FUNCTION AUDIT_ENABLED RETURN BOOLEAN IS
    BEGIN
        RETURN g_audit;
    END AUDIT_ENABLED;

    PROCEDURE SET_AUDIT (p_enabled IN BOOLEAN) IS
    BEGIN
        IF NOT NVL(p_enabled, TRUE) THEN
            ASSERT_ROLE(C_ADMINISTRATOR);
        END IF;
        g_audit := NVL(p_enabled, TRUE);
    END SET_AUDIT;

    PROCEDURE check_password_hash (p_hash IN VARCHAR2) IS
    BEGIN
        IF p_hash IS NULL OR LENGTH(p_hash) < 20 THEN
            RAISE_APPLICATION_ERROR(-20104, 'A password hash from the backend is required (plain passwords are not stored)');
        END IF;
    END check_password_hash;

    PROCEDURE insert_user (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_email IN VARCHAR2,
                           p_password_hash IN VARCHAR2, p_role_code IN VARCHAR2, o_user_id OUT NUMBER) IS
    BEGIN
        IF TRIM(p_username) IS NULL OR TRIM(p_full_name) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20107, 'Username and full name are required');
        END IF;
        check_password_hash(p_password_hash);
        INSERT INTO APP_USER (USERNAME, FULL_NAME, EMAIL, PASSWORD_HASH, ROLE_CODE)
        VALUES (LOWER(TRIM(p_username)), TRIM(p_full_name), LOWER(TRIM(p_email)), p_password_hash, p_role_code)
        RETURNING USER_ID INTO o_user_id;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(-20103, 'Username or e-mail is already registered');
    END insert_user;

    PROCEDURE REGISTER_USER (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_email IN VARCHAR2,
                             p_password_hash IN VARCHAR2, o_user_id OUT NUMBER) IS
    BEGIN
        SAVEPOINT sp_register_user;
        insert_user(p_username, p_full_name, p_email, p_password_hash, C_GENERAL_USER, o_user_id);
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_register_user;
            RAISE;
    END REGISTER_USER;

    PROCEDURE CREATE_USER (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_email IN VARCHAR2,
                           p_password_hash IN VARCHAR2, p_role_code IN VARCHAR2, o_user_id OUT NUMBER) IS
        v_dummy NUMBER;
    BEGIN
        SAVEPOINT sp_create_user;
        ASSERT_ROLE(C_ADMINISTRATOR);
        v_dummy := role_level_of(p_role_code);          -- validates the role
        insert_user(p_username, p_full_name, p_email, p_password_hash, UPPER(TRIM(p_role_code)), o_user_id);
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_create_user;
            RAISE;
    END CREATE_USER;

    PROCEDURE ensure_another_admin (p_username IN VARCHAR2) IS
        v_admins NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_admins
          FROM APP_USER
         WHERE ROLE_CODE = C_ADMINISTRATOR AND IS_ACTIVE = 'Y' AND USERNAME <> LOWER(TRIM(p_username));
        IF v_admins = 0 THEN
            RAISE_APPLICATION_ERROR(-20106, 'At least one active administrator must remain');
        END IF;
    END ensure_another_admin;

    PROCEDURE CHANGE_ROLE (p_username IN VARCHAR2, p_role_code IN VARCHAR2) IS
        v_dummy   NUMBER;
        v_current VARCHAR2(20);
    BEGIN
        SAVEPOINT sp_change_role;
        ASSERT_ROLE(C_ADMINISTRATOR);
        v_dummy := role_level_of(p_role_code);
        BEGIN
            SELECT ROLE_CODE INTO v_current FROM APP_USER WHERE USERNAME = LOWER(TRIM(p_username));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20105, 'User not found: ' || p_username);
        END;
        IF v_current = C_ADMINISTRATOR AND UPPER(TRIM(p_role_code)) <> C_ADMINISTRATOR THEN
            ensure_another_admin(p_username);
        END IF;
        UPDATE APP_USER SET ROLE_CODE = UPPER(TRIM(p_role_code)) WHERE USERNAME = LOWER(TRIM(p_username));
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_change_role;
            RAISE;
    END CHANGE_ROLE;

    PROCEDURE SET_ACTIVE (p_username IN VARCHAR2, p_active IN VARCHAR2) IS
        v_role VARCHAR2(20);
    BEGIN
        SAVEPOINT sp_set_active;
        ASSERT_ROLE(C_ADMINISTRATOR);
        IF UPPER(p_active) NOT IN ('Y', 'N') OR p_active IS NULL THEN
            RAISE_APPLICATION_ERROR(-20108, 'Active flag must be Y or N');
        END IF;
        BEGIN
            SELECT ROLE_CODE INTO v_role FROM APP_USER WHERE USERNAME = LOWER(TRIM(p_username));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20105, 'User not found: ' || p_username);
        END;
        IF v_role = C_ADMINISTRATOR AND UPPER(p_active) = 'N' THEN
            ensure_another_admin(p_username);
        END IF;
        UPDATE APP_USER SET IS_ACTIVE = UPPER(p_active) WHERE USERNAME = LOWER(TRIM(p_username));
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_set_active;
            RAISE;
    END SET_ACTIVE;

    PROCEDURE SET_PASSWORD_HASH (p_username IN VARCHAR2, p_password_hash IN VARCHAR2) IS
    BEGIN
        SAVEPOINT sp_set_pwd;
        IF NOT (LOWER(TRIM(p_username)) = g_username OR HAS_ROLE(C_ADMINISTRATOR)) THEN
            RAISE_APPLICATION_ERROR(-20101, 'Access denied: you can only change your own password');
        END IF;
        check_password_hash(p_password_hash);
        UPDATE APP_USER SET PASSWORD_HASH = p_password_hash, FAILED_LOGINS = 0
         WHERE USERNAME = LOWER(TRIM(p_username));
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20105, 'User not found: ' || p_username);
        END IF;
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_set_pwd;
            RAISE;
    END SET_PASSWORD_HASH;

    FUNCTION GET_LOGIN_INFO (p_username IN VARCHAR2) RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        OPEN c FOR
            SELECT u.USER_ID, u.USERNAME, u.FULL_NAME, u.PASSWORD_HASH, u.ROLE_CODE, u.IS_ACTIVE, u.FAILED_LOGINS
              FROM APP_USER u
             WHERE u.USERNAME = LOWER(TRIM(p_username));
        RETURN c;
    END GET_LOGIN_INFO;

    PROCEDURE RECORD_LOGIN (p_username IN VARCHAR2, p_success IN VARCHAR2) IS
    BEGIN
        IF UPPER(p_success) = 'Y' THEN
            UPDATE APP_USER SET LAST_LOGIN_AT = SYSTIMESTAMP, FAILED_LOGINS = 0
             WHERE USERNAME = LOWER(TRIM(p_username));
        ELSE
            UPDATE APP_USER SET FAILED_LOGINS = LEAST(FAILED_LOGINS + 1, 999)
             WHERE USERNAME = LOWER(TRIM(p_username));
        END IF;
        COMMIT;
    END RECORD_LOGIN;

END AGRI_SEC_PKG;
/

-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY AGRI_AUDIT_PKG AS

    PROCEDURE write_entry (p_table IN VARCHAR2, p_record_id IN NUMBER, p_record_code IN VARCHAR2,
                           p_action IN VARCHAR2, p_column IN VARCHAR2, p_old IN VARCHAR2, p_new IN VARCHAR2) IS
        v_actor VARCHAR2(128) := AGRI_SEC_PKG.CURRENT_ACTOR;
    BEGIN
        INSERT INTO AUDIT_LOG (TABLE_NAME, RECORD_ID, RECORD_CODE, ACTION, COLUMN_NAME, OLD_VALUE, NEW_VALUE, CHANGED_BY)
        VALUES (p_table, p_record_id, SUBSTR(p_record_code, 1, 80), p_action, p_column,
                SUBSTR(p_old, 1, 4000), SUBSTR(p_new, 1, 4000), v_actor);
    END write_entry;

    PROCEDURE LOG_ROW (p_table IN VARCHAR2, p_record_id IN NUMBER, p_record_code IN VARCHAR2, p_action IN VARCHAR2) IS
    BEGIN
        write_entry(p_table, p_record_id, p_record_code, p_action, NULL, NULL, NULL);
    END LOG_ROW;

    PROCEDURE LOG_COL (p_table IN VARCHAR2, p_record_id IN NUMBER, p_record_code IN VARCHAR2,
                       p_column IN VARCHAR2, p_old IN VARCHAR2, p_new IN VARCHAR2) IS
    BEGIN
        IF (p_old IS NULL AND p_new IS NOT NULL) OR (p_old IS NOT NULL AND p_new IS NULL) OR p_old <> p_new THEN
            write_entry(p_table, p_record_id, p_record_code, 'UPDATE', p_column, p_old, p_new);
        END IF;
    END LOG_COL;

    PROCEDURE LOG_COL (p_table IN VARCHAR2, p_record_id IN NUMBER, p_record_code IN VARCHAR2,
                       p_column IN VARCHAR2, p_old IN NUMBER, p_new IN NUMBER) IS
    BEGIN
        IF (p_old IS NULL AND p_new IS NOT NULL) OR (p_old IS NOT NULL AND p_new IS NULL) OR p_old <> p_new THEN
            write_entry(p_table, p_record_id, p_record_code, 'UPDATE', p_column, TO_CHAR(p_old), TO_CHAR(p_new));
        END IF;
    END LOG_COL;

    PROCEDURE LOG_COL (p_table IN VARCHAR2, p_record_id IN NUMBER, p_record_code IN VARCHAR2,
                       p_column IN VARCHAR2, p_old IN DATE, p_new IN DATE) IS
    BEGIN
        IF (p_old IS NULL AND p_new IS NOT NULL) OR (p_old IS NOT NULL AND p_new IS NULL) OR p_old <> p_new THEN
            write_entry(p_table, p_record_id, p_record_code, 'UPDATE', p_column,
                        TO_CHAR(p_old, 'YYYY-MM-DD HH24:MI:SS'), TO_CHAR(p_new, 'YYYY-MM-DD HH24:MI:SS'));
        END IF;
    END LOG_COL;

    PROCEDURE LOG_EVENT (p_table IN VARCHAR2, p_action IN VARCHAR2, p_message IN VARCHAR2) IS
    BEGIN
        write_entry(p_table, NULL, NULL, p_action, NULL, NULL, p_message);
    END LOG_EVENT;

END AGRI_AUDIT_PKG;
/

-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY AGRI_DATA_PKG AS

    g_autocommit BOOLEAN := TRUE;

    PROCEDURE finish IS
    BEGIN
        IF g_autocommit THEN
            COMMIT;
        END IF;
    END finish;

    -- Turn common Oracle errors into readable application errors.
    -- Returns normally for other errors, so the caller re-raises the original.
    PROCEDURE map_error (p_code IN NUMBER, p_message IN VARCHAR2) IS
    BEGIN
        IF p_code = -1 THEN
            RAISE_APPLICATION_ERROR(-20201, 'Duplicate record (rule 11 / unique identifier): ' || p_message);
        ELSIF p_code = -2290 THEN
            RAISE_APPLICATION_ERROR(-20202, 'Business rule violated: ' || p_message);
        ELSIF p_code = -2291 THEN
            RAISE_APPLICATION_ERROR(-20203, 'Referenced record does not exist (rule 6): ' || p_message);
        ELSIF p_code = -2292 THEN
            RAISE_APPLICATION_ERROR(-20204, 'Record is still used by other records: ' || p_message);
        ELSIF p_code = -1400 THEN
            RAISE_APPLICATION_ERROR(-20205, 'Required value missing: ' || p_message);
        END IF;
    END map_error;

    PROCEDURE check_yn (p_value IN VARCHAR2, p_name IN VARCHAR2) IS
    BEGIN
        IF p_value IS NOT NULL AND p_value NOT IN ('Y', 'N') THEN
            RAISE_APPLICATION_ERROR(-20206, p_name || ' must be Y or N');
        END IF;
    END check_yn;

    PROCEDURE REGISTER_FARMER (p_full_name IN VARCHAR2, p_sex IN VARCHAR2, p_district_id IN NUMBER,
                               p_phone IN VARCHAR2 DEFAULT NULL, p_age IN NUMBER DEFAULT NULL,
                               o_farmer_id OUT NUMBER, o_farmer_code OUT VARCHAR2) IS
        v_code VARCHAR2(20);
    BEGIN
        SAVEPOINT sp_register_farmer;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        IF TRIM(p_full_name) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20207, 'Farmer name is required');
        END IF;
        v_code := 'FRM-A' || LPAD(TO_CHAR(FARMER_CODE_SEQ.NEXTVAL), 6, '0');      -- rule 1
        INSERT INTO FARMER (FARMER_CODE, FULL_NAME, SEX, AGE_AT_SURVEY, PHONE, DISTRICT_ID)
        VALUES (v_code, TRIM(p_full_name), UPPER(p_sex), p_age, p_phone, p_district_id)
        RETURNING FARMER_ID INTO o_farmer_id;
        o_farmer_code := v_code;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_register_farmer;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END REGISTER_FARMER;

    PROCEDURE UPDATE_FARMER (p_farmer_id IN NUMBER, p_full_name IN VARCHAR2, p_sex IN VARCHAR2,
                             p_district_id IN NUMBER, p_phone IN VARCHAR2 DEFAULT NULL, p_age IN NUMBER DEFAULT NULL) IS
    BEGIN
        SAVEPOINT sp_update_farmer;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        UPDATE FARMER
           SET FULL_NAME = TRIM(p_full_name), SEX = UPPER(p_sex), DISTRICT_ID = p_district_id,
               PHONE = p_phone, AGE_AT_SURVEY = p_age
         WHERE FARMER_ID = p_farmer_id;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20208, 'Farmer not found: ' || p_farmer_id);
        END IF;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_update_farmer;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END UPDATE_FARMER;

    PROCEDURE REGISTER_FARM (p_farmer_id IN NUMBER, p_farm_name IN VARCHAR2, p_district_id IN NUMBER,
                             p_total_land_ha IN NUMBER DEFAULT NULL,
                             o_farm_id OUT NUMBER, o_farm_code OUT VARCHAR2) IS
        v_code VARCHAR2(25);
    BEGIN
        SAVEPOINT sp_register_farm;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        v_code := 'FARM-A' || LPAD(TO_CHAR(FARM_CODE_SEQ.NEXTVAL), 6, '0');      -- rule 3
        INSERT INTO FARM (FARM_CODE, FARMER_ID, FARM_NAME, DISTRICT_ID, TOTAL_AGRI_LAND_HA)
        VALUES (v_code, p_farmer_id, p_farm_name, p_district_id, p_total_land_ha)   -- rule 2: one farmer
        RETURNING FARM_ID INTO o_farm_id;
        o_farm_code := v_code;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_register_farm;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END REGISTER_FARM;

    PROCEDURE REGISTER_PLOT (p_farm_id IN NUMBER, p_plot_no IN NUMBER DEFAULT NULL,
                             p_land_title IN NUMBER DEFAULT NULL,
                             o_plot_id OUT NUMBER, o_plot_code OUT VARCHAR2) IS
        v_farm_code VARCHAR2(25);
        v_plot_no   NUMBER := p_plot_no;
        v_code      VARCHAR2(30);
    BEGIN
        SAVEPOINT sp_register_plot;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        BEGIN
            SELECT FARM_CODE INTO v_farm_code FROM FARM WHERE FARM_ID = p_farm_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20209, 'Farm not found: ' || p_farm_id || ' (rule 4: a plot belongs to one farm)');
        END;
        IF v_plot_no IS NULL THEN
            SELECT NVL(MAX(PLOT_NO), 0) + 1 INTO v_plot_no FROM PLOT WHERE FARM_ID = p_farm_id;
        END IF;
        v_code := REPLACE(v_farm_code, 'FARM-', 'PLT-') || '-' || LPAD(TO_CHAR(v_plot_no), 3, '0');   -- rule 5
        INSERT INTO PLOT (PLOT_CODE, FARM_ID, PLOT_NO, LAND_TITLE_STATUS)
        VALUES (v_code, p_farm_id, v_plot_no, p_land_title)
        RETURNING PLOT_ID INTO o_plot_id;
        o_plot_code := v_code;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_register_plot;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END REGISTER_PLOT;

    PROCEDURE ADD_SEASON (p_agric_year IN NUMBER, p_letter IN VARCHAR2, p_start_date IN DATE, p_end_date IN DATE,
                          o_season_id OUT NUMBER) IS
        v_letter VARCHAR2(1) := UPPER(TRIM(p_letter));
    BEGIN
        SAVEPOINT sp_add_season;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        IF p_start_date IS NULL OR p_end_date IS NULL OR p_end_date <= p_start_date THEN
            RAISE_APPLICATION_ERROR(-20210, 'Season end date must be later than its start date (rule 9)');
        END IF;
        INSERT INTO AGRI_SEASON (SEASON_CODE, AGRIC_YEAR, SEASON_LETTER, SEASON_NAME, START_DATE, END_DATE)
        VALUES (TO_CHAR(p_agric_year) || v_letter, p_agric_year, v_letter,
                'Season ' || v_letter || ' ' || TO_CHAR(p_agric_year), p_start_date, p_end_date)
        RETURNING SEASON_ID INTO o_season_id;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_add_season;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END ADD_SEASON;

    PROCEDURE SAVE_PLOT_SEASON (p_plot_id IN NUMBER, p_season_id IN NUMBER, p_area_sqm IN NUMBER,
                                p_land_use_code IN NUMBER DEFAULT 96, p_access_mode_code IN NUMBER DEFAULT NULL,
                                o_plot_season_id OUT NUMBER) IS
    BEGIN
        SAVEPOINT sp_save_plot_season;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        IF p_area_sqm IS NULL OR p_area_sqm <= 0 THEN
            RAISE_APPLICATION_ERROR(-20211, 'Cultivated area must be greater than zero (rule 8)');
        END IF;
        MERGE INTO PLOT_SEASON t
        USING (SELECT p_plot_id AS PLOT_ID, p_season_id AS SEASON_ID FROM DUAL) s
        ON (t.PLOT_ID = s.PLOT_ID AND t.SEASON_ID = s.SEASON_ID)
        WHEN MATCHED THEN UPDATE
             SET t.PLOT_AREA_SQM = p_area_sqm, t.LAND_USE_CODE = p_land_use_code,
                 t.ACCESS_MODE_CODE = NVL(p_access_mode_code, t.ACCESS_MODE_CODE)
        WHEN NOT MATCHED THEN INSERT (PLOT_ID, SEASON_ID, PLOT_AREA_SQM, LAND_USE_CODE, ACCESS_MODE_CODE)
             VALUES (s.PLOT_ID, s.SEASON_ID, p_area_sqm, p_land_use_code, p_access_mode_code);
        SELECT PLOT_SEASON_ID INTO o_plot_season_id
          FROM PLOT_SEASON WHERE PLOT_ID = p_plot_id AND SEASON_ID = p_season_id;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_save_plot_season;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END SAVE_PLOT_SEASON;

    PROCEDURE SAVE_PRODUCTION (p_plot_season_id IN NUMBER, p_crop_id IN NUMBER, p_area_share_pct IN NUMBER,
                               p_total_harvest_kg IN NUMBER, p_harvested_kg IN NUMBER DEFAULT NULL,
                               p_remaining_kg IN NUMBER DEFAULT NULL, p_seed_type_code IN NUMBER DEFAULT NULL,
                               p_harvest_cycle IN NUMBER DEFAULT 1, o_production_id OUT NUMBER) IS
        v_cycle NUMBER := NVL(p_harvest_cycle, 1);
    BEGIN
        SAVEPOINT sp_save_production;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        IF p_total_harvest_kg < 0 OR p_harvested_kg < 0 OR p_remaining_kg < 0 THEN
            RAISE_APPLICATION_ERROR(-20212, 'Harvest quantities must not be negative (rule 10)');
        END IF;
        IF p_area_share_pct IS NULL OR p_area_share_pct < 0 OR p_area_share_pct > 100 THEN
            RAISE_APPLICATION_ERROR(-20213, 'Share of the plot must be between 0 and 100 percent');
        END IF;
        -- NULL harvest stays NULL (missing); 0 is a recorded zero (rule 12)
        MERGE INTO PRODUCTION_RECORD t
        USING (SELECT p_plot_season_id AS PLOT_SEASON_ID, p_crop_id AS CROP_ID, v_cycle AS HARVEST_CYCLE FROM DUAL) s
        ON (t.PLOT_SEASON_ID = s.PLOT_SEASON_ID AND t.CROP_ID = s.CROP_ID AND t.HARVEST_CYCLE = s.HARVEST_CYCLE)
        WHEN MATCHED THEN UPDATE
             SET t.AREA_SHARE_PCT = p_area_share_pct, t.TOTAL_HARVEST_KG = p_total_harvest_kg,
                 t.HARVESTED_KG = p_harvested_kg, t.REMAINING_KG = p_remaining_kg,
                 t.SEED_TYPE_CODE = NVL(p_seed_type_code, t.SEED_TYPE_CODE)
        WHEN NOT MATCHED THEN INSERT (PLOT_SEASON_ID, CROP_ID, HARVEST_CYCLE, AREA_SHARE_PCT, TOTAL_HARVEST_KG,
                                      HARVESTED_KG, REMAINING_KG, SEED_TYPE_CODE)
             VALUES (s.PLOT_SEASON_ID, s.CROP_ID, s.HARVEST_CYCLE, p_area_share_pct, p_total_harvest_kg,
                     p_harvested_kg, p_remaining_kg, p_seed_type_code);
        SELECT PRODUCTION_ID INTO o_production_id
          FROM PRODUCTION_RECORD
         WHERE PLOT_SEASON_ID = p_plot_season_id AND CROP_ID = p_crop_id AND HARVEST_CYCLE = v_cycle;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_save_production;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END SAVE_PRODUCTION;

    PROCEDURE SAVE_PRACTICE (p_plot_season_id IN NUMBER, p_organic IN VARCHAR2, p_inorganic IN VARCHAR2,
                             p_pesticide IN VARCHAR2, p_irrigated IN VARCHAR2,
                             p_anti_erosion IN VARCHAR2 DEFAULT NULL, p_mechanisation IN VARCHAR2 DEFAULT NULL,
                             p_agroforestry IN VARCHAR2 DEFAULT NULL, o_practice_id OUT NUMBER) IS
    BEGIN
        SAVEPOINT sp_save_practice;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        check_yn(p_organic, 'Organic fertilizer');
        check_yn(p_inorganic, 'Inorganic fertilizer');
        check_yn(p_pesticide, 'Pesticide');
        check_yn(p_irrigated, 'Irrigated');
        check_yn(p_anti_erosion, 'Anti-erosion');
        check_yn(p_mechanisation, 'Mechanisation');
        check_yn(p_agroforestry, 'Agroforestry');
        -- a NULL argument keeps the stored value
        MERGE INTO AGRICULTURAL_PRACTICE t
        USING (SELECT p_plot_season_id AS PLOT_SEASON_ID FROM DUAL) s
        ON (t.PLOT_SEASON_ID = s.PLOT_SEASON_ID)
        WHEN MATCHED THEN UPDATE
             SET t.ORGANIC_FERTILIZER_USED   = NVL(p_organic, t.ORGANIC_FERTILIZER_USED),
                 t.INORGANIC_FERTILIZER_USED = NVL(p_inorganic, t.INORGANIC_FERTILIZER_USED),
                 t.PESTICIDE_USED            = NVL(p_pesticide, t.PESTICIDE_USED),
                 t.IRRIGATED                 = NVL(p_irrigated, t.IRRIGATED),
                 t.ANTI_EROSION_USED         = NVL(p_anti_erosion, t.ANTI_EROSION_USED),
                 t.MECHANISATION_USED        = NVL(p_mechanisation, t.MECHANISATION_USED),
                 t.AGROFORESTRY_USED         = NVL(p_agroforestry, t.AGROFORESTRY_USED)
        WHEN NOT MATCHED THEN INSERT (PLOT_SEASON_ID, ORGANIC_FERTILIZER_USED, INORGANIC_FERTILIZER_USED, PESTICIDE_USED,
                                      IRRIGATED, ANTI_EROSION_USED, MECHANISATION_USED, AGROFORESTRY_USED)
             VALUES (s.PLOT_SEASON_ID, p_organic, p_inorganic, p_pesticide, p_irrigated,
                     p_anti_erosion, p_mechanisation, p_agroforestry);
        SELECT PRACTICE_ID INTO o_practice_id FROM AGRICULTURAL_PRACTICE WHERE PLOT_SEASON_ID = p_plot_season_id;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_save_practice;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END SAVE_PRACTICE;

    PROCEDURE ADD_PRACTICE_INPUT (p_practice_id IN NUMBER, p_input_type IN VARCHAR2, p_product_code IN NUMBER,
                                  p_quantity IN NUMBER, p_unit_code IN NUMBER DEFAULT NULL,
                                  p_target_crop_id IN NUMBER DEFAULT NULL, o_input_id OUT NUMBER) IS
        v_type VARCHAR2(10) := UPPER(TRIM(p_input_type));
        v_seq  NUMBER;
        v_name VARCHAR2(200);
    BEGIN
        SAVEPOINT sp_add_input;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        IF v_type NOT IN ('FERTILIZER', 'PESTICIDE') OR v_type IS NULL THEN
            RAISE_APPLICATION_ERROR(-20215, 'Input type must be FERTILIZER or PESTICIDE');
        END IF;
        IF p_quantity < 0 THEN
            RAISE_APPLICATION_ERROR(-20214, 'Quantity must not be negative');
        END IF;
        SELECT NVL(MAX(INPUT_SEQ), 0) + 1 INTO v_seq
          FROM PRACTICE_INPUT WHERE PRACTICE_ID = p_practice_id AND INPUT_TYPE = v_type;
        SELECT MAX(LABEL) INTO v_name FROM REF_CODE WHERE CODE_SET = v_type AND CODE = p_product_code;
        INSERT INTO PRACTICE_INPUT (PRACTICE_ID, INPUT_TYPE, INPUT_SEQ, PRODUCT_CODE, PRODUCT_NAME, UNIT_CODE,
                                    QUANTITY, TARGET_CROP_ID)
        VALUES (p_practice_id, v_type, v_seq, p_product_code, SUBSTR(v_name, 1, 100), p_unit_code,
                p_quantity, p_target_crop_id)
        RETURNING INPUT_ID INTO o_input_id;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_add_input;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END ADD_PRACTICE_INPUT;

    PROCEDURE SAVE_HARVEST_ENTRY (p_plot_id IN NUMBER, p_season_id IN NUMBER, p_area_sqm IN NUMBER,
                                  p_crop_id IN NUMBER, p_area_share_pct IN NUMBER, p_total_harvest_kg IN NUMBER,
                                  p_inorganic IN VARCHAR2, p_irrigated IN VARCHAR2,
                                  o_production_id OUT NUMBER) IS
        v_ps_id       NUMBER;
        v_practice_id NUMBER;
    BEGIN
        SAVEPOINT sp_harvest_entry;
        g_autocommit := FALSE;                      -- one transaction for all three steps
        SAVE_PLOT_SEASON(p_plot_id, p_season_id, p_area_sqm, 96, NULL, v_ps_id);
        SAVE_PRODUCTION(v_ps_id, p_crop_id, p_area_share_pct, p_total_harvest_kg,
                        o_production_id => o_production_id);
        SAVE_PRACTICE(v_ps_id, NULL, p_inorganic, NULL, p_irrigated, o_practice_id => v_practice_id);
        g_autocommit := TRUE;
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            g_autocommit := TRUE;
            ROLLBACK TO sp_harvest_entry;
            RAISE;
    END SAVE_HARVEST_ENTRY;

    PROCEDURE DELETE_PRODUCTION (p_production_id IN NUMBER) IS
    BEGIN
        SAVEPOINT sp_delete_production;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_ADMINISTRATOR);     -- rule 19: restricted operation
        DELETE FROM PRODUCTION_RECORD WHERE PRODUCTION_ID = p_production_id;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20216, 'Production record not found: ' || p_production_id);
        END IF;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_delete_production;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END DELETE_PRODUCTION;

    PROCEDURE DELETE_FARMER (p_farmer_id IN NUMBER) IS
    BEGIN
        SAVEPOINT sp_delete_farmer;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_ADMINISTRATOR);
        DELETE FROM FARMER WHERE FARMER_ID = p_farmer_id;     -- fails while the farmer still has farms
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20208, 'Farmer not found: ' || p_farmer_id);
        END IF;
        finish;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_delete_farmer;
            map_error(SQLCODE, SQLERRM);
            RAISE;
    END DELETE_FARMER;

END AGRI_DATA_PKG;
/

-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY AGRI_LOAD_PKG AS

    C_SURVEY_YEAR CONSTANT NUMBER := 2024;

    FUNCTION LATEST_VERIFIED_LOAD RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT MAX(LOAD_ID) INTO v_id FROM AHS_STG.ETL_LOAD_BATCH WHERE STATUS = 'VERIFIED';
        RETURN v_id;
    END LATEST_VERIFIED_LOAD;

    -- run log is written in autonomous transactions so it survives a rollback
    FUNCTION run_start (p_source_load_id IN NUMBER) RETURN NUMBER IS
        PRAGMA AUTONOMOUS_TRANSACTION;
        v_run   NUMBER;
        v_actor VARCHAR2(128) := AGRI_SEC_PKG.CURRENT_ACTOR;
    BEGIN
        INSERT INTO LOAD_RUN (SOURCE_LOAD_ID, STARTED_BY) VALUES (p_source_load_id, v_actor)
        RETURNING RUN_ID INTO v_run;
        COMMIT;
        RETURN v_run;
    END run_start;

    PROCEDURE run_detail (p_run IN NUMBER, p_table IN VARCHAR2, p_rows IN NUMBER) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO LOAD_RUN_DETAIL (RUN_ID, TABLE_NAME, ROWS_MERGED) VALUES (p_run, p_table, p_rows);
        COMMIT;
    END run_detail;

    PROCEDURE run_finish (p_run IN NUMBER, p_status IN VARCHAR2, p_message IN VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        UPDATE LOAD_RUN SET STATUS = p_status, FINISHED_AT = SYSTIMESTAMP, MESSAGE = SUBSTR(p_message, 1, 4000)
         WHERE RUN_ID = p_run;
        COMMIT;
    END run_finish;

    PROCEDURE LOAD_FROM_STAGING (p_source_load_id IN NUMBER DEFAULT NULL) IS
        v_load     NUMBER := p_source_load_id;
        v_status   VARCHAR2(20);
        v_run      NUMBER;
        v_rows     NUMBER;
        v_expected NUMBER;
        v_note     VARCHAR2(2000);
        v_msg      VARCHAR2(4000);
        v_by       VARCHAR2(128);
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_ADMINISTRATOR);
        IF v_load IS NULL THEN
            v_load := LATEST_VERIFIED_LOAD;
        END IF;
        IF v_load IS NULL THEN
            RAISE_APPLICATION_ERROR(-20301, 'No VERIFIED batch found in AHS_STG.ETL_LOAD_BATCH');
        END IF;
        BEGIN
            SELECT STATUS INTO v_status FROM AHS_STG.ETL_LOAD_BATCH WHERE LOAD_ID = v_load;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20302, 'Staging batch ' || v_load || ' does not exist');
        END;
        IF v_status <> 'VERIFIED' THEN
            RAISE_APPLICATION_ERROR(-20302, 'Staging batch ' || v_load || ' is ' || v_status || ', not VERIFIED');
        END IF;

        v_run := run_start(v_load);
        v_by  := 'ETL_LOAD#' || v_run;
        AGRI_SEC_PKG.SET_SYSTEM_ACTOR(v_by);
        AGRI_SEC_PKG.SET_AUDIT(FALSE);           -- one summary audit entry instead of ~1M row entries

        -- 1. code labels (variable names repeat across files, so the source file is part of the match)
        MERGE INTO REF_CODE r
        USING (SELECT x.CODE_SET, x.CODE, MAX(x.LABEL) AS LABEL
                 FROM (SELECT m.CODE_SET,
                              TO_NUMBER(cb.CODE_VALUE DEFAULT NULL ON CONVERSION ERROR) AS CODE,
                              SUBSTR(cb.CODE_LABEL, 1, 200) AS LABEL
                         FROM AHS_STG.STG_CODEBOOK cb
                         JOIN (SELECT 'PROVINCE' AS CODE_SET, 'province' AS VAR, 'Section0' AS SRC FROM DUAL UNION ALL
                               SELECT 'DISTRICT',          'district', 'Section0'   FROM DUAL UNION ALL
                               SELECT 'CROP',              's3_q4_1',  'Section3_4' FROM DUAL UNION ALL
                               SELECT 'LAND_USE',          's2q2a',    'Section2'   FROM DUAL UNION ALL
                               SELECT 'LAND_ACCESS',       's2q4',     'Section2'   FROM DUAL UNION ALL
                               SELECT 'LAND_TITLE',        's2q7',     'Section2'   FROM DUAL UNION ALL
                               SELECT 'SEED_TYPE',         's3_q9_1',  'Section3_4' FROM DUAL UNION ALL
                               SELECT 'SOWING_PERIOD',     's3_q7_1',  'Section3_4' FROM DUAL UNION ALL
                               SELECT 'HARVEST_UNIT',      's3_q17_1', 'Section3_4' FROM DUAL UNION ALL
                               SELECT 'IRRIGATION_STATUS', 's4_q22',   'Section3_4' FROM DUAL UNION ALL
                               SELECT 'INPUT_UNIT',        's4_q7',    'Section3_4' FROM DUAL UNION ALL
                               SELECT 'FERTILIZER',        's4_q6',    'Section3_4' FROM DUAL UNION ALL
                               SELECT 'PESTICIDE',         's4_q13',   'Section3_4' FROM DUAL) m
                           ON cb.VARIABLE_NAME = m.VAR AND INSTR(cb.SOURCE_FILE, m.SRC) > 0
                        WHERE cb.LOAD_ID = v_load AND cb.CODE_LABEL IS NOT NULL) x
                WHERE x.CODE IS NOT NULL
                GROUP BY x.CODE_SET, x.CODE) s
        ON (r.CODE_SET = s.CODE_SET AND r.CODE = s.CODE)
        WHEN MATCHED THEN UPDATE SET r.LABEL = s.LABEL
        WHEN NOT MATCHED THEN INSERT (CODE_SET, CODE, LABEL) VALUES (s.CODE_SET, s.CODE, s.LABEL);
        run_detail(v_run, 'REF_CODE', SQL%ROWCOUNT);

        -- 2. provinces, districts, crops
        MERGE INTO PROVINCE p
        USING (SELECT CODE, LABEL FROM REF_CODE WHERE CODE_SET = 'PROVINCE') s
        ON (p.PROVINCE_ID = s.CODE)
        WHEN MATCHED THEN UPDATE SET p.PROVINCE_NAME = SUBSTR(s.LABEL, 1, 60)
        WHEN NOT MATCHED THEN INSERT (PROVINCE_ID, PROVINCE_NAME) VALUES (s.CODE, SUBSTR(s.LABEL, 1, 60));
        run_detail(v_run, 'PROVINCE', SQL%ROWCOUNT);

        MERGE INTO DISTRICT d
        USING (SELECT CODE, LABEL FROM REF_CODE WHERE CODE_SET = 'DISTRICT') s
        ON (d.DISTRICT_ID = s.CODE)
        WHEN MATCHED THEN UPDATE SET d.DISTRICT_NAME = SUBSTR(s.LABEL, 1, 60)
        WHEN NOT MATCHED THEN INSERT (DISTRICT_ID, DISTRICT_NAME, PROVINCE_ID)
             VALUES (s.CODE, SUBSTR(s.LABEL, 1, 60), TRUNC(s.CODE / 10));
        run_detail(v_run, 'DISTRICT', SQL%ROWCOUNT);

        MERGE INTO CROP c
        USING (SELECT CODE, LABEL FROM REF_CODE WHERE CODE_SET = 'CROP') s
        ON (c.CROP_ID = s.CODE)
        WHEN MATCHED THEN UPDATE SET c.CROP_NAME = SUBSTR(s.LABEL, 1, 80)
        WHEN NOT MATCHED THEN INSERT (CROP_ID, CROP_NAME) VALUES (s.CODE, SUBSTR(s.LABEL, 1, 80));
        run_detail(v_run, 'CROP', SQL%ROWCOUNT);

        -- 3. farmers: one per survey household; sex and age of the household head
        MERGE INTO FARMER f
        USING (SELECT h.HHID, h.DISTRICT, h.S0Q14, h.QUINTILE, h.POV_JAN, h.EPOV_JAN, hd.S1Q1, hd.S1Q3Y
                 FROM AHS_STG.STG_HOUSEHOLD h
                 LEFT JOIN (SELECT m.HHID, m.S1Q1, m.S1Q3Y,
                                   ROW_NUMBER() OVER (PARTITION BY m.HHID ORDER BY m.PID) AS RN
                              FROM AHS_STG.STG_HOUSEHOLD_MEMBER m
                             WHERE m.LOAD_ID = v_load AND m.S1Q2 = 1) hd
                        ON hd.HHID = h.HHID AND hd.RN = 1
                WHERE h.LOAD_ID = v_load) s
        ON (f.SOURCE_HHID = s.HHID)
        WHEN MATCHED THEN UPDATE
             SET f.DISTRICT_ID = s.DISTRICT,
                 f.SEX = CASE s.S1Q1 WHEN 1 THEN 'M' WHEN 2 THEN 'F' END,
                 f.AGE_AT_SURVEY = CASE WHEN s.S1Q3Y BETWEEN 0 AND 120 THEN s.S1Q3Y END,
                 f.MAIN_LIVELIHOOD_AGRI = AGRI_UTIL_PKG.YN(s.S0Q14),
                 f.CONSUMPTION_QUINTILE = CASE WHEN s.QUINTILE BETWEEN 1 AND 5 THEN s.QUINTILE END,
                 f.IS_POOR = CASE s.POV_JAN WHEN 1 THEN 'Y' WHEN 0 THEN 'N' END,
                 f.IS_EXTREME_POOR = CASE s.EPOV_JAN WHEN 1 THEN 'Y' WHEN 0 THEN 'N' END,
                 f.SOURCE_LOAD_ID = v_load
        WHEN NOT MATCHED THEN INSERT (FARMER_CODE, SOURCE_HHID, SEX, AGE_AT_SURVEY, DISTRICT_ID, MAIN_LIVELIHOOD_AGRI,
                                      CONSUMPTION_QUINTILE, IS_POOR, IS_EXTREME_POOR, SOURCE_LOAD_ID)
             VALUES (AGRI_UTIL_PKG.FARMER_CODE_FOR_HH(s.HHID), s.HHID,
                     CASE s.S1Q1 WHEN 1 THEN 'M' WHEN 2 THEN 'F' END,
                     CASE WHEN s.S1Q3Y BETWEEN 0 AND 120 THEN s.S1Q3Y END,
                     s.DISTRICT, AGRI_UTIL_PKG.YN(s.S0Q14),
                     CASE WHEN s.QUINTILE BETWEEN 1 AND 5 THEN s.QUINTILE END,
                     CASE s.POV_JAN WHEN 1 THEN 'Y' WHEN 0 THEN 'N' END,
                     CASE s.EPOV_JAN WHEN 1 THEN 'Y' WHEN 0 THEN 'N' END, v_load);
        run_detail(v_run, 'FARMER', SQL%ROWCOUNT);

        -- 4. farms: one per survey farmer
        MERGE INTO FARM fm
        USING (SELECT f.FARMER_ID, f.SOURCE_HHID, f.DISTRICT_ID, h.TOTAL_AGR_LAND
                 FROM FARMER f
                 JOIN AHS_STG.STG_HOUSEHOLD h ON h.HHID = f.SOURCE_HHID AND h.LOAD_ID = v_load) s
        ON (fm.FARM_CODE = AGRI_UTIL_PKG.FARM_CODE_FOR_HH(s.SOURCE_HHID))
        WHEN MATCHED THEN UPDATE
             SET fm.DISTRICT_ID = s.DISTRICT_ID,
                 fm.TOTAL_AGRI_LAND_HA = AGRI_UTIL_PKG.NON_NEGATIVE(s.TOTAL_AGR_LAND),
                 fm.SOURCE_LOAD_ID = v_load
        WHEN NOT MATCHED THEN INSERT (FARM_CODE, FARMER_ID, FARM_NAME, DISTRICT_ID, TOTAL_AGRI_LAND_HA, SOURCE_LOAD_ID)
             VALUES (AGRI_UTIL_PKG.FARM_CODE_FOR_HH(s.SOURCE_HHID), s.FARMER_ID,
                     'Holding of household ' || TO_CHAR(s.SOURCE_HHID), s.DISTRICT_ID,
                     AGRI_UTIL_PKG.NON_NEGATIVE(s.TOTAL_AGR_LAND), v_load);
        run_detail(v_run, 'FARM', SQL%ROWCOUNT);

        -- 5. plots
        MERGE INTO PLOT pl
        USING (SELECT fm.FARM_ID, x.HHID, x.S2Q1, x.LAND_TITLE
                 FROM (SELECT p.HHID, p.S2Q1, MAX(CASE WHEN p.S2Q7 IN (1, 2, 3) THEN p.S2Q7 END) AS LAND_TITLE
                         FROM AHS_STG.STG_PLOT p
                        WHERE p.LOAD_ID = v_load
                        GROUP BY p.HHID, p.S2Q1) x
                 JOIN FARM fm ON fm.FARM_CODE = AGRI_UTIL_PKG.FARM_CODE_FOR_HH(x.HHID)) s
        ON (pl.PLOT_CODE = AGRI_UTIL_PKG.PLOT_CODE_FOR_HH(s.HHID, s.S2Q1))
        WHEN MATCHED THEN UPDATE SET pl.LAND_TITLE_STATUS = s.LAND_TITLE, pl.SOURCE_LOAD_ID = v_load
        WHEN NOT MATCHED THEN INSERT (PLOT_CODE, FARM_ID, PLOT_NO, LAND_TITLE_STATUS, SOURCE_LOAD_ID)
             VALUES (AGRI_UTIL_PKG.PLOT_CODE_FOR_HH(s.HHID, s.S2Q1), s.FARM_ID, s.S2Q1, s.LAND_TITLE, v_load);
        run_detail(v_run, 'PLOT', SQL%ROWCOUNT);

        -- 6. plot-seasons (area per season)
        MERGE INTO PLOT_SEASON ps
        USING (SELECT pl.PLOT_ID, se.SEASON_ID, p.S2Q2, p.S2Q2A, p.S2Q4, p.PLOT_WEIGHT
                 FROM AHS_STG.STG_PLOT p
                 JOIN PLOT pl        ON pl.PLOT_CODE = AGRI_UTIL_PKG.PLOT_CODE_FOR_HH(p.HHID, p.S2Q1)
                 JOIN AGRI_SEASON se ON se.AGRIC_YEAR = C_SURVEY_YEAR AND se.SOURCE_SEASON_NO = p.SEASON
                WHERE p.LOAD_ID = v_load AND p.S2Q2 > 0) s
        ON (ps.PLOT_ID = s.PLOT_ID AND ps.SEASON_ID = s.SEASON_ID)
        WHEN MATCHED THEN UPDATE
             SET ps.PLOT_AREA_SQM = s.S2Q2, ps.LAND_USE_CODE = s.S2Q2A, ps.ACCESS_MODE_CODE = s.S2Q4,
                 ps.SURVEY_WEIGHT = s.PLOT_WEIGHT, ps.SOURCE_LOAD_ID = v_load
        WHEN NOT MATCHED THEN INSERT (PLOT_ID, SEASON_ID, PLOT_AREA_SQM, LAND_USE_CODE, ACCESS_MODE_CODE,
                                      SURVEY_WEIGHT, SOURCE_LOAD_ID)
             VALUES (s.PLOT_ID, s.SEASON_ID, s.S2Q2, s.S2Q2A, s.S2Q4, s.PLOT_WEIGHT, v_load);
        run_detail(v_run, 'PLOT_SEASON', SQL%ROWCOUNT);

        -- 7. production records
        MERGE INTO PRODUCTION_RECORD pr
        USING (SELECT ps.PLOT_SEASON_ID, ps.PLOT_AREA_SQM, c.S3_Q4, c.CROP_SEQ_NO, c.S3_Q4A, c.S3_Q4B,
                      c.S3_Q7, c.S3_Q9, c.S3Q18_3, c.S3Q19_3, c.S3_Q20
                 FROM AHS_STG.STG_PLOT_CROP c
                 JOIN PLOT pl        ON pl.PLOT_CODE = AGRI_UTIL_PKG.PLOT_CODE_FOR_HH(c.HHID, c.S2Q1)
                 JOIN AGRI_SEASON se ON se.AGRIC_YEAR = C_SURVEY_YEAR AND se.SOURCE_SEASON_NO = c.SEASON
                 JOIN PLOT_SEASON ps ON ps.PLOT_ID = pl.PLOT_ID AND ps.SEASON_ID = se.SEASON_ID
                WHERE c.LOAD_ID = v_load) s
        ON (pr.PLOT_SEASON_ID = s.PLOT_SEASON_ID AND pr.CROP_ID = s.S3_Q4 AND pr.HARVEST_CYCLE = 1)
        WHEN MATCHED THEN UPDATE
             SET pr.CROP_SEQ_NO = s.CROP_SEQ_NO,
                 pr.AREA_SHARE_PCT = s.S3_Q4A,
                 pr.PLANTING_DENSITY_PCT = AGRI_UTIL_PKG.NON_NEGATIVE(s.S3_Q4B),
                 pr.SOWING_PERIOD_CODE = s.S3_Q7,
                 pr.SEED_TYPE_CODE = CASE WHEN s.S3_Q9 IN (1, 2, 3) THEN s.S3_Q9 END,
                 pr.HARVESTED_KG = AGRI_UTIL_PKG.NON_NEGATIVE(s.S3Q18_3),
                 pr.REMAINING_KG = AGRI_UTIL_PKG.NON_NEGATIVE(s.S3Q19_3),
                 pr.TOTAL_HARVEST_KG = AGRI_UTIL_PKG.NON_NEGATIVE(s.S3_Q20),
                 pr.CULTIVATED_AREA_HA = AGRI_UTIL_PKG.SHARE_AREA_HA(s.PLOT_AREA_SQM, s.S3_Q4A),
                 pr.SOURCE_LOAD_ID = v_load
        WHEN NOT MATCHED THEN INSERT (PLOT_SEASON_ID, CROP_ID, HARVEST_CYCLE, CROP_SEQ_NO, AREA_SHARE_PCT,
                                      PLANTING_DENSITY_PCT, SOWING_PERIOD_CODE, SEED_TYPE_CODE, HARVESTED_KG,
                                      REMAINING_KG, TOTAL_HARVEST_KG, CULTIVATED_AREA_HA, SOURCE_LOAD_ID)
             VALUES (s.PLOT_SEASON_ID, s.S3_Q4, 1, s.CROP_SEQ_NO, s.S3_Q4A,
                     AGRI_UTIL_PKG.NON_NEGATIVE(s.S3_Q4B), s.S3_Q7,
                     CASE WHEN s.S3_Q9 IN (1, 2, 3) THEN s.S3_Q9 END,
                     AGRI_UTIL_PKG.NON_NEGATIVE(s.S3Q18_3), AGRI_UTIL_PKG.NON_NEGATIVE(s.S3Q19_3),
                     AGRI_UTIL_PKG.NON_NEGATIVE(s.S3_Q20),
                     AGRI_UTIL_PKG.SHARE_AREA_HA(s.PLOT_AREA_SQM, s.S3_Q4A), v_load);
        v_rows := SQL%ROWCOUNT;
        run_detail(v_run, 'PRODUCTION_RECORD', v_rows);
        SELECT COUNT(*) INTO v_expected FROM AHS_STG.STG_PLOT_CROP WHERE LOAD_ID = v_load;
        IF v_rows <> v_expected THEN
            v_note := v_note || 'PRODUCTION_RECORD: ' || v_rows || ' merged of ' || v_expected || ' staging rows. ';
        END IF;

        -- 8. practices (plot level)
        MERGE INTO AGRICULTURAL_PRACTICE ap
        USING (SELECT ps.PLOT_SEASON_ID, ip.S4_Q1, ip.S4_Q3, ip.S4_Q4, ip.S4_Q12, ip.S4_Q19, ip.S4_Q21,
                      ip.S4_Q22, ip.S4_Q26, ip.S4_Q27, ip.S4_Q29, ip.S4_Q30, ip.S4_Q31
                 FROM AHS_STG.STG_PLOT_INPUT_PRACTICE ip
                 JOIN PLOT pl        ON pl.PLOT_CODE = AGRI_UTIL_PKG.PLOT_CODE_FOR_HH(ip.HHID, ip.S2Q1)
                 JOIN AGRI_SEASON se ON se.AGRIC_YEAR = C_SURVEY_YEAR AND se.SOURCE_SEASON_NO = ip.SEASON
                 JOIN PLOT_SEASON ps ON ps.PLOT_ID = pl.PLOT_ID AND ps.SEASON_ID = se.SEASON_ID
                WHERE ip.LOAD_ID = v_load) s
        ON (ap.PLOT_SEASON_ID = s.PLOT_SEASON_ID)
        WHEN MATCHED THEN UPDATE
             SET ap.ORGANIC_FERTILIZER_USED   = AGRI_UTIL_PKG.YN(s.S4_Q1),
                 ap.ORGANIC_FERTILIZER_COST   = AGRI_UTIL_PKG.NON_NEGATIVE(s.S4_Q3),
                 ap.INORGANIC_FERTILIZER_USED = AGRI_UTIL_PKG.YN(s.S4_Q4),
                 ap.PESTICIDE_USED            = AGRI_UTIL_PKG.YN(s.S4_Q12),
                 ap.IRRIGATION_STATUS_CODE    = CASE WHEN s.S4_Q22 BETWEEN 1 AND 4 THEN s.S4_Q22 END,
                 ap.IRRIGATED                 = CASE WHEN s.S4_Q22 = 1 THEN 'Y' WHEN s.S4_Q22 IN (2, 3, 4) THEN 'N' END,
                 ap.IRRIGATION_COST           = AGRI_UTIL_PKG.NON_NEGATIVE(s.S4_Q26),
                 ap.ANTI_EROSION_USED         = AGRI_UTIL_PKG.YN(s.S4_Q19),
                 ap.ANTI_EROSION_COST         = AGRI_UTIL_PKG.NON_NEGATIVE(s.S4_Q21),
                 ap.MECHANISATION_USED        = AGRI_UTIL_PKG.YN(s.S4_Q27),
                 ap.MECHANISATION_COST        = AGRI_UTIL_PKG.NON_NEGATIVE(s.S4_Q29),
                 ap.AGROFORESTRY_USED         = AGRI_UTIL_PKG.YN(s.S4_Q31),
                 ap.OTHER_COST                = AGRI_UTIL_PKG.NON_NEGATIVE(s.S4_Q30),
                 ap.SOURCE_LOAD_ID            = v_load
        WHEN NOT MATCHED THEN INSERT (PLOT_SEASON_ID, ORGANIC_FERTILIZER_USED, ORGANIC_FERTILIZER_COST,
                                      INORGANIC_FERTILIZER_USED, PESTICIDE_USED, IRRIGATION_STATUS_CODE, IRRIGATED,
                                      IRRIGATION_COST, ANTI_EROSION_USED, ANTI_EROSION_COST, MECHANISATION_USED,
                                      MECHANISATION_COST, AGROFORESTRY_USED, OTHER_COST, SOURCE_LOAD_ID)
             VALUES (s.PLOT_SEASON_ID, AGRI_UTIL_PKG.YN(s.S4_Q1), AGRI_UTIL_PKG.NON_NEGATIVE(s.S4_Q3),
                     AGRI_UTIL_PKG.YN(s.S4_Q4), AGRI_UTIL_PKG.YN(s.S4_Q12),
                     CASE WHEN s.S4_Q22 BETWEEN 1 AND 4 THEN s.S4_Q22 END,
                     CASE WHEN s.S4_Q22 = 1 THEN 'Y' WHEN s.S4_Q22 IN (2, 3, 4) THEN 'N' END,
                     AGRI_UTIL_PKG.NON_NEGATIVE(s.S4_Q26), AGRI_UTIL_PKG.YN(s.S4_Q19),
                     AGRI_UTIL_PKG.NON_NEGATIVE(s.S4_Q21), AGRI_UTIL_PKG.YN(s.S4_Q27),
                     AGRI_UTIL_PKG.NON_NEGATIVE(s.S4_Q29), AGRI_UTIL_PKG.YN(s.S4_Q31),
                     AGRI_UTIL_PKG.NON_NEGATIVE(s.S4_Q30), v_load);
        run_detail(v_run, 'AGRICULTURAL_PRACTICE', SQL%ROWCOUNT);

        -- 9. fertilizer and pesticide inputs
        MERGE INTO PRACTICE_INPUT pi
        USING (SELECT ap.PRACTICE_ID, 'FERTILIZER' AS INPUT_TYPE, f.FERTILIZER_SEQ_NO AS INPUT_SEQ,
                      f.S4_Q6 AS PRODUCT_CODE, SUBSTR(rc.LABEL, 1, 100) AS PRODUCT_NAME, f.S4_Q7 AS UNIT_CODE,
                      f.S4_Q8 AS QUANTITY, f.S4_Q9 AS QUANTITY_PURCHASED, f.S4_Q10 AS UNIT_PRICE,
                      CAST(NULL AS NUMBER) AS TOTAL_COST, tc.CROP_ID AS TARGET_CROP_ID
                 FROM AHS_STG.STG_PLOT_INORGANIC_FERTILIZER f
                 JOIN PLOT pl        ON pl.PLOT_CODE = AGRI_UTIL_PKG.PLOT_CODE_FOR_HH(f.HHID, f.S2Q1)
                 JOIN AGRI_SEASON se ON se.AGRIC_YEAR = C_SURVEY_YEAR AND se.SOURCE_SEASON_NO = f.SEASON
                 JOIN PLOT_SEASON ps ON ps.PLOT_ID = pl.PLOT_ID AND ps.SEASON_ID = se.SEASON_ID
                 JOIN AGRICULTURAL_PRACTICE ap ON ap.PLOT_SEASON_ID = ps.PLOT_SEASON_ID
                 LEFT JOIN REF_CODE rc ON rc.CODE_SET = 'FERTILIZER' AND rc.CODE = f.S4_Q6
                 LEFT JOIN CROP tc     ON tc.CROP_ID = f.S4_Q11
                WHERE f.LOAD_ID = v_load
               UNION ALL
               SELECT ap.PRACTICE_ID, 'PESTICIDE', p.PESTICIDE_SEQ_NO,
                      p.S4_Q13, SUBSTR(rc.LABEL, 1, 100), p.S4_Q14,
                      p.S4_Q15, p.S4_Q16, CAST(NULL AS NUMBER),
                      p.S4_Q17, CAST(NULL AS NUMBER)
                 FROM AHS_STG.STG_PLOT_PESTICIDE p
                 JOIN PLOT pl        ON pl.PLOT_CODE = AGRI_UTIL_PKG.PLOT_CODE_FOR_HH(p.HHID, p.S2Q1)
                 JOIN AGRI_SEASON se ON se.AGRIC_YEAR = C_SURVEY_YEAR AND se.SOURCE_SEASON_NO = p.SEASON
                 JOIN PLOT_SEASON ps ON ps.PLOT_ID = pl.PLOT_ID AND ps.SEASON_ID = se.SEASON_ID
                 JOIN AGRICULTURAL_PRACTICE ap ON ap.PLOT_SEASON_ID = ps.PLOT_SEASON_ID
                 LEFT JOIN REF_CODE rc ON rc.CODE_SET = 'PESTICIDE' AND rc.CODE = p.S4_Q13
                WHERE p.LOAD_ID = v_load) s
        ON (pi.PRACTICE_ID = s.PRACTICE_ID AND pi.INPUT_TYPE = s.INPUT_TYPE AND pi.INPUT_SEQ = s.INPUT_SEQ)
        WHEN MATCHED THEN UPDATE
             SET pi.PRODUCT_CODE = s.PRODUCT_CODE, pi.PRODUCT_NAME = s.PRODUCT_NAME, pi.UNIT_CODE = s.UNIT_CODE,
                 pi.QUANTITY = AGRI_UTIL_PKG.NON_NEGATIVE(s.QUANTITY),
                 pi.QUANTITY_PURCHASED = AGRI_UTIL_PKG.NON_NEGATIVE(s.QUANTITY_PURCHASED),
                 pi.UNIT_PRICE = AGRI_UTIL_PKG.NON_NEGATIVE(s.UNIT_PRICE),
                 pi.TOTAL_COST = AGRI_UTIL_PKG.NON_NEGATIVE(s.TOTAL_COST),
                 pi.TARGET_CROP_ID = s.TARGET_CROP_ID, pi.SOURCE_LOAD_ID = v_load
        WHEN NOT MATCHED THEN INSERT (PRACTICE_ID, INPUT_TYPE, INPUT_SEQ, PRODUCT_CODE, PRODUCT_NAME, UNIT_CODE,
                                      QUANTITY, QUANTITY_PURCHASED, UNIT_PRICE, TOTAL_COST, TARGET_CROP_ID,
                                      SOURCE_LOAD_ID)
             VALUES (s.PRACTICE_ID, s.INPUT_TYPE, s.INPUT_SEQ, s.PRODUCT_CODE, s.PRODUCT_NAME, s.UNIT_CODE,
                     AGRI_UTIL_PKG.NON_NEGATIVE(s.QUANTITY), AGRI_UTIL_PKG.NON_NEGATIVE(s.QUANTITY_PURCHASED),
                     AGRI_UTIL_PKG.NON_NEGATIVE(s.UNIT_PRICE), AGRI_UTIL_PKG.NON_NEGATIVE(s.TOTAL_COST),
                     s.TARGET_CROP_ID, v_load);
        run_detail(v_run, 'PRACTICE_INPUT', SQL%ROWCOUNT);

        -- 10. flag source values that could not be stored (negative quantities -> NULL)
        INSERT INTO DATA_QUALITY_ISSUE (TABLE_NAME, RECORD_ID, RULE_CODE, SEVERITY, MESSAGE, DETECTED_BY)
        SELECT 'PRACTICE_INPUT', pi.INPUT_ID, 'NEGATIVE_SOURCE_VALUE', 'WARNING',
               'Fertilizer quantity purchased was ' || TO_CHAR(f.S4_Q9) || ' in the source; stored as NULL', v_by
          FROM AHS_STG.STG_PLOT_INORGANIC_FERTILIZER f
          JOIN PLOT pl        ON pl.PLOT_CODE = AGRI_UTIL_PKG.PLOT_CODE_FOR_HH(f.HHID, f.S2Q1)
          JOIN AGRI_SEASON se ON se.AGRIC_YEAR = C_SURVEY_YEAR AND se.SOURCE_SEASON_NO = f.SEASON
          JOIN PLOT_SEASON ps ON ps.PLOT_ID = pl.PLOT_ID AND ps.SEASON_ID = se.SEASON_ID
          JOIN AGRICULTURAL_PRACTICE ap ON ap.PLOT_SEASON_ID = ps.PLOT_SEASON_ID
          JOIN PRACTICE_INPUT pi ON pi.PRACTICE_ID = ap.PRACTICE_ID AND pi.INPUT_TYPE = 'FERTILIZER'
                                AND pi.INPUT_SEQ = f.FERTILIZER_SEQ_NO
         WHERE f.LOAD_ID = v_load AND f.S4_Q9 < 0
           AND NOT EXISTS (SELECT 1 FROM DATA_QUALITY_ISSUE q
                            WHERE q.TABLE_NAME = 'PRACTICE_INPUT' AND q.RECORD_ID = pi.INPUT_ID
                              AND q.RULE_CODE = 'NEGATIVE_SOURCE_VALUE');
        run_detail(v_run, 'DATA_QUALITY_ISSUE', SQL%ROWCOUNT);

        AGRI_AUDIT_PKG.LOG_EVENT('ALL_CORE_TABLES', 'LOAD',
            'Loaded staging batch ' || v_load || ' as run ' || v_run || '. ' || v_note);
        COMMIT;

        AGRI_SEC_PKG.SET_AUDIT(TRUE);
        AGRI_SEC_PKG.SET_SYSTEM_ACTOR(NULL);
        run_finish(v_run, 'SUCCESS', NVL(v_note, 'All staging rows merged'));
        DBMS_OUTPUT.PUT_LINE('Load run ' || v_run || ' finished: staging batch ' || v_load || ' merged. ' || v_note);
    EXCEPTION
        WHEN OTHERS THEN
            v_msg := SQLERRM || ' | ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
            ROLLBACK;
            AGRI_SEC_PKG.SET_AUDIT(TRUE);
            AGRI_SEC_PKG.SET_SYSTEM_ACTOR(NULL);
            IF v_run IS NOT NULL THEN
                run_finish(v_run, 'FAILED', v_msg);
            END IF;
            RAISE_APPLICATION_ERROR(-20303, 'Load failed: ' || SUBSTR(v_msg, 1, 1800));
    END LOAD_FROM_STAGING;

END AGRI_LOAD_PKG;
/

-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY AGRI_VALIDATE_PKG AS

    PROCEDURE RUN_VALIDATION (o_open_issues OUT NUMBER) IS
        v_by VARCHAR2(128);
        -- explicit cursor: practices whose Y/N flags disagree with the recorded inputs
        CURSOR c_flag_mismatch IS
            SELECT ap.PRACTICE_ID, ap.INORGANIC_FERTILIZER_USED, ap.PESTICIDE_USED,
                   (SELECT COUNT(*) FROM PRACTICE_INPUT i
                     WHERE i.PRACTICE_ID = ap.PRACTICE_ID AND i.INPUT_TYPE = 'FERTILIZER') AS N_FERT,
                   (SELECT COUNT(*) FROM PRACTICE_INPUT i
                     WHERE i.PRACTICE_ID = ap.PRACTICE_ID AND i.INPUT_TYPE = 'PESTICIDE') AS N_PEST
              FROM AGRICULTURAL_PRACTICE ap;
    BEGIN
        SAVEPOINT sp_validation;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        v_by := AGRI_SEC_PKG.CURRENT_ACTOR;

        -- previous automatic findings are closed; still-valid ones are found again below
        UPDATE DATA_QUALITY_ISSUE
           SET STATUS = 'RESOLVED', RESOLVED_AT = SYSTIMESTAMP, RESOLVED_BY = v_by
         WHERE STATUS = 'OPEN'
           AND RULE_CODE IN ('YIELD_OUTLIER', 'YIELD_NOT_COMPUTABLE', 'HARVEST_TOTAL_MISMATCH',
                             'FERTILIZER_FLAG_MISMATCH', 'PESTICIDE_FLAG_MISMATCH');

        -- yields above the 99th percentile of their crop (crops with at least 30 yields)
        INSERT INTO DATA_QUALITY_ISSUE (TABLE_NAME, RECORD_ID, RULE_CODE, SEVERITY, MESSAGE, DETECTED_BY)
        SELECT 'PRODUCTION_RECORD', x.PRODUCTION_ID, 'YIELD_OUTLIER', 'WARNING',
               'Yield ' || TO_CHAR(ROUND(x.YIELD_KG_HA)) || ' kg/ha is above the 99th percentile for this crop ('
               || TO_CHAR(ROUND(x.P99)) || ' kg/ha)', v_by
          FROM (SELECT pr.PRODUCTION_ID, pr.YIELD_KG_HA,
                       PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY pr.YIELD_KG_HA) OVER (PARTITION BY pr.CROP_ID) AS P99,
                       COUNT(*) OVER (PARTITION BY pr.CROP_ID) AS N
                  FROM PRODUCTION_RECORD pr
                 WHERE pr.YIELD_KG_HA IS NOT NULL) x
         WHERE x.N >= 30 AND x.YIELD_KG_HA > x.P99;

        -- rule 15 made visible: harvest recorded but no usable area
        INSERT INTO DATA_QUALITY_ISSUE (TABLE_NAME, RECORD_ID, RULE_CODE, SEVERITY, MESSAGE, DETECTED_BY)
        SELECT 'PRODUCTION_RECORD', pr.PRODUCTION_ID, 'YIELD_NOT_COMPUTABLE', 'INFO',
               'Harvest recorded but cultivated area is missing or zero (share ' || TO_CHAR(pr.AREA_SHARE_PCT) || ' %)', v_by
          FROM PRODUCTION_RECORD pr
         WHERE pr.TOTAL_HARVEST_KG > 0 AND NVL(pr.CULTIVATED_AREA_HA, 0) = 0;

        -- total harvest should equal harvested + remaining
        INSERT INTO DATA_QUALITY_ISSUE (TABLE_NAME, RECORD_ID, RULE_CODE, SEVERITY, MESSAGE, DETECTED_BY)
        SELECT 'PRODUCTION_RECORD', pr.PRODUCTION_ID, 'HARVEST_TOTAL_MISMATCH', 'WARNING',
               'Total ' || TO_CHAR(pr.TOTAL_HARVEST_KG) || ' kg differs from harvested + remaining ('
               || TO_CHAR(NVL(pr.HARVESTED_KG, 0) + NVL(pr.REMAINING_KG, 0)) || ' kg)', v_by
          FROM PRODUCTION_RECORD pr
         WHERE pr.TOTAL_HARVEST_KG IS NOT NULL
           AND (pr.HARVESTED_KG IS NOT NULL OR pr.REMAINING_KG IS NOT NULL)
           AND ABS(pr.TOTAL_HARVEST_KG - (NVL(pr.HARVESTED_KG, 0) + NVL(pr.REMAINING_KG, 0)))
               > GREATEST(1, 0.01 * pr.TOTAL_HARVEST_KG);

        -- practice flags versus recorded inputs (cursor loop)
        FOR r IN c_flag_mismatch LOOP
            IF (r.INORGANIC_FERTILIZER_USED = 'N' AND r.N_FERT > 0) OR (r.INORGANIC_FERTILIZER_USED = 'Y' AND r.N_FERT = 0) THEN
                INSERT INTO DATA_QUALITY_ISSUE (TABLE_NAME, RECORD_ID, RULE_CODE, SEVERITY, MESSAGE, DETECTED_BY)
                VALUES ('AGRICULTURAL_PRACTICE', r.PRACTICE_ID, 'FERTILIZER_FLAG_MISMATCH', 'WARNING',
                        'Inorganic fertilizer flag is ' || r.INORGANIC_FERTILIZER_USED || ' but ' || r.N_FERT
                        || ' fertilizer input(s) are recorded', v_by);
            END IF;
            IF (r.PESTICIDE_USED = 'N' AND r.N_PEST > 0) OR (r.PESTICIDE_USED = 'Y' AND r.N_PEST = 0) THEN
                INSERT INTO DATA_QUALITY_ISSUE (TABLE_NAME, RECORD_ID, RULE_CODE, SEVERITY, MESSAGE, DETECTED_BY)
                VALUES ('AGRICULTURAL_PRACTICE', r.PRACTICE_ID, 'PESTICIDE_FLAG_MISMATCH', 'WARNING',
                        'Pesticide flag is ' || r.PESTICIDE_USED || ' but ' || r.N_PEST
                        || ' pesticide input(s) are recorded', v_by);
            END IF;
        END LOOP;

        SELECT COUNT(*) INTO o_open_issues FROM DATA_QUALITY_ISSUE WHERE STATUS = 'OPEN';
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Validation finished: ' || o_open_issues || ' open issue(s)');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_validation;
            RAISE;
    END RUN_VALIDATION;

    PROCEDURE SET_ISSUE_STATUS (p_issue_id IN NUMBER, p_status IN VARCHAR2) IS
        v_status VARCHAR2(10) := UPPER(TRIM(p_status));
        v_by     VARCHAR2(128);
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
        IF v_status NOT IN ('OPEN', 'RESOLVED', 'ACCEPTED') OR v_status IS NULL THEN
            RAISE_APPLICATION_ERROR(-20217, 'Status must be OPEN, RESOLVED or ACCEPTED');
        END IF;
        v_by := AGRI_SEC_PKG.CURRENT_ACTOR;
        UPDATE DATA_QUALITY_ISSUE
           SET STATUS = v_status,
               RESOLVED_AT = CASE WHEN v_status = 'OPEN' THEN NULL ELSE SYSTIMESTAMP END,
               RESOLVED_BY = CASE WHEN v_status = 'OPEN' THEN NULL ELSE v_by END
         WHERE ISSUE_ID = p_issue_id;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20218, 'Issue not found: ' || p_issue_id);
        END IF;
        COMMIT;
    END SET_ISSUE_STATUS;

END AGRI_VALIDATE_PKG;
/

-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY AGRI_REPORT_PKG AS

    FUNCTION TOP_DISTRICTS_BY_YIELD (p_crop_id IN NUMBER, p_season_code IN VARCHAR2, p_top_n IN NUMBER DEFAULT 10)
        RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        OPEN c FOR
            SELECT * FROM (
                SELECT RANK() OVER (ORDER BY y.AREA_WEIGHTED_YIELD_KG_HA DESC NULLS LAST) AS YIELD_RANK,
                       y.DISTRICT_ID, y.DISTRICT_NAME, y.PROVINCE_NAME, y.CROP_NAME, y.SEASON_CODE,
                       y.RECORDS_WITH_YIELD, y.AREA_WEIGHTED_YIELD_KG_HA, y.MEDIAN_YIELD_KG_HA, y.MEAN_YIELD_KG_HA
                  FROM V_YIELD_SUMMARY y
                 WHERE y.CROP_ID = p_crop_id
                   AND y.SEASON_CODE = UPPER(p_season_code)
                   AND y.RECORDS_WITH_YIELD >= 5)          -- small samples are left out
             WHERE YIELD_RANK <= NVL(p_top_n, 10)
             ORDER BY YIELD_RANK;
        RETURN c;
    END TOP_DISTRICTS_BY_YIELD;

    FUNCTION PRODUCTION_CHANGE (p_season_from IN VARCHAR2, p_season_to IN VARCHAR2, p_crop_id IN NUMBER DEFAULT NULL)
        RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        OPEN c FOR
            SELECT x.CROP_ID, x.CROP_NAME, x.HARVEST_KG_FROM, x.HARVEST_KG_TO,
                   x.HARVEST_KG_TO - x.HARVEST_KG_FROM AS CHANGE_KG,
                   ROUND(100 * (x.HARVEST_KG_TO - x.HARVEST_KG_FROM) / NULLIF(x.HARVEST_KG_FROM, 0), 1) AS CHANGE_PCT,
                   x.EST_PRODUCTION_KG_FROM, x.EST_PRODUCTION_KG_TO,
                   ROUND(100 * (x.EST_PRODUCTION_KG_TO - x.EST_PRODUCTION_KG_FROM)
                         / NULLIF(x.EST_PRODUCTION_KG_FROM, 0), 1) AS EST_CHANGE_PCT
              FROM (SELECT s.CROP_ID, s.CROP_NAME,
                           SUM(CASE WHEN s.SEASON_CODE = UPPER(p_season_from) THEN s.HARVEST_KG END) AS HARVEST_KG_FROM,
                           SUM(CASE WHEN s.SEASON_CODE = UPPER(p_season_to)   THEN s.HARVEST_KG END) AS HARVEST_KG_TO,
                           SUM(CASE WHEN s.SEASON_CODE = UPPER(p_season_from) THEN s.EST_TOTAL_PRODUCTION_KG END) AS EST_PRODUCTION_KG_FROM,
                           SUM(CASE WHEN s.SEASON_CODE = UPPER(p_season_to)   THEN s.EST_TOTAL_PRODUCTION_KG END) AS EST_PRODUCTION_KG_TO
                      FROM V_SEASON_PRODUCTION s
                     WHERE s.SEASON_CODE IN (UPPER(p_season_from), UPPER(p_season_to))
                       AND (p_crop_id IS NULL OR s.CROP_ID = p_crop_id)
                     GROUP BY s.CROP_ID, s.CROP_NAME) x
             ORDER BY NVL(x.EST_PRODUCTION_KG_TO, 0) + NVL(x.EST_PRODUCTION_KG_FROM, 0) DESC;
        RETURN c;
    END PRODUCTION_CHANGE;

    FUNCTION AVERAGE_YIELD (p_crop_id IN NUMBER, p_season_code IN VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        OPEN c FOR
            SELECT d.CROP_ID, d.CROP_NAME, NVL(UPPER(p_season_code), 'ALL') AS SEASON,
                   COUNT(*)                                             AS RECORDS_WITH_YIELD,
                   ROUND(AVG(d.YIELD_KG_HA), 1)                         AS MEAN_YIELD_KG_HA,
                   ROUND(MEDIAN(d.YIELD_KG_HA), 1)                      AS MEDIAN_YIELD_KG_HA,
                   ROUND(SUM(d.TOTAL_HARVEST_KG) / NULLIF(SUM(d.CULTIVATED_AREA_HA), 0), 1) AS AREA_WEIGHTED_YIELD_KG_HA,
                   ROUND(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY d.YIELD_KG_HA), 1) AS P25_YIELD_KG_HA,
                   ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY d.YIELD_KG_HA), 1) AS P75_YIELD_KG_HA
              FROM V_PRODUCTION_DETAIL d
             WHERE d.CROP_ID = p_crop_id
               AND (p_season_code IS NULL OR d.SEASON_CODE = UPPER(p_season_code))
               AND d.YIELD_KG_HA IS NOT NULL
               AND d.IS_YIELD_OUTLIER = 'N'
             GROUP BY d.CROP_ID, d.CROP_NAME;
        RETURN c;
    END AVERAGE_YIELD;

    FUNCTION AREA_VS_HARVEST (p_crop_id IN NUMBER DEFAULT NULL, p_season_code IN VARCHAR2 DEFAULT NULL)
        RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        OPEN c FOR
            SELECT d.DISTRICT_ID, d.DISTRICT_NAME, d.PROVINCE_NAME,
                   COUNT(*)                                                 AS PRODUCTION_RECORDS,
                   ROUND(SUM(d.CULTIVATED_AREA_HA), 3)                      AS SAMPLE_AREA_HA,
                   ROUND(SUM(d.TOTAL_HARVEST_KG), 0)                        AS SAMPLE_HARVEST_KG,
                   ROUND(SUM(CASE WHEN d.YIELD_KG_HA IS NOT NULL THEN d.TOTAL_HARVEST_KG END)
                         / NULLIF(SUM(CASE WHEN d.YIELD_KG_HA IS NOT NULL THEN d.CULTIVATED_AREA_HA END), 0), 1)
                                                                            AS AREA_WEIGHTED_YIELD_KG_HA,
                   ROUND(SUM(d.CULTIVATED_AREA_HA * d.SURVEY_WEIGHT), 0)    AS EST_AREA_HA,
                   ROUND(SUM(d.TOTAL_HARVEST_KG * d.SURVEY_WEIGHT), 0)      AS EST_PRODUCTION_KG
              FROM V_PRODUCTION_DETAIL d
             WHERE (p_crop_id IS NULL OR d.CROP_ID = p_crop_id)
               AND (p_season_code IS NULL OR d.SEASON_CODE = UPPER(p_season_code))
               AND d.IS_YIELD_OUTLIER = 'N'
             GROUP BY d.DISTRICT_ID, d.DISTRICT_NAME, d.PROVINCE_NAME
             ORDER BY EST_PRODUCTION_KG DESC NULLS LAST;
        RETURN c;
    END AREA_VS_HARVEST;

    FUNCTION PRACTICE_EFFECT (p_crop_id IN NUMBER, p_season_code IN VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        OPEN c FOR
            SELECT NVL(d.INORGANIC_FERTILIZER_USED, '?') AS INORGANIC_FERTILIZER,
                   NVL(d.IRRIGATED, '?')                 AS IRRIGATED,
                   COUNT(*)                              AS RECORDS_WITH_YIELD,
                   ROUND(MEDIAN(d.YIELD_KG_HA), 1)       AS MEDIAN_YIELD_KG_HA,
                   ROUND(AVG(d.YIELD_KG_HA), 1)          AS MEAN_YIELD_KG_HA,
                   ROUND(SUM(d.TOTAL_HARVEST_KG) / NULLIF(SUM(d.CULTIVATED_AREA_HA), 0), 1) AS AREA_WEIGHTED_YIELD_KG_HA
              FROM V_PRODUCTION_DETAIL d
             WHERE d.CROP_ID = p_crop_id
               AND (p_season_code IS NULL OR d.SEASON_CODE = UPPER(p_season_code))
               AND d.YIELD_KG_HA IS NOT NULL
               AND d.IS_YIELD_OUTLIER = 'N'
             GROUP BY NVL(d.INORGANIC_FERTILIZER_USED, '?'), NVL(d.IRRIGATED, '?')
             ORDER BY 1, 2;
        RETURN c;
    END PRACTICE_EFFECT;

    FUNCTION PRODUCTION_TREND (p_crop_id IN NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        OPEN c FOR
            SELECT s.SEASON_CODE, s.SEASON_START,
                   SUM(s.PRODUCTION_RECORDS)           AS PRODUCTION_RECORDS,
                   ROUND(SUM(s.CULTIVATED_AREA_HA), 3) AS SAMPLE_AREA_HA,
                   ROUND(SUM(s.HARVEST_KG), 0)         AS SAMPLE_HARVEST_KG,
                   SUM(s.EST_TOTAL_PRODUCTION_KG)      AS EST_PRODUCTION_KG,
                   ROUND(SUM(s.HARVEST_KG) / NULLIF(SUM(s.CULTIVATED_AREA_HA), 0), 1) AS AREA_WEIGHTED_YIELD_KG_HA
              FROM V_SEASON_PRODUCTION s
             WHERE p_crop_id IS NULL OR s.CROP_ID = p_crop_id
             GROUP BY s.SEASON_CODE, s.SEASON_START
             ORDER BY s.SEASON_START;
        RETURN c;
    END PRODUCTION_TREND;

    FUNCTION YIELD_CONTEXT (p_crop_id IN NUMBER, p_district_id IN NUMBER) RETURN SYS_REFCURSOR IS
        c          SYS_REFCURSOR;
        v_province NUMBER;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        SELECT MAX(PROVINCE_ID) INTO v_province FROM DISTRICT WHERE DISTRICT_ID = p_district_id;
        OPEN c FOR
            SELECT 'DISTRICT' AS LEVEL_NAME, COUNT(*) AS RECORDS_WITH_YIELD,
                   ROUND(MEDIAN(d.YIELD_KG_HA), 1) AS MEDIAN_YIELD_KG_HA,
                   ROUND(SUM(d.TOTAL_HARVEST_KG) / NULLIF(SUM(d.CULTIVATED_AREA_HA), 0), 1) AS AREA_WEIGHTED_YIELD_KG_HA,
                   ROUND(100 * AVG(CASE WHEN d.INORGANIC_FERTILIZER_USED = 'Y' THEN 1 ELSE 0 END), 1) AS PCT_WITH_FERTILIZER,
                   ROUND(100 * AVG(CASE WHEN d.IRRIGATED = 'Y' THEN 1 ELSE 0 END), 1) AS PCT_IRRIGATED
              FROM V_PRODUCTION_DETAIL d
             WHERE d.CROP_ID = p_crop_id AND d.DISTRICT_ID = p_district_id
               AND d.YIELD_KG_HA IS NOT NULL AND d.IS_YIELD_OUTLIER = 'N'
            UNION ALL
            SELECT 'PROVINCE', COUNT(*), ROUND(MEDIAN(d.YIELD_KG_HA), 1),
                   ROUND(SUM(d.TOTAL_HARVEST_KG) / NULLIF(SUM(d.CULTIVATED_AREA_HA), 0), 1),
                   ROUND(100 * AVG(CASE WHEN d.INORGANIC_FERTILIZER_USED = 'Y' THEN 1 ELSE 0 END), 1),
                   ROUND(100 * AVG(CASE WHEN d.IRRIGATED = 'Y' THEN 1 ELSE 0 END), 1)
              FROM V_PRODUCTION_DETAIL d
             WHERE d.CROP_ID = p_crop_id AND d.PROVINCE_ID = v_province
               AND d.YIELD_KG_HA IS NOT NULL AND d.IS_YIELD_OUTLIER = 'N'
            UNION ALL
            SELECT 'NATIONAL', COUNT(*), ROUND(MEDIAN(d.YIELD_KG_HA), 1),
                   ROUND(SUM(d.TOTAL_HARVEST_KG) / NULLIF(SUM(d.CULTIVATED_AREA_HA), 0), 1),
                   ROUND(100 * AVG(CASE WHEN d.INORGANIC_FERTILIZER_USED = 'Y' THEN 1 ELSE 0 END), 1),
                   ROUND(100 * AVG(CASE WHEN d.IRRIGATED = 'Y' THEN 1 ELSE 0 END), 1)
              FROM V_PRODUCTION_DETAIL d
             WHERE d.CROP_ID = p_crop_id
               AND d.YIELD_KG_HA IS NOT NULL AND d.IS_YIELD_OUTLIER = 'N';
        RETURN c;
    END YIELD_CONTEXT;

    FUNCTION AUDIT_TRAIL (p_table_name IN VARCHAR2, p_record_id IN NUMBER) RETURN SYS_REFCURSOR IS
        c       SYS_REFCURSOR;
        v_actor VARCHAR2(128);
    BEGIN
        IF AGRI_SEC_PKG.HAS_ROLE(AGRI_SEC_PKG.C_ADMINISTRATOR) THEN
            OPEN c FOR
                SELECT a.AUDIT_ID, a.TABLE_NAME, a.RECORD_ID, a.RECORD_CODE, a.ACTION, a.COLUMN_NAME,
                       a.OLD_VALUE, a.NEW_VALUE, a.CHANGED_BY, a.CHANGED_AT
                  FROM AUDIT_LOG a
                 WHERE a.TABLE_NAME = UPPER(p_table_name) AND a.RECORD_ID = p_record_id
                 ORDER BY a.CHANGED_AT, a.AUDIT_ID;
        ELSE
            AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_DATA_OFFICER);
            v_actor := AGRI_SEC_PKG.CURRENT_ACTOR;
            OPEN c FOR
                SELECT a.AUDIT_ID, a.TABLE_NAME, a.RECORD_ID, a.RECORD_CODE, a.ACTION, a.COLUMN_NAME,
                       a.OLD_VALUE, a.NEW_VALUE, a.CHANGED_BY, a.CHANGED_AT
                  FROM AUDIT_LOG a
                 WHERE a.TABLE_NAME = UPPER(p_table_name) AND a.RECORD_ID = p_record_id
                   AND a.CHANGED_BY = v_actor
                 ORDER BY a.CHANGED_AT, a.AUDIT_ID;
        END IF;
        RETURN c;
    END AUDIT_TRAIL;

    FUNCTION SEARCH_PRODUCTION (p_district_id IN NUMBER DEFAULT NULL, p_crop_id IN NUMBER DEFAULT NULL,
                                p_season_code IN VARCHAR2 DEFAULT NULL, p_max_rows IN NUMBER DEFAULT 500)
        RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        OPEN c FOR
            SELECT d.PRODUCTION_ID, d.SEASON_CODE, d.PROVINCE_NAME, d.DISTRICT_NAME, d.FARMER_CODE, d.PLOT_CODE,
                   d.CROP_NAME, d.PLOT_AREA_HA, d.AREA_SHARE_PCT, d.CULTIVATED_AREA_HA, d.TOTAL_HARVEST_KG,
                   d.HARVEST_STATUS, d.YIELD_KG_HA, d.INORGANIC_FERTILIZER_USED, d.IRRIGATED, d.IS_YIELD_OUTLIER
              FROM V_PRODUCTION_DETAIL d
             WHERE (p_district_id IS NULL OR d.DISTRICT_ID = p_district_id)
               AND (p_crop_id IS NULL OR d.CROP_ID = p_crop_id)
               AND (p_season_code IS NULL OR d.SEASON_CODE = UPPER(p_season_code))
             ORDER BY d.SEASON_CODE, d.DISTRICT_NAME, d.PLOT_CODE, d.CROP_NAME
             FETCH FIRST NVL(p_max_rows, 500) ROWS ONLY;
        RETURN c;
    END SEARCH_PRODUCTION;

END AGRI_REPORT_PKG;
/

-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY AGRI_ML_PKG AS

    PROCEDURE REGISTER_MODEL (p_version_label IN VARCHAR2, p_algorithm IN VARCHAR2,
                              p_trained_at IN TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP,
                              p_training_rows IN NUMBER DEFAULT NULL, p_mae IN NUMBER DEFAULT NULL,
                              p_rmse IN NUMBER DEFAULT NULL, p_r2 IN NUMBER DEFAULT NULL,
                              p_artifact_path IN VARCHAR2 DEFAULT NULL, p_notes IN VARCHAR2 DEFAULT NULL,
                              o_model_id OUT NUMBER) IS
    BEGIN
        SAVEPOINT sp_register_model;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_ADMINISTRATOR);
        INSERT INTO MODEL_VERSION (VERSION_LABEL, ALGORITHM, TRAINED_AT, TRAINING_ROWS, MAE, RMSE, R2,
                                   ARTIFACT_PATH, NOTES)
        VALUES (p_version_label, p_algorithm, p_trained_at, p_training_rows, p_mae, p_rmse, p_r2,
                p_artifact_path, p_notes)
        RETURNING MODEL_ID INTO o_model_id;
        COMMIT;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK TO sp_register_model;
            RAISE_APPLICATION_ERROR(-20410, 'Model version label already exists: ' || p_version_label);
        WHEN OTHERS THEN
            ROLLBACK TO sp_register_model;
            RAISE;
    END REGISTER_MODEL;

    PROCEDURE ADD_FEATURE (p_model_id IN NUMBER, p_feature_name IN VARCHAR2) IS
        v_name   VARCHAR2(60) := UPPER(TRIM(p_feature_name));
        v_exists NUMBER;
    BEGIN
        SAVEPOINT sp_add_feature;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_ADMINISTRATOR);
        IF v_name IN ('TOTAL_HARVEST_KG', 'HARVESTED_KG', 'REMAINING_KG', 'YIELD_KG_HA',
                      'HARVEST_STATUS', 'TARGET_YIELD_KG_HA') THEN
            RAISE_APPLICATION_ERROR(-20401, v_name || ' cannot be a feature: it is the target or derived from it (rule 17)');
        END IF;
        SELECT COUNT(*) INTO v_exists
          FROM USER_TAB_COLUMNS
         WHERE TABLE_NAME = 'V_ML_TRAINING_DATA' AND COLUMN_NAME = v_name
           AND COLUMN_NAME NOT IN ('PRODUCTION_ID', 'TARGET_YIELD_KG_HA');
        IF v_exists = 0 THEN
            RAISE_APPLICATION_ERROR(-20402, v_name || ' is not a column of V_ML_TRAINING_DATA');
        END IF;
        INSERT INTO MODEL_FEATURE (MODEL_ID, FEATURE_NAME) VALUES (p_model_id, v_name);
        COMMIT;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK TO sp_add_feature;            -- already registered: nothing to do
        WHEN OTHERS THEN
            ROLLBACK TO sp_add_feature;
            RAISE;
    END ADD_FEATURE;

    PROCEDURE ACTIVATE_MODEL (p_model_id IN NUMBER) IS
        v_features NUMBER;
    BEGIN
        SAVEPOINT sp_activate_model;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_ADMINISTRATOR);
        SELECT COUNT(*) INTO v_features FROM MODEL_FEATURE WHERE MODEL_ID = p_model_id;
        IF v_features = 0 THEN
            RAISE_APPLICATION_ERROR(-20404, 'Register the model''s features before activating it');
        END IF;
        UPDATE MODEL_VERSION SET IS_ACTIVE = 'N' WHERE IS_ACTIVE = 'Y' AND MODEL_ID <> p_model_id;
        UPDATE MODEL_VERSION SET IS_ACTIVE = 'Y' WHERE MODEL_ID = p_model_id;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20403, 'Model not found: ' || p_model_id);
        END IF;
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_activate_model;
            RAISE;
    END ACTIVATE_MODEL;

    FUNCTION ACTIVE_MODEL_ID RETURN NUMBER IS
        v_id NUMBER;
    BEGIN
        SELECT MAX(MODEL_ID) INTO v_id FROM MODEL_VERSION WHERE IS_ACTIVE = 'Y';
        RETURN v_id;
    END ACTIVE_MODEL_ID;

    FUNCTION TRAINING_DATA (p_crop_id IN NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR IS
        c SYS_REFCURSOR;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_ADMINISTRATOR);
        OPEN c FOR
            SELECT t.* FROM V_ML_TRAINING_DATA t
             WHERE p_crop_id IS NULL OR t.CROP_ID = p_crop_id;
        RETURN c;
    END TRAINING_DATA;

    PROCEDURE RECORD_PREDICTION (p_crop_id IN NUMBER, p_district_id IN NUMBER, p_season_letter IN VARCHAR2,
                                 p_area_ha IN NUMBER, p_seed_type_code IN NUMBER, p_inorganic IN VARCHAR2,
                                 p_organic IN VARCHAR2, p_pesticide IN VARCHAR2, p_irrigated IN VARCHAR2,
                                 p_predicted_yield IN NUMBER, p_input_json IN CLOB DEFAULT NULL,
                                 p_model_id IN NUMBER DEFAULT NULL, o_prediction_id OUT NUMBER) IS
        v_model   NUMBER := p_model_id;
        v_user_id NUMBER;
    BEGIN
        SAVEPOINT sp_record_prediction;
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        IF v_model IS NULL THEN
            v_model := ACTIVE_MODEL_ID;
        END IF;
        IF v_model IS NULL THEN
            RAISE_APPLICATION_ERROR(-20405, 'No active model version: an administrator must activate one (rule 18)');
        END IF;
        IF p_area_ha IS NOT NULL AND p_area_ha <= 0 THEN
            RAISE_APPLICATION_ERROR(-20406, 'Area must be greater than zero');
        END IF;
        IF p_predicted_yield IS NULL OR p_predicted_yield < 0 THEN
            RAISE_APPLICATION_ERROR(-20407, 'Predicted yield must be zero or more');
        END IF;
        IF p_input_json IS NOT NULL
           AND (DBMS_LOB.INSTR(UPPER(p_input_json), 'HARVEST') > 0 OR DBMS_LOB.INSTR(UPPER(p_input_json), 'YIELD') > 0) THEN
            RAISE_APPLICATION_ERROR(-20408, 'Prediction inputs must not include harvest or yield values (rule 17)');
        END IF;
        v_user_id := AGRI_SEC_PKG.ACTOR_USER_ID;
        INSERT INTO YIELD_PREDICTION (MODEL_ID, REQUESTED_BY, CROP_ID, DISTRICT_ID, SEASON_LETTER, AREA_HA,
                                      SEED_TYPE_CODE, INORGANIC_FERTILIZER, ORGANIC_FERTILIZER, PESTICIDE, IRRIGATED,
                                      INPUT_JSON, PREDICTED_YIELD_KG_HA)
        VALUES (v_model, v_user_id, p_crop_id, p_district_id, UPPER(p_season_letter), p_area_ha,
                p_seed_type_code, UPPER(p_inorganic), UPPER(p_organic), UPPER(p_pesticide), UPPER(p_irrigated),
                p_input_json, ROUND(p_predicted_yield, 2))
        RETURNING PREDICTION_ID INTO o_prediction_id;
        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO sp_record_prediction;
            IF SQLCODE = -2291 THEN
                RAISE_APPLICATION_ERROR(-20409, 'Unknown crop, district or model: ' || SQLERRM);
            ELSIF SQLCODE = -2290 THEN
                RAISE_APPLICATION_ERROR(-20411, 'Invalid prediction input: ' || SQLERRM);
            END IF;
            RAISE;
    END RECORD_PREDICTION;

    FUNCTION MY_PREDICTIONS RETURN SYS_REFCURSOR IS
        c         SYS_REFCURSOR;
        v_user_id NUMBER;
    BEGIN
        AGRI_SEC_PKG.ASSERT_ROLE(AGRI_SEC_PKG.C_GENERAL_USER);
        v_user_id := AGRI_SEC_PKG.ACTOR_USER_ID;
        OPEN c FOR
            SELECT p.PREDICTION_ID, p.PREDICTION_DATE, c2.CROP_NAME, d.DISTRICT_NAME, p.SEASON_LETTER, p.AREA_HA,
                   p.PREDICTED_YIELD_KG_HA, p.PREDICTED_PRODUCTION_KG, m.VERSION_LABEL AS MODEL_VERSION
              FROM YIELD_PREDICTION p
              JOIN CROP c2          ON c2.CROP_ID = p.CROP_ID
              JOIN DISTRICT d       ON d.DISTRICT_ID = p.DISTRICT_ID
              JOIN MODEL_VERSION m  ON m.MODEL_ID = p.MODEL_ID
             WHERE p.REQUESTED_BY = v_user_id
             ORDER BY p.PREDICTION_DATE DESC;
        RETURN c;
    END MY_PREDICTIONS;

END AGRI_ML_PKG;
/
