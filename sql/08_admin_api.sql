-- =============================================================================
-- 08_admin_api.sql   (run as CCRS)
-- CCRS_ADMIN_API : accounts, products/issues and settings. ADMIN only.
-- =============================================================================

create or replace package ccrs_admin_api as
  procedure create_user(p_username  varchar2,
                        p_full_name varchar2,
                        p_email     varchar2,
                        p_role      varchar2,
                        p_state     varchar2 default null);
  -- an officer's open complaints go back to the unassigned queue (BULK COLLECT + FORALL)
  procedure deactivate_user(p_username varchar2, p_reason varchar2 default null);
  procedure reactivate_user(p_username varchar2);
  procedure add_product(p_name varchar2);
  procedure set_product_active(p_name varchar2, p_active varchar2);
  procedure add_issue(p_issue varchar2, p_product varchar2);
  procedure set_setting(p_key varchar2, p_value number);
end ccrs_admin_api;
/

create or replace package body ccrs_admin_api as

  function user_row(p_username varchar2) return app_users%rowtype is
    l app_users%rowtype;
  begin
    select * into l from app_users where username = lower(trim(p_username));
    return l;
  exception when no_data_found then
    ccrs_err.raise_err(ccrs_err.c_not_found, 'No account named "' || p_username || '".');
  end;

  procedure create_user(p_username  varchar2,
                        p_full_name varchar2,
                        p_email     varchar2,
                        p_role      varchar2,
                        p_state     varchar2 default null) is
    l_role_id roles.role_id%type;
  begin
    ccrs_sec.require_role('ADMIN');
    if not regexp_like(trim(p_username), '^[A-Za-z][A-Za-z0-9_.]{2,29}$') then
      ccrs_err.raise_err(ccrs_err.c_bad_input,
        'Username must start with a letter and have 3-30 letters, digits, "_" or ".".');
    end if;
    if trim(p_full_name) is null then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Full name is required.');
    end if;
    if p_email is not null and not regexp_like(trim(p_email), '^[^@ ]+@[^@ ]+\.[^@ ]+$') then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Email "' || p_email || '" is not valid.');
    end if;
    begin
      select role_id into l_role_id from roles where role_name = upper(trim(p_role));
    exception when no_data_found then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Role must be CONSUMER, OFFICER or ADMIN (not "' || p_role || '").');
    end;
    insert into app_users (username, full_name, email, role_id, state_code)
    values (lower(trim(p_username)), trim(p_full_name), lower(trim(p_email)), l_role_id, upper(trim(p_state)));
  exception
    when dup_val_on_index then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Username or email already in use: ' || p_username || ' / ' || p_email);
  end create_user;

  procedure deactivate_user(p_username varchar2, p_reason varchar2 default null) is
    l       app_users%rowtype;
    type t_ids is table of complaints.complaint_id%type;
    l_ids   t_ids;
    l_moved pls_integer;
  begin
    ccrs_sec.require_role('ADMIN');
    l := user_row(p_username);
    if l.user_id = ccrs_sec.current_user_id then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'You cannot deactivate your own account.');
    end if;
    if l.is_active = 'N' then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Account "' || l.username || '" is already inactive.');
    end if;

    -- give the officer's open complaints back to the queue
    select complaint_id bulk collect into l_ids
      from complaints
     where assigned_officer_id = l.user_id and status <> 'CLOSED';

    ccrs_sec.api_on;
    ccrs_sec.set_note('Officer ' || l.username || ' deactivated' || nvl2(p_reason, ': ' || p_reason, ''));
    forall i in 1 .. l_ids.count
      update complaints
         set assigned_officer_id = null, assigned_at = null, status = 'NEW'
       where complaint_id = l_ids(i);
    ccrs_sec.set_note(null);
    ccrs_sec.api_off;

    update app_users set is_active = 'N', deactivated_at = sysdate where user_id = l.user_id;
    l_moved := l_ids.count;
    if l_moved > 0 then
      insert into alerts (alert_type, recipient_id, message)
      values ('ACCOUNT', null, l_moved || ' open complaints of ' || l.username ||
              ' went back to the unassigned queue. Please reassign them.');
    end if;
  exception
    when others then ccrs_sec.set_note(null); ccrs_sec.api_off; raise;
  end deactivate_user;

  procedure reactivate_user(p_username varchar2) is
    l app_users%rowtype;
  begin
    ccrs_sec.require_role('ADMIN');
    l := user_row(p_username);
    if l.is_active = 'Y' then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Account "' || l.username || '" is already active.');
    end if;
    update app_users set is_active = 'Y', deactivated_at = null where user_id = l.user_id;
  end;

  procedure add_product(p_name varchar2) is
  begin
    ccrs_sec.require_role('ADMIN');
    if trim(p_name) is null then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Product name is required.');
    end if;
    insert into products (product_name) values (trim(p_name));
  exception
    when dup_val_on_index then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Product "' || p_name || '" already exists.');
  end;

  procedure set_product_active(p_name varchar2, p_active varchar2) is
  begin
    ccrs_sec.require_role('ADMIN');
    if upper(p_active) not in ('Y', 'N') then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Active must be Y or N.');
    end if;
    update products set is_active = upper(p_active) where upper(product_name) = upper(trim(p_name));
    if sql%rowcount = 0 then
      ccrs_err.raise_err(ccrs_err.c_not_found, 'No product named "' || p_name || '".');
    end if;
  end;

  procedure add_issue(p_issue varchar2, p_product varchar2) is
    l_pid products.product_id%type;
    l_iid issues.issue_id%type;
  begin
    ccrs_sec.require_role('ADMIN');
    begin
      select product_id into l_pid from products where upper(product_name) = upper(trim(p_product));
    exception when no_data_found then
      ccrs_err.raise_err(ccrs_err.c_not_found, 'No product named "' || p_product || '".');
    end;
    begin
      select issue_id into l_iid from issues where upper(issue_name) = upper(trim(p_issue));
    exception when no_data_found then
      if trim(p_issue) is null then
        ccrs_err.raise_err(ccrs_err.c_bad_input, 'Issue name is required.');
      end if;
      insert into issues (issue_name) values (trim(p_issue)) returning issue_id into l_iid;
    end;
    insert into product_issues (product_id, issue_id) values (l_pid, l_iid);
  exception
    when dup_val_on_index then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Issue "' || p_issue || '" is already linked to "' || p_product || '".');
  end;

  procedure set_setting(p_key varchar2, p_value number) is
  begin
    ccrs_sec.require_role('ADMIN');
    if p_value is null or p_value < 0 then
      ccrs_err.raise_err(ccrs_err.c_bad_input, 'Setting value must be a number >= 0.');
    end if;
    update settings set setting_value = p_value where setting_key = upper(trim(p_key));
    if sql%rowcount = 0 then
      ccrs_err.raise_err(ccrs_err.c_not_found, 'No setting named "' || p_key || '".');
    end if;
  end;

end ccrs_admin_api;
/
