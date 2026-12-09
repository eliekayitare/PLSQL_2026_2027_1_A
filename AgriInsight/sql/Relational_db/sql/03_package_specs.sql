-- =====================================================================
-- 03_package_specs.sql  –  AgriInsight Rwanda package specifications
-- Run as AGRI (via install.sql). Bodies are in 05_package_bodies.sql.
--
-- AGRI_UTIL_PKG      unit conversion and yield rules (rules 13–15)
-- AGRI_SEC_PKG       current user, roles, user management (rule 19)
-- AGRI_AUDIT_PKG     audit-trail writer used by triggers (rule 20)
-- AGRI_DATA_PKG      register/update farmers, farms, plots, production (Data Officer)
-- AGRI_LOAD_PKG      load the cleaned dataset from AHS_STG (Administrator)
-- AGRI_VALIDATE_PKG  data validation; flags records without altering them
-- AGRI_REPORT_PKG    answers to the proposal's questions 1–8 (ref cursors)
-- AGRI_ML_PKG        model versions and stored predictions (rules 16–18)
--
-- Error numbers: -20100..-20199 security, -20200..-20299 data rules,
--                -20300..-20399 load, -20400..-20499 predictions.
-- =====================================================================

CREATE OR REPLACE PACKAGE AGRI_UTIL_PKG AS
    -- 1 -> 'Y', 2 -> 'N', anything else -> NULL (survey yes/no coding)
    FUNCTION YN (p_code IN NUMBER) RETURN VARCHAR2 DETERMINISTIC;
    -- rule 14: square metres to hectares
    FUNCTION SQM_TO_HA (p_sqm IN NUMBER) RETURN NUMBER DETERMINISTIC;
    -- area of a crop = plot area x share of the plot, in hectares
    FUNCTION SHARE_AREA_HA (p_plot_area_sqm IN NUMBER, p_share_pct IN NUMBER) RETURN NUMBER DETERMINISTIC;
    -- rules 13 and 15: kg/ha, or NULL when harvest is missing or area missing/zero/invalid
    FUNCTION CALC_YIELD_KG_HA (p_harvest_kg IN NUMBER, p_area_ha IN NUMBER) RETURN NUMBER DETERMINISTIC;
    -- negative -> NULL (invalid values are not turned into zeros, rule 12)
    FUNCTION NON_NEGATIVE (p_value IN NUMBER) RETURN NUMBER DETERMINISTIC;
    -- business codes for survey records
    FUNCTION FARMER_CODE_FOR_HH (p_hhid IN NUMBER) RETURN VARCHAR2 DETERMINISTIC;
    FUNCTION FARM_CODE_FOR_HH (p_hhid IN NUMBER) RETURN VARCHAR2 DETERMINISTIC;
    FUNCTION PLOT_CODE_FOR_HH (p_hhid IN NUMBER, p_plot_no IN NUMBER) RETURN VARCHAR2 DETERMINISTIC;
END AGRI_UTIL_PKG;
/

CREATE OR REPLACE PACKAGE AGRI_SEC_PKG AS
    C_GENERAL_USER  CONSTANT VARCHAR2(20) := 'GENERAL_USER';
    C_DATA_OFFICER  CONSTANT VARCHAR2(20) := 'DATA_OFFICER';
    C_ADMINISTRATOR CONSTANT VARCHAR2(20) := 'ADMINISTRATOR';

    -- The backend calls SET_ACTOR at the start of every request (after it has checked
    -- the password) and CLEAR_ACTOR at the end. Raises -20100 for unknown/inactive users.
    PROCEDURE SET_ACTOR (p_username IN VARCHAR2);
    PROCEDURE CLEAR_ACTOR;
    -- name recorded by stamps and audit for batch jobs (e.g. 'ETL_LOAD#3')
    PROCEDURE SET_SYSTEM_ACTOR (p_name IN VARCHAR2);
    FUNCTION  CURRENT_ACTOR RETURN VARCHAR2;
    FUNCTION  ACTOR_USER_ID RETURN NUMBER;
    FUNCTION  ACTOR_ROLE RETURN VARCHAR2;
    -- TRUE when the current actor has at least the given role
    -- (ADMINISTRATOR > DATA_OFFICER > GENERAL_USER). The schema owner working
    -- directly in SQL Developer counts as a system administrator.
    FUNCTION  HAS_ROLE (p_min_role IN VARCHAR2) RETURN BOOLEAN;
    FUNCTION  HAS_ROLE_YN (p_min_role IN VARCHAR2) RETURN VARCHAR2;
    -- raises -20101 when the actor lacks the role (rule 19)
    PROCEDURE ASSERT_ROLE (p_min_role IN VARCHAR2);

    -- audit switch used by bulk loads (triggers skip row-level audit when FALSE)
    FUNCTION  AUDIT_ENABLED RETURN BOOLEAN;
    PROCEDURE SET_AUDIT (p_enabled IN BOOLEAN);

    -- self-registration: every new account starts as GENERAL_USER
    PROCEDURE REGISTER_USER (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_email IN VARCHAR2,
                             p_password_hash IN VARCHAR2, o_user_id OUT NUMBER);
    -- administrator only
    PROCEDURE CREATE_USER (p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_email IN VARCHAR2,
                           p_password_hash IN VARCHAR2, p_role_code IN VARCHAR2, o_user_id OUT NUMBER);
    PROCEDURE CHANGE_ROLE (p_username IN VARCHAR2, p_role_code IN VARCHAR2);
    PROCEDURE SET_ACTIVE (p_username IN VARCHAR2, p_active IN VARCHAR2);
    -- the user themself or an administrator
    PROCEDURE SET_PASSWORD_HASH (p_username IN VARCHAR2, p_password_hash IN VARCHAR2);
    -- for the backend's login check (no actor needed): user_id, password_hash, role, is_active
    FUNCTION  GET_LOGIN_INFO (p_username IN VARCHAR2) RETURN SYS_REFCURSOR;
    PROCEDURE RECORD_LOGIN (p_username IN VARCHAR2, p_success IN VARCHAR2);
END AGRI_SEC_PKG;
/

CREATE OR REPLACE PACKAGE AGRI_AUDIT_PKG AS
    PROCEDURE LOG_ROW (p_table IN VARCHAR2, p_record_id IN NUMBER, p_record_code IN VARCHAR2, p_action IN VARCHAR2);
    -- logs only when old and new differ (NULL-safe)
    PROCEDURE LOG_COL (p_table IN VARCHAR2, p_record_id IN NUMBER, p_record_code IN VARCHAR2,
                       p_column IN VARCHAR2, p_old IN VARCHAR2, p_new IN VARCHAR2);
    PROCEDURE LOG_COL (p_table IN VARCHAR2, p_record_id IN NUMBER, p_record_code IN VARCHAR2,
                       p_column IN VARCHAR2, p_old IN NUMBER, p_new IN NUMBER);
    PROCEDURE LOG_COL (p_table IN VARCHAR2, p_record_id IN NUMBER, p_record_code IN VARCHAR2,
                       p_column IN VARCHAR2, p_old IN DATE, p_new IN DATE);
    -- one summary entry, e.g. for a bulk load
    PROCEDURE LOG_EVENT (p_table IN VARCHAR2, p_action IN VARCHAR2, p_message IN VARCHAR2);
END AGRI_AUDIT_PKG;
/

CREATE OR REPLACE PACKAGE AGRI_DATA_PKG AS
    -- All procedures require DATA_OFFICER (deletes require ADMINISTRATOR).
    -- Each call is one transaction: it commits on success and rolls back its own
    -- changes on error (except inside SAVE_HARVEST_ENTRY, which commits once at the end).
    PROCEDURE REGISTER_FARMER (p_full_name IN VARCHAR2, p_sex IN VARCHAR2, p_district_id IN NUMBER,
                               p_phone IN VARCHAR2 DEFAULT NULL, p_age IN NUMBER DEFAULT NULL,
                               o_farmer_id OUT NUMBER, o_farmer_code OUT VARCHAR2);
    PROCEDURE UPDATE_FARMER (p_farmer_id IN NUMBER, p_full_name IN VARCHAR2, p_sex IN VARCHAR2,
                             p_district_id IN NUMBER, p_phone IN VARCHAR2 DEFAULT NULL, p_age IN NUMBER DEFAULT NULL);
    PROCEDURE REGISTER_FARM (p_farmer_id IN NUMBER, p_farm_name IN VARCHAR2, p_district_id IN NUMBER,
                             p_total_land_ha IN NUMBER DEFAULT NULL,
                             o_farm_id OUT NUMBER, o_farm_code OUT VARCHAR2);
    PROCEDURE REGISTER_PLOT (p_farm_id IN NUMBER, p_plot_no IN NUMBER DEFAULT NULL,
                             p_land_title IN NUMBER DEFAULT NULL,
                             o_plot_id OUT NUMBER, o_plot_code OUT VARCHAR2);
    PROCEDURE ADD_SEASON (p_agric_year IN NUMBER, p_letter IN VARCHAR2, p_start_date IN DATE, p_end_date IN DATE,
                          o_season_id OUT NUMBER);
    -- insert or update the plot's area and use for a season
    PROCEDURE SAVE_PLOT_SEASON (p_plot_id IN NUMBER, p_season_id IN NUMBER, p_area_sqm IN NUMBER,
                                p_land_use_code IN NUMBER DEFAULT 96, p_access_mode_code IN NUMBER DEFAULT NULL,
                                o_plot_season_id OUT NUMBER);
    -- insert or update a production record (plot-season + crop + harvest cycle)
    PROCEDURE SAVE_PRODUCTION (p_plot_season_id IN NUMBER, p_crop_id IN NUMBER, p_area_share_pct IN NUMBER,
                               p_total_harvest_kg IN NUMBER, p_harvested_kg IN NUMBER DEFAULT NULL,
                               p_remaining_kg IN NUMBER DEFAULT NULL, p_seed_type_code IN NUMBER DEFAULT NULL,
                               p_harvest_cycle IN NUMBER DEFAULT 1, o_production_id OUT NUMBER);
    -- insert or update the practices of a plot-season (Y/N flags)
    PROCEDURE SAVE_PRACTICE (p_plot_season_id IN NUMBER, p_organic IN VARCHAR2, p_inorganic IN VARCHAR2,
                             p_pesticide IN VARCHAR2, p_irrigated IN VARCHAR2,
                             p_anti_erosion IN VARCHAR2 DEFAULT NULL, p_mechanisation IN VARCHAR2 DEFAULT NULL,
                             p_agroforestry IN VARCHAR2 DEFAULT NULL, o_practice_id OUT NUMBER);
    PROCEDURE ADD_PRACTICE_INPUT (p_practice_id IN NUMBER, p_input_type IN VARCHAR2, p_product_code IN NUMBER,
                                  p_quantity IN NUMBER, p_unit_code IN NUMBER DEFAULT NULL,
                                  p_target_crop_id IN NUMBER DEFAULT NULL, o_input_id OUT NUMBER);
    -- one transaction: plot-season + production record + practices
    PROCEDURE SAVE_HARVEST_ENTRY (p_plot_id IN NUMBER, p_season_id IN NUMBER, p_area_sqm IN NUMBER,
                                  p_crop_id IN NUMBER, p_area_share_pct IN NUMBER, p_total_harvest_kg IN NUMBER,
                                  p_inorganic IN VARCHAR2, p_irrigated IN VARCHAR2,
                                  o_production_id OUT NUMBER);
    -- restricted (ADMINISTRATOR)
    PROCEDURE DELETE_PRODUCTION (p_production_id IN NUMBER);
    PROCEDURE DELETE_FARMER (p_farmer_id IN NUMBER);
END AGRI_DATA_PKG;
/

CREATE OR REPLACE PACKAGE AGRI_LOAD_PKG AS
    -- latest VERIFIED batch in AHS_STG.ETL_LOAD_BATCH
    FUNCTION  LATEST_VERIFIED_LOAD RETURN NUMBER;
    -- Merge one staging batch into the core tables (ADMINISTRATOR). Re-runnable:
    -- existing records are updated, new ones inserted. One transaction; logged in LOAD_RUN.
    PROCEDURE LOAD_FROM_STAGING (p_source_load_id IN NUMBER DEFAULT NULL);
END AGRI_LOAD_PKG;
/

CREATE OR REPLACE PACKAGE AGRI_VALIDATE_PKG AS
    -- DATA_OFFICER. Re-checks all data; previous automatic findings that no longer
    -- apply are resolved. Records are flagged in DATA_QUALITY_ISSUE, never altered.
    PROCEDURE RUN_VALIDATION (o_open_issues OUT NUMBER);
    PROCEDURE SET_ISSUE_STATUS (p_issue_id IN NUMBER, p_status IN VARCHAR2);
END AGRI_VALIDATE_PKG;
/

CREATE OR REPLACE PACKAGE AGRI_REPORT_PKG AS
    -- Q1 districts ranked by yield for a crop and season (e.g. maize, '2024A')
    FUNCTION TOP_DISTRICTS_BY_YIELD (p_crop_id IN NUMBER, p_season_code IN VARCHAR2, p_top_n IN NUMBER DEFAULT 10)
        RETURN SYS_REFCURSOR;
    -- Q2 production per crop in two seasons and the change
    FUNCTION PRODUCTION_CHANGE (p_season_from IN VARCHAR2, p_season_to IN VARCHAR2, p_crop_id IN NUMBER DEFAULT NULL)
        RETURN SYS_REFCURSOR;
    -- Q3 average, median and area-weighted yield for a crop
    FUNCTION AVERAGE_YIELD (p_crop_id IN NUMBER, p_season_code IN VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR;
    -- Q4 cultivated area and harvest by district
    FUNCTION AREA_VS_HARVEST (p_crop_id IN NUMBER DEFAULT NULL, p_season_code IN VARCHAR2 DEFAULT NULL)
        RETURN SYS_REFCURSOR;
    -- Q5 yield with / without inorganic fertilizer and irrigation
    FUNCTION PRACTICE_EFFECT (p_crop_id IN NUMBER, p_season_code IN VARCHAR2 DEFAULT NULL) RETURN SYS_REFCURSOR;
    -- Q6 production and yield by season, in date order
    FUNCTION PRODUCTION_TREND (p_crop_id IN NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR;
    -- Q7 historical context for a yield estimate (the estimate itself: AGRI_ML_PKG)
    FUNCTION YIELD_CONTEXT (p_crop_id IN NUMBER, p_district_id IN NUMBER) RETURN SYS_REFCURSOR;
    -- Q8 who changed a record and when (ADMINISTRATOR: all; DATA_OFFICER: own changes)
    FUNCTION AUDIT_TRAIL (p_table_name IN VARCHAR2, p_record_id IN NUMBER) RETURN SYS_REFCURSOR;
    -- search for the records screen
    FUNCTION SEARCH_PRODUCTION (p_district_id IN NUMBER DEFAULT NULL, p_crop_id IN NUMBER DEFAULT NULL,
                                p_season_code IN VARCHAR2 DEFAULT NULL, p_max_rows IN NUMBER DEFAULT 500)
        RETURN SYS_REFCURSOR;
END AGRI_REPORT_PKG;
/

CREATE OR REPLACE PACKAGE AGRI_ML_PKG AS
    -- ADMINISTRATOR
    PROCEDURE REGISTER_MODEL (p_version_label IN VARCHAR2, p_algorithm IN VARCHAR2,
                              p_trained_at IN TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP,
                              p_training_rows IN NUMBER DEFAULT NULL, p_mae IN NUMBER DEFAULT NULL,
                              p_rmse IN NUMBER DEFAULT NULL, p_r2 IN NUMBER DEFAULT NULL,
                              p_artifact_path IN VARCHAR2 DEFAULT NULL, p_notes IN VARCHAR2 DEFAULT NULL,
                              o_model_id OUT NUMBER);
    -- raises -20401 for harvest/yield columns (rule 17)
    PROCEDURE ADD_FEATURE (p_model_id IN NUMBER, p_feature_name IN VARCHAR2);
    PROCEDURE ACTIVATE_MODEL (p_model_id IN NUMBER);
    FUNCTION  ACTIVE_MODEL_ID RETURN NUMBER;
    -- features + target for training, outliers and missing targets excluded
    FUNCTION  TRAINING_DATA (p_crop_id IN NUMBER DEFAULT NULL) RETURN SYS_REFCURSOR;
    -- GENERAL_USER: store an estimate computed by the backend's model (rules 16, 18)
    PROCEDURE RECORD_PREDICTION (p_crop_id IN NUMBER, p_district_id IN NUMBER, p_season_letter IN VARCHAR2,
                                 p_area_ha IN NUMBER, p_seed_type_code IN NUMBER, p_inorganic IN VARCHAR2,
                                 p_organic IN VARCHAR2, p_pesticide IN VARCHAR2, p_irrigated IN VARCHAR2,
                                 p_predicted_yield IN NUMBER, p_input_json IN CLOB DEFAULT NULL,
                                 p_model_id IN NUMBER DEFAULT NULL, o_prediction_id OUT NUMBER);
    FUNCTION  MY_PREDICTIONS RETURN SYS_REFCURSOR;
END AGRI_ML_PKG;
/
