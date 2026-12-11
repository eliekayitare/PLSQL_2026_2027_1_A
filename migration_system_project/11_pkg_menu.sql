-- 11: PKG_MENU  : OPTION B
-- One procedure for each user action. Run it in SQL Developer. It prints clear results with DBMS_OUTPUT
--
-- HOW EVERY ACTION WORKS (same pattern each time):
--   1. print a title
--   2. call the real package (pkg_reports, pkg_analysis, ...) or do the change
--   3. if something goes wrong, print_error shows a short clear message instead of a long Oracle error

-- =====================================================================
-- SPECIFICATION: the list of user actions
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_menu AS

    PROCEDURE help;                                                    -- list of all actions
    PROCEDURE who_am_i;                                                -- my user name and role

    -- View actions (all roles)
    PROCEDURE top_destinations (p_year IN NUMBER DEFAULT 2024, p_top IN NUMBER DEFAULT 10);
    PROCEDURE top_origins      (p_year IN NUMBER DEFAULT 2024, p_top IN NUMBER DEFAULT 10);
    PROCEDURE country_trend    (p_country IN VARCHAR2);
    PROCEDURE sex_report       (p_country IN VARCHAR2, p_year IN NUMBER DEFAULT 2024);
    PROCEDURE rejected_summary;
    PROCEDURE findings;
    PROCEDURE alerts           (p_status IN VARCHAR2 DEFAULT 'NEW');

    -- Change actions (the security check decides who may do them)
    PROCEDURE add_record    (p_destination IN VARCHAR2, p_origin IN VARCHAR2, p_year IN NUMBER,
                             p_sex IN VARCHAR2, p_migrants IN NUMBER, p_data_type IN VARCHAR2 DEFAULT 'B R');
    PROCEDURE delete_record (p_destination IN VARCHAR2, p_origin IN VARCHAR2, p_year IN NUMBER,
                             p_sex IN VARCHAR2);

END pkg_menu;
/

-- =====================================================================
-- BODY
-- =====================================================================
CREATE OR REPLACE PACKAGE BODY pkg_menu AS

    ------------------------------------------------------------------
    -- Small helpers (private: only used inside this package)
    ------------------------------------------------------------------
    PROCEDURE line IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD('=', 64, '='));
    END line;

    PROCEDURE title (p_text IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(' ');
        line;
        DBMS_OUTPUT.PUT_LINE(p_text);
        line;
    END title;

    -- Shows a PL/SQL error in a short, clear way
    PROCEDURE print_error (p_code IN NUMBER, p_message IN VARCHAR2) IS
        v_text  VARCHAR2(500);
        v_label VARCHAR2(20);
    BEGIN
        v_text := SUBSTR(p_message, INSTR(p_message, ': ') + 2);         -- remove "ORA-20020: "
        IF INSTR(v_text, CHR(10)) > 0 THEN                               -- keep the first line only
            v_text := SUBSTR(v_text, 1, INSTR(v_text, CHR(10)) - 1);
        END IF;

        IF    p_code = -20020                 THEN v_label := 'ACCESS DENIED';
        ELSIF p_code = -20030                 THEN v_label := 'NOT FOUND';
        ELSIF p_code BETWEEN -20049 AND -20040 THEN v_label := 'RULE BROKEN';
        ELSIF p_code = -1                     THEN v_label := 'ALREADY EXISTS';
        ELSE                                       v_label := 'ERROR';
        END IF;

        DBMS_OUTPUT.PUT_LINE('*** ' || v_label || ' ***');
        DBMS_OUTPUT.PUT_LINE(v_text);
        DBMS_OUTPUT.PUT_LINE('(error code ' || p_code || ')');
    END print_error;

    ------------------------------------------------------------------
    -- ACTION: list of actions
    ------------------------------------------------------------------
    PROCEDURE help IS
    BEGIN
        title('MIGRATION SYSTEM: LIST OF ACTIONS (type them in a PL/SQL block)');
        DBMS_OUTPUT.PUT_LINE('pkg_menu.who_am_i;');
        DBMS_OUTPUT.PUT_LINE('pkg_menu.top_destinations(2024, 5);');
        DBMS_OUTPUT.PUT_LINE('pkg_menu.top_origins(2024, 5);');
        DBMS_OUTPUT.PUT_LINE('pkg_menu.country_trend(''Rwanda'');');
        DBMS_OUTPUT.PUT_LINE('pkg_menu.sex_report(''Rwanda'', 2024);');
        DBMS_OUTPUT.PUT_LINE('pkg_menu.rejected_summary;');
        DBMS_OUTPUT.PUT_LINE('pkg_menu.findings;');
        DBMS_OUTPUT.PUT_LINE('pkg_menu.alerts;');
        DBMS_OUTPUT.PUT_LINE('pkg_menu.add_record(''Burundi'', ''Uganda'', 2024, ''Male'', 600);   -- admin, data entry');
        DBMS_OUTPUT.PUT_LINE('pkg_menu.delete_record(''Burundi'', ''Uganda'', 2024, ''Male'');      -- admin only');
    END help;

    ------------------------------------------------------------------
    -- ACTION: who am I?
    ------------------------------------------------------------------
    PROCEDURE who_am_i IS
        v_role VARCHAR2(30) := pkg_security.get_role;
    BEGIN
        title('WHO AM I');
        DBMS_OUTPUT.PUT_LINE('User : ' || SYS_CONTEXT('USERENV', 'SESSION_USER'));
        DBMS_OUTPUT.PUT_LINE('Role : ' || NVL(v_role, 'not registered in APP_USER'));
        DBMS_OUTPUT.PUT_LINE('View   : ' || CASE WHEN pkg_security.is_allowed('VIEW')   THEN 'yes' ELSE 'NO' END);
        DBMS_OUTPUT.PUT_LINE('Insert : ' || CASE WHEN pkg_security.is_allowed('INSERT') THEN 'yes' ELSE 'NO' END);
        DBMS_OUTPUT.PUT_LINE('Update : ' || CASE WHEN pkg_security.is_allowed('UPDATE') THEN 'yes' ELSE 'NO' END);
        DBMS_OUTPUT.PUT_LINE('Delete : ' || CASE WHEN pkg_security.is_allowed('DELETE') THEN 'yes' ELSE 'NO' END);
    END who_am_i;

    ------------------------------------------------------------------
    -- VIEW ACTIONS: each one calls the real report and catches any error
    ------------------------------------------------------------------
    PROCEDURE top_destinations (p_year IN NUMBER DEFAULT 2024, p_top IN NUMBER DEFAULT 10) IS
    BEGIN
        title('ACTION: top destination countries');
        pkg_reports.top_destinations(p_year, p_top);
    EXCEPTION
        WHEN OTHERS THEN print_error(SQLCODE, SQLERRM);
    END top_destinations;

    PROCEDURE top_origins (p_year IN NUMBER DEFAULT 2024, p_top IN NUMBER DEFAULT 10) IS
    BEGIN
        title('ACTION: top origin countries');
        pkg_reports.top_origins(p_year, p_top);
    EXCEPTION
        WHEN OTHERS THEN print_error(SQLCODE, SQLERRM);
    END top_origins;

    PROCEDURE country_trend (p_country IN VARCHAR2) IS
    BEGIN
        title('ACTION: trend of one country');
        pkg_reports.country_trend(p_country);
    EXCEPTION
        WHEN OTHERS THEN print_error(SQLCODE, SQLERRM);
    END country_trend;

    PROCEDURE sex_report (p_country IN VARCHAR2, p_year IN NUMBER DEFAULT 2024) IS
    BEGIN
        title('ACTION: male and female migrants');
        pkg_reports.sex_report(p_country, p_year);
    EXCEPTION
        WHEN OTHERS THEN print_error(SQLCODE, SQLERRM);
    END sex_report;

    PROCEDURE rejected_summary IS
    BEGIN
        title('ACTION: rejected rows and why');
        pkg_security.check_permission('VIEW');
        pkg_data_load.show_reject_summary;
    EXCEPTION
        WHEN OTHERS THEN print_error(SQLCODE, SQLERRM);
    END rejected_summary;

    PROCEDURE findings IS
    BEGIN
        title('ACTION: 3 findings and prediction');
        pkg_analysis.show_findings;
    EXCEPTION
        WHEN OTHERS THEN print_error(SQLCODE, SQLERRM);
    END findings;

    PROCEDURE alerts (p_status IN VARCHAR2 DEFAULT 'NEW') IS
        v_count PLS_INTEGER := 0;
    BEGIN
        title('ACTION: arrival alerts (status ' || p_status || ')');
        pkg_security.check_permission('VIEW');
        FOR r IN (SELECT destination, origin, year_from, year_to, old_value, new_value, increase_pct
                    FROM v_arrival_alerts
                   WHERE status = UPPER(p_status)
                   ORDER BY increase_pct DESC)
        LOOP
            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE(r.origin || ' -> ' || r.destination || ': ' ||
                                 r.old_value || ' (' || r.year_from || ') to ' ||
                                 r.new_value || ' (' || r.year_to || '), +' || r.increase_pct || ' %');
        END LOOP;
        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No alerts with this status.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN print_error(SQLCODE, SQLERRM);
    END alerts;

    ------------------------------------------------------------------
    -- CHANGE ACTION: add one record. The triggers check the person and the business rules.
    ------------------------------------------------------------------
    PROCEDURE add_record (p_destination IN VARCHAR2, p_origin IN VARCHAR2, p_year IN NUMBER,
                          p_sex IN VARCHAR2, p_migrants IN NUMBER, p_data_type IN VARCHAR2 DEFAULT 'B R') IS
        v_dest NUMBER;
        v_orig NUMBER;
        v_sex  NUMBER;
    BEGIN
        title('ACTION: add a record');
        v_dest := pkg_reports.get_country_id(p_destination);
        v_orig := pkg_reports.get_country_id(p_origin);
        SELECT sex_id INTO v_sex FROM sex_ref WHERE UPPER(sex_name) = UPPER(TRIM(p_sex));

        INSERT INTO migrant_stock (destination_id, origin_id, year_value, sex_id, migrants, data_type_code)
        VALUES (v_dest, v_orig, p_year, v_sex, p_migrants, p_data_type);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Record added: ' || p_origin || ' -> ' || p_destination || ', ' ||
                             p_year || ', ' || p_sex || ', ' || p_migrants);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('*** NOT FOUND ***');
            DBMS_OUTPUT.PUT_LINE('Sex must be: Both sexes, Male or Female.');
        WHEN OTHERS THEN
            ROLLBACK;
            print_error(SQLCODE, SQLERRM);
    END add_record;

    ------------------------------------------------------------------
    -- CHANGE ACTION: delete one record (only the admin; the delete is logged by the trigger)
    ------------------------------------------------------------------
    PROCEDURE delete_record (p_destination IN VARCHAR2, p_origin IN VARCHAR2, p_year IN NUMBER,
                             p_sex IN VARCHAR2) IS
        v_dest NUMBER;
        v_orig NUMBER;
        v_sex  NUMBER;
    BEGIN
        title('ACTION: delete a record');
        v_dest := pkg_reports.get_country_id(p_destination);
        v_orig := pkg_reports.get_country_id(p_origin);
        SELECT sex_id INTO v_sex FROM sex_ref WHERE UPPER(sex_name) = UPPER(TRIM(p_sex));

        DELETE FROM migrant_stock
         WHERE destination_id = v_dest AND origin_id = v_orig
           AND year_value = p_year AND sex_id = v_sex;

        IF SQL%ROWCOUNT = 0 THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('No matching record found. Nothing deleted.');
        ELSE
            COMMIT;
            DBMS_OUTPUT.PUT_LINE('Record deleted (and written to AUDIT_LOG).');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK;
            DBMS_OUTPUT.PUT_LINE('*** NOT FOUND ***');
            DBMS_OUTPUT.PUT_LINE('Sex must be: Both sexes, Male or Female.');
        WHEN OTHERS THEN
            ROLLBACK;
            print_error(SQLCODE, SQLERRM);
    END delete_record;

END pkg_menu;
/

-- =====================================================================
-- Let the 3 roles run the menu
-- =====================================================================
GRANT EXECUTE ON pkg_menu     TO analyst_user;
GRANT EXECUTE ON pkg_menu     TO data_entry_user;
GRANT EXECUTE ON pkg_menu     TO migration_admin;
GRANT EXECUTE ON pkg_analysis TO analyst_user;
GRANT EXECUTE ON pkg_analysis TO data_entry_user;
GRANT EXECUTE ON pkg_analysis TO migration_admin;
-- (The menu runs with the rights of its owner PROJECT, so the users do not need rights on the
--  other packages. The checks of WHO the person is still happen inside PKG_SECURITY.)

-- =====================================================================
-- TRY IT  (SET SERVEROUTPUT ON first; as each user write project.pkg_menu...)
-- =====================================================================
 SET SERVEROUTPUT ON
 BEGIN pkg_menu.help;                                 
 END;
 /
 BEGIN pkg_menu.who_am_i;                             
 END;
 /
 BEGIN pkg_menu.top_destinations(2024, 5);            
 END;
 /
-- clear NOT FOUND message
 BEGIN pkg_menu.country_trend('Narnia');              
 END;     
 /
 -- RULE BROKEN
 BEGIN pkg_menu.add_record('Burundi', 'Uganda', 2024, 'Male', -5); 
 END;   
 /