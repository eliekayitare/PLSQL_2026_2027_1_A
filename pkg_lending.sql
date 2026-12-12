create or replace package pkg_context as
    procedure set_actor (p_user_id in number);
    function  get_actor return number;
end pkg_context;

/


create or replace package body pkg_context as
    g_actor number;

    procedure set_actor (p_user_id in number) is
    begin
        g_actor := p_user_id;
    end set_actor;

    function get_actor return number is
    begin
        return g_actor;
    end get_actor;
end pkg_context;
/

create or replace package pkg_lending as
    procedure issue_book  (p_actor_id in number, p_student_id in number, p_copy_id in number);
    procedure return_book (p_actor_id in number, p_loan_id in number);
end pkg_lending;
/


create or replace package body pkg_lending as


    function get_rule (p_key in varchar2) return number is
        l_value number;
    begin
        select rule_value into l_value from loan_rules where rule_key = p_key;
        return l_value;
    end get_rule;

    procedure issue_book (p_actor_id in number, p_student_id in number, p_copy_id in number) is
        l_max      number := get_rule('MAX_ACTIVE_LOANS');
        l_active   number;
        l_overdue  number;
        l_unpaid   number;
        l_status   book_copies.status%type;
        l_loan_id  loans.loan_id%type;
        l_due      loans.due_date%type;
        l_book     book_copies.book_id%type;
        l_held     number;
    begin
        pkg_security.require_role(p_actor_id, 'LIBRARIAN');
        pkg_context.set_actor(p_actor_id);

        pkg_security.require_active(p_student_id);
        if pkg_security.get_role(p_student_id) <> 'STUDENT' then
            raise_application_error(-20013,
                'User ' || p_student_id || ' is not a student and cannot borrow.');
        end if;

        -- rule 1: at most 5 active loans

        select count(*) into l_active from loans
         where user_id = p_student_id and status in ('ACTIVE', 'OVERDUE');
        if l_active >= l_max then
            raise_application_error(-20020,
                'Borrowing limit reached: ' || l_active || ' of ' || l_max || ' active loans.');
        end if;

        -- rule 3: no overdue book and no unpaid fine
        select count(*) into l_overdue from loans
         where user_id = p_student_id and status in ('ACTIVE', 'OVERDUE')
           and return_date is null and due_date < sysdate;
        if l_overdue > 0 then
            raise_application_error(-20021,
                'Student ' || p_student_id || ' has an overdue book. Return it before borrowing.');
        end if;

        select count(*) into l_unpaid
          from fines f join loans l on l.loan_id = f.loan_id
         where l.user_id = p_student_id and f.status = 'UNPAID';
        if l_unpaid > 0 then
            raise_application_error(-20022,
                'Student ' || p_student_id || ' has an unpaid fine. Pay it before borrowing.');
        end if;

        -- rule 4: the copy must be free 
        begin
            select status into l_status from book_copies where copy_id = p_copy_id for update;
        exception
            when no_data_found then
                raise_application_error(-20023, 'Copy ' || p_copy_id || ' does not exist.');
        end;
        if l_status <> 'AVAILABLE' then
            raise_application_error(-20024,
                'Copy ' || p_copy_id || ' is not available (status: ' || l_status || ').');
        end if;

        -- rule 5: book held for another student cannot be lent to someone else
        select book_id into l_book from book_copies where copy_id = p_copy_id;
        select count(*) into l_held from reservations
         where book_id = l_book and status = 'READY' and user_id <> p_student_id;
        if l_held > 0 then
            raise_application_error(-20027, 'Book ' || l_book || ' is held for another student.');
        end if;

        -- due date is filled in by the trigger (rule 2)
        insert into loans (copy_id, user_id, issued_by, loan_date, status, source)
        values (p_copy_id, p_student_id, p_actor_id, sysdate, 'ACTIVE', 'SYSTEM')
        returning loan_id, due_date into l_loan_id, l_due;

        -- the holder has the book now, so the reservation is done
        update reservations set status = 'FULFILLED'
         where book_id = l_book and user_id = p_student_id and status = 'READY';

        commit;
        dbms_output.put_line('Loan ' || l_loan_id || ' issued. Due on ' || to_char(l_due, 'DD-MON-YYYY') || '.');
    end issue_book;

    procedure return_book (p_actor_id in number, p_loan_id in number) is
        l_status  loans.status%type;
        l_fine    fines.amount%type;
    begin
        pkg_security.require_role(p_actor_id, 'LIBRARIAN');
        pkg_context.set_actor(p_actor_id);

        begin
            select status into l_status from loans where loan_id = p_loan_id for update;
        exception
            when no_data_found then
                raise_application_error(-20025, 'Loan ' || p_loan_id || ' does not exist.');
        end;
        if l_status not in ('ACTIVE', 'OVERDUE') then
            raise_application_error(-20026,
                'Loan ' || p_loan_id || ' cannot be returned (status: ' || l_status || ').');
        end if;

        -- the trigger sets the status, frees the copy and works out any fine
        update loans set return_date = sysdate where loan_id = p_loan_id;

        select max(amount) into l_fine from fines where loan_id = p_loan_id;
        commit;
        if l_fine is null then
            dbms_output.put_line('Loan ' || p_loan_id || ' returned on time. No fine.');
        else
            dbms_output.put_line('Loan ' || p_loan_id || ' returned late. Fine: ' || l_fine || '.');
        end if;
    end return_book;

end pkg_lending;

/
show errors