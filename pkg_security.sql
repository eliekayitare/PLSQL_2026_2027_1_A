-- demo accounts for testing; ids are too far above for the dataset ids

insert into app_users (user_id, full_name, role_id, status) values (9000001, 'Demo Librarian', 2, 'ACTIVE');
insert into app_users (user_id, full_name, role_id, status) values (9000002, 'Demo Admin', 3, 'ACTIVE');
insert into app_users (user_id, full_name, role_id, status) values (9000003, 'Demo Inactive Student', 1, 'INACTIVE');
commit;

create or replace package pkg_security as
    e_no_such_user  exception;
    e_inactive_user exception;
    e_not_allowed   exception;
    pragma exception_init(e_no_such_user,  -20010);
    pragma exception_init(e_inactive_user, -20011);
    pragma exception_init(e_not_allowed,   -20012);

    function  get_role (p_user_id in number) return varchar2;
    procedure require_active (p_user_id in number);
    procedure require_role (p_user_id in number, p_role1   in varchar2, p_role2   in varchar2 default null);
end pkg_security;
/

create or replace package body pkg_security as

    function get_role (p_user_id in number) return varchar2 is
        l_role roles.role_name%type;
    begin
        select r.role_name into l_role
          from app_users u join roles r on r.role_id = u.role_id
         where u.user_id = p_user_id;
        return l_role;
    exception
        when no_data_found then
            raise_application_error(-20010, 'User ' || p_user_id || ' does not exist.');
    end get_role;

    procedure require_active (p_user_id in number) is
        l_status app_users.status%type;
    begin
        select status into l_status from app_users where user_id = p_user_id;
        if l_status <> 'ACTIVE' then
            raise_application_error(-20011, 'Account ' || p_user_id || ' is inactive. No actions are allowed.');
        end if;
    exception
        when no_data_found then
            raise_application_error(-20010, 'User ' || p_user_id || ' does not exist.');
    end require_active;

    procedure require_role (p_user_id in number, p_role1   in varchar2, p_role2   in varchar2 default null) is l_role roles.role_name%type;
    begin
        require_active(p_user_id);
        l_role := get_role(p_user_id);
        if l_role <> p_role1 and l_role <> nvl(p_role2, p_role1) then
            raise_application_error(-20012, 'Not allowed: a ' || l_role || ' cannot do this. Required role: ' || p_role1 || nvl2(p_role2, ' or ' || p_role2, '') || '.');
        end if;
    end require_role;

end pkg_security;
/