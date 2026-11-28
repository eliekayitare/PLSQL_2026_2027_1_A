-- ============================================================
-- PACKAGE SPECIFICATION: RSHMS_CASUALTY_PKG
-- Description : CASUALTIES AND PEDESTRIANS
-- Author      : MUTANGANA Joseph | ID: 29061
-- ============================================================

CREATE OR REPLACE PACKAGE RSHMS_CASUALTY_PKG AS

-- --------------------------------------------------------
    -- VEHICLES AND DRIVERS
    -- --------------------------------------------------------

    -- PROCEDURE 18: Casualty by class
    PROCEDURE PR_CASUALTY_BY_CLASS;

     -- PROCEDURE 19: Casualty by AGE_DISTRIBUTION
    PROCEDURE PR_CASUALTY_BY_AGE_DISTRIBUTION;

    -- PROCEDURE 20: FATAL AND SERIOUS CASUALTIES
    PROCEDURE PR_CASUALTY_FATAL_SERIOUS;

    ---GENRAL REPORT
    PROCEDURE PR_CASUALTY_GENERAL_REPORT;

END RSHMS_CASUALTY_PKG;
/

-- ============================================================
-- PACKAGE BODY: RSHMS_CASUALTY_PKG
-- Description : CASUALTIES AND PEDESTRIANS
-- Author      : MUTANGANA Joseph | ID: 29061
-- ============================================================

CREATE OR REPLACE PACKAGE BODY RSHMS_CASUALTY_PKG AS

-- --------------------------------------------------------
    -- VEHICLES AND DRIVERS
-- --------------------------------------------------------

    -- PROCEDURE 18: Casualty by class
    PROCEDURE PR_CASUALTY_BY_CLASS IS 
    
    BEGIN
    DBMS_OUTPUT.PUT_LINE('==========CASUALTY BY CLASS ================');
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(RPAD('CLASS', 30)||RPAD('TOTAL CASUALTIES', 18));
    DBMS_OUTPUT.PUT_LINE('---------------------------------------------');
    FOR CLASS IN (select  cs.casualty_class_name , count(*) as total_casualties
        from casualty_classes cs
        join casualties c on c.casualty_class_code = cs.casualty_class_code
        group by cs.casualty_class_name)
        LOOP
        DBMS_OUTPUT.PUT_LINE(RPAD(CLASS.CASUALTY_CLASS_NAME,35) || RPAD(CLASS.TOTAL_CASUALTIES, 20));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('============================================');
    END PR_CASUALTY_BY_CLASS;


    -- PROCEDURE 19: Casualty by AGE_DISTRIBUTION
    PROCEDURE PR_CASUALTY_BY_AGE_DISTRIBUTION IS
    BEGIN
    DBMS_OUTPUT.PUT_LINE('==========CASUALTY BY AGE DISTRIBUTION ================');
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(RPAD('AGE CATEGORY', 30)||RPAD('TOTAL CASUALTIES', 18));
    DBMS_OUTPUT.PUT_LINE('---------------------------------------------');
    FOR C_AGE IN (SELECT CASE 
        WHEN age_of_casualty IS NULL THEN 'UNKNOWN'
        WHEN age_of_casualty >= 65 THEN 'OLD'
        WHEN age_of_casualty >=18 THEN 'ADULT'
        WHEN age_of_casualty >=0 THEN 'YOUNG'
        END AS AGE_CATEGORY,
        COUNT(*) AS TOTAL_CASUALTIES
        FROM casualties
        GROUP BY CASE 
        WHEN age_of_casualty IS NULL THEN 'UNKNOWN'
        WHEN age_of_casualty >= 65 THEN 'OLD'
        WHEN age_of_casualty >=18 THEN 'ADULT'
        WHEN age_of_casualty >=0 THEN 'YOUNG'
        END)
    LOOP
    DBMS_OUTPUT.PUT_LINE(RPAD(C_AGE.AGE_CATEGORY,35) || RPAD(C_AGE.TOTAL_CASUALTIES,20));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('============================================');
    END PR_CASUALTY_BY_AGE_DISTRIBUTION;

    -- PROCEDURE 20: FATAL AND SERIOUS CASUALTIES
    PROCEDURE PR_CASUALTY_FATAL_SERIOUS IS
    BEGIN
    DBMS_OUTPUT.PUT_LINE('========== FATAL AND SERIOUS CASUALTIES ================');
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE(RPAD('SEVERTY', 30)||RPAD('TOTAL CASUALTIES', 18));
    DBMS_OUTPUT.PUT_LINE('---------------------------------------------');
    FOR FS IN (SELECT CS.CASUALTY_SEVERTY_NAME, COUNT(*) AS TOTAL_CASUALTIES
        FROM casualty_severities CS
        JOIN casualties C ON c.casualty_severity = cs.casualty_severity_code
        WHERE cs.casualty_severity_code <> 3
        GROUP BY cs.casualty_severty_name) 
    LOOP
    DBMS_OUTPUT.PUT_LINE(RPAD(FS.casualty_severty_name,35) || RPAD(FS.TOTAL_CASUALTIES,20));
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('============================================');
    END PR_CASUALTY_FATAL_SERIOUS;

    -- --------------------------------------------------------
    -- PROCEDURE 105: GENERAL CASUALTIES AND PEDESTRIANS REPORT
    -- --------------------------------------------------------

    PROCEDURE PR_CASUALTY_GENERAL_REPORT IS
    BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('=====================================================');
    DBMS_OUTPUT.PUT_LINE('       CASUALTIES AND PEDESTRIANS REPRT');
    DBMS_OUTPUT.PUT_LINE('=====================================================');
    
    PR_CASUALTY_BY_CLASS;
    PR_CASUALTY_BY_AGE_DISTRIBUTION;
    PR_CASUALTY_FATAL_SERIOUS;
    
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('=====================================================');
    DBMS_OUTPUT.PUT_LINE('       END OF CASUALTIES AND PEDESTRIANS REPRT');
    DBMS_OUTPUT.PUT_LINE('=====================================================');
    END PR_CASUALTY_GENERAL_REPORT;

END RSHMS_CASUALTY_PKG;
/