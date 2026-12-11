-- pkg_services.sql

create or replace package pkg_services as
    procedure pay_fine        (p_actor_id in number, p_fine_id in number);
    procedure renew_loan      (p_actor_id in number, p_loan_id in number);
    procedure reserve_book    (p_actor_id in number, p_book_id in number);
    procedure set_user_status (p_actor_id in number, p_user_id in number, p_status in varchar2);
    procedure flag_overdue    (p_actor_id in number);
end pkg_services;
/

create or replace package body pkg_services as

    function get_rule (p_key in varchar2) return number is
        l_value number;
    begin
        select rule_value into l_value from loan_rules where rule_key = p_key;
        return l_value;
    end get_rule;

    procedure log_action (p_table in varchar2, p_record in varchar2, p_action in varchar2,
                          p_old in varchar2, p_new in varchar2) is
    begin
        insert into audit_log (table_name, record_id, action, changed_by, old_value, new_value)
        values (p_table, p_record, p_action, nvl(to_char(pkg_context.get_actor), user), p_old, p_new);
    end log_action;

    -- librarian records that a fine was paid
    procedure pay_fine (p_actor_id in number, p_fine_id in number) is
        l_status fines.status%type;
    begin
        pkg_security.require_role(p_actor_id, 'LIBRARIAN');
        pkg_context.set_actor(p_actor_id);

        begin
            select status into l_status from fines where fine_id = p_fine_id for update;
        exception
            when no_data_found then
                raise_application_error(-20040, 'Fine ' || p_fine_id || ' does not exist.');
        end;
        if l_status = 'PAID' then
            raise_application_error(-20041, 'Fine ' || p_fine_id || ' is already paid.');
        end if;

        update fines set status = 'PAID', paid_at = sysdate where fine_id = p_fine_id;
        commit;
        dbms_output.put_line('Fine ' || p_fine_id || ' marked as paid.');
    end pay_fine;

    -- rule 6: at most 2 renewals, not when the loan is late, not when another student is waiting
    procedure renew_loan (p_actor_id in number, p_loan_id in number) is
        l_loan  loans%rowtype;
        l_max   number := get_rule('MAX_RENEWALS');
        l_days  number := get_rule('RENEWAL_DAYS');
        l_book  books.book_id%type;
        l_wait  number;
        l_new   date;
    begin
        pkg_security.require_role(p_actor_id, 'LIBRARIAN');
        pkg_context.set_actor(p_actor_id);

        begin
            select * into l_loan from loans where loan_id = p_loan_id for update;
        exception
            when no_data_found then
                raise_application_error(-20042, 'Loan ' || p_loan_id || ' does not exist.');
        end;
        if l_loan.source <> 'SYSTEM' or l_loan.status <> 'ACTIVE' then
            raise_application_error(-20043,
                'Only an active loan can be renewed (status: ' || l_loan.status || ').');
        end if;
        if l_loan.due_date < sysdate then
            raise_application_error(-20043, 'A late loan cannot be renewed. Return it first.');
        end if;
        if l_loan.renewal_count >= l_max then
            raise_application_error(-20044,
                'Renewal limit reached: ' || l_loan.renewal_count || ' of ' || l_max || '.');
        end if;

        select book_id into l_book from book_copies where copy_id = l_loan.copy_id;
        select count(*) into l_wait from reservations
         where book_id = l_book and status in ('WAITING', 'READY') and user_id <> l_loan.user_id;
        if l_wait > 0 then
            raise_application_error(-20045,
                'Cannot renew: another student has reserved this book.');
        end if;

        l_new := l_loan.due_date + l_days;
        insert into renewals (loan_id, old_due_date, new_due_date, approved_by)
        values (p_loan_id, l_loan.due_date, l_new, p_actor_id);
        update loans set due_date = l_new, renewal_count = renewal_count + 1
         where loan_id = p_loan_id;

        commit;
        dbms_output.put_line('Loan ' || p_loan_id || ' renewed. New due date: '
                             || to_char(l_new, 'DD-MON-YYYY') || '.');
    end renew_loan;

    -- a student reserves a book that has no free copy
    procedure reserve_book (p_actor_id in number, p_book_id in number) is
        l_n number;
    begin
        pkg_security.require_role(p_actor_id, 'STUDENT');
        pkg_context.set_actor(p_actor_id);

        select count(*) into l_n from books where book_id = p_book_id;
        if l_n = 0 then
            raise_application_error(-20046, 'Book ' || p_book_id || ' does not exist.');
        end if;

        select count(*) into l_n from book_copies
         where book_id = p_book_id and status = 'AVAILABLE';
        if l_n > 0 then
            raise_application_error(-20047,
                'A copy of this book is available now. Ask a librarian to issue it.');
        end if;

        select count(*) into l_n from reservations
         where book_id = p_book_id and user_id = p_actor_id and status in ('WAITING', 'READY');
        if l_n > 0 then
            raise_application_error(-20048, 'You already have a reservation for this book.');
        end if;

        insert into reservations (book_id, user_id) values (p_book_id, p_actor_id);
        log_action('RESERVATIONS', to_char(p_book_id), 'INSERT', null,
                   'book=' || p_book_id || ', user=' || p_actor_id);
        commit;
        dbms_output.put_line('Book ' || p_book_id || ' reserved.');
    end reserve_book;

    -- admin switches an account on or off
    procedure set_user_status (p_actor_id in number, p_user_id in number, p_status in varchar2) is
        l_old app_users.status%type;
    begin
        pkg_security.require_role(p_actor_id, 'ADMIN');
        pkg_context.set_actor(p_actor_id);

        if p_status not in ('ACTIVE', 'INACTIVE') then
            raise_application_error(-20049, 'Status must be ACTIVE or INACTIVE.');
        end if;
        begin
            select status into l_old from app_users where user_id = p_user_id for update;
        exception
            when no_data_found then
                raise_application_error(-20010, 'User ' || p_user_id || ' does not exist.');
        end;

        update app_users set status = p_status where user_id = p_user_id;
        log_action('APP_USERS', to_char(p_user_id), 'UPDATE', 'status=' || l_old, 'status=' || p_status);
        commit;
        dbms_output.put_line('User ' || p_user_id || ' is now ' || p_status || '.');
    end set_user_status;

    -- marks late loans as OVERDUE and alerts the student
    procedure flag_overdue (p_actor_id in number) is
        cursor c_late is
            select loan_id, user_id, due_date from loans
             where source = 'SYSTEM' and status = 'ACTIVE' and due_date < sysdate
               for update;
        l_count pls_integer := 0;
    begin
        pkg_security.require_role(p_actor_id, 'ADMIN', 'LIBRARIAN');
        pkg_context.set_actor(p_actor_id);

        for r in c_late loop
            update loans set status = 'OVERDUE' where current of c_late;
            insert into notifications (user_id, loan_id, type, message)
            values (r.user_id, r.loan_id, 'OVERDUE', 'Loan ' || r.loan_id || ' was due on ' || to_char(r.due_date, 'DD-MON-YYYY') || ' and is now overdue.');
            l_count := l_count + 1;
        end loop;

        commit;
        dbms_output.put_line(l_count || ' loan(s) marked overdue.');
    end flag_overdue;

end pkg_services;
/

-- history for fines
create or replace trigger trg_audit_fines
after update on fines
for each row
declare
    l_who varchar2(60);
begin
    l_who := nvl(to_char(pkg_context.get_actor), sys_context('USERENV', 'SESSION_USER'));
    insert into audit_log (table_name, record_id, action, changed_by, old_value, new_value)
    values ('FINES', to_char(:new.fine_id), 'UPDATE', l_who,
            'status=' || :old.status,
            'status=' || :new.status || ', amount=' || :new.amount);
end;
/

-- when book comes back, the first waiting student gets it held and is told

create or replace trigger trg_loans_reserve_au
after update of return_date on loans
for each row
when (old.return_date is null and new.return_date is not null and new.source = 'SYSTEM')
declare
    l_book  number;
    l_res   number;
    l_user  number;
begin

    select book_id into l_book from book_copies where copy_id = :new.copy_id;
    select min(reservation_id) into l_res from reservations
     where book_id = l_book and status = 'WAITING';
    if l_res is not null then
        select user_id into l_user from reservations where reservation_id = l_res;
        update reservations set status = 'READY' where reservation_id = l_res;
        insert into notifications (user_id, loan_id, type, message)
        values (l_user, null, 'RESERVATION_READY', 'Book ' || l_book || ' is back and is being held for you.');
    end if;

end;
/