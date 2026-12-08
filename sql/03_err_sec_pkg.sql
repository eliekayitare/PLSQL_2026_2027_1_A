-- =============================================================================
-- 04_err_sec_pkg.sql   (run as CCRS)
-- CCRS_ERR : one named exception per error, with a clear message
-- CCRS_SEC : who is logged in, role checks, inactive-account check, and the
--            "API is active" flag that lets triggers block direct DML.
-- =============================================================================

create or replace package ccrs_err as
  -- error numbers (shown to the user as ORA-200xx with the message)
  c_not_logged_in   constant pls_integer := -20001;
  c_inactive        constant pls_integer := -20002;  -- rule 4
  c_not_allowed     constant pls_integer := -20003;
  c_bad_category    constant pls_integer := -20004;  -- rule 1
  c_cannot_close    constant pls_integer := -20005;  -- rule 2
  c_not_assigned    constant pls_integer := -20006;  -- rule 3
  c_capacity        constant pls_integer := -20007;  -- rule 5
  c_reopen_expired  constant pls_integer := -20008;  -- rule 6
  c_not_found       constant pls_integer := -20009;
  c_bad_transition  constant pls_integer := -20010;
  c_bad_input       constant pls_integer := -20011;
  c_direct_dml      constant pls_integer := -20012;
  c_not_owner       constant pls_integer := -20013;
  c_ai_failed       constant pls_integer := -20014;

  e_not_logged_in  exception; pragma exception_init(e_not_logged_in,  -20001);
  e_inactive       exception; pragma exception_init(e_inactive,       -20002);
  e_not_allowed    exception; pragma exception_init(e_not_allowed,    -20003);
  e_bad_category   exception; pragma exception_init(e_bad_category,   -20004);
  e_cannot_close   exception; pragma exception_init(e_cannot_close,   -20005);
  e_not_assigned   exception; pragma exception_init(e_not_assigned,   -20006);
  e_capacity       exception; pragma exception_init(e_capacity,       -20007);
  e_reopen_expired exception; pragma exception_init(e_reopen_expired, -20008);
  e_not_found      exception; pragma exception_init(e_not_found,      -20009);
  e_bad_transition exception; pragma exception_init(e_bad_transition, -20010);
  e_bad_input      exception; pragma exception_init(e_bad_input,      -20011);
  e_direct_dml     exception; pragma exception_init(e_direct_dml,     -20012);
  e_not_owner      exception; pragma exception_init(e_not_owner,      -20013);
  e_ai_failed      exception; pragma exception_init(e_ai_failed,      -20014);

  procedure raise_err(p_code pls_integer, p_message varchar2);
  -- message of the current error without the "ORA-200xx: " prefix
  function clean_message(p_sqlerrm varchar2) return varchar2;
end ccrs_err;
/

create or replace package body ccrs_err as
  procedure raise_err(p_code pls_integer, p_message varchar2) is
  begin
    raise_application_error(p_code, p_message);
  end;

  function clean_message(p_sqlerrm varchar2) return varchar2 is
    l_first varchar2(4000) := regexp_substr(p_sqlerrm, '^[^' || chr(10) || ']*');
  begin
    return regexp_replace(l_first, '^ORA-[0-9]+: ', '');
  end;
end ccrs_err;
/

create or replace package ccrs_sec as
  -- session
  procedure login(p_username varchar2);
  procedure logout;
  function  current_user_id   return number;
  function  current_username  return varchar2;   -- 'DB:<schema user>' when nobody is logged in
  function  current_role      return varchar2;

  -- Every action calls this first. It re-reads the account each time, so a
  -- deactivation takes effect at once (rule 4). p_roles is a comma list.
  procedure require_role(p_roles varchar2);
  function  has_role(p_role varchar2) return boolean;

  -- API flag: triggers refuse direct INSERT/UPDATE/DELETE on COMPLAINTS
  -- unless a CCRS package set this flag.
  procedure api_on;
  procedure api_off;
  function  api_active return boolean;

  -- short note the history trigger stores with the next change (e.g. a reason)
  procedure set_note(p_note varchar2);
  function  get_note return varchar2;

  -- settings helper
  function setting(p_key varchar2) return number;
end ccrs_sec;
/

create or replace package body ccrs_sec as
  g_user_id   app_users.user_id%type;
  g_username  app_users.username%type;
  g_role      roles.role_name%type;
  g_api_depth pls_integer := 0;
  g_note      varchar2(1000);

  procedure login(p_username varchar2) is
    l_active app_users.is_active%type;
  begin
    select u.user_id, u.username, r.role_name, u.is_active
      into g_user_id, g_username, g_role, l_active
      from app_users u join roles r on r.role_id = u.role_id
     where u.username = lower(trim(p_username));
    if l_active = 'N' then
      logout;
      ccrs_err.raise_err(ccrs_err.c_inactive,
        'Account "' || lower(trim(p_username)) || '" is inactive and cannot perform any action. Contact an administrator.');
    end if;
  exception
    when no_data_found then
      logout;
      ccrs_err.raise_err(ccrs_err.c_not_found, 'No account named "' || p_username || '".');
  end login;

  procedure logout is
  begin
    g_user_id := null; g_username := null; g_role := null;
  end;

  function current_user_id  return number   is begin return g_user_id; end;
  function current_role     return varchar2 is begin return g_role;    end;
  function current_username return varchar2 is
  begin
    return nvl(g_username, 'DB:' || sys_context('USERENV', 'SESSION_USER'));
  end;

  procedure require_role(p_roles varchar2) is
    l_active app_users.is_active%type;
    l_role   roles.role_name%type;
  begin
    if g_user_id is null then
      ccrs_err.raise_err(ccrs_err.c_not_logged_in,
        'You are not logged in. Run: exec ccrs_app.login(''your_username'')');
    end if;
    select u.is_active, r.role_name into l_active, l_role
      from app_users u join roles r on r.role_id = u.role_id
     where u.user_id = g_user_id;
    g_role := l_role;                       -- role may have changed
    if l_active = 'N' then
      ccrs_err.raise_err(ccrs_err.c_inactive,
        'Account "' || g_username || '" is inactive and cannot perform any action.');
    end if;
    if instr(',' || upper(replace(p_roles, ' ')) || ',', ',' || l_role || ',') = 0 then
      ccrs_err.raise_err(ccrs_err.c_not_allowed,
        'Not allowed: this action needs role ' || replace(upper(p_roles), ',', ' or ') ||
        ', but "' || g_username || '" is ' || l_role || '.');
    end if;
  exception
    when no_data_found then
      logout;
      ccrs_err.raise_err(ccrs_err.c_not_logged_in, 'Your account no longer exists. Please log in again.');
  end require_role;

  function has_role(p_role varchar2) return boolean is
  begin
    return g_role = upper(p_role);
  end;

  procedure api_on  is begin g_api_depth := g_api_depth + 1; end;
  procedure api_off is begin g_api_depth := greatest(g_api_depth - 1, 0); end;
  function  api_active return boolean is begin return g_api_depth > 0; end;

  procedure set_note(p_note varchar2) is begin g_note := substr(p_note, 1, 1000); end;
  function  get_note return varchar2  is begin return g_note; end;

  function setting(p_key varchar2) return number is
    l_val settings.setting_value%type;
  begin
    select setting_value into l_val from settings where setting_key = p_key;
    return l_val;
  exception
    when no_data_found then
      ccrs_err.raise_err(ccrs_err.c_not_found, 'Missing setting ' || p_key);
  end setting;
end ccrs_sec;
/
