create or replace package web_pkg as
  function list_users(p_user_id in number) return sys_refcursor;
  function list_thresholds(p_user_id in number) return sys_refcursor;
  function get_audit(p_user_id in number) return sys_refcursor;
end web_pkg;
/

create or create or replace package web_pkg as
  function list_users(p_user_id in number) return sys_refcursor;
  function list_thresholds(p_user_id in number) return sys_refcursor;
  function get_audit(p_user_id in number) return sys_refcursor;
end web_pkg;
/

create or replace package body web_pkg as

  function list_users(p_user_id in number) return sys_refcursor is
    v_result sys_refcursor;
  begin
    security_pkg.check_access(p_user_id, 'manage_users');

    open v_result for
      select u.user_id, u.username, u.full_name, r.role_name, d.district_name, u.is_active
      from app_users u
      join roles r on r.role_id = u.role_id
      left join districts d on d.district_id = u.district_id
      order by u.user_id;
    return v_result;
  end list_users;

  function list_thresholds(p_user_id in number) return sys_refcursor is
    v_result sys_refcursor;
  begin
    security_pkg.check_access(p_user_id, 'manage_thresholds');

    open v_result for
      select c.crop_name, n.season_code, n.min_rain_mm, n.max_rain_mm, n.dry_days_limit, n.daily_flood_mm
      from crop_season_needs n
      join crops c on c.crop_id = n.crop_id
      order by c.crop_name, n.season_code;
    return v_result;
  end list_thresholds;

  function get_audit(p_user_id in number) return sys_refcursor is
    v_result sys_refcursor;
  begin
    security_pkg.check_access(p_user_id, 'view_audit');

    open v_result for
      select to_char(changed_at, 'yyyy-mm-dd hh24:mi:ss') as changed_at,
             changed_by,
             table_name,
             action,
             record_id,
             old_value,
             new_value
      from audit_log
      order by audit_id desc
      fetch first 100 rows only;
    return v_result;
  end get_audit;

end web_pkg;
/

set serveroutput on

declare
  v_grace number;
  v_admin number;
  v_cur   sys_refcursor;
begin
  select user_id into v_grace from app_users where username = 'officer_grace';
  select user_id into v_admin from app_users where username = 'admin_justine';

  begin
    v_cur := web_pkg.get_audit(v_grace);
  exception
    when others then dbms_output.put_line('BLOCKED : ' || sqlerrm);
  end;

  v_cur := web_pkg.get_audit(v_admin);
  close v_cur;
  dbms_output.put_line('ALLOWED : admin_justine can read the audit log.');
end;
/replace package body web_pkg as

  function list_users(p_user_id in number) return sys_refcursor is
    v_result sys_refcursor;
  begin
    security_pkg.check_access(p_user_id, 'manage_users');

    open v_result for
      select u.user_id, u.username, u.full_name, r.role_name, d.district_name, u.is_active
      from app_users u
      join roles r on r.role_id = u.role_id
      left join districts d on d.district_id = u.district_id
      order by u.user_id;
    return v_result;
  end list_users;

  function list_thresholds(p_user_id in number) return sys_refcursor is
    v_result sys_refcursor;
  begin
    security_pkg.check_access(p_user_id, 'manage_thresholds');

    open v_result for
      select c.crop_name, n.season_code, n.min_rain_mm, n.max_rain_mm, n.dry_days_limit, n.daily_flood_mm
      from crop_season_needs n
      join crops c on c.crop_id = n.crop_id
      order by c.crop_name, n.season_code;
    return v_result;
  end list_thresholds;

  function get_audit(p_user_id in number) return sys_refcursor is
    v_result sys_refcursor;
  begin
    security_pkg.check_access(p_user_id, 'view_audit');

    open v_result for
      select to_char(changed_at, 'yyyy-mm-dd hh24:mi:ss') as changed_at,
             changed_by,
             table_name,
             action,
             record_id,
             old_value,
             new_value
      from audit_log
      order by audit_id desc
      fetch first 100 rows only;
    return v_result;
  end get_audit;

end web_pkg;
/

set serveroutput on

declare
  v_grace number;
  v_admin number;
  v_cur   sys_refcursor;
begin
  select user_id into v_grace from app_users where username = 'officer_grace';
  select user_id into v_admin from app_users where username = 'admin_justine';

  begin
    v_cur := web_pkg.get_audit(v_grace);
  exception
    when others then dbms_output.put_line('BLOCKED : ' || sqlerrm);
  end;

  v_cur := web_pkg.get_audit(v_admin);
  close v_cur;
  dbms_output.put_line('ALLOWED : admin_justine can read the audit log.');
end;
/