/* =====================================================================
   Kliniki360 - 11_kl_ussd.sql
   USSD for citizens with basic phones (no internet, no smartphone).

   kl_ussd.reply(phone, input) returns the next screen, using the usual
   USSD convention:
     'CON ...'  the session continues (the phone shows a menu / prompt)
     'END ...'  the session ends (final answer)
   A USSD gateway (mobile operator) calls it once per key press; the
   website's phone simulator and kl_ussd.simulate call it the same way.

   Main menu (*384#)
     1 Find nearest facility -> 1 Clinic/post 2 Health centre 3 Hospital 4 Any -> type a place
     2 Facility services     -> type a facility name -> pick one -> services
     3 Report a problem      -> type a facility name -> pick one -> problem type
     0 Exit
   '0' on any sub-menu goes back to the main menu.

   The search and report actions are the same KL_APP functions the
   website uses, so every rule (anti-spam, valid values) still applies.
   ===================================================================== */

SET DEFINE OFF

CREATE OR REPLACE PACKAGE kl_ussd AS
  -- one key press / text entry; p_input NULL or '' = the user just dialled *384#
  FUNCTION  reply    (p_phone VARCHAR2, p_input VARCHAR2 DEFAULT NULL) RETURN VARCHAR2;
  -- prints the screen with DBMS_OUTPUT
  PROCEDURE simulate (p_phone VARCHAR2, p_input VARCHAR2 DEFAULT NULL);
END kl_ussd;
/

CREATE OR REPLACE PACKAGE BODY kl_ussd AS

  nl CONSTANT VARCHAR2(1) := CHR(10);

  /* ---------- small helpers ---------- */
  FUNCTION st_get (p_state VARCHAR2, p_key VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REGEXP_SUBSTR(';' || p_state, ';' || p_key || '=([^;]*)', 1, 1, NULL, 1);
  END st_get;

  FUNCTION st_set (p_state VARCHAR2, p_key VARCHAR2, p_val VARCHAR2) RETURN VARCHAR2 IS
    v VARCHAR2(500 CHAR);
  BEGIN
    v := REGEXP_REPLACE(';' || p_state, ';' || p_key || '=[^;]*', '');
    IF p_val IS NOT NULL THEN
      v := v || ';' || p_key || '=' || p_val;
    END IF;
    RETURN SUBSTR(LTRIM(v, ';'), 1, 500);
  END st_set;

  FUNCTION hash_phone (p_phone VARCHAR2) RETURN VARCHAR2 IS
    v VARCHAR2(64);
  BEGIN
    SELECT LOWER(RAWTOHEX(STANDARD_HASH(REGEXP_REPLACE(p_phone, '[^0-9+]', ''), 'SHA256'))) INTO v FROM dual;
    RETURN v;
  END hash_phone;

  FUNCTION mask_phone (p_phone VARCHAR2) RETURN VARCHAR2 IS
    v VARCHAR2(30) := REGEXP_REPLACE(p_phone, '[^0-9+]', '');
  BEGIN
    RETURN SUBSTR(v, 1, 6) || '***' || SUBSTR(v, -2);
  END mask_phone;

  FUNCTION short (p_text VARCHAR2, p_len NUMBER DEFAULT 24) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN LENGTH(p_text) > p_len THEN SUBSTR(p_text, 1, p_len - 1) || '.' ELSE p_text END;
  END short;

  -- error text without "ORA-20xxx: " and without the call stack
  FUNCTION clean_error (p_msg VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REGEXP_REPLACE(REGEXP_SUBSTR(p_msg, '[^' || CHR(10) || ']+'), '^ORA-[0-9]+: ', '');
  END clean_error;

  FUNCTION main_menu_id RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT menu_id INTO v FROM ussd_menu WHERE parent_menu_id IS NULL AND action_code = 'MAIN_MENU';
    RETURN v;
  END main_menu_id;

  FUNCTION menu_row (p_id NUMBER) RETURN ussd_menu%ROWTYPE IS
    r ussd_menu%ROWTYPE;
  BEGIN
    SELECT * INTO r FROM ussd_menu WHERE menu_id = p_id;
    RETURN r;
  END menu_row;

  -- child of a menu by the number pressed (NULL option = the only "next step" child)
  FUNCTION child (p_parent NUMBER, p_option VARCHAR2) RETURN ussd_menu%ROWTYPE IS
    r     ussd_menu%ROWTYPE;
    empty ussd_menu%ROWTYPE;      -- all fields NULL = "no such option"
    v_opt NUMBER := kl_util.to_num(p_option);
  BEGIN
    IF p_option IS NULL THEN
      SELECT * INTO r FROM ussd_menu WHERE parent_menu_id = p_parent AND option_no IS NULL;
    ELSIF v_opt IS NULL THEN
      RETURN empty;               -- letters typed where a number was expected
    ELSE
      SELECT * INTO r FROM ussd_menu WHERE parent_menu_id = p_parent AND option_no = v_opt;
    END IF;
    RETURN r;
  EXCEPTION
    WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
      RETURN empty;
  END child;

  -- "1. Label" lines for the children of a menu (0 / Exit last)
  FUNCTION options_text (p_parent NUMBER) RETURN VARCHAR2 IS
    v VARCHAR2(400 CHAR);
  BEGIN
    FOR r IN (SELECT option_no, label FROM ussd_menu
              WHERE parent_menu_id = p_parent AND option_no IS NOT NULL
              ORDER BY CASE option_no WHEN 0 THEN 10 ELSE option_no END) LOOP
      v := v || nl || r.option_no || '. ' || r.label;
    END LOOP;
    RETURN v;
  END options_text;

  FUNCTION main_screen (p_prefix VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
    v_main ussd_menu%ROWTYPE := menu_row(main_menu_id);
  BEGIN
    RETURN 'CON ' || p_prefix || v_main.prompt_text || options_text(v_main.menu_id);
  END main_screen;

  -- does this ENTER_PLACE branch end with problem types? (report flow)
  FUNCTION is_report_branch (p_enter_place_id NUMBER) RETURN BOOLEAN IS
    v NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v
    FROM   ussd_menu pick JOIN ussd_menu kind ON kind.parent_menu_id = pick.menu_id
    WHERE  pick.parent_menu_id = p_enter_place_id AND kind.action_code = 'REPORT_PROBLEM';
    RETURN v > 0;
  END is_report_branch;

  /* ---------- the answers ---------- */
  FUNCTION nearest_screen (p_place VARCHAR2, p_level VARCHAR2) RETURN VARCHAR2 IS
    c SYS_REFCURSOR;
    r_id NUMBER; r_name VARCHAR2(100 CHAR); r_type VARCHAR2(50 CHAR); r_level VARCHAR2(20 CHAR);
    r_region VARCHAR2(60 CHAR); r_country VARCHAR2(60 CHAR); r_owner VARCHAR2(80 CHAR);
    r_status VARCHAR2(15 CHAR); r_lat NUMBER; r_lon NUMBER; r_km NUMBER;
    v VARCHAR2(400 CHAR) := 'END Nearest to ' || short(p_place, 18) || ':';
    i PLS_INTEGER := 0;
  BEGIN
    c := kl_app.find_near_place(p_place, p_level, NULL, 3);
    LOOP
      FETCH c INTO r_id, r_name, r_type, r_level, r_region, r_country, r_owner, r_status, r_lat, r_lon, r_km;
      EXIT WHEN c%NOTFOUND;
      i := i + 1;
      v := v || nl || i || '. ' || short(r_name) || ' ' || TO_CHAR(r_km, 'FM9990.0') || 'km'
             || CASE WHEN r_status = 'UNDER_REVIEW' THEN ' (check)' END;
    END LOOP;
    CLOSE c;
    IF i = 0 THEN
      RETURN 'END No open facility of that type was found near ' || short(p_place, 18) || '.';
    END IF;
    RETURN v;
  END nearest_screen;

  FUNCTION services_screen (p_facility_id NUMBER) RETURN VARCHAR2 IS
    c SYS_REFCURSOR;
    r_id NUMBER; r_name VARCHAR2(100 CHAR); r_type VARCHAR2(50 CHAR); r_level VARCHAR2(20 CHAR);
    r_region VARCHAR2(60 CHAR); r_country VARCHAR2(60 CHAR); r_owner VARCHAR2(80 CHAR);
    r_status VARCHAR2(15 CHAR); r_loc VARCHAR2(10 CHAR); r_lat NUMBER; r_lon NUMBER;
    r_service VARCHAR2(60 CHAR); r_conf DATE; r_sstatus VARCHAR2(30 CHAR);
    v_head VARCHAR2(200 CHAR);
    v_list VARCHAR2(400 CHAR);
  BEGIN
    c := kl_app.facility_details(p_facility_id);
    LOOP
      FETCH c INTO r_id, r_name, r_type, r_level, r_region, r_country, r_owner, r_status, r_loc,
                   r_lat, r_lon, r_service, r_conf, r_sstatus;
      EXIT WHEN c%NOTFOUND;
      v_head := short(r_name, 30) || ' (' || REPLACE(r_status, '_', ' ') || ')';
      IF r_sstatus = 'CONFIRMED' THEN
        v_list := v_list || nl || '- ' || short(r_service, 28);
      END IF;
    END LOOP;
    CLOSE c;
    RETURN SUBSTR('END ' || v_head || NVL(v_list, nl || 'No confirmed services yet.'), 1, 400);
  END services_screen;

  /* ---------- main entry ---------- */
  FUNCTION reply (p_phone VARCHAR2, p_input VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
    v_hash    VARCHAR2(64);
    v_sess    ussd_session%ROWTYPE;
    v_found   BOOLEAN := FALSE;
    v_timeout NUMBER := kl_util.setting('USSD_TIMEOUT_SECONDS');
    v_input   VARCHAR2(100 CHAR) := kl_util.clean_text(p_input);
    v_menu    ussd_menu%ROWTYPE;
    v_next    ussd_menu%ROWTYPE;
    v_parent  ussd_menu%ROWTYPE;
    v_state   VARCHAR2(500 CHAR);
    v_out     VARCHAR2(400 CHAR);
    v_level   VARCHAR2(20);
    v_ids     VARCHAR2(200);
    v_fid     NUMBER;
    v_pick    NUMBER;
    v_masked  VARCHAR2(30);
    v_main_id NUMBER;
    v_rep     NUMBER;
    v_type    VARCHAR2(20);
    c         SYS_REFCURSOR;
    s_id NUMBER; s_name VARCHAR2(100 CHAR); s_type VARCHAR2(50 CHAR); s_level VARCHAR2(20 CHAR);
    s_region VARCHAR2(60 CHAR); s_country VARCHAR2(60 CHAR); s_status VARCHAR2(15 CHAR); s_loc VARCHAR2(10 CHAR);
    i PLS_INTEGER;

    PROCEDURE save (p_menu NUMBER, p_state VARCHAR2, p_end BOOLEAN) IS
      -- a PL/SQL BOOLEAN cannot be used inside SQL on Oracle XE 21c,
      -- so the status text is worked out first
      v_status ussd_session.status%TYPE := 'ACTIVE';
    BEGIN
      IF p_end THEN v_status := 'ENDED'; END IF;
      UPDATE ussd_session
      SET    current_menu_id = p_menu, state_data = p_state, last_activity = CAST(SYSTIMESTAMP AS TIMESTAMP),
             status = v_status
      WHERE  session_id = v_sess.session_id;
      COMMIT;
    END save;
  BEGIN
    IF p_phone IS NULL OR NOT REGEXP_LIKE(REGEXP_REPLACE(p_phone, '[^0-9+]', ''), '^\+?[0-9]{8,15}$') THEN
      RAISE_APPLICATION_ERROR(-20019, 'A valid phone number is needed for USSD.');
    END IF;
    v_hash := hash_phone(p_phone);

    -- find the caller's active session
    BEGIN
      SELECT * INTO v_sess FROM ussd_session
      WHERE  phone_hash = v_hash AND status = 'ACTIVE'
      ORDER  BY session_id DESC FETCH FIRST 1 ROWS ONLY;
      v_found := TRUE;
      IF v_sess.last_activity < CAST(SYSTIMESTAMP AS TIMESTAMP) - NUMTODSINTERVAL(v_timeout, 'SECOND') THEN
        UPDATE ussd_session SET status = 'TIMED_OUT' WHERE session_id = v_sess.session_id;
        v_found := FALSE;
      END IF;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN v_found := FALSE;
    END;

    -- new dial (or old session gone): start at the main menu
    IF NOT v_found OR v_input IS NULL THEN
      IF v_found THEN
        UPDATE ussd_session SET status = 'ENDED' WHERE session_id = v_sess.session_id;
      END IF;
      -- private package functions cannot be called inside SQL: use variables
      v_masked  := mask_phone(p_phone);
      v_main_id := main_menu_id;
      INSERT INTO ussd_session (phone_hash, phone_masked, current_menu_id)
      VALUES (v_hash, v_masked, v_main_id)
      RETURNING session_id INTO v_sess.session_id;
      COMMIT;
      RETURN main_screen;
    END IF;

    v_menu  := menu_row(v_sess.current_menu_id);
    v_state := v_sess.state_data;

    -- '0' on a sub-menu = back to the main menu
    IF v_input = '0' AND v_menu.action_code <> 'MAIN_MENU' THEN
      save(main_menu_id, NULL, FALSE);
      RETURN main_screen;
    END IF;

    /* ---- MAIN MENU ---- */
    IF v_menu.action_code = 'MAIN_MENU' THEN
      v_next := child(v_menu.menu_id, v_input);
      IF v_next.menu_id IS NULL THEN
        RETURN main_screen('Invalid choice. ');
      ELSIF v_next.action_code = 'EXIT' THEN
        save(v_next.menu_id, NULL, TRUE);
        RETURN 'END ' || v_next.prompt_text;
      ELSIF v_next.action_code = 'PICK_LEVEL' THEN
        save(v_next.menu_id, NULL, FALSE);
        RETURN 'CON ' || v_next.prompt_text || options_text(v_next.menu_id) || nl || '0. Back';
      ELSE                                   -- ENTER_PLACE: services or report
        v_state := st_set(NULL, 'FLOW', CASE WHEN is_report_branch(v_next.menu_id) THEN 'REP' ELSE 'SVC' END);
        save(v_next.menu_id, v_state, FALSE);
        RETURN 'CON ' || v_next.prompt_text;
      END IF;

    /* ---- PICK LEVEL (find nearest) ---- */
    ELSIF v_menu.action_code = 'PICK_LEVEL' THEN
      v_next := child(v_menu.menu_id, v_input);
      IF v_next.menu_id IS NULL THEN
        RETURN 'CON Invalid choice. ' || v_menu.prompt_text || options_text(v_menu.menu_id) || nl || '0. Back';
      END IF;
      v_level := CASE v_next.option_no WHEN 1 THEN 'PRIMARY' WHEN 2 THEN 'HEALTH_CENTRE'
                                       WHEN 3 THEN 'HOSPITAL' ELSE 'ANY' END;
      save(v_next.menu_id, st_set(NULL, 'LEVEL', v_level), FALSE);
      RETURN 'CON ' || v_next.prompt_text;

    /* ---- TYPED TEXT: a place (find) or a facility name (services / report) ---- */
    ELSIF v_menu.action_code = 'ENTER_PLACE' THEN
      v_parent := menu_row(v_menu.parent_menu_id);

      IF v_parent.action_code = 'PICK_LEVEL' THEN            -- find nearest
        v_level := NULLIF(st_get(v_state, 'LEVEL'), 'ANY');
        BEGIN
          v_out := nearest_screen(v_input, v_level);
        EXCEPTION
          WHEN OTHERS THEN
            IF SQLCODE IN (-20019, -20020) THEN
              RETURN 'CON ' || short(clean_error(SQLERRM), 120) || nl || v_menu.prompt_text;
            END IF;
            RAISE;
        END;
        save(v_menu.menu_id, v_state, TRUE);
        RETURN v_out;
      END IF;

      -- services / report: list matching facilities
      BEGIN
        c := kl_app.search_facilities(v_input);
      EXCEPTION
        WHEN OTHERS THEN
          IF SQLCODE = -20019 THEN
            RETURN 'CON ' || clean_error(SQLERRM) || nl || v_menu.prompt_text;
          END IF;
          RAISE;
      END;
      i := 0; v_out := NULL; v_ids := NULL;
      LOOP
        FETCH c INTO s_id, s_name, s_type, s_level, s_region, s_country, s_status, s_loc;
        EXIT WHEN c%NOTFOUND OR i >= 5;
        i := i + 1;
        v_ids := v_ids || CASE WHEN i > 1 THEN ',' END || s_id;
        v_out := v_out || nl || i || '. ' || short(s_name, 22) || ' (' || short(s_region, 10) || ')';
      END LOOP;
      CLOSE c;
      IF i = 0 THEN
        RETURN 'CON No facility found for "' || short(v_input, 20) || '".' || nl || v_menu.prompt_text;
      END IF;
      v_next := child(v_menu.menu_id, NULL);                 -- PICK_FACILITY
      save(v_next.menu_id, st_set(v_state, 'F', v_ids), FALSE);
      RETURN SUBSTR('CON ' || v_next.prompt_text || v_out || nl || '0. Back', 1, 400);

    /* ---- PICK FACILITY, then (report flow) the problem type ---- */
    ELSIF v_menu.action_code = 'PICK_FACILITY' THEN
      IF st_get(v_state, 'FAC') IS NULL THEN
        v_ids  := st_get(v_state, 'F');
        v_pick := kl_util.to_num(v_input);
        IF v_pick = TRUNC(v_pick) AND v_pick BETWEEN 1 AND 5 THEN
          v_fid := kl_util.to_num(REGEXP_SUBSTR(v_ids, '[^,]+', 1, v_pick));
        ELSE
          v_fid := NULL;
        END IF;
        IF v_fid IS NULL THEN
          RETURN 'CON Invalid choice. Enter the number of the facility, or 0 to go back.';
        END IF;
        IF st_get(v_state, 'FLOW') = 'SVC' THEN
          save(v_menu.menu_id, v_state, TRUE);
          RETURN services_screen(v_fid);
        END IF;
        save(v_menu.menu_id, st_set(v_state, 'FAC', v_fid), FALSE);
        RETURN 'CON What is the problem?' || options_text(v_menu.menu_id) || nl || '0. Back';
      END IF;

      v_next := child(v_menu.menu_id, v_input);
      IF v_next.menu_id IS NULL OR v_next.action_code <> 'REPORT_PROBLEM' THEN
        RETURN 'CON Invalid choice. What is the problem?' || options_text(v_menu.menu_id) || nl || '0. Back';
      END IF;
      v_type := CASE v_next.option_no WHEN 1 THEN 'CLOSED' WHEN 2 THEN 'WRONG_LOCATION'
                                      WHEN 3 THEN 'SERVICE_MISSING' ELSE 'OTHER' END;
      BEGIN
        v_rep := kl_app.report_problem(TO_NUMBER(st_get(v_state, 'FAC')), v_type,
                                       'Reported by USSD: ' || v_next.label, 'USSD', p_phone);
      EXCEPTION
        WHEN OTHERS THEN
          IF SQLCODE BETWEEN -20999 AND -20000 THEN
            save(v_menu.menu_id, v_state, TRUE);
            RETURN 'END ' || clean_error(SQLERRM);
          END IF;
          RAISE;
      END;
      save(v_menu.menu_id, v_state, TRUE);
      RETURN 'END Thank you. Report #' || v_rep || ' was sent to the health officers.';
    END IF;

    -- any other state: start again
    save(main_menu_id, NULL, FALSE);
    RETURN main_screen;
  END reply;

  PROCEDURE simulate (p_phone VARCHAR2, p_input VARCHAR2 DEFAULT NULL) IS
    v_screen VARCHAR2(400 CHAR) := reply(p_phone, p_input);
  BEGIN
    DBMS_OUTPUT.PUT_LINE('+------------------------------------+');
    DBMS_OUTPUT.PUT_LINE('| you typed: ' || RPAD(NVL(p_input, '*384#'), 24) || '|');
    DBMS_OUTPUT.PUT_LINE('+------------------------------------+');
    DBMS_OUTPUT.PUT_LINE(SUBSTR(v_screen, 5));     -- without CON / END
    DBMS_OUTPUT.PUT_LINE(CASE WHEN v_screen LIKE 'END%' THEN '[session ended]' ELSE '[waiting for input]' END);
    DBMS_OUTPUT.PUT_LINE('');
  END simulate;

END kl_ussd;
/

SHOW ERRORS PACKAGE BODY kl_ussd

/* ---------- Test: three USSD sessions on a basic phone ---------- */
SET SERVEROUTPUT ON SIZE UNLIMITED
BEGIN
  DBMS_OUTPUT.PUT_LINE('=== Session 1: find the nearest hospital ===');
  kl_ussd.simulate('+250788123456', NULL);       -- dial *384#
  kl_ussd.simulate('+250788123456', '1');        -- Find nearest facility
  kl_ussd.simulate('+250788123456', '3');        -- Hospital
  kl_ussd.simulate('+250788123456', 'Rango');    -- place

  DBMS_OUTPUT.PUT_LINE('=== Session 2: services of a facility ===');
  kl_ussd.simulate('+250788123456', NULL);
  kl_ussd.simulate('+250788123456', '2');
  kl_ussd.simulate('+250788123456', 'Kabutare');
  kl_ussd.simulate('+250788123456', '1');

  DBMS_OUTPUT.PUT_LINE('=== Session 3: wrong key, then exit ===');
  kl_ussd.simulate('+250788123456', NULL);
  kl_ussd.simulate('+250788123456', '7');
  kl_ussd.simulate('+250788123456', '0');
END;
/
