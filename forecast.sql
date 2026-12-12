create table demand_forecast (
    forecast_id   number generated always as identity,
    target_month  date not null,
    method        varchar2(20) not null,
    predicted     number(8,1) not null,
    baseline      number(8,1) not null,
    test_error    number(8,1),
    created_at    timestamp default systimestamp not null,
    constraint demand_forecast_pk        primary key (forecast_id),
    constraint demand_forecast_method_ck check (method in ('SEASONAL', 'MOVING_AVG'))
);

insert into loan_rules (rule_key, rule_value, description)
values ('DEMAND_WARN_PCT', 10, 'Warn staff when forecast loans are this many percent above the last 12 months average');
commit;

create or replace package pkg_forecast as
    procedure save_forecast (p_actor_id   in number, p_month      in date, p_method     in varchar2, p_predicted  in number, p_baseline   in number, p_test_error in number);
end pkg_forecast;
/

create or replace package body pkg_forecast as

    procedure save_forecast (p_actor_id   in number, p_month      in date, p_method     in varchar2, p_predicted  in number, p_baseline   in number,
                            p_test_error in number) is
        l_pct    number;
        l_limit  number;
        l_warned pls_integer := 0;
        l_month  varchar2(30);
    begin
        pkg_security.require_role(p_actor_id, 'ADMIN');
        pkg_context.set_actor(p_actor_id);

        if p_method not in ('SEASONAL', 'MOVING_AVG') then
            raise_application_error(-20050, 'Unknown forecast method: ' || p_method);
        end if;

        select rule_value into l_pct from loan_rules where rule_key = 'DEMAND_WARN_PCT';
        l_limit := p_baseline * (1 + l_pct / 100);
        l_month := to_char(p_month, 'FMMonth YYYY', 'nls_date_language=english');

        insert into demand_forecast (target_month, method, predicted, baseline, test_error)
        values (trunc(p_month, 'MM'), p_method, p_predicted, p_baseline, p_test_error);

        if p_predicted > l_limit then
            for r in (select u.user_id
                        from app_users u join roles ro on ro.role_id = u.role_id
                       where ro.role_name = 'LIBRARIAN' and u.status = 'ACTIVE') loop
                insert into notifications (user_id, type, message)
                values (r.user_id, 'DEMAND_WARNING', 'Demand warning: about ' || round(p_predicted) || ' loans expected in ' || l_month || ', above the warning level of ' || round(l_limit) || '.');
                l_warned := l_warned + 1;
            end loop;
        end if;

        insert into audit_log (table_name, record_id, action, changed_by, new_value)
        values ('DEMAND_FORECAST', to_char(p_month, 'YYYY-MM'), 'DECISION', to_char(p_actor_id), p_method || ': predicted ' || round(p_predicted) || ', warning level ' || round(l_limit) || ', ' || l_warned || ' librarian(s) warned');
        commit;
    end save_forecast;

end pkg_forecast;
/