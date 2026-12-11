create table system_roles (
    role_id number primary key,
    role_code varchar2(40) not null unique,
    role_name varchar2(60) not null,
    can_manage_config char(1) default 'N' check (can_manage_config in ('Y', 'N')),
    can_insert_incidents char(1) default 'N' check (can_insert_incidents in ('Y', 'N')),
    can_delete_incidents char(1) default 'N' check (can_delete_incidents in ('Y', 'N')),
    can_view_analytics char(1) default 'Y' check (can_view_analytics in ('Y', 'N'))
);

create sequence seq_system_roles start with 1 increment by 1;

create or replace trigger trg_system_roles_id
before insert on system_roles
for each row
begin
    if :new.role_id is null then
        :new.role_id := seq_system_roles.nextval;
    end if;
end;
/

create table system_users (
    user_id number primary key,
    username varchar2(40) not null unique,
    full_name varchar2(80) not null,
    role_id number not null references system_roles(role_id),
    is_active char(1) default 'Y' check (is_active in ('Y', 'N')),
    created_at timestamp default current_timestamp
);

create sequence seq_system_users start with 1 increment by 1;

create or replace trigger trg_system_users_id
before insert on system_users
for each row
begin
    if :new.user_id is null then
        :new.user_id := seq_system_users.nextval;
    end if;
end;
/

insert into system_roles (role_code, role_name, can_manage_config, can_insert_incidents, can_delete_incidents, can_view_analytics)
values ('ROLE_SAFETY_ADMIN', 'System Admin / Safety Commander', 'Y', 'Y', 'Y', 'Y');

insert into system_roles (role_code, role_name, can_manage_config, can_insert_incidents, can_delete_incidents, can_view_analytics)
values ('ROLE_DISPATCH_CLERK', 'Police Officer / Dispatch Clerk', 'N', 'Y', 'N', 'Y');

insert into system_roles (role_code, role_name, can_manage_config, can_insert_incidents, can_delete_incidents, can_view_analytics)
values ('ROLE_SAFETY_ANALYST', 'Urban Safety Analyst', 'N', 'N', 'N', 'Y');

insert into system_roles (role_code, role_name, can_manage_config, can_insert_incidents, can_delete_incidents, can_view_analytics)
values ('ROLE_CITIZEN_COMMUTER', 'Citizen / Commuter', 'N', 'N', 'N', 'Y');

insert into system_users (username, full_name, role_id, is_active)
select 'safety_admin', 'Chief Safety Commander', role_id, 'Y'
from system_roles where role_code = 'ROLE_SAFETY_ADMIN';

insert into system_users (username, full_name, role_id, is_active)
select 'dispatch_clerk', 'Officer Jean Bosco', role_id, 'Y'
from system_roles where role_code = 'ROLE_DISPATCH_CLERK';

insert into system_users (username, full_name, role_id, is_active)
select 'safety_analyst', 'Analyst Claire Uwase', role_id, 'Y'
from system_roles where role_code = 'ROLE_SAFETY_ANALYST';

insert into system_users (username, full_name, role_id, is_active)
select 'citizen_commuter', 'Commuter Eric Mugisha', role_id, 'Y'
from system_roles where role_code = 'ROLE_CITIZEN_COMMUTER';

commit;

create or replace function fn_check_user_role (
    p_username in varchar2,
    p_required_role in varchar2
) return varchar2 is
    v_role_code system_roles.role_code%type;
    v_is_active system_users.is_active%type;
begin
    select r.role_code, u.is_active
    into v_role_code, v_is_active
    from system_users u
    join system_roles r on u.role_id = r.role_id
    where lower(u.username) = lower(p_username);

    if v_is_active <> 'Y' then
        return 'DENIED_INACTIVE';
    end if;

    if v_role_code = p_required_role or v_role_code = 'ROLE_SAFETY_ADMIN' then
        return 'ALLOWED';
    else
        return 'DENIED_ROLE';
    end if;
exception
    when no_data_found then
        return 'DENIED_UNKNOWN_USER';
end;
/