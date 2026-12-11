-- fills the due date from the loan rules and blocks copy that is not free (for rules 2 and 4)

create or replace trigger trg_loans_bi
before insert on loans
for each row
when (new.source = 'SYSTEM')
declare
    l_status  book_copies.status%type;
    l_exam    number;
    l_days    number;
begin

    select status into l_status from book_copies where copy_id = :new.copy_id;
    if l_status <> 'AVAILABLE' then
        raise_application_error(-20030, 'Copy ' || :new.copy_id || ' is not available (status: ' || l_status || ').');
    end if;

    if :new.due_date is null then
        select count(*) into l_exam from exam_periods
         where trunc(:new.loan_date) between start_date and end_date;
        select rule_value into l_days from loan_rules
         where rule_key = case when l_exam > 0 then 'EXAM_LOAN_DAYS' else 'LOAN_DAYS' end;
        :new.due_date := :new.loan_date + l_days;
    end if;

end;

/

-- marks the copy as on loan
create or replace trigger trg_loans_ai
after insert on loans
for each row
when (new.source = 'SYSTEM')
begin

    update book_copies set status = 'ON_LOAN' where copy_id = :new.copy_id;

end;
/

-- sets the status, frees the copy, works out the fine and alerts the student (this is for rule 5)
create or replace trigger trg_loans_bu
before update of return_date on loans
for each row
when (old.return_date is null and new.return_date is not null and old.source = 'SYSTEM')
declare
    l_late  number;
    l_rate  number;
    l_cap   number;
    l_fine  number;
begin
    :new.status := 'RETURNED';

    update book_copies set status = 'AVAILABLE' where copy_id = :new.copy_id;

    l_late := trunc(:new.return_date) - trunc(:new.due_date);
    if l_late > 0 then
        select rule_value into l_rate from loan_rules where rule_key = 'FINE_PER_DAY';
        select rule_value into l_cap  from loan_rules where rule_key = 'FINE_CAP';
        l_fine := least(l_late * l_rate, l_cap);

        insert into fines (loan_id, amount) values (:new.loan_id, l_fine);

        insert into notifications (user_id, loan_id, type, message)
        values (:new.user_id, :new.loan_id, 'OVERDUE', 'Loan ' || :new.loan_id || ' was returned ' || l_late || ' day(s) late. Fine: ' || l_fine || '.');
    end if;
end;
/

-- student with books still out can't be deactivated
create or replace trigger trg_users_bu
before update of status on app_users
for each row
when (old.status = 'ACTIVE' and new.status = 'INACTIVE')
declare
    l_active number;
begin

    select count(*) into l_active from loans
     where user_id = :old.user_id and status in ('ACTIVE', 'OVERDUE');
    if l_active > 0 then
        raise_application_error(-20031,
            'Cannot deactivate user ' || :old.user_id || ': ' || l_active || ' active loan(s) not returned.');
    end if;

end;
/

-- who changed what and when for history
create or replace trigger trg_audit_loans
after insert or update on loans
for each row
when (new.source = 'SYSTEM')
declare
    l_who     varchar2(60);
    l_action  varchar2(10);
    l_old     varchar2(400);
begin
    l_who := nvl(to_char(pkg_context.get_actor), sys_context('USERENV', 'SESSION_USER'));

    if inserting then
        l_action := 'INSERT';
    else
        l_action := 'UPDATE';
        l_old := 'status=' || :old.status || ', due=' || to_char(:old.due_date, 'YYYY-MM-DD')  || ', returned=' || to_char(:old.return_date, 'YYYY-MM-DD HH24:MI');
    end if;

    insert into audit_log (table_name, record_id, action, changed_by, old_value, new_value)
    values ('LOANS', to_char(:new.loan_id), l_action, l_who, l_old, 'status=' || :new.status || ', user=' || :new.user_id || ', copy=' || :new.copy_id || ', due=' || to_char(:new.due_date, 'YYYY-MM-DD') || ', returned=' || to_char(:new.return_date, 'YYYY-MM-DD HH24:MI'));

end;
/