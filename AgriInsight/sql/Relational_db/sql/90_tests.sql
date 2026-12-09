-- =====================================================================
-- 90_tests.sql  –  automated tests of the proposal's business rules
-- Run as AGRI with F5 AFTER 10_initial_load.sql. Prints PASS/FAIL per test
-- and removes its test records at the end (audit entries stay, by design).
-- Creates two test accounts (test_general, test_officer), left inactive.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_pass      NUMBER := 0;
    v_fail      NUMBER := 0;
    v_district  NUMBER;
    v_season_a  NUMBER;
    v_season_b  NUMBER;
    v_farmer    NUMBER;
    v_fcode     VARCHAR2(20);
    v_farm      NUMBER;
    v_farm_code VARCHAR2(25);
    v_plot      NUMBER;
    v_plot_code VARCHAR2(30);
    v_tmp_code  VARCHAR2(30);
    v_ps        NUMBER;
    v_prod      NUMBER;
    v_prod2     NUMBER;
    v_prod3     NUMBER;
    v_model     NUMBER;
    v_pred      NUMBER;
    v_dummy     NUMBER;
    v_n         NUMBER;
    v_y         NUMBER;
    v_area      NUMBER;
    v_status    VARCHAR2(10);
    v_cur       SYS_REFCURSOR;
    a_id NUMBER; a_tab VARCHAR2(40); a_rid NUMBER; a_code VARCHAR2(80); a_act VARCHAR2(10);
    a_col VARCHAR2(40); a_old VARCHAR2(4000); a_new VARCHAR2(4000); a_by VARCHAR2(128);
    a_at TIMESTAMP WITH TIME ZONE;

    PROCEDURE ok (p_name IN VARCHAR2, p_cond IN BOOLEAN, p_detail IN VARCHAR2 DEFAULT NULL) IS
    BEGIN
        IF p_cond THEN
            v_pass := v_pass + 1;
            DBMS_OUTPUT.PUT_LINE('PASS  ' || p_name);
        ELSE
            v_fail := v_fail + 1;
            DBMS_OUTPUT.PUT_LINE('FAIL  ' || p_name || '  -> ' || p_detail);
        END IF;
    END ok;

    PROCEDURE expect (p_name IN VARCHAR2, p_expected IN NUMBER, p_got IN NUMBER, p_msg IN VARCHAR2) IS
    BEGIN
        ok(p_name, p_got = p_expected, 'expected ' || p_expected || ', got ' || p_got || ': ' || SUBSTR(p_msg, 1, 300));
    END expect;

BEGIN
    DBMS_OUTPUT.PUT_LINE('==== AgriInsight business-rule tests ====');
    AGRI_SEC_PKG.CLEAR_ACTOR;                                   -- schema owner = system administrator
    SELECT MIN(DISTRICT_ID) INTO v_district FROM DISTRICT;
    IF v_district IS NULL THEN
        RAISE_APPLICATION_ERROR(-20999, 'No districts found: run 10_initial_load.sql first');
    END IF;
    SELECT SEASON_ID INTO v_season_a FROM AGRI_SEASON WHERE SEASON_CODE = '2024A';
    SELECT SEASON_ID INTO v_season_b FROM AGRI_SEASON WHERE SEASON_CODE = '2024B';

    -- test accounts
    BEGIN
        AGRI_SEC_PKG.CREATE_USER('test_general', 'Test General User', NULL, RPAD('x', 60, 'x'), 'GENERAL_USER', v_dummy);
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -20103 THEN RAISE; END IF;
    END;
    BEGIN
        AGRI_SEC_PKG.CREATE_USER('test_officer', 'Test Data Officer', NULL, RPAD('x', 60, 'x'), 'DATA_OFFICER', v_dummy);
    EXCEPTION WHEN OTHERS THEN IF SQLCODE <> -20103 THEN RAISE; END IF;
    END;
    UPDATE APP_USER SET IS_ACTIVE = 'Y' WHERE USERNAME IN ('test_general', 'test_officer');
    COMMIT;

    -- ---------------------------------------------------------------- security (rule 19)
    AGRI_SEC_PKG.SET_ACTOR('test_general');
    BEGIN
        AGRI_DATA_PKG.REGISTER_FARMER('Test Farmer', 'F', v_district, o_farmer_id => v_farmer, o_farmer_code => v_fcode);
        ok('T01 rule 19: General User cannot register a farmer', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T01 rule 19: General User cannot register a farmer', -20101, SQLCODE, SQLERRM);
    END;

    -- ---------------------------------------------------------------- identification (rules 1–5)
    AGRI_SEC_PKG.SET_ACTOR('test_officer');
    AGRI_DATA_PKG.REGISTER_FARMER('Test Farmer', 'F', v_district, o_farmer_id => v_farmer, o_farmer_code => v_fcode);
    ok('T02 rule 1: new farmer gets a unique code (' || v_fcode || ')', v_fcode LIKE 'FRM-A%');
    AGRI_DATA_PKG.REGISTER_FARM(v_farmer, 'Test farm', v_district, 1.5, v_farm, v_farm_code);
    SELECT COUNT(*) INTO v_n FROM FARM WHERE FARM_ID = v_farm AND FARMER_ID = v_farmer;
    ok('T03 rules 2-3: farm ' || v_farm_code || ' belongs to exactly one farmer', v_n = 1);
    AGRI_DATA_PKG.REGISTER_PLOT(v_farm, NULL, NULL, v_plot, v_plot_code);
    ok('T04 rule 5: plot gets a unique code (' || v_plot_code || ')', v_plot_code LIKE 'PLT-A%');
    BEGIN
        AGRI_DATA_PKG.REGISTER_PLOT(-1, NULL, NULL, v_dummy, v_tmp_code);
        ok('T05 rule 4: a plot needs an existing farm', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T05 rule 4: a plot needs an existing farm', -20209, SQLCODE, SQLERRM);
    END;

    -- ---------------------------------------------------------------- validity (rules 8–12)
    BEGIN
        AGRI_DATA_PKG.SAVE_PLOT_SEASON(v_plot, v_season_a, 0, 96, NULL, v_ps);
        ok('T06 rule 8: area must be greater than zero', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T06 rule 8: area must be greater than zero', -20211, SQLCODE, SQLERRM);
    END;
    AGRI_DATA_PKG.SAVE_PLOT_SEASON(v_plot, v_season_a, 2500, 96, NULL, v_ps);      -- 0.25 ha

    BEGIN
        AGRI_DATA_PKG.ADD_SEASON(2099, 'A', DATE '2099-03-01', DATE '2099-01-01', v_dummy);
        ok('T07 rule 9: season end must be after start', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T07 rule 9: season end must be after start', -20210, SQLCODE, SQLERRM);
    END;

    BEGIN
        AGRI_DATA_PKG.SAVE_PRODUCTION(v_ps, 101, 50, -5, o_production_id => v_prod);
        ok('T08 rule 10: harvest cannot be negative', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T08 rule 10: harvest cannot be negative', -20212, SQLCODE, SQLERRM);
    END;

    -- ---------------------------------------------------------------- yield (rules 13–15)
    AGRI_DATA_PKG.SAVE_PRODUCTION(v_ps, 101, 50, 500, o_production_id => v_prod);   -- 50 % of 0.25 ha
    SELECT YIELD_KG_HA, CULTIVATED_AREA_HA INTO v_y, v_area FROM PRODUCTION_RECORD WHERE PRODUCTION_ID = v_prod;
    ok('T09 rules 13-14: 500 kg on 50 % of 2,500 m2 = 0.125 ha -> 4,000 kg/ha',
       v_y = 4000 AND v_area = 0.125, 'yield ' || v_y || ', area ' || v_area);

    AGRI_DATA_PKG.SAVE_PRODUCTION(v_ps, 102, 0, 100, o_production_id => v_prod2);
    SELECT YIELD_KG_HA INTO v_y FROM PRODUCTION_RECORD WHERE PRODUCTION_ID = v_prod2;
    ok('T10 rule 15: no yield when the cultivated area is zero', v_y IS NULL, 'yield ' || v_y);

    AGRI_DATA_PKG.SAVE_PRODUCTION(v_ps, 102, 20, NULL, o_production_id => v_prod2);
    SELECT HARVEST_STATUS INTO v_status FROM PRODUCTION_RECORD WHERE PRODUCTION_ID = v_prod2;
    ok('T11a rule 12: missing harvest is stored as MISSING', v_status = 'MISSING', v_status);
    AGRI_DATA_PKG.SAVE_PRODUCTION(v_ps, 102, 20, 0, o_production_id => v_prod2);
    SELECT HARVEST_STATUS, YIELD_KG_HA INTO v_status, v_y FROM PRODUCTION_RECORD WHERE PRODUCTION_ID = v_prod2;
    ok('T11b rule 12: a true zero is stored as ZERO with yield 0', v_status = 'ZERO' AND v_y = 0, v_status || ' ' || v_y);

    -- ---------------------------------------------------------------- duplicates (rule 11)
    AGRI_SEC_PKG.CLEAR_ACTOR;
    BEGIN
        INSERT INTO PRODUCTION_RECORD (PLOT_SEASON_ID, CROP_ID, HARVEST_CYCLE, AREA_SHARE_PCT) VALUES (v_ps, 101, 1, 10);
        ROLLBACK;
        ok('T12 rule 11: duplicate plot + crop + season is rejected', FALSE, 'insert succeeded');
    EXCEPTION WHEN OTHERS THEN
        expect('T12 rule 11: duplicate plot + crop + season is rejected', -1, SQLCODE, SQLERRM);
    END;
    AGRI_SEC_PKG.SET_ACTOR('test_officer');
    AGRI_DATA_PKG.SAVE_PRODUCTION(v_ps, 101, 50, 200, p_harvest_cycle => 2, o_production_id => v_prod3);
    ok('T13 rule 11: a second harvest cycle is allowed when stated explicitly', v_prod3 <> v_prod);

    -- ---------------------------------------------------------------- relationships (rule 6)
    BEGIN
        AGRI_DATA_PKG.SAVE_PRODUCTION(v_ps, 99999, 10, 10, o_production_id => v_dummy);
        ok('T14 rule 6: production needs an existing crop', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T14 rule 6: production needs an existing crop', -20203, SQLCODE, SQLERRM);
    END;

    -- area change cascades to the yield
    AGRI_DATA_PKG.SAVE_PLOT_SEASON(v_plot, v_season_a, 5000, 96, NULL, v_ps);
    SELECT YIELD_KG_HA INTO v_y FROM PRODUCTION_RECORD WHERE PRODUCTION_ID = v_prod;
    ok('T15 rule 13: doubling the plot area halves the yield (2,000 kg/ha)', v_y = 2000, 'yield ' || v_y);

    -- ---------------------------------------------------------------- transactions
    BEGIN
        AGRI_DATA_PKG.SAVE_HARVEST_ENTRY(v_plot, v_season_b, 3000, 101, 50, -1, 'Y', 'N', v_dummy);
        ok('T16 transaction: invalid harvest entry is refused', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T16 transaction: invalid harvest entry is refused', -20212, SQLCODE, SQLERRM);
    END;
    SELECT COUNT(*) INTO v_n FROM PLOT_SEASON WHERE PLOT_ID = v_plot AND SEASON_ID = v_season_b;
    ok('T17 transaction: nothing from the failed entry was kept (rollback)', v_n = 0, v_n || ' plot-season rows');

    -- ---------------------------------------------------------------- audit (rule 20, question 8)
    AGRI_DATA_PKG.UPDATE_FARMER(v_farmer, 'Test Farmer Renamed', 'F', v_district);
    SELECT COUNT(*) INTO v_n FROM AUDIT_LOG
     WHERE TABLE_NAME = 'FARMER' AND RECORD_ID = v_farmer AND COLUMN_NAME = 'FULL_NAME'
       AND OLD_VALUE = 'Test Farmer' AND NEW_VALUE = 'Test Farmer Renamed' AND CHANGED_BY = 'test_officer';
    ok('T18 rule 20: the change, its author and time are audited', v_n = 1, v_n || ' audit rows');

    v_n := 0;
    v_cur := AGRI_REPORT_PKG.AUDIT_TRAIL('FARMER', v_farmer);
    LOOP
        FETCH v_cur INTO a_id, a_tab, a_rid, a_code, a_act, a_col, a_old, a_new, a_by, a_at;
        EXIT WHEN v_cur%NOTFOUND;
        v_n := v_n + 1;
    END LOOP;
    CLOSE v_cur;
    ok('T19 question 8: Data Officer sees the audit trail of own changes', v_n >= 2, v_n || ' rows');

    AGRI_SEC_PKG.SET_ACTOR('test_general');
    BEGIN
        v_cur := AGRI_REPORT_PKG.AUDIT_TRAIL('FARMER', v_farmer);
        CLOSE v_cur;
        ok('T20 rule 19: General User cannot read the audit trail', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T20 rule 19: General User cannot read the audit trail', -20101, SQLCODE, SQLERRM);
    END;

    AGRI_SEC_PKG.CLEAR_ACTOR;
    BEGIN
        DELETE FROM AUDIT_LOG WHERE ROWNUM = 1;
        ROLLBACK;
        ok('T21 rule 20: the audit log cannot be deleted', FALSE, 'delete succeeded');
    EXCEPTION WHEN OTHERS THEN
        expect('T21 rule 20: the audit log cannot be deleted', -20110, SQLCODE, SQLERRM);
    END;

    AGRI_SEC_PKG.SET_ACTOR('test_officer');
    BEGIN
        AGRI_DATA_PKG.DELETE_PRODUCTION(v_prod);
        ok('T22 rule 19: Data Officer cannot run restricted deletes', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T22 rule 19: Data Officer cannot run restricted deletes', -20101, SQLCODE, SQLERRM);
    END;

    -- ---------------------------------------------------------------- predictions (rules 16–18)
    AGRI_SEC_PKG.CLEAR_ACTOR;
    AGRI_ML_PKG.REGISTER_MODEL('TEST-' || TO_CHAR(SYSTIMESTAMP, 'YYYYMMDDHH24MISSFF3'), 'Test model', o_model_id => v_model);
    BEGIN
        AGRI_ML_PKG.ADD_FEATURE(v_model, 'TOTAL_HARVEST_KG');
        ok('T23 rule 17: harvest cannot be a model feature', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T23 rule 17: harvest cannot be a model feature', -20401, SQLCODE, SQLERRM);
    END;
    BEGIN
        INSERT INTO MODEL_FEATURE (MODEL_ID, FEATURE_NAME) VALUES (v_model, 'YIELD_KG_HA');
        ROLLBACK;
        ok('T24 rule 17: the table itself rejects yield as a feature', FALSE, 'insert succeeded');
    EXCEPTION WHEN OTHERS THEN
        expect('T24 rule 17: the table itself rejects yield as a feature', -2290, SQLCODE, SQLERRM);
    END;
    AGRI_ML_PKG.ADD_FEATURE(v_model, 'CROP_ID');
    AGRI_ML_PKG.ADD_FEATURE(v_model, 'IRRIGATED');

    AGRI_SEC_PKG.SET_ACTOR('test_general');
    AGRI_ML_PKG.RECORD_PREDICTION(101, v_district, 'A', 0.5, 1, 'Y', 'N', 'N', 'N', 1850, NULL, v_model, v_pred);
    SELECT COUNT(*) INTO v_n FROM YIELD_PREDICTION
     WHERE PREDICTION_ID = v_pred AND MODEL_ID = v_model AND PREDICTION_DATE IS NOT NULL AND REQUESTED_BY IS NOT NULL
       AND PREDICTED_PRODUCTION_KG = 925;
    ok('T25 rules 16, 18: prediction stored separately with date, model version and requester', v_n = 1, v_n || ' rows');
    BEGIN
        AGRI_ML_PKG.RECORD_PREDICTION(101, v_district, 'A', 0.5, 1, 'Y', 'N', 'N', 'N', 1850,
                                      '{"harvest_kg": 500}', v_model, v_dummy);
        ok('T26 rule 17: prediction inputs cannot contain harvest values', FALSE, 'no error raised');
    EXCEPTION WHEN OTHERS THEN
        expect('T26 rule 17: prediction inputs cannot contain harvest values', -20408, SQLCODE, SQLERRM);
    END;
    AGRI_SEC_PKG.CLEAR_ACTOR;
    BEGIN
        UPDATE YIELD_PREDICTION SET PREDICTED_YIELD_KG_HA = 1 WHERE PREDICTION_ID = v_pred;
        ROLLBACK;
        ok('T27 rule 16: stored predictions cannot be edited', FALSE, 'update succeeded');
    EXCEPTION WHEN OTHERS THEN
        expect('T27 rule 16: stored predictions cannot be edited', -20412, SQLCODE, SQLERRM);
    END;

    -- ---------------------------------------------------------------- reports (questions 1–7)
    AGRI_SEC_PKG.SET_ACTOR('test_general');
    BEGIN
        v_cur := AGRI_REPORT_PKG.TOP_DISTRICTS_BY_YIELD(101, '2024A');  CLOSE v_cur;
        v_cur := AGRI_REPORT_PKG.PRODUCTION_CHANGE('2024A', '2024B');   CLOSE v_cur;
        v_cur := AGRI_REPORT_PKG.AVERAGE_YIELD(101);                     CLOSE v_cur;
        v_cur := AGRI_REPORT_PKG.AREA_VS_HARVEST(101, '2024A');          CLOSE v_cur;
        v_cur := AGRI_REPORT_PKG.PRACTICE_EFFECT(101);                   CLOSE v_cur;
        v_cur := AGRI_REPORT_PKG.PRODUCTION_TREND(101);                  CLOSE v_cur;
        v_cur := AGRI_REPORT_PKG.YIELD_CONTEXT(101, v_district);         CLOSE v_cur;
        v_cur := AGRI_REPORT_PKG.SEARCH_PRODUCTION(v_district, 101, '2024A', 50); CLOSE v_cur;
        ok('T28 questions 1-7: all report functions run for a General User', TRUE);
    EXCEPTION WHEN OTHERS THEN
        ok('T28 questions 1-7: all report functions run for a General User', FALSE, SQLERRM);
    END;

    -- ---------------------------------------------------------------- clean-up
    AGRI_SEC_PKG.CLEAR_ACTOR;
    DELETE FROM YIELD_PREDICTION WHERE MODEL_ID = v_model;
    DELETE FROM MODEL_VERSION WHERE MODEL_ID = v_model;
    DELETE FROM AGRICULTURAL_PRACTICE WHERE PLOT_SEASON_ID IN (SELECT PLOT_SEASON_ID FROM PLOT_SEASON WHERE PLOT_ID = v_plot);
    DELETE FROM PRODUCTION_RECORD WHERE PLOT_SEASON_ID IN (SELECT PLOT_SEASON_ID FROM PLOT_SEASON WHERE PLOT_ID = v_plot);
    DELETE FROM PLOT_SEASON WHERE PLOT_ID = v_plot;
    DELETE FROM PLOT WHERE PLOT_ID = v_plot;
    DELETE FROM FARM WHERE FARM_ID = v_farm;
    DELETE FROM FARMER WHERE FARMER_ID = v_farmer;
    UPDATE APP_USER SET IS_ACTIVE = 'N' WHERE USERNAME IN ('test_general', 'test_officer');
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('==== ' || v_pass || ' passed, ' || v_fail || ' failed ====');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('TEST RUN STOPPED: ' || SQLERRM);
        DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
        DBMS_OUTPUT.PUT_LINE('(' || v_pass || ' passed, ' || v_fail || ' failed before the stop)');
        ROLLBACK;
        AGRI_SEC_PKG.CLEAR_ACTOR;
END;
/
