-- test_services.sql
set serveroutput on

-- 1. a student cannot pay a fine, the librarian can, and it cannot be paid twice
begin pkg_services.pay_fine(1340, 1);
exception when others then dbms_output.put_line('1a. ' || sqlerrm); end;
/
begin pkg_services.pay_fine(9000001, 1); end;
/
begin pkg_services.pay_fine(9000001, 1);
exception when others then dbms_output.put_line('1b. ' || sqlerrm); end;
/

-- 2. 747 can borrow again; two renewals work, the third is refused
declare l_copy number; l_loan number;
begin
    select min(copy_id) into l_copy from book_copies where status = 'AVAILABLE';
    pkg_lending.issue_book(9000001, 747, l_copy);
    select loan_id into l_loan from loans
     where user_id = 747 and status = 'ACTIVE' and source = 'SYSTEM';
    pkg_services.renew_loan(9000001, l_loan);
    pkg_services.renew_loan(9000001, l_loan);
    pkg_services.renew_loan(9000001, l_loan);
exception when others then dbms_output.put_line('2. ' || sqlerrm);
end;
/
declare l_loan number;
begin
    select loan_id into l_loan from loans
     where user_id = 747 and status = 'ACTIVE' and source = 'SYSTEM';
    pkg_lending.return_book(9000001, l_loan);
end;
/

-- 3. 747 borrows again, 1340 reserves that book, renewing is now refused,
--    then the return puts the reservation on hold for 1340
declare l_copy number; l_loan number; l_book number;
begin
    select min(copy_id) into l_copy from book_copies where status = 'AVAILABLE';
    pkg_lending.issue_book(9000001, 747, l_copy);
    select l.loan_id, bc.book_id into l_loan, l_book
      from loans l join book_copies bc on bc.copy_id = l.copy_id
     where l.user_id = 747 and l.status = 'ACTIVE' and l.source = 'SYSTEM';
    pkg_services.reserve_book(1340, l_book);
    begin
        pkg_services.reserve_book(1340, l_book);
    exception when others then dbms_output.put_line('3a. ' || sqlerrm);
    end;
    begin
        pkg_services.renew_loan(9000001, l_loan);
    exception when others then dbms_output.put_line('3b. ' || sqlerrm);
    end;
    pkg_lending.return_book(9000001, l_loan);
end;
/

-- 4. reserving a book that has a free copy is refused
declare l_book number;
begin
    select min(book_id) into l_book from book_copies where status = 'AVAILABLE';
    pkg_services.reserve_book(1340, l_book);
exception when others then dbms_output.put_line('4. ' || sqlerrm);
end;
/

-- Inactive account cannot act, and only admin can change accounts

declare l_book number;
begin
    select min(book_id) into l_book from book_copies;
    pkg_services.reserve_book(9000003, l_book);
exception when others then dbms_output.put_line('5a. ' || sqlerrm);
end;
/
begin pkg_services.set_user_status(9000001, 1340, 'INACTIVE');
exception when others then dbms_output.put_line('5b. ' || sqlerrm); end;
/

-- Account with book still out can't be deactivated; after the return it can
declare l_copy number; l_loan number;
begin
    select max(copy_id) into l_copy from book_copies where status = 'AVAILABLE';
    pkg_lending.issue_book(9000001, 747, l_copy);
    begin
        pkg_services.set_user_status(9000002, 747, 'INACTIVE');
    exception when others then dbms_output.put_line('6a. ' || sqlerrm);
    end;
    select loan_id into l_loan from loans
     where user_id = 747 and status = 'ACTIVE' and source = 'SYSTEM';
    pkg_lending.return_book(9000001, l_loan);
    pkg_services.set_user_status(9000002, 747, 'INACTIVE');
    pkg_services.set_user_status(9000002, 747, 'ACTIVE');
end;
/

-- Nothing is late yet, so nothing is flagged
begin pkg_services.flag_overdue(9000001); end;
/

-- results
select fine_id, loan_id, amount, status from fines;
select reservation_id, book_id, user_id, status from reservations;
select loan_id, user_id, due_date, renewal_count, status
  from loans where source = 'SYSTEM' order by loan_id;
select renewal_id, loan_id, old_due_date, new_due_date, approved_by from renewals;
select type, user_id, message from notifications order by notification_id;