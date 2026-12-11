
-- =====================================================
-- RWANDA HOUSEHOLD POVERTY AND SOCIAL SUPPORT SYSTEM
-- FILE: _03_packages.sql
-- PURPOSE: Package specifications
-- =====================================================



-- =====================================================
-- PACKAGE 1: PM_CONSTANTS_PKG
-- PURPOSE: Store shared system constants
-- =====================================================

CREATE OR REPLACE PACKAGE PM_CONSTANTS_PKG AS

    
    -- User roles from the approved project proposal
    c_role_government_officer CONSTANT VARCHAR2(30) := 'GOVERNMENT_OFFICER';
    c_role_officer            CONSTANT VARCHAR2(30) := 'SOCIAL_SUPPORT_OFFICER';
    c_role_data_analyst       CONSTANT VARCHAR2(30) := 'DATA_ANALYST';
    c_role_admin              CONSTANT VARCHAR2(30) := 'SYSTEM_ADMINISTRATOR';


    -- ACCOUNT STATUS
    c_account_active CONSTANT VARCHAR2(10) :=
        'ACTIVE';

    c_account_inactive CONSTANT VARCHAR2(10) :=
        'INACTIVE';


    -- HOUSEHOLD ASSESSMENT STATUS
    c_eligible CONSTANT VARCHAR2(20) :=
        'ELIGIBLE';

    c_not_eligible CONSTANT VARCHAR2(20) :=
        'NOT_ELIGIBLE';

    c_pending CONSTANT VARCHAR2(20) :=
        'PENDING';


    -- ASSISTANCE STATUS
    c_assistance_provided CONSTANT VARCHAR2(20) :=
        'PROVIDED';

    c_assistance_pending CONSTANT VARCHAR2(20) :=
        'PENDING';

    c_assistance_cancelled CONSTANT VARCHAR2(20) :=
        'CANCELLED';


    -- ASSISTANCE TYPE STATUS
    c_type_active CONSTANT VARCHAR2(10) :=
        'ACTIVE';

    c_type_inactive CONSTANT VARCHAR2(10) :=
        'INACTIVE';

END PM_CONSTANTS_PKG;
/
--testing package PM_CONSTANTS

SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'Government Officer: ' ||
        PM_CONSTANTS_PKG.c_role_government_officer
    );

    DBMS_OUTPUT.PUT_LINE(
        'Social Support Officer: ' ||
        PM_CONSTANTS_PKG.c_role_officer
    );

    DBMS_OUTPUT.PUT_LINE(
        'Data Analyst: ' ||
        PM_CONSTANTS_PKG.c_role_data_analyst
    );

    DBMS_OUTPUT.PUT_LINE(
        'System Administrator: ' ||
        PM_CONSTANTS_PKG.c_role_admin
    );

    DBMS_OUTPUT.PUT_LINE(
        'Active Status: ' ||
        PM_CONSTANTS_PKG.c_account_active
    );

    DBMS_OUTPUT.PUT_LINE(
        'Eligible Status: ' ||
        PM_CONSTANTS_PKG.c_eligible
    );
END;
/

--====================================================================================================================================
-- =====================================================
-- PACKAGE 2: PM_SECURITY_PKG
-- PURPOSE: Validate application users and permissions
-- =====================================================


CREATE OR REPLACE PACKAGE PM_SECURITY_PKG AS

    -- Check application user permissions
    PROCEDURE check_user_access (
        p_user_id       IN VARCHAR2,
        p_required_role IN VARCHAR2
    );

    -- Set the application user for the current session
    PROCEDURE set_current_user (
        p_user_id IN VARCHAR2
    );

    -- Retrieve the current application user
    FUNCTION get_current_user
        RETURN VARCHAR2;

END PM_SECURITY_PKG;
/
-- =====================================================
-- PACKAGE BODY 2: PM_SECURITY_PKG
-- PURPOSE: Validate application users and permissions
-- =====================================================

CREATE OR REPLACE PACKAGE BODY PM_SECURITY_PKG AS

    -- Store the application user in package session memory
    v_current_user_id PM_SYSTEM_USERS.USER_ID%TYPE := NULL;


    -- =================================================
    -- PROCEDURE 1: CHECK USER ACCESS
    -- =================================================

    PROCEDURE check_user_access (
        p_user_id       IN VARCHAR2,
        p_required_role IN VARCHAR2
    )
    IS
        v_role_code
            PM_SYSTEM_USERS.ROLE_CODE%TYPE;

        v_account_status
            PM_SYSTEM_USERS.ACCOUNT_STATUS%TYPE;

    BEGIN

        -- 1. Validate input
        IF p_user_id IS NULL OR p_required_role IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20004,
                'Access denied: User ID and required role are required.'
            );

        END IF;

        -- 2. Check whether the application user exists
        BEGIN

            SELECT ROLE_CODE, ACCOUNT_STATUS
            INTO v_role_code, v_account_status
            FROM PM_SYSTEM_USERS
            WHERE USER_ID = p_user_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                RAISE_APPLICATION_ERROR(
                    -20001,
                    'Access denied: Application user does not exist.'
                );

        END;

        -- 3. Check whether the account is active
        IF v_account_status <>
           PM_CONSTANTS_PKG.c_account_active THEN

            RAISE_APPLICATION_ERROR(
                -20002,
                'Access denied: User account is inactive.'
            );

        END IF;

        -- 4. Check whether the user has the required role
        IF v_role_code <> p_required_role THEN

            RAISE_APPLICATION_ERROR(
                -20003,
                'Access denied: User does not have the required role.'
            );

        END IF;

        -- 5. Grant access
        DBMS_OUTPUT.PUT_LINE(
            'Access granted for user: ' || p_user_id
        );

    END check_user_access;


    -- =================================================
    -- PROCEDURE 2: SET CURRENT USER
    -- =================================================

    PROCEDURE set_current_user (
        p_user_id IN VARCHAR2
    )
    IS
        v_role_code
            PM_SYSTEM_USERS.ROLE_CODE%TYPE;

        v_account_status
            PM_SYSTEM_USERS.ACCOUNT_STATUS%TYPE;

    BEGIN

        -- 1. Validate application user ID
        IF p_user_id IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20005,
                'Application User ID is required.'
            );

        END IF;

        -- 2. Check whether the user exists
        BEGIN

            SELECT ROLE_CODE, ACCOUNT_STATUS
            INTO v_role_code, v_account_status
            FROM PM_SYSTEM_USERS
            WHERE USER_ID = p_user_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                RAISE_APPLICATION_ERROR(
                    -20006,
                    'Cannot set session user: Application user does not exist.'
                );

        END;

        -- 3. Check whether the account is active
        IF v_account_status <>
           PM_CONSTANTS_PKG.c_account_active THEN

            RAISE_APPLICATION_ERROR(
                -20007,
                'Cannot set session user: Account is inactive.'
            );

        END IF;

        -- 4. Store application user in session memory
        v_current_user_id := p_user_id;

        DBMS_OUTPUT.PUT_LINE(
            'Current application user set successfully: '
            || p_user_id
        );

    END set_current_user;


    -- =================================================
    -- FUNCTION 1: GET CURRENT USER
    -- =================================================

    FUNCTION get_current_user
        RETURN VARCHAR2
    IS
    BEGIN

        RETURN v_current_user_id;

    END get_current_user;


END PM_SECURITY_PKG;
/
--====================================================================================================================================

-- =====================================================
-- PACKAGE 3: PM_HOUSEHOLD_PKG
-- PURPOSE: Manage household registration and information
-- =====================================================

CREATE OR REPLACE PACKAGE PM_HOUSEHOLD_PKG AS

    -- Register a household with its first member
    -- and poverty status
    PROCEDURE register_household (
        p_hhid             IN VARCHAR2,
        p_district_id      IN NUMBER,
        p_pid              IN NUMBER,
        p_sex              IN NUMBER,
        p_age              IN NUMBER,
        p_relation_to_head IN NUMBER,
        p_poverty_category IN NUMBER,
        p_quintile         IN NUMBER,
        p_user_id          IN VARCHAR2
    );


    -- Register additional household members
    PROCEDURE register_member (
        p_hhid             IN VARCHAR2,
        p_pid              IN NUMBER,
        p_sex              IN NUMBER,
        p_age              IN NUMBER,
        p_relation_to_head IN NUMBER,
        p_user_id          IN VARCHAR2
    );


    -- Display household information and members
    PROCEDURE display_household (
    p_hhid    IN VARCHAR2,
    p_user_id IN VARCHAR2
);

END PM_HOUSEHOLD_PKG;
/
-- =====================================================
-- PACKAGE BODY 3: PM_HOUSEHOLD_PKG
-- PURPOSE: Manage household registration and members
-- BUSINESS RULES: B, C AND D
-- =====================================================

CREATE OR REPLACE PACKAGE BODY PM_HOUSEHOLD_PKG AS


    -- =================================================
    -- PROCEDURE 1: REGISTER HOUSEHOLD
    -- Registers household, first member and poverty data
    -- =================================================

    PROCEDURE register_household (
        p_hhid             IN VARCHAR2,
        p_district_id      IN NUMBER,
        p_pid              IN NUMBER,
        p_sex              IN NUMBER,
        p_age              IN NUMBER,
        p_relation_to_head IN NUMBER,
        p_poverty_category IN NUMBER,
        p_quintile         IN NUMBER,
        p_user_id          IN VARCHAR2
    )
    IS
        v_count NUMBER;
    BEGIN

        -- Check required information
        IF p_hhid IS NULL OR p_poverty_category IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20010,
                'Household ID and poverty status are required.'
            );
        END IF;

        -- Check the first household member
        IF p_pid IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20011,
                'A household must have at least one member.'
            );
        END IF;

        -- Check application user authorization
        PM_SECURITY_PKG.check_user_access(
            p_user_id,
            PM_CONSTANTS_PKG.c_role_officer
        );
        
        -- Check whether district exists
        SELECT COUNT(*)
        INTO v_count
        FROM PM_DISTRICTS
        WHERE DISTRICT_ID = p_district_id;

        -- Check whether district exists
        SELECT COUNT(*)
        INTO v_count
        FROM PM_DISTRICTS
        WHERE DISTRICT_ID = p_district_id;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20012,
                'Invalid district: District does not exist.'
            );
        END IF;

        -- Check whether household already exists
        SELECT COUNT(*)
        INTO v_count
        FROM PM_HOUSEHOLDS
        WHERE HHID = p_hhid;

        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20013,
                'Household already exists.'
            );
        END IF;

        -- Register household
        INSERT INTO PM_HOUSEHOLDS (
            HHID,
            DISTRICT_ID
        )
        VALUES (
            p_hhid,
            p_district_id
        );

        -- Register the first household member
        INSERT INTO PM_PERSONS (
            HHID,
            PID,
            SEX,
            AGE,
            RELATION_TO_HEAD
        )
        VALUES (
            p_hhid,
            p_pid,
            p_sex,
            p_age,
            p_relation_to_head
        );

        -- Record poverty status
        INSERT INTO PM_POVERTY (
            HHID,
            POVERTY_CATEGORY,
            QUINTILE
        )
        VALUES (
            p_hhid,
            p_poverty_category,
            p_quintile
        );

        -- Record activity in audit log
        INSERT INTO PM_ACTIVITY_LOG (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            RECORD_ID,
            ACTION_DETAILS
        )
        VALUES (
            p_user_id,
            'REGISTER_HOUSEHOLD',
            'PM_HOUSEHOLDS',
            p_hhid,
            'Household, first member and poverty status registered.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Household registered successfully: ' || p_hhid
        );

    END register_household;


    -- =================================================
    -- PROCEDURE 2: REGISTER ADDITIONAL MEMBER
    -- =================================================

    PROCEDURE register_member (
        p_hhid             IN VARCHAR2,
        p_pid              IN NUMBER,
        p_sex              IN NUMBER,
        p_age              IN NUMBER,
        p_relation_to_head IN NUMBER,
        p_user_id          IN VARCHAR2
    )
    IS
        v_count NUMBER;
    BEGIN
    
       -- Check household ID
       IF p_hhid IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20018,
            'Household ID is required.'
        );
        END IF;

        -- Check authorization
        PM_SECURITY_PKG.check_user_access(
            p_user_id,
            PM_CONSTANTS_PKG.c_role_officer
        );

        -- Check household exists
        SELECT COUNT(*)
        INTO v_count
        FROM PM_HOUSEHOLDS
        WHERE HHID = p_hhid;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20014,
                'Household does not exist.'
            );
        END IF;

        -- Check member ID
        IF p_pid IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20015,
                'Person ID is required.'
            );
        END IF;

        -- Register additional member
        INSERT INTO PM_PERSONS (
            HHID,
            PID,
            SEX,
            AGE,
            RELATION_TO_HEAD
        )
        VALUES (
            p_hhid,
            p_pid,
            p_sex,
            p_age,
            p_relation_to_head
        );

        -- Record activity
        INSERT INTO PM_ACTIVITY_LOG (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            RECORD_ID,
            ACTION_DETAILS
        )
        VALUES (
            p_user_id,
            'REGISTER_MEMBER',
            'PM_PERSONS',
            p_hhid,
            'Additional household member registered. PID: '
                || p_pid
        );

        DBMS_OUTPUT.PUT_LINE(
            'Household member registered successfully.'
        );

    END register_member;


    -- =================================================
    -- PROCEDURE 3: DISPLAY HOUSEHOLD
    -- Displays household and member information
    -- =================================================

    PROCEDURE display_household (
        p_hhid IN VARCHAR2,
        p_user_id IN VARCHAR2
        
    )
    IS
        v_found BOOLEAN := FALSE;
    BEGIN
    PM_SECURITY_PKG.check_user_access(
    p_user_id,
    PM_CONSTANTS_PKG.c_role_officer
);

        FOR h IN (
            SELECT
                hh.HHID,
                d.DISTRICT_NAME,
                p.POVERTY_CATEGORY,
                p.QUINTILE
            FROM PM_HOUSEHOLDS hh
            JOIN PM_DISTRICTS d
                ON hh.DISTRICT_ID = d.DISTRICT_ID
            LEFT JOIN PM_POVERTY p
                ON hh.HHID = p.HHID
            WHERE hh.HHID = p_hhid
        )
        LOOP
            v_found := TRUE;

            DBMS_OUTPUT.PUT_LINE('--- HOUSEHOLD INFORMATION ---');
            DBMS_OUTPUT.PUT_LINE('Household ID: ' || h.HHID);
            DBMS_OUTPUT.PUT_LINE('District: ' || h.DISTRICT_NAME);
            DBMS_OUTPUT.PUT_LINE(
                'Poverty Category: ' || h.POVERTY_CATEGORY
            );
            DBMS_OUTPUT.PUT_LINE('Quintile: ' || h.QUINTILE);
        END LOOP;

        IF NOT v_found THEN
            RAISE_APPLICATION_ERROR(
                -20016,
                'Household not found.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE('--- HOUSEHOLD MEMBERS ---');

        FOR m IN (
            SELECT
                PID,
                SEX,
                AGE,
                RELATION_TO_HEAD
            FROM PM_PERSONS
            WHERE HHID = p_hhid
            ORDER BY PID
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                'PID: ' || m.PID ||
                ' | Sex: ' || m.SEX ||
                ' | Age: ' || m.AGE ||
                ' | Relationship: ' || m.RELATION_TO_HEAD
            );
        END LOOP;

    END display_household;


END PM_HOUSEHOLD_PKG;
/

SET SERVEROUTPUT ON;

BEGIN
    PM_HOUSEHOLD_PKG.display_household(
        '300001.0',
        'USR002'
    );
END;
/

SELECT HHID
FROM PM_HOUSEHOLDS
WHERE ROWNUM = 1;
--====================================================================================================================================

-- =====================================================
-- PACKAGE 4: PM_ASSESSMENT_PKG
-- PURPOSE: Manage household assessments and eligibility
-- =====================================================

CREATE OR REPLACE PACKAGE PM_ASSESSMENT_PKG AS

    -- Record a household assessment and decision
    PROCEDURE record_assessment (
        p_hhid               IN VARCHAR2,
        p_user_id            IN VARCHAR2,
        p_eligibility_status IN VARCHAR2,
        p_assessment_notes   IN VARCHAR2
    );

    -- Check whether a household has been assessed
   PROCEDURE check_assessment (
    p_hhid    IN VARCHAR2,
    p_user_id IN VARCHAR2
);

    -- Display assessment information
    PROCEDURE display_assessment (
    p_hhid    IN VARCHAR2,
    p_user_id IN VARCHAR2
);

END PM_ASSESSMENT_PKG;
/
-- =====================================================
-- PACKAGE BODY 4: PM_ASSESSMENT_PKG
-- PURPOSE: Manage household assessments and eligibility
-- BUSINESS RULE: Assessment required before assistance
-- =====================================================

CREATE OR REPLACE PACKAGE BODY PM_ASSESSMENT_PKG AS


    -- =================================================
    -- PROCEDURE 1: RECORD ASSESSMENT
    -- =================================================

    PROCEDURE record_assessment (
        p_hhid               IN VARCHAR2,
        p_user_id            IN VARCHAR2,
        p_eligibility_status IN VARCHAR2,
        p_assessment_notes   IN VARCHAR2
    )
    IS
        v_count NUMBER;
    BEGIN

        -- 1. Check required inputs
        IF p_hhid IS NULL OR p_eligibility_status IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20020,
                'Household ID and eligibility status are required.'
            );
        END IF;

        -- 2. Check eligibility status
        IF p_eligibility_status NOT IN (
            PM_CONSTANTS_PKG.c_eligible,
            PM_CONSTANTS_PKG.c_not_eligible,
            PM_CONSTANTS_PKG.c_pending
        ) THEN
            RAISE_APPLICATION_ERROR(
                -20021,
                'Invalid eligibility decision.'
            );
        END IF;

        -- 3. Check authorized Social Support Officer
        PM_SECURITY_PKG.check_user_access(
            p_user_id,
            PM_CONSTANTS_PKG.c_role_officer
        );

        -- 4. Check whether household exists
        SELECT COUNT(*)
        INTO v_count
        FROM PM_HOUSEHOLDS
        WHERE HHID = p_hhid;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20022,
                'Cannot assess: Household does not exist.'
            );
        END IF;

        -- 5. Check whether household was already assessed
        SELECT COUNT(*)
        INTO v_count
        FROM PM_HOUSEHOLD_ASSESSMENTS
        WHERE HHID = p_hhid;

        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20023,
                'Household has already been assessed.'
            );
        END IF;

        -- 6. Record household assessment
        INSERT INTO PM_HOUSEHOLD_ASSESSMENTS (
            HHID,
            ASSESSED_BY,
            ASSESSMENT_DATE,
            ELIGIBILITY_STATUS,
            ASSESSMENT_NOTES
        )
        VALUES (
            p_hhid,
            p_user_id,
            SYSDATE,
            p_eligibility_status,
            p_assessment_notes
        );

        -- 7. Record activity and eligibility decision
        INSERT INTO PM_ACTIVITY_LOG (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            RECORD_ID,
            ACTION_DETAILS
        )
        VALUES (
            p_user_id,
            'RECORD_ASSESSMENT',
            'PM_HOUSEHOLD_ASSESSMENTS',
            p_hhid,
            'Eligibility decision: ' ||
            p_eligibility_status ||
            '. Notes: ' ||
            NVL(p_assessment_notes, 'No notes')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Assessment recorded successfully.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Household: ' || p_hhid
        );

        DBMS_OUTPUT.PUT_LINE(
            'Eligibility: ' || p_eligibility_status
        );

    END record_assessment;


    -- =================================================
    -- PROCEDURE 2: CHECK ASSESSMENT
    -- =================================================

PROCEDURE check_assessment (
    p_hhid    IN VARCHAR2,
    p_user_id IN VARCHAR2
)
IS
    v_count NUMBER;
BEGIN

    -- 1. Check household ID
    IF p_hhid IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20025,
            'Household ID is required.'
        );
    END IF;

    -- 2. Check Social Support Officer access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_officer
    );

    -- 3. Check whether household has been assessed
    SELECT COUNT(*)
    INTO v_count
    FROM PM_HOUSEHOLD_ASSESSMENTS
    WHERE HHID = p_hhid;

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20024,
            'Household has not been assessed.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Household has been assessed: ' || p_hhid
    );

END check_assessment;


    -- =================================================
    -- PROCEDURE 3: DISPLAY ASSESSMENT
    -- =================================================

    PROCEDURE display_assessment (
    p_hhid    IN VARCHAR2,
    p_user_id IN VARCHAR2
)
    IS
        v_found BOOLEAN := FALSE;
    BEGIN
       
        IF p_hhid IS NULL THEN
           RAISE_APPLICATION_ERROR(
               -20026,
               'Household ID is required.'
          );
        END IF;
        PM_SECURITY_PKG.check_user_access(
    p_user_id,
    PM_CONSTANTS_PKG.c_role_officer
);
        FOR a IN (
            SELECT
                ASSESSMENT_ID,
                HHID,
                ASSESSED_BY,
                ASSESSMENT_DATE,
                ELIGIBILITY_STATUS,
                ASSESSMENT_NOTES
            FROM PM_HOUSEHOLD_ASSESSMENTS
            WHERE HHID = p_hhid
            ORDER BY ASSESSMENT_DATE DESC
        )
        LOOP
            v_found := TRUE;

            DBMS_OUTPUT.PUT_LINE(
                '--- HOUSEHOLD ASSESSMENT ---'
            );

            DBMS_OUTPUT.PUT_LINE(
                'Assessment ID: ' || a.ASSESSMENT_ID
            );

            DBMS_OUTPUT.PUT_LINE(
                'Household ID: ' || a.HHID
            );

            DBMS_OUTPUT.PUT_LINE(
                'Assessed By: ' || a.ASSESSED_BY
            );

            DBMS_OUTPUT.PUT_LINE(
                'Assessment Date: ' ||
                TO_CHAR(a.ASSESSMENT_DATE, 'DD-MON-YYYY')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Eligibility: ' || a.ELIGIBILITY_STATUS
            );

            DBMS_OUTPUT.PUT_LINE(
                'Notes: ' || NVL(a.ASSESSMENT_NOTES, 'No notes')
            );

        END LOOP;

        IF NOT v_found THEN
            RAISE_APPLICATION_ERROR(
                -20024,
                'No assessment found for this household.'
            );
        END IF;

    END display_assessment;


END PM_ASSESSMENT_PKG;
/

---========================
--Create a test assessment
SET SERVEROUTPUT ON;

BEGIN
    PM_ASSESSMENT_PKG.record_assessment(
        p_hhid               => '300001.0',
        p_user_id            => 'USR002',
        p_eligibility_status => 'PENDING',
        p_assessment_notes   => 'Test assessment for procedure validation'
    );
END;
/
--========================
--check assessment 

SET SERVEROUTPUT ON;

BEGIN
    PM_ASSESSMENT_PKG.check_assessment(
        '300001.0',
        'USR002'
    );
END;
/
--======================
--display assessment
SET SERVEROUTPUT ON;

BEGIN
    PM_ASSESSMENT_PKG.display_assessment(
        '300001.0',
        'USR002'
    );
END;
/

--====================================================================================================================================
-- =====================================================
-- PACKAGE 5: PM_ASSISTANCE_PKG
-- PURPOSE: Manage social assistance registration
-- =====================================================

CREATE OR REPLACE PACKAGE PM_ASSISTANCE_PKG AS

    -- Register assistance for an eligible household
    PROCEDURE register_assistance (
        p_hhid               IN VARCHAR2,
        p_assessment_id      IN NUMBER,
        p_assistance_type_id IN NUMBER,
        p_date_provided      IN DATE,
        p_user_id            IN VARCHAR2,
        p_amount_provided    IN NUMBER,
        p_notes              IN VARCHAR2
    );

    -- Display assistance records for a household
    PROCEDURE display_assistance (
    p_hhid    IN VARCHAR2,
    p_user_id IN VARCHAR2
);
    -- Update assistance status and record the decision
    PROCEDURE update_assistance_status (
        p_assistance_id IN NUMBER,
        p_new_status    IN VARCHAR2,
        p_user_id       IN VARCHAR2,
        p_notes         IN VARCHAR2
    );
END PM_ASSISTANCE_PKG;
/
-- =====================================================
-- PACKAGE BODY 5: PM_ASSISTANCE_PKG
-- PURPOSE: Manage social assistance registration
-- BUSINESS RULES: E, F, G AND H
-- =====================================================

CREATE OR REPLACE PACKAGE BODY PM_ASSISTANCE_PKG AS


    -- =================================================
    -- PROCEDURE 1: REGISTER ASSISTANCE
    -- =================================================

    PROCEDURE register_assistance (
        p_hhid               IN VARCHAR2,
        p_assessment_id      IN NUMBER,
        p_assistance_type_id IN NUMBER,
        p_date_provided      IN DATE,
        p_user_id            IN VARCHAR2,
        p_amount_provided    IN NUMBER,
        p_notes              IN VARCHAR2
    )
    IS
        v_count NUMBER;
        v_assistance_id NUMBER;
        v_eligibility_status
            PM_HOUSEHOLD_ASSESSMENTS.ELIGIBILITY_STATUS%TYPE;
        v_type_status
            PM_ASSISTANCE_TYPES.TYPE_STATUS%TYPE;

    BEGIN

        -- 1. Validate required information
        IF p_hhid IS NULL
           OR p_assessment_id IS NULL
           OR p_assistance_type_id IS NULL
           OR p_date_provided IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20030,
                'Household, assessment, assistance type and date are required.'
            );

        END IF;


       -- 2. Validate assistance amount
           IF p_amount_provided IS NULL OR p_amount_provided < 0 THEN

              RAISE_APPLICATION_ERROR(
                  -20031,
                    'Assistance amount is required and cannot be negative.'
                   );

            END IF;

        -- 3. Check user authorization
        PM_SECURITY_PKG.check_user_access(
            p_user_id,
            PM_CONSTANTS_PKG.c_role_officer
        );


        -- 4. Check whether household exists
        SELECT COUNT(*)
        INTO v_count
        FROM PM_HOUSEHOLDS
        WHERE HHID = p_hhid;

        IF v_count = 0 THEN

            RAISE_APPLICATION_ERROR(
                -20032,
                'Assistance rejected: Household does not exist.'
            );

        END IF;


        -- 5. Check assessment and eligibility
        BEGIN

            SELECT ELIGIBILITY_STATUS
            INTO v_eligibility_status
            FROM PM_HOUSEHOLD_ASSESSMENTS
            WHERE ASSESSMENT_ID = p_assessment_id
              AND HHID = p_hhid;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                RAISE_APPLICATION_ERROR(
                    -20033,
                    'Assistance rejected: No matching household assessment found.'
                );

        END;


        -- 6. Check whether household is eligible
        IF v_eligibility_status <>
           PM_CONSTANTS_PKG.c_eligible THEN

            RAISE_APPLICATION_ERROR(
                -20034,
                'Assistance rejected: Household is not approved as eligible.'
            );

        END IF;


        -- 7. Check whether assistance type exists
        BEGIN

            SELECT TYPE_STATUS
            INTO v_type_status
            FROM PM_ASSISTANCE_TYPES
            WHERE ASSISTANCE_TYPE_ID = p_assistance_type_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                RAISE_APPLICATION_ERROR(
                    -20035,
                    'Assistance type does not exist.'
                );

        END;


        -- 8. Check whether assistance type is active
        IF v_type_status <>
           PM_CONSTANTS_PKG.c_type_active THEN

            RAISE_APPLICATION_ERROR(
                -20036,
                'Assistance type is inactive.'
            );

        END IF;


        -- 9. Register assistance transaction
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
            p_hhid,
            p_assessment_id,
            p_assistance_type_id,
            p_date_provided,
            p_user_id,
            p_amount_provided,
            PM_CONSTANTS_PKG.c_assistance_provided,
            p_notes
        );


        -- 10. Record activity in audit log
        INSERT INTO PM_ACTIVITY_LOG (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            RECORD_ID,
            ACTION_DETAILS
        )
        VALUES (
            p_user_id,
            'REGISTER_ASSISTANCE',
            'PM_SOCIAL_ASSISTANCE',
            p_hhid,
            'Assistance type ID: ' || p_assistance_type_id ||
            '; Assessment ID: ' || p_assessment_id ||
            '; Amount: ' || p_amount_provided ||
            '; Date: ' || TO_CHAR(p_date_provided, 'DD-MON-YYYY')
        );


        DBMS_OUTPUT.PUT_LINE(
            'Social assistance registered successfully.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Household ID: ' || p_hhid
        );

        DBMS_OUTPUT.PUT_LINE(
            'Assistance Type ID: ' || p_assistance_type_id
        );

        DBMS_OUTPUT.PUT_LINE(
            'Amount Provided: ' || p_amount_provided
        );

    END register_assistance;


    -- =================================================
    -- PROCEDURE 2: DISPLAY ASSISTANCE
    -- =================================================

    PROCEDURE display_assistance (
    p_hhid    IN VARCHAR2,
    p_user_id IN VARCHAR2
)
    IS
        v_found BOOLEAN := FALSE;

    BEGIN
        IF p_hhid IS NULL THEN
           RAISE_APPLICATION_ERROR(
            -20038,
              'Household ID is required.'
          );
        END IF;
        
        -- Check Social Support Officer access
PM_SECURITY_PKG.check_user_access(
    p_user_id,
    PM_CONSTANTS_PKG.c_role_officer
);
        FOR a IN (
            SELECT
                sa.ASSISTANCE_ID,
                sa.HHID,
                at.TYPE_NAME,
                sa.DATE_PROVIDED,
                sa.REGISTERED_BY,
                sa.AMOUNT_PROVIDED,
                sa.ASSISTANCE_STATUS,
                sa.NOTES
            FROM PM_SOCIAL_ASSISTANCE sa
            JOIN PM_ASSISTANCE_TYPES at
                ON sa.ASSISTANCE_TYPE_ID =
                   at.ASSISTANCE_TYPE_ID
            WHERE sa.HHID = p_hhid
            ORDER BY sa.DATE_PROVIDED DESC
        )
        LOOP

            v_found := TRUE;

            DBMS_OUTPUT.PUT_LINE(
                '--- SOCIAL ASSISTANCE DETAILS ---'
            );

            DBMS_OUTPUT.PUT_LINE(
                'Assistance ID: ' || a.ASSISTANCE_ID
            );

            DBMS_OUTPUT.PUT_LINE(
                'Household ID: ' || a.HHID
            );

            DBMS_OUTPUT.PUT_LINE(
                'Assistance Type: ' || a.TYPE_NAME
            );

            DBMS_OUTPUT.PUT_LINE(
                'Date Provided: ' ||
                TO_CHAR(a.DATE_PROVIDED, 'DD-MON-YYYY')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Registered By: ' || a.REGISTERED_BY
            );

            DBMS_OUTPUT.PUT_LINE(
                'Amount: ' || a.AMOUNT_PROVIDED
            );

            DBMS_OUTPUT.PUT_LINE(
                'Status: ' || a.ASSISTANCE_STATUS
            );

            DBMS_OUTPUT.PUT_LINE(
                'Notes: ' || NVL(a.NOTES, 'No notes')
            );

        END LOOP;


        IF NOT v_found THEN

            RAISE_APPLICATION_ERROR(
                -20037,
                'No assistance records found for this household.'
            );

        END IF;

    END display_assistance;


    -- =================================================
    -- PROCEDURE 3: UPDATE ASSISTANCE STATUS
    -- Updates assistance status and records the decision
    -- =================================================

    PROCEDURE update_assistance_status (
        p_assistance_id IN NUMBER,
        p_new_status    IN VARCHAR2,
        p_user_id       IN VARCHAR2,
        p_notes         IN VARCHAR2
    )
    IS
        v_hhid PM_SOCIAL_ASSISTANCE.HHID%TYPE;
        v_old_status PM_SOCIAL_ASSISTANCE.ASSISTANCE_STATUS%TYPE;

    BEGIN

        -- 1. Validate required information
        IF p_assistance_id IS NULL
           OR p_new_status IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20039,
                'Assistance ID and new status are required.'
            );

        END IF;

        -- 2. Check user authorization
        PM_SECURITY_PKG.check_user_access(
            p_user_id,
            PM_CONSTANTS_PKG.c_role_officer
        );

        -- 3. Check permitted status
        IF UPPER(TRIM(p_new_status)) NOT IN (
            PM_CONSTANTS_PKG.c_assistance_provided,
            PM_CONSTANTS_PKG.c_assistance_pending,
            PM_CONSTANTS_PKG.c_assistance_cancelled
        ) THEN

            RAISE_APPLICATION_ERROR(
                -20040,
                'Invalid assistance status.'
            );

        END IF;

        -- 4. Find the assistance record
        BEGIN

            SELECT HHID, ASSISTANCE_STATUS
            INTO v_hhid, v_old_status
            FROM PM_SOCIAL_ASSISTANCE
            WHERE ASSISTANCE_ID = p_assistance_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN

                RAISE_APPLICATION_ERROR(
                    -20041,
                    'Assistance record does not exist.'
                );

        END;

        -- 5. Update assistance status
        UPDATE PM_SOCIAL_ASSISTANCE
        SET ASSISTANCE_STATUS = UPPER(TRIM(p_new_status)),
            NOTES = CASE
                WHEN p_notes IS NOT NULL THEN p_notes
                ELSE NOTES
            END
        WHERE ASSISTANCE_ID = p_assistance_id;

        -- 6. Record the decision in activity history
        INSERT INTO PM_ACTIVITY_LOG (
            USER_ID,
            ACTION_TYPE,
            TABLE_NAME,
            RECORD_ID,
            ACTION_DETAILS
        )
        VALUES (
            p_user_id,
            'UPDATE_ASSISTANCE_STATUS',
            'PM_SOCIAL_ASSISTANCE',
            TO_CHAR(p_assistance_id),
            'Household: ' || v_hhid ||
            '; Previous status: ' || v_old_status ||
            '; New status: ' || UPPER(TRIM(p_new_status)) ||
            '; Decision notes: ' || NVL(p_notes, 'No notes')
        );

        -- 7. Display confirmation
        DBMS_OUTPUT.PUT_LINE(
            'Assistance status updated successfully.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Assistance ID: ' || p_assistance_id
        );

        DBMS_OUTPUT.PUT_LINE(
            'Previous Status: ' || v_old_status
        );

        DBMS_OUTPUT.PUT_LINE(
            'New Status: ' || UPPER(TRIM(p_new_status))
        );

    END update_assistance_status;

END PM_ASSISTANCE_PKG;
/

--dispkay assistance
SET SERVEROUTPUT ON;

BEGIN
    PM_ASSISTANCE_PKG.display_assistance(
        '300001.0',
        'USR002'
    );
END;
/
--===================================================================================================================================


-- =====================================================
-- PACKAGE 6: PM_REPORT_PKG
-- PURPOSE: Generate household and social assistance reports
-- =====================================================

CREATE OR REPLACE PACKAGE PM_REPORT_PKG AS

    -- Display registered households
    PROCEDURE registered_households (
    p_user_id IN VARCHAR2
);

    -- Show households by poverty category
    PROCEDURE poverty_category_summary (
    p_user_id IN VARCHAR2
);

    -- Show assessed and eligible households
    PROCEDURE assessment_summary (
    p_user_id IN VARCHAR2
);


    -- Report assistance provided
    PROCEDURE assistance_summary (
    p_user_id IN VARCHAR2
);

    -- Summarize assistance by district and type
    PROCEDURE assistance_by_district_type (
    p_user_id IN VARCHAR2
);
    
    
    -- Display application activity history
    PROCEDURE display_activity_history (
        p_user_id IN VARCHAR2
    );
    
        -- Compare baseline and Naive Bayes poverty prediction
    PROCEDURE run_prediction (
        p_user_id IN VARCHAR2
    );
    
END PM_REPORT_PKG;
/

-- =====================================================
-- PACKAGE BODY 6: PM_REPORT_PKG
-- PURPOSE: Generate household and social assistance reports
-- =====================================================

CREATE OR REPLACE PACKAGE BODY PM_REPORT_PKG AS


    -- =================================================
    -- PROCEDURE 1: REGISTERED HOUSEHOLDS
    -- Display registered households and their details
    -- =================================================

 PROCEDURE registered_households (
    p_user_id IN VARCHAR2
)
IS
    v_total NUMBER;
    v_displayed NUMBER := 0;
BEGIN

    -- Check Government Officer access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_government_officer
    );

    -- Count all registered households
    SELECT COUNT(*)
    INTO v_total
    FROM PM_HOUSEHOLDS;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('REGISTERED HOUSEHOLDS REPORT');
    DBMS_OUTPUT.PUT_LINE('Total Households: ' || v_total);
    DBMS_OUTPUT.PUT_LINE('Displaying first 50 records');
    DBMS_OUTPUT.PUT_LINE('================================');

    -- Display only the first 50 households
    FOR h IN (
        SELECT *
        FROM (
            SELECT
                hh.HHID,
                d.DISTRICT_NAME,
                p.POVERTY_CATEGORY,
                hh.RESIDENCE_AREA
            FROM PM_HOUSEHOLDS hh
            LEFT JOIN PM_DISTRICTS d
                ON hh.DISTRICT_ID = d.DISTRICT_ID
            LEFT JOIN PM_POVERTY p
                ON hh.HHID = p.HHID
            ORDER BY hh.HHID
        )
        WHERE ROWNUM <= 50
    )
    LOOP

        v_displayed := v_displayed + 1;

        DBMS_OUTPUT.PUT_LINE(
            'Household: ' || h.HHID ||
            ' | District: ' || NVL(h.DISTRICT_NAME, 'Unknown') ||
            ' | Poverty: ' || NVL(TO_CHAR(h.POVERTY_CATEGORY), 'Not recorded') ||
            ' | Area: ' || NVL(TO_CHAR(h.RESIDENCE_AREA), 'Not recorded')
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE(
        'Records displayed: ' || v_displayed
    );

END registered_households;
    -- =================================================
    -- PROCEDURE 2: POVERTY CATEGORY SUMMARY
    -- Show households grouped by poverty category
    -- =================================================

    PROCEDURE poverty_category_summary (
    p_user_id IN VARCHAR2
)
IS
BEGIN

    -- Check Government Officer access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_government_officer
    );

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('POVERTY CATEGORY SUMMARY');
        DBMS_OUTPUT.PUT_LINE('================================');

        FOR p IN (
            SELECT
                POVERTY_CATEGORY,
                COUNT(*) AS HOUSEHOLD_COUNT
            FROM PM_POVERTY
            GROUP BY POVERTY_CATEGORY
            ORDER BY POVERTY_CATEGORY
        )
        LOOP

            DBMS_OUTPUT.PUT_LINE(
    'Category: ' || NVL(TO_CHAR(p.POVERTY_CATEGORY), 'Not recorded') ||
    ' | Households: ' || p.HOUSEHOLD_COUNT
);

        END LOOP;

    END poverty_category_summary;


    -- =================================================
    -- PROCEDURE 3: ASSESSMENT SUMMARY
    -- Show assessed households and eligibility status
    -- =================================================

    PROCEDURE assessment_summary (
    p_user_id IN VARCHAR2
)
IS
        v_total_assessed NUMBER;
        v_total_eligible NUMBER;

    BEGIN
    
    -- Check Social Support Officer access
PM_SECURITY_PKG.check_user_access(
    p_user_id,
    PM_CONSTANTS_PKG.c_role_officer
);

        SELECT COUNT(*)
        INTO v_total_assessed
        FROM PM_HOUSEHOLD_ASSESSMENTS;

        SELECT COUNT(*)
        INTO v_total_eligible
        FROM PM_HOUSEHOLD_ASSESSMENTS
        WHERE ELIGIBILITY_STATUS = PM_CONSTANTS_PKG.c_eligible;

        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE('HOUSEHOLD ASSESSMENT SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Total Assessed: ' || v_total_assessed);
        DBMS_OUTPUT.PUT_LINE('Total Eligible: ' || v_total_eligible);
        DBMS_OUTPUT.PUT_LINE('================================');

        FOR a IN (
            SELECT
                ELIGIBILITY_STATUS,
                COUNT(*) AS HOUSEHOLD_COUNT
            FROM PM_HOUSEHOLD_ASSESSMENTS
            GROUP BY ELIGIBILITY_STATUS
            ORDER BY ELIGIBILITY_STATUS
        )
        LOOP

            DBMS_OUTPUT.PUT_LINE(
                'Status: ' || a.ELIGIBILITY_STATUS ||
                ' | Households: ' || a.HOUSEHOLD_COUNT
            );

        END LOOP;

    END assessment_summary;


    -- =================================================
    -- PROCEDURE 4: ASSISTANCE SUMMARY
    -- Report assistance provided by assistance type
    -- =================================================

PROCEDURE assistance_summary (
    p_user_id IN VARCHAR2
)
IS
BEGIN

    -- Check Social Support Officer access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_officer
    );

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('SOCIAL ASSISTANCE SUMMARY');
    DBMS_OUTPUT.PUT_LINE('================================');

    FOR a IN (
        SELECT
            at.TYPE_NAME,
            sa.ASSISTANCE_STATUS,
            COUNT(*) AS RECORD_COUNT,
            NVL(SUM(sa.AMOUNT_PROVIDED), 0) AS TOTAL_AMOUNT
        FROM PM_SOCIAL_ASSISTANCE sa
        JOIN PM_ASSISTANCE_TYPES at
            ON sa.ASSISTANCE_TYPE_ID = at.ASSISTANCE_TYPE_ID
        GROUP BY
            at.TYPE_NAME,
            sa.ASSISTANCE_STATUS
        ORDER BY
            at.TYPE_NAME,
            sa.ASSISTANCE_STATUS
    )
    LOOP

        DBMS_OUTPUT.PUT_LINE(
            'Type: ' || a.TYPE_NAME ||
            ' | Status: ' || a.ASSISTANCE_STATUS ||
            ' | Records: ' || a.RECORD_COUNT ||
            ' | Total Amount: ' || TO_CHAR(a.TOTAL_AMOUNT)
        );

    END LOOP;

END assistance_summary;
    -- =================================================
    -- PROCEDURE 5: ASSISTANCE BY DISTRICT AND TYPE
    -- Summarize assistance by district and assistance type
    -- =================================================

 
PROCEDURE assistance_by_district_type (
    p_user_id IN VARCHAR2
)
IS
BEGIN

    -- Check Government Officer access
    PM_SECURITY_PKG.check_user_access(
        p_user_id,
        PM_CONSTANTS_PKG.c_role_government_officer
    );

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('ASSISTANCE BY DISTRICT AND TYPE');
    DBMS_OUTPUT.PUT_LINE('================================');

    FOR a IN (
        SELECT
            d.DISTRICT_NAME,
            at.TYPE_NAME,
            COUNT(sa.ASSISTANCE_ID) AS RECORD_COUNT,
            NVL(SUM(sa.AMOUNT_PROVIDED), 0) AS TOTAL_AMOUNT
        FROM PM_SOCIAL_ASSISTANCE sa
        JOIN PM_HOUSEHOLDS hh
            ON sa.HHID = hh.HHID
        JOIN PM_DISTRICTS d
            ON hh.DISTRICT_ID = d.DISTRICT_ID
        JOIN PM_ASSISTANCE_TYPES at
            ON sa.ASSISTANCE_TYPE_ID = at.ASSISTANCE_TYPE_ID
        GROUP BY
            d.DISTRICT_NAME,
            at.TYPE_NAME
        ORDER BY
            d.DISTRICT_NAME,
            at.TYPE_NAME
    )
    LOOP

        DBMS_OUTPUT.PUT_LINE(
            'District: ' || a.DISTRICT_NAME ||
            ' | Type: ' || a.TYPE_NAME ||
            ' | Records: ' || a.RECORD_COUNT ||
            ' | Total Amount: ' || TO_CHAR(a.TOTAL_AMOUNT)
        );

    END LOOP;

END assistance_by_district_type;
    
    -- =================================================
    -- PROCEDURE 6: DISPLAY ACTIVITY HISTORY
    -- Displays who performed an action, what happened
    -- and when the action occurred.
    -- =================================================

    PROCEDURE display_activity_history (
        p_user_id IN VARCHAR2
    )
    IS
        v_found BOOLEAN := FALSE;

    BEGIN

        -- 1. Validate application user
        IF p_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20050,
                'Application User ID is required.'
            );
        END IF;

        -- 2. Check System Administrator access
        PM_SECURITY_PKG.check_user_access(
            p_user_id,
            PM_CONSTANTS_PKG.c_role_admin
        );

        -- 3. Display activity history
        DBMS_OUTPUT.PUT_LINE('====================================');
        DBMS_OUTPUT.PUT_LINE('SYSTEM ACTIVITY HISTORY');
        DBMS_OUTPUT.PUT_LINE('====================================');

        FOR h IN (
            SELECT
                l.LOG_ID,
                u.FULL_NAME,
                u.USERNAME,
                l.ACTION_TYPE,
                l.TABLE_NAME,
                l.RECORD_ID,
                l.ACTION_DETAILS,
                l.ACTION_DATE
            FROM PM_ACTIVITY_LOG l
            LEFT JOIN PM_SYSTEM_USERS u
                ON l.USER_ID = u.USER_ID
            ORDER BY l.ACTION_DATE DESC, l.LOG_ID DESC
        )
        LOOP

            v_found := TRUE;

            DBMS_OUTPUT.PUT_LINE('------------------------------------');

            DBMS_OUTPUT.PUT_LINE(
                'Log ID: ' || h.LOG_ID
            );

            DBMS_OUTPUT.PUT_LINE(
                'Performed By: ' ||
                NVL(h.FULL_NAME, 'Unknown User')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Username: ' ||
                NVL(h.USERNAME, 'Unknown')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Action: ' || h.ACTION_TYPE
            );

            DBMS_OUTPUT.PUT_LINE(
                'Affected Table: ' || h.TABLE_NAME
            );

            DBMS_OUTPUT.PUT_LINE(
                'Record ID: ' || NVL(h.RECORD_ID, 'Not recorded')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Details: ' ||
                NVL(h.ACTION_DETAILS, 'No details')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Date and Time: ' ||
                TO_CHAR(
                    h.ACTION_DATE,
                    'DD-MON-YYYY HH24:MI:SS'
                )
            );

        END LOOP;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE(
                'No activity history records found.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE('====================================');

    END display_activity_history;
    
    
    -- =====================================================
    -- PROCEDURE 7: RUN POVERTY PREDICTION
    -- Compare majority baseline with Naive Bayes
    -- Training: 80% | Testing: 20%
    -- =====================================================

    PROCEDURE run_prediction (
        p_user_id IN VARCHAR2
    )
    IS
        v_training_count   NUMBER := 0;
        v_test_count       NUMBER := 0;
        v_nb_correct       NUMBER := 0;
        v_baseline_correct NUMBER := 0;
        v_baseline_class   NUMBER;

    BEGIN

        -- 1. Validate application user
        IF p_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20051,
                'Application user ID is required.'
            );
        END IF;

        -- Only an active Data Analyst can run prediction
        PM_SECURITY_PKG.check_user_access(
            p_user_id,
            PM_CONSTANTS_PKG.c_role_data_analyst
        );

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('HOUSEHOLD POVERTY PREDICTION');
        DBMS_OUTPUT.PUT_LINE('================================');

        -- 2. Extract household features, train and evaluate
        FOR r IN (
            WITH
            person_counts AS (
                SELECT
                    HHID,
                    COUNT(*) AS HOUSEHOLD_SIZE
                FROM PM_PERSONS
                GROUP BY HHID
            ),

            service_features AS (
                SELECT
                    HHID,

                    SUM(
                        CASE
                            WHEN REASON_NOT_USED IN (1, 2, 3, 4, 5)
                            THEN 1
                            ELSE 0
                        END
                    ) AS BARRIER_COUNT,

                    SUM(
                        CASE
                            WHEN SATISFACTION = 2
                            THEN 1
                            ELSE 0
                        END
                    ) AS NOT_SATISFIED_COUNT

                FROM PM_ACCESS_SERVICES
                GROUP BY HHID
            ),

            base_features AS (
                SELECT
                    h.HHID,
                    p.POVERTY_CATEGORY AS ACTUAL_CLASS,

                    NVL(h.RESIDENCE_AREA, 0) AS AREA_CODE,

                    CASE
                        WHEN NVL(pc.HOUSEHOLD_SIZE, 0) <= 3 THEN 1
                        WHEN pc.HOUSEHOLD_SIZE <= 6 THEN 2
                        ELSE 3
                    END AS SIZE_BAND,

                    CASE
                        WHEN NVL(sf.BARRIER_COUNT, 0) = 0 THEN 1
                        WHEN sf.BARRIER_COUNT <= 2 THEN 2
                        ELSE 3
                    END AS BARRIER_BAND,

                    CASE
                        WHEN NVL(sf.NOT_SATISFIED_COUNT, 0) = 0 THEN 1
                        WHEN sf.NOT_SATISFIED_COUNT <= 2 THEN 2
                        ELSE 3
                    END AS SATISFACTION_BAND

                FROM PM_HOUSEHOLDS h

                JOIN PM_POVERTY p
                    ON h.HHID = p.HHID

                LEFT JOIN person_counts pc
                    ON h.HHID = pc.HHID

                LEFT JOIN service_features sf
                    ON h.HHID = sf.HHID

                WHERE p.POVERTY_CATEGORY IN (1, 2, 3)
            ),

            -- Keep the same deterministic split for both methods
            training_set AS (
                SELECT *
                FROM base_features
                WHERE MOD(ORA_HASH(HHID), 5) <> 0
            ),

            test_set AS (
                SELECT *
                FROM base_features
                WHERE MOD(ORA_HASH(HHID), 5) = 0
            ),

            class_codes AS (
                SELECT 1 AS CLASS_CODE FROM DUAL
                UNION ALL
                SELECT 2 FROM DUAL
                UNION ALL
                SELECT 3 FROM DUAL
            ),

            training_total AS (
                SELECT COUNT(*) AS TOTAL_COUNT
                FROM training_set
            ),

            class_counts AS (
                SELECT
                    ACTUAL_CLASS AS CLASS_CODE,
                    COUNT(*) AS CLASS_COUNT
                FROM training_set
                GROUP BY ACTUAL_CLASS
            ),

            area_counts AS (
                SELECT
                    ACTUAL_CLASS AS CLASS_CODE,
                    AREA_CODE,
                    COUNT(*) AS VALUE_COUNT
                FROM training_set
                GROUP BY ACTUAL_CLASS, AREA_CODE
            ),

            size_counts AS (
                SELECT
                    ACTUAL_CLASS AS CLASS_CODE,
                    SIZE_BAND,
                    COUNT(*) AS VALUE_COUNT
                FROM training_set
                GROUP BY ACTUAL_CLASS, SIZE_BAND
            ),

            barrier_counts AS (
                SELECT
                    ACTUAL_CLASS AS CLASS_CODE,
                    BARRIER_BAND,
                    COUNT(*) AS VALUE_COUNT
                FROM training_set
                GROUP BY ACTUAL_CLASS, BARRIER_BAND
            ),

            satisfaction_counts AS (
                SELECT
                    ACTUAL_CLASS AS CLASS_CODE,
                    SATISFACTION_BAND,
                    COUNT(*) AS VALUE_COUNT
                FROM training_set
                GROUP BY ACTUAL_CLASS, SATISFACTION_BAND
            ),

            -- Calculate Naive Bayes probability scores
            scored AS (
                SELECT
                    t.HHID,
                    t.ACTUAL_CLASS,
                    c.CLASS_CODE AS CANDIDATE_CLASS,

                    (
                        ((NVL(cc.CLASS_COUNT, 0) + 1)
                            / (tt.TOTAL_COUNT + 3))

                        * ((NVL(ac.VALUE_COUNT, 0) + 1)
                            / (NVL(cc.CLASS_COUNT, 0) + 3))

                        * ((NVL(sc.VALUE_COUNT, 0) + 1)
                            / (NVL(cc.CLASS_COUNT, 0) + 3))

                        * ((NVL(bc.VALUE_COUNT, 0) + 1)
                            / (NVL(cc.CLASS_COUNT, 0) + 3))

                        * ((NVL(qc.VALUE_COUNT, 0) + 1)
                            / (NVL(cc.CLASS_COUNT, 0) + 3))
                    ) AS NB_SCORE

                FROM test_set t

                CROSS JOIN class_codes c
                CROSS JOIN training_total tt

                LEFT JOIN class_counts cc
                    ON cc.CLASS_CODE = c.CLASS_CODE

                LEFT JOIN area_counts ac
                    ON ac.CLASS_CODE = c.CLASS_CODE
                   AND ac.AREA_CODE = t.AREA_CODE

                LEFT JOIN size_counts sc
                    ON sc.CLASS_CODE = c.CLASS_CODE
                   AND sc.SIZE_BAND = t.SIZE_BAND

                LEFT JOIN barrier_counts bc
                    ON bc.CLASS_CODE = c.CLASS_CODE
                   AND bc.BARRIER_BAND = t.BARRIER_BAND

                LEFT JOIN satisfaction_counts qc
                    ON qc.CLASS_CODE = c.CLASS_CODE
                   AND qc.SATISFACTION_BAND = t.SATISFACTION_BAND
            ),

            ranked AS (
                SELECT
                    HHID,
                    ACTUAL_CLASS,
                    CANDIDATE_CLASS,
                    ROW_NUMBER() OVER (
                        PARTITION BY HHID
                        ORDER BY NB_SCORE DESC, CANDIDATE_CLASS
                    ) AS RN
                FROM scored
            ),

            best_predictions AS (
                SELECT
                    HHID,
                    ACTUAL_CLASS,
                    CANDIDATE_CLASS AS PREDICTED_CLASS
                FROM ranked
                WHERE RN = 1
            ),

            -- Majority-class baseline trained on the same training data
            majority_class AS (
                SELECT CLASS_CODE
                FROM (
                    SELECT
                        CLASS_CODE,
                        ROW_NUMBER() OVER (
                            ORDER BY CLASS_COUNT DESC, CLASS_CODE
                        ) AS RN
                    FROM class_counts
                )
                WHERE RN = 1
            )

            -- Confusion matrix and accuracy counts
            SELECT
                b.ACTUAL_CLASS,
                b.PREDICTED_CLASS,
                COUNT(*) AS HOUSEHOLD_COUNT,

                SUM(
                    CASE
                        WHEN b.ACTUAL_CLASS = b.PREDICTED_CLASS
                        THEN 1 ELSE 0
                    END
                ) AS NB_CORRECT,

                SUM(
                    CASE
                        WHEN b.ACTUAL_CLASS = m.CLASS_CODE
                        THEN 1 ELSE 0
                    END
                ) AS BASELINE_CORRECT,

                m.CLASS_CODE AS BASELINE_CLASS,
                tt.TOTAL_COUNT AS TRAINING_COUNT

            FROM best_predictions b

            CROSS JOIN majority_class m
            CROSS JOIN training_total tt

            GROUP BY
                b.ACTUAL_CLASS,
                b.PREDICTED_CLASS,
                m.CLASS_CODE,
                tt.TOTAL_COUNT

            ORDER BY
                b.ACTUAL_CLASS,
                b.PREDICTED_CLASS
        )
        LOOP

            v_training_count := r.TRAINING_COUNT;
            v_baseline_class := r.BASELINE_CLASS;

            v_test_count :=
                v_test_count + r.HOUSEHOLD_COUNT;

            v_nb_correct :=
                v_nb_correct + r.NB_CORRECT;

            v_baseline_correct :=
                v_baseline_correct + r.BASELINE_CORRECT;

            DBMS_OUTPUT.PUT_LINE(
                'Actual: ' || r.ACTUAL_CLASS ||
                ' | Predicted: ' || r.PREDICTED_CLASS ||
                ' | Households: ' || r.HOUSEHOLD_COUNT
            );

        END LOOP;

        -- 3. Check that the model had enough data
        IF v_training_count = 0 OR v_test_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20052,
                'Prediction could not run. Training or test data is empty.'
            );
        END IF;

        -- 4. Display model comparison
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Training households: ' || v_training_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Testing households: ' || v_test_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Baseline majority category: ' || v_baseline_class
        );

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            'Majority baseline accuracy: ' ||
            ROUND(v_baseline_correct / v_test_count * 100, 2) || '%'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Naive Bayes accuracy: ' ||
            ROUND(v_nb_correct / v_test_count * 100, 2) || '%'
        );

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        IF v_nb_correct > v_baseline_correct THEN
            DBMS_OUTPUT.PUT_LINE(
                'RESULT: Naive Bayes performed better.'
            );

        ELSIF v_nb_correct < v_baseline_correct THEN
            DBMS_OUTPUT.PUT_LINE(
                'RESULT: Majority baseline performed better.'
            );

        ELSE
            DBMS_OUTPUT.PUT_LINE(
                'RESULT: Both methods achieved equal accuracy.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE('========================================');

    END run_prediction;

END PM_REPORT_PKG;
/

SET SERVEROUTPUT ON SIZE UNLIMITED;

BEGIN
    PM_REPORT_PKG.registered_households(
        'USR005'
    );
END;
/

SET SERVEROUTPUT ON;

BEGIN
    PM_REPORT_PKG.poverty_category_summary(
        'USR005'
    );
END;
/

SET SERVEROUTPUT ON;

BEGIN
    PM_REPORT_PKG.assessment_summary(
        'USR002'
    );
END;
/

SET SERVEROUTPUT ON;

BEGIN
    PM_REPORT_PKG.assistance_summary(
        'USR002'
    );
END;
/

SET SERVEROUTPUT ON;

BEGIN
    PM_REPORT_PKG.assistance_by_district_type(
        'USR005'
    );
END;
/

--Test user with the wrong role

SET SERVEROUTPUT ON;

BEGIN
    PM_HOUSEHOLD_PKG.display_household(
        '300001.0',
        'USR005'
    );
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/

--Test 2 — Inactive user
BEGIN
    PM_HOUSEHOLD_PKG.display_household(
        '300001.0',
        'USR004'
    );
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
END;
/
--====================================================================================================================================
--Check compilation
SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME LIKE 'PM_%PKG'
ORDER BY OBJECT_NAME, OBJECT_TYPE;