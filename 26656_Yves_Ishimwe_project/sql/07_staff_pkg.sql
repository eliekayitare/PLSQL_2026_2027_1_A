-- MindCheck Rwanda - 07_staff_pkg.sql (run after 01-06)
-- Counsellor and admin actions. Every call checks the role in PL/SQL.
-- New error codes: -20015 case taken/not found, -20016 not your case,
-- -20017 empty note, -20018 self-deactivation, -20019 bad flag.

CREATE OR REPLACE PACKAGE staff_pkg AS
  PROCEDURE login (p_email IN VARCHAR2, p_user_id OUT NUMBER,
                   p_name OUT VARCHAR2, p_role OUT VARCHAR2);
  PROCEDURE list_cases  (p_staff_id IN NUMBER, p_cursor OUT SYS_REFCURSOR);
  PROCEDURE claim_case  (p_staff_id IN NUMBER, p_case_id IN NUMBER);
  PROCEDURE add_note    (p_staff_id IN NUMBER, p_case_id IN NUMBER, p_text IN VARCHAR2);
  PROCEDURE close_case  (p_staff_id IN NUMBER, p_case_id IN NUMBER);
  PROCEDURE list_alerts (p_staff_id IN NUMBER, p_cursor OUT SYS_REFCURSOR);
  PROCEDURE read_alert  (p_staff_id IN NUMBER, p_alert_id IN NUMBER);
  PROCEDURE report      (p_staff_id IN NUMBER, p_summary OUT SYS_REFCURSOR,
                         p_bands OUT SYS_REFCURSOR);
  PROCEDURE set_user_active (p_staff_id IN NUMBER, p_user_id IN NUMBER, p_active IN VARCHAR2);
END staff_pkg;
/

CREATE OR REPLACE PACKAGE BODY staff_pkg AS

  -- Active staff only (COUNSELLOR or ADMIN); returns the role.
  FUNCTION staff_role (p_id NUMBER, p_admin_only BOOLEAN DEFAULT FALSE) RETURN VARCHAR2 IS
    v_role   roles.role_name%TYPE;
    v_active users.is_active%TYPE;
  BEGIN
    SELECT r.role_name, u.is_active INTO v_role, v_active
      FROM users u JOIN roles r ON r.role_id = u.role_id
     WHERE u.user_id = p_id;
    IF v_active <> 'Y' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Your account is inactive. No action is allowed.');
    END IF;
    IF v_role = 'CITIZEN' OR (p_admin_only AND v_role <> 'ADMIN') THEN
      RAISE_APPLICATION_ERROR(-20002, 'You do not have permission for this action.');
    END IF;
    DBMS_SESSION.SET_IDENTIFIER('staff:' || p_id);   -- recorded by audit triggers
    RETURN v_role;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20006, 'User not found.');
  END staff_role;

  PROCEDURE only_counsellor (p_id NUMBER) IS
  BEGIN
    IF staff_role(p_id) <> 'COUNSELLOR' THEN
      RAISE_APPLICATION_ERROR(-20002, 'Only counsellors can do this.');
    END IF;
  END only_counsellor;

  PROCEDURE own_case (p_staff_id NUMBER, p_case_id NUMBER) IS
    v NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v FROM cases
     WHERE case_id = p_case_id AND counsellor_id = p_staff_id;
    IF v = 0 THEN
      RAISE_APPLICATION_ERROR(-20016, 'You can only work on your own cases.');
    END IF;
  END own_case;

  PROCEDURE login (p_email IN VARCHAR2, p_user_id OUT NUMBER,
                   p_name OUT VARCHAR2, p_role OUT VARCHAR2) IS
    v_dummy VARCHAR2(20);
  BEGIN
    BEGIN
      SELECT u.user_id, u.full_name, r.role_name INTO p_user_id, p_name, p_role
        FROM users u JOIN roles r ON r.role_id = u.role_id
       WHERE u.email = LOWER(TRIM(p_email));
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20006, 'No staff account found for this email.');
    END;
    v_dummy := staff_role(p_user_id);   -- rejects citizens and inactive users
  END login;

  PROCEDURE list_cases (p_staff_id IN NUMBER, p_cursor OUT SYS_REFCURSOR) IS
    v_role VARCHAR2(20) := staff_role(p_staff_id);
  BEGIN
    OPEN p_cursor FOR
      SELECT c.case_id, c.status, c.opened_at, cu.full_name AS counsellor,
             rs.country, rs.age,
             b1.band_name AS dep, res.dep_score,
             b2.band_name AS anx, res.anx_score,
             b3.band_name AS str, res.str_score,
             (SELECT COUNT(*) FROM counsellor_notes n WHERE n.case_id = c.case_id) AS notes
        FROM cases c
        JOIN screenings s   ON s.screening_id = c.screening_id
        JOIN respondents rs ON rs.respondent_id = s.respondent_id
        LEFT JOIN results res ON res.screening_id = c.screening_id
        LEFT JOIN severity_bands b1 ON b1.band_id = res.dep_band_id
        LEFT JOIN severity_bands b2 ON b2.band_id = res.anx_band_id
        LEFT JOIN severity_bands b3 ON b3.band_id = res.str_band_id
        LEFT JOIN users cu ON cu.user_id = c.counsellor_id
       WHERE c.status <> 'CLOSED'
         AND (v_role = 'ADMIN' OR c.counsellor_id IS NULL OR c.counsellor_id = p_staff_id)
       ORDER BY c.opened_at DESC;
  END list_cases;

  PROCEDURE claim_case (p_staff_id IN NUMBER, p_case_id IN NUMBER) IS
  BEGIN
    only_counsellor(p_staff_id);
    UPDATE cases SET counsellor_id = p_staff_id, status = 'IN_PROGRESS'
     WHERE case_id = p_case_id AND counsellor_id IS NULL;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20015, 'This case was not found or is already assigned.');
    END IF;
  END claim_case;

  PROCEDURE add_note (p_staff_id IN NUMBER, p_case_id IN NUMBER, p_text IN VARCHAR2) IS
  BEGIN
    only_counsellor(p_staff_id);
    own_case(p_staff_id, p_case_id);
    IF p_text IS NULL OR LENGTH(TRIM(p_text)) = 0 THEN
      RAISE_APPLICATION_ERROR(-20017, 'Please write a note.');
    END IF;
    INSERT INTO counsellor_notes (case_id, counsellor_id, note_text)
    VALUES (p_case_id, p_staff_id, SUBSTR(TRIM(p_text), 1, 1000));
  END add_note;

  PROCEDURE close_case (p_staff_id IN NUMBER, p_case_id IN NUMBER) IS
  BEGIN
    only_counsellor(p_staff_id);
    own_case(p_staff_id, p_case_id);
    UPDATE cases SET status = 'CLOSED' WHERE case_id = p_case_id;  -- trigger checks the rules
  END close_case;

  PROCEDURE list_alerts (p_staff_id IN NUMBER, p_cursor OUT SYS_REFCURSOR) IS
    v_role VARCHAR2(20) := staff_role(p_staff_id);
  BEGIN
    OPEN p_cursor FOR
      SELECT alert_id, alert_type, alert_message, created_at, screening_id
        FROM alerts WHERE is_read = 'N'
       ORDER BY CASE alert_type WHEN 'SAFETY_ITEM' THEN 0 ELSE 1 END, created_at DESC
       FETCH FIRST 50 ROWS ONLY;
  END list_alerts;

  PROCEDURE read_alert (p_staff_id IN NUMBER, p_alert_id IN NUMBER) IS
    v_role VARCHAR2(20) := staff_role(p_staff_id);
  BEGIN
    UPDATE alerts SET is_read = 'Y' WHERE alert_id = p_alert_id;
  END read_alert;

  PROCEDURE report (p_staff_id IN NUMBER, p_summary OUT SYS_REFCURSOR,
                    p_bands OUT SYS_REFCURSOR) IS
    v_role VARCHAR2(20) := staff_role(p_staff_id, TRUE);   -- admin only
  BEGIN
    OPEN p_summary FOR
      SELECT (SELECT COUNT(*) FROM screenings WHERE status = 'COMPLETED') AS completed,
             (SELECT COUNT(*) FROM cases WHERE status <> 'CLOSED')        AS open_cases,
             (SELECT COUNT(*) FROM alerts WHERE is_read = 'N')            AS unread_alerts
        FROM dual;
    OPEN p_bands FOR
      SELECT b.subscale, b.band_name, COUNT(res.screening_id) AS n
        FROM severity_bands b
        LEFT JOIN results res
          ON b.band_id IN (res.dep_band_id, res.anx_band_id, res.str_band_id)
       GROUP BY b.subscale, b.band_name, b.min_score
       ORDER BY b.subscale, b.min_score;
  END report;

  PROCEDURE set_user_active (p_staff_id IN NUMBER, p_user_id IN NUMBER, p_active IN VARCHAR2) IS
    v_role VARCHAR2(20) := staff_role(p_staff_id, TRUE);   -- admin only
  BEGIN
    IF p_active NOT IN ('Y','N') THEN
      RAISE_APPLICATION_ERROR(-20019, 'Active must be Y or N.');
    END IF;
    IF p_user_id = p_staff_id THEN
      RAISE_APPLICATION_ERROR(-20018, 'You cannot change your own account status.');
    END IF;
    UPDATE users SET is_active = p_active WHERE user_id = p_user_id;
  END set_user_active;

END staff_pkg;
/
SHOW ERRORS PACKAGE BODY staff_pkg

-- Demo staff accounts (login is by email in this demo)
INSERT INTO users (full_name, email, role_id)
SELECT 'Demo Counsellor', 'counsellor@mindcheck.rw', role_id FROM roles
 WHERE role_name = 'COUNSELLOR'
   AND NOT EXISTS (SELECT 1 FROM users WHERE email = 'counsellor@mindcheck.rw');
INSERT INTO users (full_name, email, role_id)
SELECT 'Demo Admin', 'admin@mindcheck.rw', role_id FROM roles
 WHERE role_name = 'ADMIN'
   AND NOT EXISTS (SELECT 1 FROM users WHERE email = 'admin@mindcheck.rw');
COMMIT;
