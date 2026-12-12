-- ============================================================
-- RWANDA HOUSEHOLD POVERTY AND SOCIAL SUPPORT MONITORING SYSTEM
-- FILE: _06_testing.sql
-- PURPOSE: Final testing of business rules, security, functions,
--          triggers, and activity history / audit.
-- IMPORTANT: Test transaction is rolled back. No test records remain.
-- NOTE: Previously submitted package logging is left unchanged; therefore,
-- some procedure-based actions may create duplicate audit entries because
-- both the package and the matching trigger log the same event.
-- ============================================================

--=========================
--Business Rules A–H TESTS
--=========================
--Business Rule A: Duplicate household ID
SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT TEST_RULE_A;

DECLARE
    v_test_hhid VARCHAR2(30);
BEGIN

    -- Set authorized application user
    PM_SECURITY_PKG.set_current_user('USR002');

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE A: DUPLICATE HOUSEHOLD');
    DBMS_OUTPUT.PUT_LINE('================================');

    -- TEST 1: Attempt duplicate household registration
    BEGIN

        PM_HOUSEHOLD_PKG.register_household(
            p_hhid             => '300001.0',
            p_district_id      => 1,
            p_pid              => 999999991,
            p_sex              => 1,
            p_age              => 30,
            p_relation_to_head => 1,
            p_poverty_category => 1,
            p_quintile         => 1,
            p_user_id          => 'USR002'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: Duplicate household was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF SQLCODE = -20013 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Duplicate household rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;

    END;

    -- TEST 2: Register a new household correctly
    v_test_hhid :=
        'TESTA_' || TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF3');

    BEGIN

        PM_HOUSEHOLD_PKG.register_household(
            p_hhid             => v_test_hhid,
            p_district_id      => 1,
            p_pid              => 999999992,
            p_sex              => 1,
            p_age              => 30,
            p_relation_to_head => 1,
            p_poverty_category => 1,
            p_quintile         => 1,
            p_user_id          => 'USR002'
        );

        DBMS_OUTPUT.PUT_LINE(
            'PASSED: New household registered successfully.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'REGISTRATION ERROR: ' || SQLERRM
            );

    END;

    -- Remove temporary test data
    ROLLBACK TO TEST_RULE_A;

    DBMS_OUTPUT.PUT_LINE('Temporary test data rolled back.');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE A TEST COMPLETED.');

END;
/
--===============================================
--Business Rule B: Invalid district
SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT TEST_RULE_B;

DECLARE
    v_test_hhid VARCHAR2(30);
BEGIN

    PM_SECURITY_PKG.set_current_user('USR002');

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE B: INVALID DISTRICT');
    DBMS_OUTPUT.PUT_LINE('================================');

    -- TEST 1: Attempt registration with invalid district
    BEGIN

        PM_HOUSEHOLD_PKG.register_household(
            p_hhid             => 'TESTB_INVALID',
            p_district_id      => 999999,
            p_pid              => 999999993,
            p_sex              => 1,
            p_age              => 30,
            p_relation_to_head => 1,
            p_poverty_category => 1,
            p_quintile         => 1,
            p_user_id          => 'USR002'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: Invalid district was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF SQLCODE = -20012 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Invalid district rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;

    END;

    -- TEST 2: Register with a valid district
    v_test_hhid :=
        'TESTB_' || TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF3');

    BEGIN

        PM_HOUSEHOLD_PKG.register_household(
            p_hhid             => v_test_hhid,
            p_district_id      => 1,
            p_pid              => 999999994,
            p_sex              => 1,
            p_age              => 30,
            p_relation_to_head => 1,
            p_poverty_category => 1,
            p_quintile         => 1,
            p_user_id          => 'USR002'
        );

        DBMS_OUTPUT.PUT_LINE(
            'PASSED: Valid district accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'REGISTRATION ERROR: ' || SQLERRM
            );

    END;

    ROLLBACK TO TEST_RULE_B;
    
--======================================================
--Business Rule C: Household without a member
SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT TEST_RULE_C;

DECLARE
    v_test_hhid VARCHAR2(30);
BEGIN

    PM_SECURITY_PKG.set_current_user('USR002');

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE C: HOUSEHOLD WITHOUT MEMBER');
    DBMS_OUTPUT.PUT_LINE('================================');

    -- TEST 1: Try registering without a first member
    BEGIN

        PM_HOUSEHOLD_PKG.register_household(
            p_hhid             => 'TESTC_NOMEMBER',
            p_district_id      => 1,
            p_pid              => NULL,
            p_sex              => 1,
            p_age              => 30,
            p_relation_to_head => 1,
            p_poverty_category => 1,
            p_quintile         => 1,
            p_user_id          => 'USR002'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: Household without a member was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF SQLCODE = -20011 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Household without a member rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;

    END;

    -- TEST 2: Register a household with a valid member
    v_test_hhid :=
        'TESTC_' || TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF3');

    BEGIN

        PM_HOUSEHOLD_PKG.register_household(
            p_hhid             => v_test_hhid,
            p_district_id      => 1,
            p_pid              => 999999995,
            p_sex              => 1,
            p_age              => 30,
            p_relation_to_head => 1,
            p_poverty_category => 1,
            p_quintile         => 1,
            p_user_id          => 'USR002'
        );

        DBMS_OUTPUT.PUT_LINE(
            'PASSED: Household with a member registered.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'REGISTRATION ERROR: ' || SQLERRM
            );

    END;

    ROLLBACK TO TEST_RULE_C;

    DBMS_OUTPUT.PUT_LINE('Temporary test data rolled back.');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE C TEST COMPLETED.');

END;
/
--======================================================
--Business Rule D: Missing poverty status

SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT TEST_RULE_D;

DECLARE
    v_test_hhid VARCHAR2(30);
BEGIN

    PM_SECURITY_PKG.set_current_user('USR002');

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE D: MISSING POVERTY STATUS');
    DBMS_OUTPUT.PUT_LINE('================================');

    -- TEST 1: Register household without poverty status
    BEGIN

        PM_HOUSEHOLD_PKG.register_household(
            p_hhid             => 'TESTD_NOPOVERTY',
            p_district_id      => 1,
            p_pid              => 999999996,
            p_sex              => 1,
            p_age              => 30,
            p_relation_to_head => 1,
            p_poverty_category => NULL,
            p_quintile         => 1,
            p_user_id          => 'USR002'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: Household without poverty status was accepted.'
        );

    EXCEPTION
        WHEN OTHERS THEN

            IF SQLCODE = -20010 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Missing poverty status rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;

    END;

    -- TEST 2: Register household with valid poverty status
    v_test_hhid :=
        'TESTD_' || TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF3');

    BEGIN

        PM_HOUSEHOLD_PKG.register_household(
            p_hhid             => v_test_hhid,
            p_district_id      => 1,
            p_pid              => 999999997,
            p_sex              => 1,
            p_age              => 30,
            p_relation_to_head => 1,
            p_poverty_category => 1,
            p_quintile         => 1,
            p_user_id          => 'USR002'
        );

        DBMS_OUTPUT.PUT_LINE(
            'PASSED: Household with poverty status registered.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'REGISTRATION ERROR: ' || SQLERRM
            );

    END;

    ROLLBACK TO TEST_RULE_D;

    DBMS_OUTPUT.PUT_LINE('Temporary test data rolled back.');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE D TEST COMPLETED.');

END;
/
--=======================================================
--Business Rule E: Unauthorized assistance registration
SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT TEST_RULE_E;

DECLARE
    v_hhid VARCHAR2(30);
    v_assessment_id NUMBER;
    v_type_id NUMBER;

BEGIN
    PM_SECURITY_PKG.set_current_user('USR002');

    v_hhid :=
        'TESTE_' || TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF3');

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE E: UNAUTHORIZED ASSISTANCE');
    DBMS_OUTPUT.PUT_LINE('================================');

    -- Create temporary household
    PM_HOUSEHOLD_PKG.register_household(
        p_hhid             => v_hhid,
        p_district_id      => 1,
        p_pid              => 999999998,
        p_sex              => 1,
        p_age              => 30,
        p_relation_to_head => 1,
        p_poverty_category => 1,
        p_quintile         => 1,
        p_user_id          => 'USR002'
    );

    -- Create eligible assessment
    PM_ASSESSMENT_PKG.record_assessment(
        p_hhid               => v_hhid,
        p_user_id            => 'USR002',
        p_eligibility_status => 'ELIGIBLE',
        p_assessment_notes   => 'Business Rule E test'
    );

    SELECT ASSESSMENT_ID
    INTO v_assessment_id
    FROM PM_HOUSEHOLD_ASSESSMENTS
    WHERE HHID = v_hhid;

    -- Find an active assistance type
    SELECT MIN(ASSISTANCE_TYPE_ID)
    INTO v_type_id
    FROM PM_ASSISTANCE_TYPES
    WHERE TYPE_STATUS = PM_CONSTANTS_PKG.c_type_active;

    IF v_type_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20110,
            'No active assistance type found.'
        );
    END IF;

    -- TEST 1: Active user with wrong role
    BEGIN
        PM_ASSISTANCE_PKG.register_assistance(
            p_hhid               => v_hhid,
            p_assessment_id      => v_assessment_id,
            p_assistance_type_id => v_type_id,
            p_date_provided      => SYSDATE,
            p_user_id            => 'USR005',
            p_amount_provided    => 10000,
            p_notes              => 'Wrong role test'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: Government Officer registered assistance.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20003 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Wrong role rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;
    END;

    -- TEST 2: Inactive user
    BEGIN
        PM_ASSISTANCE_PKG.register_assistance(
            p_hhid               => v_hhid,
            p_assessment_id      => v_assessment_id,
            p_assistance_type_id => v_type_id,
            p_date_provided      => SYSDATE,
            p_user_id            => 'USR004',
            p_amount_provided    => 10000,
            p_notes              => 'Inactive user test'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: Inactive user registered assistance.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20002 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Inactive user rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;
    END;

    -- TEST 3: Authorized Social Support Officer
    BEGIN
        PM_ASSISTANCE_PKG.register_assistance(
            p_hhid               => v_hhid,
            p_assessment_id      => v_assessment_id,
            p_assistance_type_id => v_type_id,
            p_date_provided      => SYSDATE,
            p_user_id            => 'USR002',
            p_amount_provided    => 10000,
            p_notes              => 'Authorized registration test'
        );

        DBMS_OUTPUT.PUT_LINE(
            'PASSED: Authorized officer registered assistance.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'REGISTRATION ERROR: ' || SQLERRM
            );
    END;

    ROLLBACK TO TEST_RULE_E;

    DBMS_OUTPUT.PUT_LINE('Temporary test data rolled back.');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE E TEST COMPLETED.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_RULE_E;
        DBMS_OUTPUT.PUT_LINE('TEST SETUP ERROR: ' || SQLERRM);
END;
/
--======================================================
--Business Rule F: Assistance requires an eligible assessment
SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT TEST_RULE_F;

DECLARE
    v_suffix VARCHAR2(20);

    v_unassessed_hhid VARCHAR2(30);
    v_ineligible_hhid VARCHAR2(30);
    v_eligible_hhid VARCHAR2(30);

    v_ineligible_assessment NUMBER;
    v_eligible_assessment NUMBER;
    v_type_id NUMBER;

BEGIN

    PM_SECURITY_PKG.set_current_user('USR002');

    v_suffix := TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF3');

    v_unassessed_hhid := 'TESTF_U_' || v_suffix;
    v_ineligible_hhid := 'TESTF_N_' || v_suffix;
    v_eligible_hhid := 'TESTF_E_' || v_suffix;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE F: ASSESSMENT REQUIRED');
    DBMS_OUTPUT.PUT_LINE('================================');

    -- Find an active assistance type
    SELECT MIN(ASSISTANCE_TYPE_ID)
    INTO v_type_id
    FROM PM_ASSISTANCE_TYPES
    WHERE TYPE_STATUS = PM_CONSTANTS_PKG.c_type_active;

    IF v_type_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20110,
            'No active assistance type found.'
        );
    END IF;

    -- Create household 1: Not assessed
    PM_HOUSEHOLD_PKG.register_household(
        v_unassessed_hhid, 1, 999999901,
        1, 30, 1, 1, 1, 'USR002'
    );

    -- Create household 2: Assessed but not eligible
    PM_HOUSEHOLD_PKG.register_household(
        v_ineligible_hhid, 1, 999999902,
        1, 30, 1, 1, 1, 'USR002'
    );

    PM_ASSESSMENT_PKG.record_assessment(
        v_ineligible_hhid,
        'USR002',
        PM_CONSTANTS_PKG.c_not_eligible,
        'Rule F test: not eligible'
    );

    SELECT ASSESSMENT_ID
    INTO v_ineligible_assessment
    FROM PM_HOUSEHOLD_ASSESSMENTS
    WHERE HHID = v_ineligible_hhid;

    -- Create household 3: Assessed and eligible
    PM_HOUSEHOLD_PKG.register_household(
        v_eligible_hhid, 1, 999999903,
        1, 30, 1, 1, 1, 'USR002'
    );

    PM_ASSESSMENT_PKG.record_assessment(
        v_eligible_hhid,
        'USR002',
        PM_CONSTANTS_PKG.c_eligible,
        'Rule F test: eligible'
    );

    SELECT ASSESSMENT_ID
    INTO v_eligible_assessment
    FROM PM_HOUSEHOLD_ASSESSMENTS
    WHERE HHID = v_eligible_hhid;

    -- TEST 1: Assistance without an assessment
    BEGIN

        PM_ASSISTANCE_PKG.register_assistance(
            v_unassessed_hhid,
            -99999,
            v_type_id,
            SYSDATE,
            'USR002',
            10000,
            'Unassessed household test'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: Unassessed household received assistance.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20033 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Unassessed household rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;

    END;

    -- TEST 2: Assistance for an ineligible household
    BEGIN

        PM_ASSISTANCE_PKG.register_assistance(
            v_ineligible_hhid,
            v_ineligible_assessment,
            v_type_id,
            SYSDATE,
            'USR002',
            10000,
            'Ineligible household test'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: Ineligible household received assistance.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20034 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Ineligible household rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;

    END;

    -- TEST 3: Assistance for an eligible household
    BEGIN

        PM_ASSISTANCE_PKG.register_assistance(
            v_eligible_hhid,
            v_eligible_assessment,
            v_type_id,
            SYSDATE,
            'USR002',
            10000,
            'Eligible household test'
        );

        DBMS_OUTPUT.PUT_LINE(
            'PASSED: Eligible household received assistance.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'REGISTRATION ERROR: ' || SQLERRM
            );

    END;

    ROLLBACK TO TEST_RULE_F;

    DBMS_OUTPUT.PUT_LINE('Temporary test data rolled back.');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE F TEST COMPLETED.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_RULE_F;
        DBMS_OUTPUT.PUT_LINE('TEST SETUP ERROR: ' || SQLERRM);

END;
/
--==========================================================
--Business Rule G: Missing assistance information
SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT TEST_RULE_G;

DECLARE
    v_hhid VARCHAR2(30);
    v_assessment_id NUMBER;
    v_type_id NUMBER;

BEGIN
    PM_SECURITY_PKG.set_current_user('USR002');

    v_hhid := 'TESTG_' ||
              TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF3');

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE G: REQUIRED INFORMATION');
    DBMS_OUTPUT.PUT_LINE('================================');

    -- Create a temporary eligible household
    PM_HOUSEHOLD_PKG.register_household(
        v_hhid, 1, 999999911,
        1, 30, 1, 1, 1, 'USR002'
    );

    PM_ASSESSMENT_PKG.record_assessment(
        v_hhid,
        'USR002',
        'ELIGIBLE',
        'Rule G test'
    );

    SELECT ASSESSMENT_ID
    INTO v_assessment_id
    FROM PM_HOUSEHOLD_ASSESSMENTS
    WHERE HHID = v_hhid;

    SELECT MIN(ASSISTANCE_TYPE_ID)
    INTO v_type_id
    FROM PM_ASSISTANCE_TYPES
    WHERE TYPE_STATUS = PM_CONSTANTS_PKG.c_type_active;

    IF v_type_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20110, 'No active assistance type found.');
    END IF;

    -- TEST 1: Missing household ID
    BEGIN
        PM_ASSISTANCE_PKG.register_assistance(
            NULL, v_assessment_id, v_type_id,
            SYSDATE, 'USR002', 10000, 'Missing household test'
        );

        DBMS_OUTPUT.PUT_LINE('FAILED: Missing household accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20030 THEN
                DBMS_OUTPUT.PUT_LINE('PASSED: Missing household rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('UNEXPECTED ERROR: ' || SQLERRM);
            END IF;
    END;

    -- TEST 2: Missing assessment ID
    BEGIN
        PM_ASSISTANCE_PKG.register_assistance(
            v_hhid, NULL, v_type_id,
            SYSDATE, 'USR002', 10000, 'Missing assessment test'
        );

        DBMS_OUTPUT.PUT_LINE('FAILED: Missing assessment accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20030 THEN
                DBMS_OUTPUT.PUT_LINE('PASSED: Missing assessment rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('UNEXPECTED ERROR: ' || SQLERRM);
            END IF;
    END;

    -- TEST 3: Missing assistance type
    BEGIN
        PM_ASSISTANCE_PKG.register_assistance(
            v_hhid, v_assessment_id, NULL,
            SYSDATE, 'USR002', 10000, 'Missing type test'
        );

        DBMS_OUTPUT.PUT_LINE('FAILED: Missing assistance type accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20030 THEN
                DBMS_OUTPUT.PUT_LINE('PASSED: Missing assistance type rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('UNEXPECTED ERROR: ' || SQLERRM);
            END IF;
    END;

    -- TEST 4: Missing assistance date
    BEGIN
        PM_ASSISTANCE_PKG.register_assistance(
            v_hhid, v_assessment_id, v_type_id,
            NULL, 'USR002', 10000, 'Missing date test'
        );

        DBMS_OUTPUT.PUT_LINE('FAILED: Missing date accepted.');

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20030 THEN
                DBMS_OUTPUT.PUT_LINE('PASSED: Missing date rejected.');
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE('UNEXPECTED ERROR: ' || SQLERRM);
            END IF;
    END;

    -- TEST 5: Valid assistance registration
    BEGIN
        PM_ASSISTANCE_PKG.register_assistance(
            v_hhid, v_assessment_id, v_type_id,
            SYSDATE, 'USR002', 10000, 'Valid Rule G test'
        );

        DBMS_OUTPUT.PUT_LINE('PASSED: Valid assistance registered.');

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('REGISTRATION ERROR: ' || SQLERRM);
    END;

    ROLLBACK TO TEST_RULE_G;

    DBMS_OUTPUT.PUT_LINE('Temporary test data rolled back.');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE G TEST COMPLETED.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_RULE_G;
        DBMS_OUTPUT.PUT_LINE('TEST SETUP ERROR: ' || SQLERRM);
END;
/
--============================================================
--Business Rule H: Important activities must be logged
SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT TEST_RULE_H;

DECLARE
    v_hhid VARCHAR2(30);
    v_assessment_id NUMBER;
    v_assistance_id NUMBER;
    v_type_id NUMBER;

    v_total NUMBER;
    v_complete NUMBER;
    v_decisions NUMBER;

BEGIN

    PM_SECURITY_PKG.set_current_user('USR002');

    v_hhid := 'TESTH_' ||
              TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF3');

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE H: ACTIVITY AUDIT');
    DBMS_OUTPUT.PUT_LINE('================================');

    -- Find an active assistance type
    SELECT MIN(ASSISTANCE_TYPE_ID)
    INTO v_type_id
    FROM PM_ASSISTANCE_TYPES
    WHERE TYPE_STATUS = PM_CONSTANTS_PKG.c_type_active;

    IF v_type_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20110, 'No active assistance type found.');
    END IF;

    -- 1. Register household directly
    INSERT INTO PM_HOUSEHOLDS (
        HHID,
        DISTRICT_ID
    )
    VALUES (
        v_hhid,
        1
    );

    -- 2. Create assessment
    INSERT INTO PM_HOUSEHOLD_ASSESSMENTS (
        HHID,
        ASSESSED_BY,
        ASSESSMENT_DATE,
        ELIGIBILITY_STATUS,
        ASSESSMENT_NOTES
    )
    VALUES (
        v_hhid,
        'USR002',
        SYSDATE,
        'ELIGIBLE',
        'Rule H audit test'
    )
    RETURNING ASSESSMENT_ID INTO v_assessment_id;

    -- 3. Register assistance
    INSERT INTO PM_SOCIAL_ASSISTANCE (
        HHID,
        ASSESSMENT_ID,
        ASSISTANCE_TYPE_ID,
        DATE_PROVIDED,
        REGISTERED_BY,
        AMOUNT_PROVIDED,
        ASSISTANCE_STATUS,
        NOTES
    )
    VALUES (
        v_hhid,
        v_assessment_id,
        v_type_id,
        SYSDATE,
        'USR002',
        10000,
        PM_CONSTANTS_PKG.c_assistance_provided,
        'Rule H audit test'
    )
    RETURNING ASSISTANCE_ID INTO v_assistance_id;

    -- 4. Change status to CANCELLED
    UPDATE PM_SOCIAL_ASSISTANCE
    SET ASSISTANCE_STATUS =
        PM_CONSTANTS_PKG.c_assistance_cancelled
    WHERE ASSISTANCE_ID = v_assistance_id;

    -- 5. Count audit records for this test
    SELECT COUNT(*)
    INTO v_total
    FROM PM_ACTIVITY_LOG
    WHERE
        (TABLE_NAME = 'PM_HOUSEHOLDS'
         AND RECORD_ID = v_hhid)
        OR
        (TABLE_NAME = 'PM_HOUSEHOLD_ASSESSMENTS'
         AND RECORD_ID = TO_CHAR(v_assessment_id))
        OR
        (TABLE_NAME = 'PM_SOCIAL_ASSISTANCE'
         AND RECORD_ID = TO_CHAR(v_assistance_id));

    -- 6. Verify application user, date and details
    SELECT COUNT(*)
    INTO v_complete
    FROM PM_ACTIVITY_LOG
    WHERE USER_ID = 'USR002'
      AND ACTION_DATE IS NOT NULL
      AND ACTION_DETAILS IS NOT NULL
      AND (
          (TABLE_NAME = 'PM_HOUSEHOLDS'
           AND RECORD_ID = v_hhid)
          OR
          (TABLE_NAME = 'PM_HOUSEHOLD_ASSESSMENTS'
           AND RECORD_ID = TO_CHAR(v_assessment_id))
          OR
          (TABLE_NAME = 'PM_SOCIAL_ASSISTANCE'
           AND RECORD_ID = TO_CHAR(v_assistance_id))
      );

    -- 7. Verify eligibility and status decisions
    SELECT COUNT(*)
    INTO v_decisions
    FROM PM_ACTIVITY_LOG
    WHERE (
        ACTION_TYPE = 'RECORD_ASSESSMENT'
        AND RECORD_ID = TO_CHAR(v_assessment_id)
        AND INSTR(ACTION_DETAILS, 'ELIGIBLE') > 0
    )
    OR (
        ACTION_TYPE = 'UPDATE_ASSISTANCE_STATUS'
        AND RECORD_ID = TO_CHAR(v_assistance_id)
        AND INSTR(ACTION_DETAILS, 'PROVIDED') > 0
        AND INSTR(ACTION_DETAILS, 'CANCELLED') > 0
    );

    DBMS_OUTPUT.PUT_LINE('--- AUDIT DETAILS ---');

    FOR a IN (
        SELECT
            u.USERNAME,
            l.ACTION_TYPE,
            l.TABLE_NAME,
            l.RECORD_ID,
            l.ACTION_DETAILS,
            l.ACTION_DATE
        FROM PM_ACTIVITY_LOG l
        LEFT JOIN PM_SYSTEM_USERS u
            ON l.USER_ID = u.USER_ID
        WHERE
            (l.TABLE_NAME = 'PM_HOUSEHOLDS'
             AND l.RECORD_ID = v_hhid)
            OR
            (l.TABLE_NAME = 'PM_HOUSEHOLD_ASSESSMENTS'
             AND l.RECORD_ID = TO_CHAR(v_assessment_id))
            OR
            (l.TABLE_NAME = 'PM_SOCIAL_ASSISTANCE'
             AND l.RECORD_ID = TO_CHAR(v_assistance_id))
        ORDER BY l.LOG_ID
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE('----------------------------');
        DBMS_OUTPUT.PUT_LINE('User: ' || NVL(a.USERNAME, 'Unknown'));
        DBMS_OUTPUT.PUT_LINE('Action: ' || a.ACTION_TYPE);
        DBMS_OUTPUT.PUT_LINE('Table: ' || a.TABLE_NAME);
        DBMS_OUTPUT.PUT_LINE('Record: ' || a.RECORD_ID);
        DBMS_OUTPUT.PUT_LINE('Details: ' || a.ACTION_DETAILS);
        DBMS_OUTPUT.PUT_LINE(
            'Date: ' ||
            TO_CHAR(a.ACTION_DATE, 'DD-MON-YYYY HH24:MI:SS')
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('TOTAL AUDIT RECORDS: ' || v_total);
    DBMS_OUTPUT.PUT_LINE('COMPLETE USER/TIME/DETAIL LOGS: ' || v_complete);
    DBMS_OUTPUT.PUT_LINE('DECISIONS RECORDED: ' || v_decisions);

    IF v_total = 4
       AND v_complete = 4
       AND v_decisions = 2 THEN

        DBMS_OUTPUT.PUT_LINE(
            'PASSED: IMPORTANT ACTIVITIES LOGGED CORRECTLY.'
        );

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'FAILED: CHECK AUDIT RECORDS.'
        );
    END IF;

    ROLLBACK TO TEST_RULE_H;

    DBMS_OUTPUT.PUT_LINE('Temporary audit test data rolled back.');
    DBMS_OUTPUT.PUT_LINE('BUSINESS RULE H TEST COMPLETED.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_RULE_H;
        DBMS_OUTPUT.PUT_LINE('TEST ERROR: ' || SQLERRM);
END;
/
--===============================================================
--History & Audit Tests
--==============================
--Activity History Report test 
--==============================
SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT TEST_HISTORY;

DECLARE
BEGIN
    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('ACTIVITY HISTORY REPORT TEST');
    DBMS_OUTPUT.PUT_LINE('================================');

    -- Create one temporary audit record
    INSERT INTO PM_ACTIVITY_LOG (
        USER_ID,
        ACTION_TYPE,
        TABLE_NAME,
        RECORD_ID,
        ACTION_DETAILS
    )
    VALUES (
        'USR002',
        'TEST_HISTORY',
        'PM_HOUSEHOLDS',
        'HISTORY_TEST_001',
        'Temporary record to test activity history display.'
    );

    DBMS_OUTPUT.PUT_LINE('Temporary history record created.');

    -- TEST 1: Administrator should access the history report
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- TEST 1: ADMINISTRATOR ACCESS ---');

        PM_REPORT_PKG.display_activity_history('USR001');

        DBMS_OUTPUT.PUT_LINE(
            'PASSED: Administrator accessed activity history.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'FAILED: Administrator access: ' || SQLERRM
            );
    END;

    -- TEST 2: Social support officer should be denied
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--- TEST 2: OFFICER ACCESS ---');

        PM_REPORT_PKG.display_activity_history('USR002');

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: Officer should not access administrator history.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20003 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Officer access rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;
    END;

    ROLLBACK TO TEST_HISTORY;

    DBMS_OUTPUT.PUT_LINE('Temporary history record rolled back.');
    DBMS_OUTPUT.PUT_LINE('ACTIVITY HISTORY TEST COMPLETED.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_HISTORY;
        DBMS_OUTPUT.PUT_LINE('TEST ERROR: ' || SQLERRM);
END;
/

--================================================
--Audit log integrity check
SET SERVEROUTPUT ON;

SELECT
    COUNT(*) AS TOTAL_LOGS,
    SUM(
        CASE
            WHEN L.USER_ID IS NOT NULL
             AND L.ACTION_TYPE IS NOT NULL
             AND L.TABLE_NAME IS NOT NULL
             AND L.RECORD_ID IS NOT NULL
             AND L.ACTION_DETAILS IS NOT NULL
             AND L.ACTION_DATE IS NOT NULL
            THEN 1
            ELSE 0
        END
    ) AS COMPLETE_LOGS,
    SUM(
        CASE
            WHEN U.USER_ID IS NULL THEN 1
            ELSE 0
        END
    ) AS LOGS_WITH_INVALID_USERS
FROM PM_ACTIVITY_LOG L
LEFT JOIN PM_SYSTEM_USERS U
    ON L.USER_ID = U.USER_ID;
    
--====================================
--Check the audit action breakdown
SELECT
    L.ACTION_TYPE,
    L.TABLE_NAME,
    COUNT(*) AS TOTAL_ACTIONS,
    MIN(L.ACTION_DATE) AS FIRST_ACTION,
    MAX(L.ACTION_DATE) AS LAST_ACTION
FROM PM_ACTIVITY_LOG L
GROUP BY
    L.ACTION_TYPE,
    L.TABLE_NAME
ORDER BY
    L.TABLE_NAME,
    L.ACTION_TYPE;
    
--=====================================
--Are all four audit triggers enabled
--=====================================
SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    STATUS,
    TRIGGERING_EVENT
FROM USER_TRIGGERS
WHERE TRIGGER_NAME IN (
    'TRG_PM_HOUSEHOLD_AUDIT',
    'TRG_PM_ASSESSMENT_AUDIT',
    'TRG_PM_ASSISTANCE_AUDIT',
    'TRG_PM_ASSISTANCE_STATUS_AUDIT'
)
ORDER BY TRIGGER_NAME;

--==============================
--Final database object validation
SELECT
    OBJECT_TYPE,
    OBJECT_NAME,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE IN (
    'PACKAGE',
    'PACKAGE BODY',
    'FUNCTION',
    'PROCEDURE',
    'TRIGGER'
)
AND STATUS <> 'VALID'
ORDER BY OBJECT_TYPE, OBJECT_NAME;

--=================================================================
--==============================================
--Security test 1: Inactive user and wrong role
--==============================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('SECURITY TESTS');
    DBMS_OUTPUT.PUT_LINE('====================================');

    -- TEST 1: Inactive support officer
    DBMS_OUTPUT.PUT_LINE('--- TEST 1: INACTIVE USER ---');

    BEGIN
        PM_SECURITY_PKG.check_user_access(
            'USR004',
            'SOCIAL_SUPPORT_OFFICER'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: Inactive user was allowed access.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20002 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Inactive user rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;
    END;

    -- TEST 2: Active user with the wrong role
    DBMS_OUTPUT.PUT_LINE('--- TEST 2: WRONG ROLE ---');

    BEGIN
        PM_SECURITY_PKG.check_user_access(
            'USR005',
            'SOCIAL_SUPPORT_OFFICER'
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAILED: User with wrong role was allowed access.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20003 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASSED: Wrong role rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
            END IF;
    END;

    -- TEST 3: Active user with the correct role
    DBMS_OUTPUT.PUT_LINE('--- TEST 3: CORRECT ROLE ---');

    BEGIN
        PM_SECURITY_PKG.check_user_access(
            'USR002',
            'SOCIAL_SUPPORT_OFFICER'
        );

        DBMS_OUTPUT.PUT_LINE(
            'PASSED: Active user with correct role allowed.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                'FAILED: ' || SQLERRM
            );
    END;

    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('SECURITY TESTS COMPLETED');
    DBMS_OUTPUT.PUT_LINE('====================================');

END;
/
--===============================================================
--==================================================
--Valid household and assistance registration tests.
--==================================================
SET SERVEROUTPUT ON SIZE UNLIMITED;

SAVEPOINT TEST_VALID_REGISTRATION;

DECLARE
    v_hhid              VARCHAR2(30);
    v_pid               NUMBER;
    v_type_id           NUMBER;
    v_assessment_id     NUMBER;
    v_assistance_id     NUMBER;

    v_households        NUMBER;
    v_persons           NUMBER;
    v_poverty           NUMBER;
    v_assessments       NUMBER;
    v_assistances       NUMBER;

    v_eligibility       VARCHAR2(30);
    v_assistance_status VARCHAR2(30);

    v_hh_logs           NUMBER;
    v_assessment_logs  NUMBER;
    v_assistance_logs  NUMBER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================');
    DBMS_OUTPUT.PUT_LINE('VALID REGISTRATION TEST');
    DBMS_OUTPUT.PUT_LINE('====================================');

    -- Set the current application user
    PM_SECURITY_PKG.set_current_user('USR002');

    -- Generate unique test household and person IDs
    v_hhid := 'VALID_' || TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF3');

    SELECT NVL(MAX(PID), 0) + 1
    INTO v_pid
    FROM PM_PERSONS;

    -- Find an active assistance type
    SELECT MIN(ASSISTANCE_TYPE_ID)
    INTO v_type_id
    FROM PM_ASSISTANCE_TYPES
    WHERE TYPE_STATUS = PM_CONSTANTS_PKG.c_type_active;

    IF v_type_id IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20110,
            'No active assistance type found.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('Test Household: ' || v_hhid);
    DBMS_OUTPUT.PUT_LINE('Test Person ID: ' || v_pid);
    DBMS_OUTPUT.PUT_LINE('Assistance Type ID: ' || v_type_id);

    -- TEST 1: Register household, first member and poverty status
    DBMS_OUTPUT.PUT_LINE('--- TEST 1: HOUSEHOLD REGISTRATION ---');

    PM_HOUSEHOLD_PKG.register_household(
        p_hhid             => v_hhid,
        p_district_id      => 1,
        p_pid              => v_pid,
        p_sex              => 1,
        p_age              => 35,
        p_relation_to_head => 1,
        p_poverty_category => 2,
        p_quintile         => 2,
        p_user_id          => 'USR002'
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASSED: Household, first member and poverty status registered.'
    );

    -- TEST 2: Record an eligible assessment
    DBMS_OUTPUT.PUT_LINE('--- TEST 2: ELIGIBILITY ASSESSMENT ---');

    PM_ASSESSMENT_PKG.record_assessment(
        p_hhid               => v_hhid,
        p_user_id            => 'USR002',
        p_eligibility_status => PM_CONSTANTS_PKG.c_eligible,
        p_assessment_notes   => 'Valid registration test.'
    );

    SELECT MAX(ASSESSMENT_ID)
    INTO v_assessment_id
    FROM PM_HOUSEHOLD_ASSESSMENTS
    WHERE HHID = v_hhid;

    DBMS_OUTPUT.PUT_LINE(
        'PASSED: Eligible assessment recorded. ID: ' || v_assessment_id
    );

    -- TEST 3: Register assistance
    DBMS_OUTPUT.PUT_LINE('--- TEST 3: ASSISTANCE REGISTRATION ---');

    PM_ASSISTANCE_PKG.register_assistance(
        p_hhid               => v_hhid,
        p_assessment_id      => v_assessment_id,
        p_assistance_type_id => v_type_id,
        p_date_provided      => SYSDATE,
        p_user_id            => 'USR002',
        p_amount_provided    => 10000,
        p_notes              => 'Valid assistance registration test.'
    );

    SELECT MAX(ASSISTANCE_ID)
    INTO v_assistance_id
    FROM PM_SOCIAL_ASSISTANCE
    WHERE HHID = v_hhid;

    -- Verify the records
    SELECT COUNT(*) INTO v_households
    FROM PM_HOUSEHOLDS
    WHERE HHID = v_hhid;

    SELECT COUNT(*) INTO v_persons
    FROM PM_PERSONS
    WHERE HHID = v_hhid AND PID = v_pid;

    SELECT COUNT(*) INTO v_poverty
    FROM PM_POVERTY
    WHERE HHID = v_hhid;

    SELECT COUNT(*) INTO v_assessments
    FROM PM_HOUSEHOLD_ASSESSMENTS
    WHERE HHID = v_hhid
      AND ELIGIBILITY_STATUS = PM_CONSTANTS_PKG.c_eligible;

    SELECT COUNT(*) INTO v_assistances
    FROM PM_SOCIAL_ASSISTANCE
    WHERE HHID = v_hhid
      AND AMOUNT_PROVIDED = 10000;

    SELECT ELIGIBILITY_STATUS
    INTO v_eligibility
    FROM PM_HOUSEHOLD_ASSESSMENTS
    WHERE ASSESSMENT_ID = v_assessment_id;

    SELECT ASSISTANCE_STATUS
    INTO v_assistance_status
    FROM PM_SOCIAL_ASSISTANCE
    WHERE ASSISTANCE_ID = v_assistance_id;

    -- Check audit records created by packages and triggers
    SELECT COUNT(*) INTO v_hh_logs
    FROM PM_ACTIVITY_LOG
    WHERE TABLE_NAME = 'PM_HOUSEHOLDS'
      AND RECORD_ID = v_hhid;

    SELECT COUNT(*) INTO v_assessment_logs
    FROM PM_ACTIVITY_LOG
    WHERE TABLE_NAME = 'PM_HOUSEHOLD_ASSESSMENTS'
      AND (RECORD_ID = v_hhid
           OR RECORD_ID = TO_CHAR(v_assessment_id));

    SELECT COUNT(*) INTO v_assistance_logs
    FROM PM_ACTIVITY_LOG
    WHERE TABLE_NAME = 'PM_SOCIAL_ASSISTANCE'
      AND (RECORD_ID = v_hhid
           OR RECORD_ID = TO_CHAR(v_assistance_id));

    DBMS_OUTPUT.PUT_LINE('--- VERIFICATION RESULTS ---');
    DBMS_OUTPUT.PUT_LINE('Household records: ' || v_households);
    DBMS_OUTPUT.PUT_LINE('Person records: ' || v_persons);
    DBMS_OUTPUT.PUT_LINE('Poverty records: ' || v_poverty);
    DBMS_OUTPUT.PUT_LINE('Assessment records: ' || v_assessments);
    DBMS_OUTPUT.PUT_LINE('Assistance records: ' || v_assistances);
    DBMS_OUTPUT.PUT_LINE('Eligibility: ' || v_eligibility);
    DBMS_OUTPUT.PUT_LINE('Assistance status: ' || v_assistance_status);

    DBMS_OUTPUT.PUT_LINE('--- AUDIT VERIFICATION ---');
    DBMS_OUTPUT.PUT_LINE('Household audit entries: ' || v_hh_logs);
    DBMS_OUTPUT.PUT_LINE('Assessment audit entries: ' || v_assessment_logs);
    DBMS_OUTPUT.PUT_LINE('Assistance audit entries: ' || v_assistance_logs);

    IF v_households = 1
       AND v_persons = 1
       AND v_poverty = 1
       AND v_assessments = 1
       AND v_assistances = 1
       AND v_eligibility = PM_CONSTANTS_PKG.c_eligible
       AND v_assistance_status = PM_CONSTANTS_PKG.c_assistance_provided
       AND v_hh_logs >= 1
       AND v_assessment_logs >= 1
       AND v_assistance_logs >= 1
    THEN
        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('PASSED: VALID REGISTRATION FLOW.');
        DBMS_OUTPUT.PUT_LINE('====================================');
    ELSE
        RAISE_APPLICATION_ERROR(
            -20111,
            'One or more registration checks failed.'
        );
    END IF;

    ROLLBACK TO TEST_VALID_REGISTRATION;

    DBMS_OUTPUT.PUT_LINE('Temporary test data rolled back.');
    DBMS_OUTPUT.PUT_LINE('VALID REGISTRATION TEST COMPLETED.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO TEST_VALID_REGISTRATION;
        DBMS_OUTPUT.PUT_LINE('TEST FAILED: ' || SQLERRM);
END;
/
--===============================================================
--=================================================
--Final package, function and trigger status checks
--=================================================
SELECT
    OBJECT_TYPE,
    OBJECT_NAME,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN (
    'PM_CONSTANTS_PKG',
    'PM_SECURITY_PKG',
    'PM_HOUSEHOLD_PKG',
    'PM_ASSESSMENT_PKG',
    'PM_ASSISTANCE_PKG',
    'PM_REPORT_PKG',

    'FN_POOR_HH_COUNT_DISTRICT',
    'FN_POV_CAT_COUNT',
    'FN_SERVICE_BARRIER_PCT',
    'FN_SOC_ASSIST_HH_COUNT',
    'FN_POVERTY_FACTOR_CORR',
    'FN_DISTRICT_PRIORITY_SCORE',

    'TRG_PM_HOUSEHOLD_AUDIT',
    'TRG_PM_ASSESSMENT_AUDIT',
    'TRG_PM_ASSISTANCE_AUDIT',
    'TRG_PM_ASSISTANCE_STATUS_AUDIT'
)
ORDER BY OBJECT_TYPE, OBJECT_NAME;
--===========================================================