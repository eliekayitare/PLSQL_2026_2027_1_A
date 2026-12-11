/* =====================================================================
   Kliniki360 - 08_seed_users.sql
   Creates the first administrator and the staff accounts, using the same
   PL/SQL actions as the website (so every rule is checked).

     username           password        role               area
     -----------------  --------------  -----------------  ------------------------------
     admin              Admin#2026      ADMIN              everything
     rw.officer         Officer#2026    HEALTH_OFFICER     Rwanda (whole country)
     zw.officer         Officer#2026    HEALTH_OFFICER     Zimbabwe (whole country)
     kabutare.manager   Manager#2026    FACILITY_MANAGER   Kabutare District Hospital
     muhima.manager     Manager#2026    FACILITY_MANAGER   Muhima Health Centre
     old.officer        Officer#2026    HEALTH_OFFICER     Rwanda - made INACTIVE
   ===================================================================== */

SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

DECLARE
  v_token    VARCHAR2(64);
  v_rwanda   NUMBER;
  v_zimbabwe NUMBER;
  v_kabutare NUMBER;
  v_muhima   NUMBER;
  v_id       NUMBER;
  v_count    NUMBER;

  FUNCTION facility_id_of (p_name VARCHAR2, p_country VARCHAR2) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT MIN(f.facility_id) INTO v
    FROM   facility f JOIN admin1_region a ON a.admin1_id = f.admin1_id
           JOIN country c ON c.country_id = a.country_id
    WHERE  UPPER(f.facility_name) = UPPER(p_name) AND c.country_name = p_country;
    IF v IS NULL THEN
      RAISE_APPLICATION_ERROR(-20020, p_name || ' (' || p_country || ') was not found. Was the data loaded?');
    END IF;
    RETURN v;
  END;
BEGIN
  SELECT country_id INTO v_rwanda   FROM country WHERE country_name = 'Rwanda';
  SELECT country_id INTO v_zimbabwe FROM country WHERE country_name = 'Zimbabwe';
  v_kabutare := facility_id_of('Kabutare District Hospital', 'Rwanda');
  v_muhima   := facility_id_of('Muhima Health Centre', 'Rwanda');

  -- 1. first administrator (only possible while no admin exists)
  SELECT COUNT(*) INTO v_count FROM app_user;
  IF v_count = 0 THEN
    kl_security.bootstrap_admin('admin', 'Admin#2026', 'System Administrator');
    DBMS_OUTPUT.PUT_LINE('Created admin');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Users already exist: skipping (re-run 01..08 to start again).');
    RETURN;
  END IF;

  -- 2. the admin logs in and creates the staff accounts
  v_token := kl_security.login('admin', 'Admin#2026');

  v_id := kl_security.create_user(v_token, 'rw.officer', 'Rwanda Health Officer', 'Officer#2026',
                                  'HEALTH_OFFICER', p_country_id => v_rwanda);
  DBMS_OUTPUT.PUT_LINE('Created rw.officer       (user ' || v_id || ')');

  v_id := kl_security.create_user(v_token, 'zw.officer', 'Zimbabwe Health Officer', 'Officer#2026',
                                  'HEALTH_OFFICER', p_country_id => v_zimbabwe);
  DBMS_OUTPUT.PUT_LINE('Created zw.officer       (user ' || v_id || ')');

  v_id := kl_security.create_user(v_token, 'kabutare.manager', 'Kabutare Hospital Manager', 'Manager#2026',
                                  'FACILITY_MANAGER', p_facility_id => v_kabutare);
  DBMS_OUTPUT.PUT_LINE('Created kabutare.manager (user ' || v_id || ', facility ' || v_kabutare || ')');

  v_id := kl_security.create_user(v_token, 'muhima.manager', 'Muhima Health Centre Manager', 'Manager#2026',
                                  'FACILITY_MANAGER', p_facility_id => v_muhima);
  DBMS_OUTPUT.PUT_LINE('Created muhima.manager   (user ' || v_id || ', facility ' || v_muhima || ')');

  v_id := kl_security.create_user(v_token, 'old.officer', 'Former Officer', 'Officer#2026',
                                  'HEALTH_OFFICER', p_country_id => v_rwanda);
  kl_security.set_user_active(v_token, v_id, 'N');
  DBMS_OUTPUT.PUT_LINE('Created old.officer      (user ' || v_id || ', INACTIVE)');

  kl_security.logout(v_token);
END;
/

SELECT u.user_id, u.username, r.role_code, u.is_active, f.facility_name,
       c.country_name AS scope_country
FROM   app_user u
JOIN   app_role r        ON r.role_id = u.role_id
LEFT   JOIN facility f   ON f.facility_id = u.facility_id
LEFT   JOIN user_scope s ON s.user_id = u.user_id
LEFT   JOIN country c    ON c.country_id = s.country_id
ORDER  BY u.user_id;
