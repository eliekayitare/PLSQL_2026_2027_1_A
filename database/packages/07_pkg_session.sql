-- Thin facade: the ONLY security entry points granted to the web app / read-only AI account.
-- (pkg_security itself, which contains begin_system_job, is never granted to application accounts.)
CREATE OR REPLACE PACKAGE pkg_session AS
  PROCEDURE login(p_username IN VARCHAR2, p_password IN VARCHAR2,
                  p_token OUT VARCHAR2, p_role OUT VARCHAR2, p_full_name OUT VARCHAR2);
  PROCEDURE resume(p_token IN VARCHAR2);
  PROCEDURE logout(p_token IN VARCHAR2);
  PROCEDURE reset;
  PROCEDURE create_user(p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_password IN VARCHAR2,
                        p_role_code IN VARCHAR2, p_org_id IN NUMBER, p_country_id IN NUMBER);
  PROCEDURE set_user_status(p_username IN VARCHAR2, p_status IN VARCHAR2);
END pkg_session;
/
CREATE OR REPLACE PACKAGE BODY pkg_session AS
  PROCEDURE login(p_username IN VARCHAR2, p_password IN VARCHAR2,
                  p_token OUT VARCHAR2, p_role OUT VARCHAR2, p_full_name OUT VARCHAR2) IS
  BEGIN pkg_security.login_web(p_username, p_password, p_token, p_role, p_full_name); END;
  PROCEDURE resume(p_token IN VARCHAR2) IS BEGIN pkg_security.resume_session(p_token); END;
  PROCEDURE logout(p_token IN VARCHAR2) IS BEGIN pkg_security.logout(p_token); END;
  PROCEDURE reset IS BEGIN pkg_security.clear_session; END;
  PROCEDURE create_user(p_username IN VARCHAR2, p_full_name IN VARCHAR2, p_password IN VARCHAR2,
                        p_role_code IN VARCHAR2, p_org_id IN NUMBER, p_country_id IN NUMBER) IS
  BEGIN pkg_security.create_user(p_username, p_full_name, p_password, p_role_code, p_org_id, p_country_id); END;
  PROCEDURE set_user_status(p_username IN VARCHAR2, p_status IN VARCHAR2) IS
  BEGIN pkg_security.set_user_status(p_username, p_status); END;
END pkg_session;
/
