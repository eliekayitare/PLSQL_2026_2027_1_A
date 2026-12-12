set serveroutput on


declare
  v_student number;
  v_copy    number;
  v_book    number;
  v_loan    number;
  v_librarian constant number := 9000001;

begin
  select min(user_id) into v_student from app_users
   where status = 'ACTIVE' and user_id < 9000000;
  select min(copy_id) into v_copy from book_copies where status = 'AVAILABLE';
  select book_id into v_book from book_copies where copy_id = v_copy;

  dbms_output.put_line('--- 1. look at the book');
  pkg_interface.find_book(v_book);

  dbms_output.put_line('--- 2. lend it');
  pkg_interface.issue(v_librarian, v_student, v_copy);
  select max(loan_id) into v_loan from loans
   where user_id = v_student and copy_id = v_copy and status = 'ACTIVE';

  dbms_output.put_line('--- 3. lend the same copy again (must be refused)');
  pkg_interface.issue(v_librarian, v_student, v_copy);

  dbms_output.put_line('--- 4. student sees the loan');
  pkg_interface.my_loans(v_student);

  dbms_output.put_line('--- 5. student tries to lend a book (must be refused)');
  pkg_interface.issue(v_student, v_student, v_copy);

  dbms_output.put_line('--- 6. renew');
  pkg_interface.renew(v_librarian, v_loan);


  dbms_output.put_line('--- 7. return');
  pkg_interface.give_back(v_librarian, v_loan);


  dbms_output.put_line('--- 8. final state');
  pkg_interface.find_book(v_book);
  pkg_interface.my_loans(v_student);
end;
/