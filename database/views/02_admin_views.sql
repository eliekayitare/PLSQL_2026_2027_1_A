-- Admin view without password columns (replaces direct SELECT on USERS_ACCOUNT for the web app)
CREATE OR REPLACE VIEW v_admin_users AS
SELECT u.user_id, u.username, u.full_name, r.role_code, o.org_name, c.iso3_code AS country_iso3,
       u.status, u.failed_attempts, u.last_login
  FROM users_account u JOIN roles r ON r.role_id = u.role_id
  LEFT JOIN organisations o ON o.org_id = u.org_id
  LEFT JOIN countries c ON c.country_id = u.country_id
 WHERE (SELECT pkg_security.perm_flag('USER_MANAGE') FROM dual) = 1;
GRANT SELECT ON v_admin_users TO hca_app;
