-- =============================================================================
-- TITLE:       SAPEMS Database Evaluation & Verification Script 
-- STUDENT:      DUSHIMIMANA Daniel
-- STUDENT ID:  29496
-- COURSE:      PL/SQL (Final Project)
-- INSTITUTION: AUCA 
-- DATE: 10/12/2026
 
-- =============================================================================

SET SERVEROUTPUT ON;
SET LINESIZE 200;
SET PAGESIZE 100;

-- =============================================================================
-- STEP 1: INTRODUCTION, DATA VOLUME & REAL STORED DATA
-- =============================================================================

-- 1a. Verify Core Table Row Counts
 
  

DECLARE
    v_actual  PLS_INTEGER;
    v_expected PLS_INTEGER;
    v_total_actual PLS_INTEGER := 0;
    v_passed PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                   TABLE ROW COUNT REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR r IN (
        SELECT 'STUDENT' AS TABLE_CHECK,
               10000 AS EXPECTED_ROWS
        FROM DUAL
        UNION ALL
        SELECT 'DEPARTMENT', 24 FROM DUAL
        UNION ALL
        SELECT 'LECTURER', 350 FROM DUAL
        UNION ALL
        SELECT 'COURSE', 112 FROM DUAL
    ) LOOP
        CASE r.TABLE_CHECK
            WHEN 'STUDENT' THEN
                SELECT COUNT(*) INTO v_actual FROM STUDENT;
            WHEN 'DEPARTMENT' THEN
                SELECT COUNT(*) INTO v_actual FROM DEPARTMENT;
            WHEN 'LECTURER' THEN
                SELECT COUNT(*) INTO v_actual FROM LECTURER;
            WHEN 'COURSE' THEN
                SELECT COUNT(*) INTO v_actual FROM COURSE;
        END CASE;

        v_expected := r.EXPECTED_ROWS;
        v_total_actual := v_total_actual + v_actual;

        IF v_actual = v_expected THEN
            v_passed := v_passed + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            RPAD(r.TABLE_CHECK, 12, ' ') ||
            ' | Actual: ' || LPAD(TO_CHAR(v_actual), 6, ' ') ||
            ' | Expected: ' || LPAD(TO_CHAR(v_expected), 6, ' ') ||
            ' | ' || CASE
                WHEN v_actual = v_expected THEN 'PASS'
                ELSE 'CHECK'
            END
        );
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'Tables passed: ' || v_passed ||
        ' / 4 | Total actual rows: ' || v_total_actual
    );
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 1b. Verify Main Oracle Database User Accounts (REGISTRAR, LECTURER, STUDENT)
 
  

DECLARE
    v_count PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                  APPLICATION SCHEMA USERS');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR u IN (
        SELECT USERNAME,
               USER_ID,
               CREATED
        FROM ALL_USERS
        WHERE UPPER(USERNAME) IN ('REGISTRAR', 'LECTURER', 'STUDENT')
        ORDER BY USERNAME
    ) LOOP
        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            LPAD(TO_CHAR(v_count), 2, '0') || '. ' ||
            RPAD(u.USERNAME, 12, ' ')
        );
        DBMS_OUTPUT.PUT_LINE('    User ID : ' || u.USER_ID);
        DBMS_OUTPUT.PUT_LINE(
            '    Created : ' ||
            TO_CHAR(u.CREATED, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    END LOOP;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No matching users found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('Total matching users: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 1c. Active APP_USER Accounts Only (IS_ACTIVE = 1)
 

DECLARE
    v_count PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                 ACTIVE APPLICATION USERS');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR u IN (
        SELECT USER_ID,
               USERNAME,
               ROLE,
               STUDENT_ID,
               LECTURER_ID,
               IS_ACTIVE
        FROM APP_USER
        WHERE IS_ACTIVE = 1
        ORDER BY USER_ID
    ) LOOP
        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            LPAD(TO_CHAR(v_count), 3, '0') || '. ' ||
            RPAD(u.USERNAME, 25, ' ')
        );
        DBMS_OUTPUT.PUT_LINE('    User ID      : ' || u.USER_ID);
        DBMS_OUTPUT.PUT_LINE('    Role         : ' || NVL(u.ROLE, 'N/A'));
        DBMS_OUTPUT.PUT_LINE(
            '    Student ID   : ' || NVL(TO_CHAR(u.STUDENT_ID), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            '    Lecturer ID  : ' || NVL(TO_CHAR(u.LECTURER_ID), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE('    Active       : ' || u.IS_ACTIVE);
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    END LOOP;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No active application users found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('Total active users: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 1d. Live Database Row-Count Report Across All SAPEMS Tables (Excludes DMRS_%)
DECLARE
    v_rows NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('====================================================================');
    DBMS_OUTPUT.PUT_LINE('         SAPEMS REAL DATABASE DATA REPORT (ACTUAL STORED ROWS)      ');
    DBMS_OUTPUT.PUT_LINE('====================================================================');
    FOR t IN (
        SELECT TABLE_NAME
        FROM USER_TABLES
        WHERE TABLE_NAME NOT LIKE 'DMRS\_%' ESCAPE '\'
        ORDER BY TABLE_NAME
    ) LOOP
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || t.TABLE_NAME INTO v_rows;
        DBMS_OUTPUT.PUT_LINE(RPAD(t.TABLE_NAME, 28) || ' | ACTUAL STORED ROWS: ' || v_rows);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('====================================================================');
END;
/

-- 1e. Sample Real Stored Rows from Core Tables
  

 DECLARE
    PROCEDURE print_table(
        p_table_name IN VARCHAR2,
        p_row_limit  IN PLS_INTEGER
    ) IS
        v_cursor       INTEGER := NULL;
        v_dummy        INTEGER;
        v_column_count PLS_INTEGER := 0;
        v_select_list  VARCHAR2(32767);
        v_column_name  VARCHAR2(128);
        v_column_value VARCHAR2(4000);
        v_rows         PLS_INTEGER := 0;
        v_sql          VARCHAR2(32767);
    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '============================================================');
        DBMS_OUTPUT.PUT_LINE(
            p_table_name || ' — FIRST ' || p_row_limit || ' ROWS'
        );
        DBMS_OUTPUT.PUT_LINE(
            '============================================================'
        );

        -- Build a SELECT list using the table's actual columns.
        FOR c IN (
            SELECT COLUMN_NAME, DATA_TYPE
            FROM USER_TAB_COLUMNS
            WHERE TABLE_NAME = UPPER(p_table_name)
              -- Do not display the password hash.
              AND NOT (
                  UPPER(p_table_name) = 'APP_USER'
                  AND UPPER(COLUMN_NAME) = 'PASSWORD_HASH'
              )
            ORDER BY COLUMN_ID
        ) LOOP
            v_column_count := v_column_count + 1;
            v_column_name := DBMS_ASSERT.ENQUOTE_NAME(c.COLUMN_NAME, FALSE);

            IF v_select_list IS NOT NULL THEN
                v_select_list := v_select_list || ', ';
            END IF;

            IF c.DATA_TYPE IN ('VARCHAR2', 'CHAR', 'NVARCHAR2', 'NCHAR') THEN
                v_select_list := v_select_list ||
                    'CAST(' || v_column_name || ' AS VARCHAR2(4000))';
            ELSIF c.DATA_TYPE = 'NUMBER' THEN
                v_select_list := v_select_list ||
                    'TO_CHAR(' || v_column_name || ')';
            ELSIF c.DATA_TYPE = 'DATE' THEN
                v_select_list := v_select_list ||
                    'TO_CHAR(' || v_column_name ||
                    ', ''YYYY-MM-DD HH24:MI:SS'')';
            ELSIF c.DATA_TYPE LIKE 'TIMESTAMP%' THEN
                v_select_list := v_select_list ||
                    'TO_CHAR(' || v_column_name || ')';
            ELSIF c.DATA_TYPE IN ('CLOB', 'NCLOB') THEN
                v_select_list := v_select_list ||
                    'DBMS_LOB.SUBSTR(' || v_column_name || ', 4000, 1)';
            ELSIF c.DATA_TYPE = 'RAW' THEN
                v_select_list := v_select_list ||
                    'RAWTOHEX(' || v_column_name || ')';
            ELSIF c.DATA_TYPE = 'BLOB' THEN
                v_select_list := v_select_list ||
                    '''[BLOB value omitted]''';
            ELSE
                v_select_list := v_select_list ||
                    'TO_CHAR(' || v_column_name || ')';
            END IF;
        END LOOP;

        IF v_column_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('[No accessible columns found.]');
            RETURN;
        END IF;

        v_sql := 'SELECT ' || v_select_list ||
                 ' FROM ' ||
                 DBMS_ASSERT.SIMPLE_SQL_NAME(UPPER(p_table_name)) ||
                 ' ORDER BY 1 FETCH FIRST ' || TO_CHAR(p_row_limit) ||
                 ' ROWS ONLY';

        v_cursor := DBMS_SQL.OPEN_CURSOR;
        DBMS_SQL.PARSE(v_cursor, v_sql, DBMS_SQL.NATIVE);

        FOR i IN 1 .. v_column_count LOOP
            DBMS_SQL.DEFINE_COLUMN(v_cursor, i, v_column_value, 4000);
        END LOOP;

        v_dummy := DBMS_SQL.EXECUTE(v_cursor);

        WHILE DBMS_SQL.FETCH_ROWS(v_cursor) > 0 LOOP
            v_rows := v_rows + 1;
            DBMS_OUTPUT.PUT_LINE('-- Row ' || v_rows || ' --');

            FOR i IN 1 .. v_column_count LOOP
                DBMS_SQL.COLUMN_VALUE(v_cursor, i, v_column_value);
                DBMS_OUTPUT.PUT_LINE(
                    '  Column ' || i || ': ' ||
                    NVL(SUBSTR(v_column_value, 1, 1000), '<NULL>')
                );
            END LOOP;
        END LOOP;

        IF v_rows = 0 THEN
            DBMS_OUTPUT.PUT_LINE('[No rows found]');
        END IF;

        DBMS_SQL.CLOSE_CURSOR(v_cursor);

    EXCEPTION
        WHEN OTHERS THEN
            IF v_cursor IS NOT NULL AND DBMS_SQL.IS_OPEN(v_cursor) THEN
                DBMS_SQL.CLOSE_CURSOR(v_cursor);
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                '[ERROR reading ' || p_table_name || ']: ' || SQLERRM
            );
    END print_table;

BEGIN
    print_table('DEPARTMENT', 15);
    print_table('COURSE', 15);
    print_table('LECTURER', 15);
    print_table('STUDENT', 15);
    print_table('APP_USER', 20);
END;
/

-- =============================================================================
-- STEP 2: DATABASE DESIGN AUDIT (SAPEMS TABLES, EXCLUDING DMRS_%)
-- =============================================================================

-- 2a. Total Number of SAPEMS Application Tables 

 
 

DECLARE
    v_table_count PLS_INTEGER := 0;
BEGIN
    SELECT COUNT(*)
    INTO v_table_count
    FROM USER_TABLES
    WHERE TABLE_NAME NOT LIKE 'DMRS\_%' ESCAPE '\';

    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE('             USER TABLES REPORT (DMRS EXCLUDED)');
    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE('TOTAL TABLES: ' || v_table_count);

    IF v_table_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No matching tables found.]');
    ELSE
        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TABLE DETAILS');
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------');

        FOR t IN (
            SELECT TABLE_NAME,
                   NUM_ROWS,
                   LAST_ANALYZED
            FROM USER_TABLES
            WHERE TABLE_NAME NOT LIKE 'DMRS\_%' ESCAPE '\'
            ORDER BY TABLE_NAME
        ) LOOP
            DBMS_OUTPUT.PUT_LINE('Table        : ' || t.TABLE_NAME);
            DBMS_OUTPUT.PUT_LINE(
                'Stats rows   : ' ||
                NVL(TO_CHAR(t.NUM_ROWS), 'Not analyzed')
            );
            DBMS_OUTPUT.PUT_LINE(
                'Last analyzed: ' ||
                NVL(TO_CHAR(t.LAST_ANALYZED, 'YYYY-MM-DD HH24:MI:SS'), 'N/A')
            );
            DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------');
        END LOOP;
    END IF;

    DBMS_OUTPUT.PUT_LINE('==============================================================');
END;
/

-- 2b. Number of Keys (Primary Keys 'P' and Foreign Keys 'R')
SELECT c.CONSTRAINT_TYPE,
       DECODE(c.CONSTRAINT_TYPE, 'P', 'Primary Key', 'R', 'Foreign Key', c.CONSTRAINT_TYPE) AS KEY_TYPE,
       COUNT(*) AS TOTAL_KEYS
FROM USER_CONSTRAINTS c
JOIN USER_TABLES t ON c.TABLE_NAME = t.TABLE_NAME
WHERE c.CONSTRAINT_TYPE IN ('P', 'R')
  AND t.TABLE_NAME NOT LIKE 'DMRS\_%' ESCAPE '\'
GROUP BY c.CONSTRAINT_TYPE;

-- 2c. Entity Relationships Between SAPEMS Tables (Parent -> Child Foreign Keys)
 
  

DECLARE
    v_total       PLS_INTEGER := 0;
    v_enabled     PLS_INTEGER := 0;
    v_disabled    PLS_INTEGER := 0;
    v_cascade     PLS_INTEGER := 0;
    v_current_pk  VARCHAR2(128);
BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE('                    FOREIGN KEY REPORT');
    DBMS_OUTPUT.PUT_LINE('==============================================================');

    FOR r IN (
        SELECT a.TABLE_NAME AS CHILD_TABLE,
               a.CONSTRAINT_NAME AS FK_NAME,
               c_pk.TABLE_NAME AS PARENT_TABLE,
               c_pk.CONSTRAINT_NAME AS PK_NAME,
               a.DELETE_RULE,
               a.STATUS
        FROM USER_CONSTRAINTS a
        JOIN USER_CONSTRAINTS c_pk
          ON a.R_CONSTRAINT_NAME = c_pk.CONSTRAINT_NAME
         AND a.R_OWNER = c_pk.OWNER
        JOIN USER_TABLES t
          ON a.TABLE_NAME = t.TABLE_NAME
        WHERE a.CONSTRAINT_TYPE = 'R'
          AND t.TABLE_NAME NOT LIKE 'DMRS\_%' ESCAPE '\'
        ORDER BY c_pk.TABLE_NAME, a.TABLE_NAME, a.CONSTRAINT_NAME
    ) LOOP
        v_total := v_total + 1;

        IF r.STATUS = 'ENABLED' THEN
            v_enabled := v_enabled + 1;
        ELSE
            v_disabled := v_disabled + 1;
        END IF;

        IF r.DELETE_RULE = 'CASCADE' THEN
            v_cascade := v_cascade + 1;
        END IF;

        IF v_current_pk IS NULL OR v_current_pk <> r.PARENT_TABLE THEN
            IF v_current_pk IS NOT NULL THEN
                DBMS_OUTPUT.PUT_LINE('');
            END IF;

            v_current_pk := r.PARENT_TABLE;
            DBMS_OUTPUT.PUT_LINE('PARENT TABLE: ' || r.PARENT_TABLE);
            DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------');
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            '  ' || LPAD(TO_CHAR(v_total), 3, '0') || '. ' ||
            r.FK_NAME
        );
        DBMS_OUTPUT.PUT_LINE('      Child table : ' || r.CHILD_TABLE);
        DBMS_OUTPUT.PUT_LINE('      Parent key  : ' || r.PK_NAME);
        DBMS_OUTPUT.PUT_LINE('      Delete rule : ' || r.DELETE_RULE);
        DBMS_OUTPUT.PUT_LINE('      Status      : ' || r.STATUS);
    END LOOP;

    IF v_total = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No foreign keys found in SAPEMS tables.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '==============================================================');
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL: ' || v_total ||
        ' | ENABLED: ' || v_enabled ||
        ' | DISABLED: ' || v_disabled ||
        ' | CASCADE: ' || v_cascade
    );
    DBMS_OUTPUT.PUT_LINE('==============================================================');
END;
/

-- 2d. All Constraints on SAPEMS Tables (PK, FK, Unique, Check)
 


DECLARE
    v_previous_table  USER_CONSTRAINTS.TABLE_NAME%TYPE;
    v_type            VARCHAR2(30);
    v_total           PLS_INTEGER := 0;
    v_primary_keys    PLS_INTEGER := 0;
    v_foreign_keys    PLS_INTEGER := 0;
    v_unique          PLS_INTEGER := 0;
    v_check_not_null  PLS_INTEGER := 0;
    v_other           PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('          SAPEMS TABLE CONSTRAINTS');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR c IN (
        SELECT uc.TABLE_NAME,
               uc.CONSTRAINT_NAME,
               uc.CONSTRAINT_TYPE,
               uc.SEARCH_CONDITION_VC AS SEARCH_CONDITION,
               uc.STATUS
        FROM USER_CONSTRAINTS uc
        JOIN USER_TABLES ut
          ON ut.TABLE_NAME = uc.TABLE_NAME
        WHERE ut.TABLE_NAME NOT LIKE 'DMRS\_%' ESCAPE '\'
        ORDER BY uc.TABLE_NAME, uc.CONSTRAINT_TYPE, uc.CONSTRAINT_NAME
    ) LOOP
        IF v_previous_table IS NULL
           OR v_previous_table <> c.TABLE_NAME
        THEN
            DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TABLE: ' || c.TABLE_NAME);
            DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
            v_previous_table := c.TABLE_NAME;
        END IF;

        v_total := v_total + 1;

        CASE c.CONSTRAINT_TYPE
            WHEN 'P' THEN
                v_type := 'Primary Key';
                v_primary_keys := v_primary_keys + 1;
            WHEN 'R' THEN
                v_type := 'Foreign Key';
                v_foreign_keys := v_foreign_keys + 1;
            WHEN 'U' THEN
                v_type := 'Unique';
                v_unique := v_unique + 1;
            WHEN 'C' THEN
                v_type := 'Check / Not Null';
                v_check_not_null := v_check_not_null + 1;
            ELSE
                v_type := c.CONSTRAINT_TYPE;
                v_other := v_other + 1;
        END CASE;

        DBMS_OUTPUT.PUT_LINE(
            '  ' || c.CONSTRAINT_NAME || ' | ' ||
            v_type || ' | Status: ' || c.STATUS
        );

        IF c.SEARCH_CONDITION IS NOT NULL THEN
            DBMS_OUTPUT.PUT_LINE(
                '    Condition: ' || c.SEARCH_CONDITION
            );
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '============================================================');
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL: ' || v_total ||
        ' | PK: ' || v_primary_keys ||
        ' | FK: ' || v_foreign_keys ||
        ' | Unique: ' || v_unique ||
        ' | Check/Not Null: ' || v_check_not_null ||
        ' | Other: ' || v_other
    );
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/


-- =============================================================================
-- STEP 3: BUSINESS RULES (PROCEDURES, FUNCTIONS, TRIGGERS)
-- =============================================================================

-- 3a. All PL/SQL Business Rule Objects
 
 

DECLARE
    v_total       PLS_INTEGER := 0;
    v_valid       PLS_INTEGER := 0;
    v_invalid     PLS_INTEGER := 0;
    v_previous    VARCHAR2(30);
BEGIN
    DBMS_OUTPUT.PUT_LINE('======================================================================');
    DBMS_OUTPUT.PUT_LINE('             PROCEDURES, FUNCTIONS AND TRIGGERS');
    DBMS_OUTPUT.PUT_LINE('======================================================================');

    FOR r IN (
        SELECT OBJECT_NAME,
               OBJECT_TYPE,
               STATUS,
               CREATED,
               LAST_DDL_TIME
        FROM USER_OBJECTS
        WHERE OBJECT_TYPE IN ('PROCEDURE', 'FUNCTION', 'TRIGGER')
        ORDER BY OBJECT_TYPE, OBJECT_NAME
    ) LOOP
        v_total := v_total + 1;

        IF r.STATUS = 'VALID' THEN
            v_valid := v_valid + 1;
        ELSE
            v_invalid := v_invalid + 1;
        END IF;

        IF v_previous IS NULL OR v_previous <> r.OBJECT_TYPE THEN
            IF v_previous IS NOT NULL THEN
                DBMS_OUTPUT.PUT_LINE('');
            END IF;

            DBMS_OUTPUT.PUT_LINE('--- ' || r.OBJECT_TYPE || ' ---');
            v_previous := r.OBJECT_TYPE;
        END IF;

        DBMS_OUTPUT.PUT_LINE('  Object       : ' || r.OBJECT_NAME);
        DBMS_OUTPUT.PUT_LINE('  Status       : ' || r.STATUS);
        DBMS_OUTPUT.PUT_LINE(
            '  Created      : ' || TO_CHAR(r.CREATED, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE(
            '  Last DDL time: ' || TO_CHAR(r.LAST_DDL_TIME, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('---------------------------------------------------------------------');
    END LOOP;

    IF v_total = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No matching objects found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('======================================================================');
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL: ' || v_total ||
        ' | VALID: ' || v_valid ||
        ' | INVALID: ' || v_invalid
    );
    DBMS_OUTPUT.PUT_LINE('======================================================================');
END;
/

-- 3b. All Procedures Report
  

DECLARE
    v_total       PLS_INTEGER := 0;
    v_valid       PLS_INTEGER := 0;
    v_invalid     PLS_INTEGER := 0;
    v_parameters  PLS_INTEGER := 0;
    v_lines       PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                      PROCEDURE REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR r IN (
        SELECT p.OBJECT_NAME AS PROCEDURE_NAME,
               o.STATUS,
               COUNT(a.ARGUMENT_NAME) AS PARAM_COUNT,
               (
                   SELECT COUNT(*)
                   FROM USER_SOURCE s
                   WHERE s.NAME = p.OBJECT_NAME
                     AND s.TYPE = 'PROCEDURE'
               ) AS LINES_OF_CODE
        FROM USER_PROCEDURES p
        JOIN USER_OBJECTS o
          ON p.OBJECT_NAME = o.OBJECT_NAME
         AND o.OBJECT_TYPE = 'PROCEDURE'
        LEFT JOIN USER_ARGUMENTS a
          ON p.OBJECT_NAME = a.OBJECT_NAME
        GROUP BY p.OBJECT_NAME, o.STATUS
        ORDER BY p.OBJECT_NAME
    ) LOOP
        v_total      := v_total + 1;
        v_parameters := v_parameters + r.PARAM_COUNT;
        v_lines      := v_lines + r.LINES_OF_CODE;

        IF r.STATUS = 'VALID' THEN
            v_valid := v_valid + 1;
        ELSE
            v_invalid := v_invalid + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Procedure      : ' || r.PROCEDURE_NAME);
        DBMS_OUTPUT.PUT_LINE('Status         : ' || r.STATUS);
        DBMS_OUTPUT.PUT_LINE('Parameters     : ' || r.PARAM_COUNT);
        DBMS_OUTPUT.PUT_LINE('Lines of code  : ' || r.LINES_OF_CODE);
    END LOOP;

    IF v_total = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No user-defined procedures found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '============================================================');
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL PROCEDURES: ' || v_total ||
        ' | VALID: ' || v_valid ||
        ' | INVALID: ' || v_invalid
    );
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL PARAMETERS: ' || v_parameters ||
        ' | TOTAL SOURCE LINES: ' || v_lines
    );
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 3c. All Functions Report
 

DECLARE
    v_total   PLS_INTEGER := 0;
    v_valid   PLS_INTEGER := 0;
    v_invalid PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                       FUNCTION REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR r IN (
        SELECT f.OBJECT_NAME AS FUNCTION_NAME,
               o.STATUS,
               a.DATA_TYPE AS RETURN_DATA_TYPE,
               (
                   SELECT COUNT(*)
                   FROM USER_SOURCE s
                   WHERE s.NAME = f.OBJECT_NAME
                     AND s.TYPE = 'FUNCTION'
               ) AS LINES_OF_CODE
        FROM USER_PROCEDURES f
        JOIN USER_OBJECTS o
          ON f.OBJECT_NAME = o.OBJECT_NAME
         AND o.OBJECT_TYPE = 'FUNCTION'
        LEFT JOIN USER_ARGUMENTS a
          ON f.OBJECT_NAME = a.OBJECT_NAME
         AND a.POSITION = 0
        ORDER BY f.OBJECT_NAME
    ) LOOP
        v_total := v_total + 1;

        IF r.STATUS = 'VALID' THEN
            v_valid := v_valid + 1;
        ELSE
            v_invalid := v_invalid + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Function      : ' || r.FUNCTION_NAME);
        DBMS_OUTPUT.PUT_LINE('Status        : ' || r.STATUS);
        DBMS_OUTPUT.PUT_LINE(
            'Return type   : ' || NVL(r.RETURN_DATA_TYPE, '(not available)')
        );
        DBMS_OUTPUT.PUT_LINE('Lines of code : ' || r.LINES_OF_CODE);
    END LOOP;

    IF v_total = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No user-defined functions found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '============================================================');
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL: ' || v_total ||
        ' | VALID: ' || v_valid ||
        ' | INVALID: ' || v_invalid
    );
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 3d. All Triggers Report
  

DECLARE
    v_count       PLS_INTEGER := 0;
    v_enabled     PLS_INTEGER := 0;
    v_disabled    PLS_INTEGER := 0;
    v_current_tbl VARCHAR2(128);
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                      TRIGGER REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR t IN (
        SELECT TRIGGER_NAME,
               TABLE_NAME,
               TRIGGER_TYPE,
               TRIGGERING_EVENT,
               STATUS
        FROM USER_TRIGGERS
        ORDER BY TABLE_NAME, TRIGGER_NAME
    ) LOOP
        v_count := v_count + 1;

        IF t.STATUS = 'ENABLED' THEN
            v_enabled := v_enabled + 1;
        ELSIF t.STATUS = 'DISABLED' THEN
            v_disabled := v_disabled + 1;
        END IF;

        IF v_current_tbl IS NULL OR v_current_tbl <> t.TABLE_NAME THEN
            IF v_current_tbl IS NOT NULL THEN
                DBMS_OUTPUT.PUT_LINE('');
            END IF;

            v_current_tbl := t.TABLE_NAME;
            DBMS_OUTPUT.PUT_LINE('TABLE: ' || t.TABLE_NAME);
            DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            '  ' || LPAD(TO_CHAR(v_count), 2, '0') || '. ' ||
            t.TRIGGER_NAME
        );
        DBMS_OUTPUT.PUT_LINE('      Type       : ' || t.TRIGGER_TYPE);
        DBMS_OUTPUT.PUT_LINE('      Event      : ' || t.TRIGGERING_EVENT);
        DBMS_OUTPUT.PUT_LINE('      Status     : ' || t.STATUS);
    END LOOP;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No triggers found in this schema.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '============================================================');
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL: ' || v_count ||
        ' | ENABLED: ' || v_enabled ||
        ' | DISABLED: ' || v_disabled
    );
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/


-- =============================================================================
-- STEP 4: USER ACCOUNTS SUMMARY
-- =============================================================================

-- 4a. Check Database tppe of User Accounts (REGISTRAR, LECTURER, STUDENT)
 
 

DECLARE
    v_count PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('     REGISTRAR, LECTURER AND STUDENT DATABASE USERS');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR u IN (
        SELECT USERNAME,
               USER_ID,
               CREATED
        FROM ALL_USERS
        WHERE UPPER(USERNAME) IN ('REGISTRAR', 'LECTURER', 'STUDENT')
        ORDER BY USERNAME
    ) LOOP
        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || 'User ' || v_count);
        DBMS_OUTPUT.PUT_LINE('  Username : ' || u.USERNAME);
        DBMS_OUTPUT.PUT_LINE('  User ID  : ' || u.USER_ID);
        DBMS_OUTPUT.PUT_LINE(
            '  Created  : ' || TO_CHAR(u.CREATED, 'YYYY-MM-DD HH24:MI:SS')
        );
    END LOOP;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No matching database users found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '============================================================');
    DBMS_OUTPUT.PUT_LINE('Total matching users: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 4b. Check Active APP_USER Accounts Only (IS_ACTIVE = 1)
 

DECLARE
    v_count PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                 ACTIVE APPLICATION USERS');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR u IN (
        SELECT USER_ID,
               USERNAME,
               ROLE,
               STUDENT_ID,
               LECTURER_ID,
               IS_ACTIVE
        FROM APP_USER
        WHERE IS_ACTIVE = 1
        ORDER BY USER_ID
    ) LOOP
        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            LPAD(TO_CHAR(v_count), 3, '0') || '. ' ||
            'User ID: ' || u.USER_ID ||
            ' | Username: ' || u.USERNAME ||
            ' | Role: ' || u.ROLE ||
            ' | Student ID: ' ||
                NVL(TO_CHAR(u.STUDENT_ID), '-') ||
            ' | Lecturer ID: ' ||
                NVL(TO_CHAR(u.LECTURER_ID), '-') ||
            ' | Active: ' || u.IS_ACTIVE
        );
    END LOOP;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No active application users found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('Total active users: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 4c. Summary Count Across Core Entity Tables
SELECT 'APP_USER (All System Logins)' AS ACCOUNT_GROUP, COUNT(*) AS TOTAL_ACCOUNTS FROM APP_USER
UNION ALL
SELECT 'APP_USER (Active Only: IS_ACTIVE = 1)', COUNT(*) FROM APP_USER WHERE IS_ACTIVE = 1
UNION ALL
SELECT 'STUDENT Records', COUNT(*) FROM STUDENT
UNION ALL
SELECT 'LECTURER Records', COUNT(*) FROM LECTURER;


-- =============================================================================
-- STEP 5: TRIGGER EVALUATION & AUDIT DETAILS
-- =============================================================================

-- 5a. List All Triggers
 DECLARE
    v_total     PLS_INTEGER := 0;
    v_enabled   PLS_INTEGER := 0;
    v_disabled  PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                  DATABASE TRIGGER REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR t IN (
        SELECT TRIGGER_NAME,
               TABLE_NAME,
               TRIGGER_TYPE,
               TRIGGERING_EVENT,
               STATUS
        FROM USER_TRIGGERS
        ORDER BY TRIGGER_NAME
    ) LOOP
        v_total := v_total + 1;

        IF t.STATUS = 'ENABLED' THEN
            v_enabled := v_enabled + 1;
        ELSIF t.STATUS = 'DISABLED' THEN
            v_disabled := v_disabled + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Trigger: '  || t.TRIGGER_NAME);
        DBMS_OUTPUT.PUT_LINE('Table: '    || t.TABLE_NAME);
        DBMS_OUTPUT.PUT_LINE('Type: '     || t.TRIGGER_TYPE);
        DBMS_OUTPUT.PUT_LINE('Event: '    || t.TRIGGERING_EVENT);
        DBMS_OUTPUT.PUT_LINE('Status: '   || t.STATUS);
    END LOOP;

    IF v_total = 0 THEN
        DBMS_OUTPUT.PUT_LINE(CHR(10) || '[No triggers found in this schema.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '============================================================');
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL: ' || v_total ||
        ' | ENABLED: ' || v_enabled ||
        ' | DISABLED: ' || v_disabled
    );
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 5b. View Trigger Body / Logic
 

DECLARE
    v_trigger_count PLS_INTEGER := 0;
    v_source_count  PLS_INTEGER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                 TRIGGER DEFINITIONS REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR t IN (
        SELECT TRIGGER_NAME,
               TABLE_NAME,
               TRIGGERING_EVENT,
               STATUS
        FROM USER_TRIGGERS
        ORDER BY TRIGGER_NAME
    ) LOOP
        v_trigger_count := v_trigger_count + 1;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Trigger : ' || t.TRIGGER_NAME);
        DBMS_OUTPUT.PUT_LINE('Table   : ' || t.TABLE_NAME);
        DBMS_OUTPUT.PUT_LINE('Event   : ' || t.TRIGGERING_EVENT);
        DBMS_OUTPUT.PUT_LINE('Status  : ' || t.STATUS);
        DBMS_OUTPUT.PUT_LINE('Source:');

        v_source_count := 0;

        FOR s IN (
            SELECT LINE, TEXT
            FROM USER_SOURCE
            WHERE NAME = t.TRIGGER_NAME
              AND TYPE = 'TRIGGER'
            ORDER BY LINE
        ) LOOP
            v_source_count := v_source_count + 1;
            DBMS_OUTPUT.PUT_LINE(
                LPAD(TO_CHAR(s.LINE), 4, ' ') || ' | ' ||
                RTRIM(s.TEXT, CHR(10))
            );
        END LOOP;

        IF v_source_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('  [Source unavailable in USER_SOURCE]');
        END IF;
    END LOOP;

    IF v_trigger_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No triggers found in this schema.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '============================================================');
    DBMS_OUTPUT.PUT_LINE('Total triggers: ' || v_trigger_count);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 5c. Enabled vs. Disabled Triggers
SELECT STATUS, COUNT(*) AS TRIGGER_COUNT
FROM USER_TRIGGERS
GROUP BY STATUS;


-- =============================================================================
-- STEP 6: DATABASE HISTORY & DDL AUDIT (WHO, WHAT, WHEN)
-- =============================================================================

-- 6a. Current Schema Owner & Creation Date
  

DECLARE
    v_count PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                  CURRENT SCHEMA REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR u IN (
        SELECT USERNAME AS SCHEMA_OWNER,
               USER_ID,
               CREATED AS SCHEMA_CREATED_DATE
        FROM USER_USERS
    ) LOOP
        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE('Schema owner : ' || u.SCHEMA_OWNER);
        DBMS_OUTPUT.PUT_LINE('User ID      : ' || u.USER_ID);
        DBMS_OUTPUT.PUT_LINE(
            'Created      : ' ||
            TO_CHAR(u.SCHEMA_CREATED_DATE, 'YYYY-MM-DD HH24:MI:SS')
        );
    END LOOP;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No current schema information found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('Total schemas: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 6b. Procedures Created & Compiled Dates
  

DECLARE
    v_count PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                 PROCEDURE CREATION REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR p IN (
        SELECT OBJECT_NAME AS PROCEDURE_NAME,
               CREATED,
               LAST_DDL_TIME,
               STATUS
        FROM USER_OBJECTS
        WHERE OBJECT_TYPE = 'PROCEDURE'
        ORDER BY LAST_DDL_TIME DESC
    ) LOOP
        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            LPAD(TO_CHAR(v_count), 3, '0') || '. ' ||
            p.PROCEDURE_NAME
        );
        DBMS_OUTPUT.PUT_LINE(
            '    Status        : ' || p.STATUS
        );
        DBMS_OUTPUT.PUT_LINE(
            '    Created       : ' ||
            TO_CHAR(p.CREATED, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE(
            '    Last DDL time : ' ||
            TO_CHAR(p.LAST_DDL_TIME, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    END LOOP;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No procedures found in this schema.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('Total procedures: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 6c. Functions Created & Compiled Dates
 

DECLARE
    v_count PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                   FUNCTION CREATION REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR f IN (
        SELECT OBJECT_NAME AS FUNCTION_NAME,
               CREATED,
               LAST_DDL_TIME,
               STATUS
        FROM USER_OBJECTS
        WHERE OBJECT_TYPE = 'FUNCTION'
        ORDER BY LAST_DDL_TIME DESC
    ) LOOP
        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            LPAD(TO_CHAR(v_count), 3, '0') || '. ' ||
            f.FUNCTION_NAME
        );
        DBMS_OUTPUT.PUT_LINE(
            '    Status        : ' || f.STATUS
        );
        DBMS_OUTPUT.PUT_LINE(
            '    Created       : ' ||
            TO_CHAR(f.CREATED, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE(
            '    Last DDL time : ' ||
            TO_CHAR(f.LAST_DDL_TIME, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    END LOOP;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No functions found in this schema.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('Total functions: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 6d. Triggers Created & Compiled Dates
 

DECLARE
    v_count PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('                   TRIGGER CREATION REPORT');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR t IN (
        SELECT OBJECT_NAME AS TRIGGER_NAME,
               CREATED,
               LAST_DDL_TIME,
               STATUS
        FROM USER_OBJECTS
        WHERE OBJECT_TYPE = 'TRIGGER'
        ORDER BY LAST_DDL_TIME DESC
    ) LOOP
        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            LPAD(TO_CHAR(v_count), 3, '0') || '. ' ||
            t.TRIGGER_NAME
        );
        DBMS_OUTPUT.PUT_LINE('    Status        : ' || t.STATUS);
        DBMS_OUTPUT.PUT_LINE(
            '    Created       : ' ||
            TO_CHAR(t.CREATED, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE(
            '    Last DDL time : ' ||
            TO_CHAR(t.LAST_DDL_TIME, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    END LOOP;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No triggers found in this schema.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('Total triggers: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/

-- 6e. Most Recently Modified Objects in Schema
 

DECLARE
    v_count PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('           OBJECTS WITH THE MOST RECENT DDL TIME');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    FOR r IN (
        SELECT OBJECT_NAME,
               OBJECT_TYPE,
               CREATED,
               LAST_DDL_TIME,
               STATUS
        FROM USER_OBJECTS
        WHERE LAST_DDL_TIME = (
            SELECT MAX(LAST_DDL_TIME)
            FROM USER_OBJECTS
        )
        ORDER BY OBJECT_TYPE, OBJECT_NAME
    ) LOOP
        v_count := v_count + 1;

        DBMS_OUTPUT.PUT_LINE(
            LPAD(TO_CHAR(v_count), 3, '0') || '. ' ||
            r.OBJECT_NAME
        );
        DBMS_OUTPUT.PUT_LINE('    Object type : ' || r.OBJECT_TYPE);
        DBMS_OUTPUT.PUT_LINE('    Status      : ' || r.STATUS);
        DBMS_OUTPUT.PUT_LINE(
            '    Created     : ' ||
            TO_CHAR(r.CREATED, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE(
            '    Last DDL    : ' ||
            TO_CHAR(r.LAST_DDL_TIME, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
    END LOOP;

    IF v_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No objects found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('Total matching objects: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('============================================================');
END;
/


-- =============================================================================
-- STEP 7: BUSINESS RULES CONTROL (ACTIVE / INACTIVE / STOP)
-- =============================================================================

-- 7a. All Business Rule Objects
 
  

DECLARE
    v_total    PLS_INTEGER := 0;
    v_valid    PLS_INTEGER := 0;
    v_invalid  PLS_INTEGER := 0;
    v_previous VARCHAR2(20);
BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE('             PROCEDURES, FUNCTIONS AND TRIGGERS');
    DBMS_OUTPUT.PUT_LINE('==============================================================');

    FOR r IN (
        SELECT OBJECT_NAME AS RULE_NAME,
               OBJECT_TYPE,
               STATUS
        FROM USER_OBJECTS
        WHERE OBJECT_TYPE IN ('PROCEDURE', 'FUNCTION', 'TRIGGER')
        ORDER BY OBJECT_TYPE, OBJECT_NAME
    ) LOOP
        IF v_previous IS NULL OR v_previous <> r.OBJECT_TYPE THEN
            IF v_previous IS NOT NULL THEN
                DBMS_OUTPUT.PUT_LINE('');
            END IF;

            DBMS_OUTPUT.PUT_LINE('--- ' || r.OBJECT_TYPE || ' ---');
            v_previous := r.OBJECT_TYPE;
        END IF;

        v_total := v_total + 1;

        IF r.STATUS = 'VALID' THEN
            v_valid := v_valid + 1;
        ELSE
            v_invalid := v_invalid + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            LPAD(TO_CHAR(v_total), 3, '0') || '. ' ||
            RPAD(r.RULE_NAME, 35, ' ') ||
            ' | ' || r.STATUS
        );
    END LOOP;

    IF v_total = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No matching objects found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL: ' || v_total ||
        ' | VALID: ' || v_valid ||
        ' | INVALID: ' || v_invalid
    );
    DBMS_OUTPUT.PUT_LINE('==============================================================');
END;
/

-- 7b. Active (VALID / ENABLED) Business Rules
 
 

DECLARE
    v_total PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE('              VALID AND ENABLED RULE OBJECTS');
    DBMS_OUTPUT.PUT_LINE('==============================================================');

    FOR r IN (
        SELECT o.OBJECT_NAME AS RULE_NAME,
               o.OBJECT_TYPE,
               o.STATUS AS OBJECT_STATUS,
               NVL(t.STATUS, 'ENABLED') AS TRIGGER_STATUS
        FROM USER_OBJECTS o
        LEFT JOIN USER_TRIGGERS t
          ON o.OBJECT_NAME = t.TRIGGER_NAME
         AND o.OBJECT_TYPE = 'TRIGGER'
        WHERE o.OBJECT_TYPE IN ('PROCEDURE', 'FUNCTION', 'TRIGGER')
          AND o.STATUS = 'VALID'
          AND NVL(t.STATUS, 'ENABLED') = 'ENABLED'
        ORDER BY o.OBJECT_TYPE, o.OBJECT_NAME
    ) LOOP
        v_total := v_total + 1;

        DBMS_OUTPUT.PUT_LINE(
            LPAD(TO_CHAR(v_total), 3, '0') || '. ' ||
            RPAD(r.RULE_NAME, 32, ' ') ||
            ' | Type: ' || RPAD(r.OBJECT_TYPE, 10, ' ') ||
            ' | Object: ' || r.OBJECT_STATUS ||
            ' | Trigger: ' || r.TRIGGER_STATUS
        );
    END LOOP;

    IF v_total = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No valid and enabled rule objects found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE('Total valid and enabled objects: ' || v_total);
    DBMS_OUTPUT.PUT_LINE('==============================================================');
END;
/

-- 7c. Inactive (INVALID / DISABLED) Business Rules
 

DECLARE
    v_total       PLS_INTEGER := 0;
    v_invalid     PLS_INTEGER := 0;
    v_disabled    PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE('       INVALID OBJECTS AND DISABLED TRIGGERS');
    DBMS_OUTPUT.PUT_LINE('==============================================================');

    FOR r IN (
        SELECT o.OBJECT_NAME AS RULE_NAME,
               o.OBJECT_TYPE,
               o.STATUS AS OBJECT_STATUS,
               NVL(t.STATUS, 'N/A') AS TRIGGER_STATUS
        FROM USER_OBJECTS o
        LEFT JOIN USER_TRIGGERS t
          ON o.OBJECT_NAME = t.TRIGGER_NAME
         AND o.OBJECT_TYPE = 'TRIGGER'
        WHERE o.OBJECT_TYPE IN ('PROCEDURE', 'FUNCTION', 'TRIGGER')
          AND (o.STATUS = 'INVALID' OR t.STATUS = 'DISABLED')
        ORDER BY o.OBJECT_TYPE, o.OBJECT_NAME
    ) LOOP
        v_total := v_total + 1;

        IF r.OBJECT_STATUS = 'INVALID' THEN
            v_invalid := v_invalid + 1;
        END IF;

        IF r.TRIGGER_STATUS = 'DISABLED' THEN
            v_disabled := v_disabled + 1;
        END IF;

        DBMS_OUTPUT.PUT_LINE(CHR(10) || '--------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Name           : ' || r.RULE_NAME);
        DBMS_OUTPUT.PUT_LINE('Type           : ' || r.OBJECT_TYPE);
        DBMS_OUTPUT.PUT_LINE('Object status  : ' || r.OBJECT_STATUS);
        DBMS_OUTPUT.PUT_LINE('Trigger status : ' || r.TRIGGER_STATUS);
    END LOOP;

    IF v_total = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No invalid objects or disabled triggers found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '==============================================================');
    DBMS_OUTPUT.PUT_LINE(
        'Total listed: ' || v_total ||
        ' | Invalid: ' || v_invalid ||
        ' | Disabled triggers: ' || v_disabled
    );
    DBMS_OUTPUT.PUT_LINE('==============================================================');
END;
/

-- 7d. Reference Commands to STOP (Disable) or RE-ENABLE a Business Rule
-- ALTER TRIGGER <TRIGGER_NAME> DISABLE;
-- ALTER TRIGGER <TRIGGER_NAME> ENABLE;
-- REVOKE EXECUTE ON <PROCEDURE_OR_FUNCTION_NAME> FROM PUBLIC;

-- 1. Enrollment at-risk guard
-- ALTER TRIGGER TRG_AT_RISK_GUARD DISABLE;
-- ALTER TRIGGER TRG_AT_RISK_GUARD ENABLE;

-- 2. Enrollment capacity rule
-- ALTER TRIGGER TRG_ENROLLMENT_CAPACITY DISABLE;
-- ALTER TRIGGER TRG_ENROLLMENT_CAPACITY ENABLE;

-- 3. Enrollment rules
-- ALTER TRIGGER TRG_ENROLLMENT_RULES DISABLE;
-- ALTER TRIGGER TRG_ENROLLMENT_RULES ENABLE;

-- 4. Grade lock rule
-- ALTER TRIGGER TRG_GRADE_LOCK DISABLE;
-- ALTER TRIGGER TRG_GRADE_LOCK ENABLE;

-- 5. Grade total rule
-- ALTER TRIGGER TRG_GRADE_TOTAL DISABLE;
-- ALTER TRIGGER TRG_GRADE_TOTAL ENABLE;

-- 6. Recommendation guard
-- ALTER TRIGGER TRG_RECOMMENDATION_GUARD DISABLE;
-- ALTER TRIGGER TRG_RECOMMENDATION_GUARD ENABLE;


-- Procedures
-- REVOKE EXECUTE ON SP_END_SEMESTER       FROM PUBLIC;
-- REVOKE EXECUTE ON SP_ENROLL_STUDENT     FROM PUBLIC;
-- REVOKE EXECUTE ON SP_FLAG_AT_RISK       FROM PUBLIC;
-- REVOKE EXECUTE ON SP_RELEASE_LATE_MARKS FROM PUBLIC;
-- REVOKE EXECUTE ON SP_START_SEMESTER     FROM PUBLIC;
-- REVOKE EXECUTE ON SP_SUBMIT_MARKS       FROM PUBLIC;
-- REVOKE EXECUTE ON SP_UNLOCK_MARKS       FROM PUBLIC;

-- Functions
-- REVOKE EXECUTE ON FN_ALLOWED_COURSES    FROM PUBLIC;
-- REVOKE EXECUTE ON FN_COURSE_LOAD        FROM PUBLIC;
-- REVOKE EXECUTE ON FN_MUST_REPEAT        FROM PUBLIC;
-- REVOKE EXECUTE ON FN_PASS_RATE          FROM PUBLIC;
-- REVOKE EXECUTE ON FN_PERFORMANCE        FROM PUBLIC;
-- REVOKE EXECUTE ON FN_PREDICT_SCORE      FROM PUBLIC;



-- =============================================================================
-- STEP 8: SAFE FUNCTION, PROCEDURE & TRIGGER VERIFICATION
-- =============================================================================
-- Every test block catches exceptions and rolls back any test DML so no
-- unhandled errors abort the evaluation script and live data stays clean.

-- 8a. Inspect Exact Parameters for All Procedures & Functions
 
  

DECLARE
    v_current_object VARCHAR2(128);
    v_object_count   PLS_INTEGER := 0;
    v_argument_count PLS_INTEGER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE('              PROCEDURE AND FUNCTION SIGNATURES');
    DBMS_OUTPUT.PUT_LINE('==============================================================');

    FOR r IN (
        SELECT OBJECT_NAME,
               NVL(PACKAGE_NAME, 'STANDALONE') AS PACKAGE_NAME,
               OVERLOAD,
               SUBPROGRAM_ID,
               ARGUMENT_NAME,
               POSITION,
               IN_OUT,
               DATA_TYPE
        FROM USER_ARGUMENTS
        WHERE OBJECT_NAME IN (
            'FN_ALLOWED_COURSES', 'FN_COURSE_LOAD', 'FN_MUST_REPEAT',
            'FN_PASS_RATE', 'FN_PERFORMANCE', 'FN_PREDICT_SCORE',
            'SP_END_SEMESTER', 'SP_ENROLL_STUDENT', 'SP_FLAG_AT_RISK',
            'SP_RELEASE_LATE_MARKS', 'SP_START_SEMESTER', 'SP_SUBMIT_MARKS',
            'SP_UNLOCK_MARKS'
        )
        ORDER BY OBJECT_NAME, PACKAGE_NAME, SUBPROGRAM_ID, POSITION
    ) LOOP
        IF v_current_object IS NULL
           OR v_current_object <> r.OBJECT_NAME
        THEN
            IF v_current_object IS NOT NULL THEN
                DBMS_OUTPUT.PUT_LINE('');
            END IF;

            v_current_object := r.OBJECT_NAME;
            v_object_count := v_object_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                '--------------------------------------------------------------'
            );
            DBMS_OUTPUT.PUT_LINE(
                'OBJECT: ' || r.OBJECT_NAME ||
                '  |  Scope: ' || r.PACKAGE_NAME
            );
        END IF;

        v_argument_count := v_argument_count + 1;

        IF r.POSITION = 0 THEN
            DBMS_OUTPUT.PUT_LINE(
                '  RETURN    | ' ||
                NVL(r.DATA_TYPE, '(unknown type)')
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                '  POSITION ' || LPAD(TO_CHAR(r.POSITION), 2, ' ') ||
                ' | ' || NVL(r.IN_OUT, 'IN') ||
                ' | ' || NVL(r.ARGUMENT_NAME, '(unnamed)') ||
                ' | ' || NVL(r.DATA_TYPE, '(unknown type)')
            );
        END IF;
    END LOOP;

    IF v_object_count = 0 THEN
        DBMS_OUTPUT.PUT_LINE('[No matching procedures or functions found.]');
    END IF;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE(
        'Objects: ' || v_object_count ||
        ' | Arguments/return entries: ' || v_argument_count
    );
    DBMS_OUTPUT.PUT_LINE('==============================================================');
END;
/

-- 8b. Test All 6 Functions (Displays return value or caught error message)
  

  

DECLARE
    v_student_id     NUMBER;
    v_semester       VARCHAR2(100);

    v_allowed        NUMBER;
    v_course_load    NUMBER;
    v_must_repeat    NUMBER;
    v_pass_rate      NUMBER;
    v_performance    VARCHAR2(200);
    v_predicted      NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE('                 TEST MAIN 6 FUNCTIONS');
    DBMS_OUTPUT.PUT_LINE('==============================================================');
    DBMS_OUTPUT.PUT_LINE('Function checks: 7  |  Distinct functions: 6');
    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------');

    SELECT MIN(STUDENT_ID)
    INTO v_student_id
    FROM STUDENT;

    IF v_student_id IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('[SKIPPED] Student-based function tests: STUDENT table has no rows.');
    ELSE
        v_semester := '2026S1';

        BEGIN
            v_allowed := FN_ALLOWED_COURSES(v_student_id, v_semester);
            DBMS_OUTPUT.PUT_LINE(
                '[OK] FN_ALLOWED_COURSES(' ||
                v_student_id || ', ' || v_semester || ') = ' ||
                NVL(TO_CHAR(v_allowed), '<NULL>')
            );
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE(
                    '[ERROR] FN_ALLOWED_COURSES: ' || SQLERRM
                );
        END;

        BEGIN
            v_course_load := FN_COURSE_LOAD(v_student_id);
            DBMS_OUTPUT.PUT_LINE(
                '[OK] FN_COURSE_LOAD(' || v_student_id || ') = ' ||
                NVL(TO_CHAR(v_course_load), '<NULL>')
            );
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE(
                    '[ERROR] FN_COURSE_LOAD: ' || SQLERRM
                );
        END;

        BEGIN
            v_must_repeat := FN_MUST_REPEAT(v_student_id);
            DBMS_OUTPUT.PUT_LINE(
                '[OK] FN_MUST_REPEAT(' || v_student_id || ') = ' ||
                NVL(TO_CHAR(v_must_repeat), '<NULL>')
            );
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE(
                    '[ERROR] FN_MUST_REPEAT: ' || SQLERRM
                );
        END;
    END IF;

    BEGIN
        v_semester := '2025S2';
        v_pass_rate := FN_PASS_RATE(v_semester);
        DBMS_OUTPUT.PUT_LINE(
            '[OK] FN_PASS_RATE(' || v_semester || ') = ' ||
            NVL(TO_CHAR(v_pass_rate), '<NULL>')
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                '[ERROR] FN_PASS_RATE(' || v_semester || '): ' || SQLERRM
            );
    END;

    BEGIN
        v_semester := '2026S1';
        v_pass_rate := FN_PASS_RATE(v_semester);
        DBMS_OUTPUT.PUT_LINE(
            '[OK] FN_PASS_RATE(' || v_semester || ') = ' ||
            NVL(TO_CHAR(v_pass_rate), '<NULL>')
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                '[ERROR] FN_PASS_RATE(' || v_semester || '): ' || SQLERRM
            );
    END;

    BEGIN
        v_performance := FN_PERFORMANCE(75, 85);
        DBMS_OUTPUT.PUT_LINE(
            '[OK] FN_PERFORMANCE(75, 85) = ' ||
            NVL(v_performance, '<NULL>')
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                '[ERROR] FN_PERFORMANCE: ' || SQLERRM
            );
    END;

    BEGIN
        v_predicted := FN_PREDICT_SCORE(7, 8, 3, 2);
        DBMS_OUTPUT.PUT_LINE(
            '[OK] FN_PREDICT_SCORE(7, 8, 3, 2) = ' ||
            NVL(TO_CHAR(v_predicted), '<NULL>')
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(
                '[ERROR] FN_PREDICT_SCORE: ' || SQLERRM
            );
    END;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('[DONE] TEST MAIN 6 FUNCTIONS completed.');
    DBMS_OUTPUT.PUT_LINE('==============================================================');
END;
/

-- 8c. Test Trigger & Procedure Rule Enforcement (To break the business rules for purpose)
 
 
  
SET VERIFY OFF
SET FEEDBACK OFF
SET DEFINE OFF

DECLARE
    v_student_id  STUDENT.STUDENT_ID%TYPE;
    v_rowid       ROWID;
    v_rows        PLS_INTEGER;
    v_passed      PLS_INTEGER := 0;
    v_failed      PLS_INTEGER := 0;
    v_skipped     PLS_INTEGER := 0;

    v_null_number   NUMBER       := NULL;
    v_null_varchar  VARCHAR2(100) := NULL;
    v_semester      VARCHAR2(100) := '2026S1';
    v_test_user     VARCHAR2(100) := 'STEP8_TEST';
    v_test_reason   VARCHAR2(200) := 'Step 8 verification test';

    PROCEDURE print_header IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(CHR(10) ||
            '==============================================================');
        DBMS_OUTPUT.PUT_LINE(
            '       INTENTIONAL BUSINESS RULE VIOLATION TEST REPORT');
        DBMS_OUTPUT.PUT_LINE(
            '==============================================================');
        DBMS_OUTPUT.PUT_LINE(
            'Purpose : Verify that invalid data and operations are rejected');
        DBMS_OUTPUT.PUT_LINE(
            'WARNING : The following tests intentionally break business rules');
        DBMS_OUTPUT.PUT_LINE(
            '--------------------------------------------------------------');
    END;

    PROCEDURE print_result(
        p_test_name IN VARCHAR2,
        p_result    IN VARCHAR2,
        p_message   IN VARCHAR2
    ) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            RPAD(p_test_name, 28, '.') ||
            ' [' || RPAD(p_result, 8, ' ') || ']'
        );

        IF p_message IS NOT NULL THEN
            DBMS_OUTPUT.PUT_LINE('  Result: ' || p_message);
        END IF;
    END;
BEGIN
    print_header;

    ---------------------------------------------------------------------
    -- Test 1: Incomplete ENROLLMENT insert
    ---------------------------------------------------------------------
    BEGIN
        SELECT MIN(STUDENT_ID)
        INTO v_student_id
        FROM STUDENT;

        IF v_student_id IS NULL THEN
            v_skipped := v_skipped + 1;
            print_result(
                'Test 1 - Incomplete enrollment',
                'SKIPPED',
                'STUDENT has no rows.'
            );
        ELSE
            SAVEPOINT s8_test_1;

            BEGIN
                INSERT INTO ENROLLMENT (STUDENT_ID)
                VALUES (v_student_id);

                v_failed := v_failed + 1;
                print_result(
                    'Test 1 - Incomplete enrollment',
                    'FAILED',
                    'Insert unexpectedly succeeded.'
                );

                ROLLBACK TO s8_test_1;
            EXCEPTION
                WHEN OTHERS THEN
                    v_passed := v_passed + 1;
                    print_result(
                        'Test 1 - Incomplete enrollment',
                        'PASS',
                        'Rejected: ' || SQLERRM
                    );

                    ROLLBACK TO s8_test_1;
            END;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            v_failed := v_failed + 1;
            print_result(
                'Test 1 - Incomplete enrollment',
                'FAILED',
                SQLERRM
            );
    END;

    ---------------------------------------------------------------------
    -- Test 2: Invalid GRADE_RECORD total score
    ---------------------------------------------------------------------
    BEGIN
        SELECT ROWID
        INTO v_rowid
        FROM GRADE_RECORD
        WHERE ROWNUM = 1;

        SAVEPOINT s8_test_2;

        BEGIN
            EXECUTE IMMEDIATE
                'UPDATE GRADE_RECORD
                 SET TOTAL_SCORE = 999999
                 WHERE ROWID = :row_id'
                USING v_rowid;

            v_rows := SQL%ROWCOUNT;
            v_failed := v_failed + 1;

            print_result(
                'Test 2 - Invalid total score',
                'FAILED',
                'Update unexpectedly affected ' || v_rows || ' row(s).'
            );

            ROLLBACK TO s8_test_2;
        EXCEPTION
            WHEN OTHERS THEN
                v_passed := v_passed + 1;
                print_result(
                    'Test 2 - Invalid total score',
                    'PASS',
                    'Rejected: ' || SQLERRM
                );

                ROLLBACK TO s8_test_2;
        END;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_skipped := v_skipped + 1;
            print_result(
                'Test 2 - Invalid total score',
                'SKIPPED',
                'GRADE_RECORD has no rows.'
            );
        WHEN OTHERS THEN
            v_failed := v_failed + 1;
            print_result(
                'Test 2 - Invalid total score',
                'FAILED',
                SQLERRM
            );
    END;

    ---------------------------------------------------------------------
    -- Test 3: Invalid SICK_REQUEST status
    ---------------------------------------------------------------------
    BEGIN
        SELECT ROWID
        INTO v_rowid
        FROM SICK_REQUEST
        WHERE ROWNUM = 1;

        SAVEPOINT s8_test_3;

        BEGIN
            EXECUTE IMMEDIATE
                'UPDATE SICK_REQUEST
                 SET STATUS = :new_status
                 WHERE ROWID = :row_id'
                USING 'INVALID_TEST_STATUS', v_rowid;

            v_rows := SQL%ROWCOUNT;
            v_failed := v_failed + 1;

            print_result(
                'Test 3 - Invalid sick status',
                'FAILED',
                'Update unexpectedly affected ' || v_rows || ' row(s).'
            );

            ROLLBACK TO s8_test_3;
        EXCEPTION
            WHEN OTHERS THEN
                v_passed := v_passed + 1;
                print_result(
                    'Test 3 - Invalid sick status',
                    'PASS',
                    'Rejected: ' || SQLERRM
                );

                ROLLBACK TO s8_test_3;
        END;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_skipped := v_skipped + 1;
            print_result(
                'Test 3 - Invalid sick status',
                'SKIPPED',
                'SICK_REQUEST has no rows.'
            );
        WHEN OTHERS THEN
            v_failed := v_failed + 1;
            print_result(
                'Test 3 - Invalid sick status',
                'FAILED',
                SQLERRM
            );
    END;

    ---------------------------------------------------------------------
    -- Test 4: SP_ENROLL_STUDENT with NULL arguments
    ---------------------------------------------------------------------
    SAVEPOINT s8_test_4;

    BEGIN
        EXECUTE IMMEDIATE
            'BEGIN
                 SP_ENROLL_STUDENT(
                     :student_id,
                     :course_id,
                     :semester
                 );
             END;'
            USING v_null_number, v_null_number, v_null_varchar;

        v_failed := v_failed + 1;
        print_result(
            'Test 4 - Enroll procedure',
            'FAILED',
            'Procedure unexpectedly returned with NULL arguments.'
        );

        ROLLBACK TO s8_test_4;
    EXCEPTION
        WHEN OTHERS THEN
            v_passed := v_passed + 1;
            print_result(
                'Test 4 - Enroll procedure',
                'PASS',
                'Rejected: ' || SQLERRM
            );

            ROLLBACK TO s8_test_4;
    END;

    ---------------------------------------------------------------------
    -- Test 5: SP_SUBMIT_MARKS with NULL course
    ---------------------------------------------------------------------
    SAVEPOINT s8_test_5;

    BEGIN
        EXECUTE IMMEDIATE
            'BEGIN
                 SP_SUBMIT_MARKS(:course_id, :semester);
             END;'
            USING v_null_number, v_semester;

        v_failed := v_failed + 1;
        print_result(
            'Test 5 - Submit marks procedure',
            'FAILED',
            'Procedure unexpectedly returned with a NULL course.'
        );

        ROLLBACK TO s8_test_5;
    EXCEPTION
        WHEN OTHERS THEN
            v_passed := v_passed + 1;
            print_result(
                'Test 5 - Submit marks procedure',
                'PASS',
                'Rejected: ' || SQLERRM
            );

            ROLLBACK TO s8_test_5;
    END;

    ---------------------------------------------------------------------
    -- Test 6: SP_UNLOCK_MARKS with NULL course
    ---------------------------------------------------------------------
    SAVEPOINT s8_test_6;

    BEGIN
        EXECUTE IMMEDIATE
            'BEGIN
                 SP_UNLOCK_MARKS(
                     :course_id,
                     :semester,
                     :user_name,
                     :reason
                 );
             END;'
            USING v_null_number, v_semester, v_test_user, v_test_reason;

        v_failed := v_failed + 1;
        print_result(
            'Test 6 - Unlock marks procedure',
            'FAILED',
            'Procedure unexpectedly returned with a NULL course.'
        );

        ROLLBACK TO s8_test_6;
    EXCEPTION
        WHEN OTHERS THEN
            v_passed := v_passed + 1;
            print_result(
                'Test 6 - Unlock marks procedure',
                'PASS',
                'Rejected: ' || SQLERRM
            );

            ROLLBACK TO s8_test_6;
    END;

    ---------------------------------------------------------------------
    -- Final summary
    ---------------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE(CHR(10) ||
        '==============================================================');
    DBMS_OUTPUT.PUT_LINE(
        'TOTAL: 6  | PASS: ' || v_passed ||
        ' | FAILED: ' || v_failed ||
        ' | SKIPPED: ' || v_skipped
    );
    DBMS_OUTPUT.PUT_LINE(
        '==============================================================');
END;
/

SET FEEDBACK ON
SET VERIFY ON




-- END OF SAPEMS.SQL FILE