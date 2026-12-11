SET SERVEROUTPUT ON

-- Librarian issues book to student 1340
declare l_copy number;
begin

    select min(copy_id) into l_copy from book_copies where status = 'AVAILABLE';
    pkg_lending.issue_book(9000001, 1340, l_copy);
end;


/

-- Same copy to another student; must fail
declare l_copy number;
begin
    select copy_id into l_copy from loans
     where loan_id = (select max(loan_id) from loans where source = 'SYSTEM');
    pkg_lending.issue_book(9000001, 747, l_copy);
exception when others then dbms_output.put_line('2. ' || sqlerrm);
end;

/

-- Student tries to issue book; must fail
declare l_copy number;
begin
    select min(copy_id) into l_copy from book_copies where status = 'AVAILABLE';
    pkg_lending.issue_book(1340, 747, l_copy);
exception when others then dbms_output.put_line('3. ' || sqlerrm);
end;
/

-- Return the first loan on time
declare l_loan number;
begin
    select max(loan_id) into l_loan from loans where source = 'SYSTEM';
    pkg_lending.return_book(9000001, l_loan);
end;
/

-- Issue to student 747, backdate it so it is 16 days late, then return it
declare l_copy number; l_loan number;
begin
    select min(copy_id) into l_copy from book_copies where status = 'AVAILABLE';
    pkg_lending.issue_book(9000001, 747, l_copy);
    select max(loan_id) into l_loan from loans where source = 'SYSTEM';
    update loans set loan_date = sysdate - 30, due_date = sysdate - 16 where loan_id = l_loan;
    pkg_lending.return_book(9000001, l_loan);
end;
/

-- student 747 now has unpaid fine; a new loan must fail
declare l_copy number;
begin
    select min(copy_id) into l_copy from book_copies where status = 'AVAILABLE';
    pkg_lending.issue_book(9000001, 747, l_copy);
exception when others then dbms_output.put_line('6. ' || sqlerrm);
end;
/

-- results

select loan_id, user_id, copy_id, due_date, return_date, status
  from loans where source = 'SYSTEM' order by loan_id;
select fine_id, loan_id, amount, status from fines;
select type, message from notifications;
select action, changed_by, new_value from audit_log
 where table_name = 'LOANS' and action in ('INSERT', 'UPDATE') order by audit_id;