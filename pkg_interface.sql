create or replace package pkg_interface as
  procedure help;
  procedure my_loans(p_user_id number);
  procedure find_book(p_book_id number);
  procedure issue(p_actor_id number, p_student_id number, p_copy_id number);
  procedure give_back(p_actor_id number, p_loan_id number);
  procedure renew(p_actor_id number, p_loan_id number);
  procedure reserve(p_actor_id number, p_book_id number);
  procedure pay(p_actor_id number, p_fine_id number);
  procedure overdue_report(p_actor_id number);
  procedure demand_report(p_actor_id number);
end pkg_interface;
/

create or replace package body pkg_interface as
  procedure refused(p_text varchar2) is
  begin
    dbms_output.put_line('REFUSED: ' || regexp_replace(p_text, '^ORA-\d+: ', ''));
  end;

  procedure help is
  begin
    dbms_output.put_line('CAMPUS LIBRARY - what you can do');
    dbms_output.put_line('  my_loans(user)      see your latest loans');
    dbms_output.put_line('  find_book(book)                see copies of a book and their status');
    dbms_output.put_line('  issue(actor, student, copy)   lend a copy (librarian)');
    dbms_output.put_line('  give_back(actor, loan)        return book (librarian)');
    dbms_output.put_line('  renew(actor, loan)           extend  loan');
    dbms_output.put_line('  reserve(actor, book)         reserve  book');
    dbms_output.put_line('  pay(actor, fine)      pay fine');
    dbms_output.put_line('  overdue_report(actor)       late loans (librarian or admin)');
    dbms_output.put_line('  demand_report(actor)        demand and forecast (librarian or admin)');
  end;

  procedure my_loans(p_user_id number) is
    v_found number := 0;
  begin
    pkg_security.require_active(p_user_id);
    dbms_output.put_line('Latest loans of user ' || p_user_id);
    for r in (select loan_id, copy_id, loan_date, due_date, status
              from loans
              where user_id = p_user_id
              order by loan_date desc
              fetch first 10 rows only) loop
      v_found := v_found + 1;
      dbms_output.put_line('  loan ' || r.loan_id || ', copy ' || r.copy_id || ', taken ' || to_char(r.loan_date, 'YYYY-MM-DD') || ', due ' || to_char(r.due_date, 'YYYY-MM-DD') || ', ' || r.status);
    end loop;
    if v_found = 0 then
      dbms_output.put_line('  no loans found');
    end if;
  exception
    when others then refused(sqlerrm);
  end;

  procedure find_book(p_book_id number) is
    v_found number := 0;
  begin
    dbms_output.put_line('Copies of book ' || p_book_id);
    for r in (select copy_id, status from book_copies
              where book_id = p_book_id
              order by copy_id) loop
      v_found := v_found + 1;
      dbms_output.put_line('  copy ' || r.copy_id || ' is ' || r.status);
    end loop;
    if v_found = 0 then
      dbms_output.put_line('  no such book');
    end if;
  end;

  procedure issue(p_actor_id number, p_student_id number, p_copy_id number) is
  begin
    pkg_lending.issue_book(p_actor_id, p_student_id, p_copy_id);
    dbms_output.put_line('Done: copy ' || p_copy_id || ' lent to user ' || p_student_id);
  exception
    when others then refused(sqlerrm);
  end;

  procedure give_back(p_actor_id number, p_loan_id number) is
  begin
    pkg_lending.return_book(p_actor_id, p_loan_id);
    dbms_output.put_line('Done: loan ' || p_loan_id || ' returned');
  exception
    when others then refused(sqlerrm);
  end;

  procedure renew(p_actor_id number, p_loan_id number) is
  begin
    pkg_services.renew_loan(p_actor_id, p_loan_id);
    dbms_output.put_line('Done: loan ' || p_loan_id || ' renewed');
  exception
    when others then refused(sqlerrm);
  end;

  procedure reserve(p_actor_id number, p_book_id number) is
  begin
    pkg_services.reserve_book(p_actor_id, p_book_id);
    dbms_output.put_line('Done: book ' || p_book_id || ' reserved');
  exception
    when others then refused(sqlerrm);
  end;

  procedure pay(p_actor_id number, p_fine_id number) is
  begin
    pkg_services.pay_fine(p_actor_id, p_fine_id);
    dbms_output.put_line('Done: fine ' || p_fine_id || ' paid');
  exception
    when others then refused(sqlerrm);
  end;

  procedure overdue_report(p_actor_id number) is
    v_found number := 0;
  begin
    pkg_security.require_role(p_actor_id, 'LIBRARIAN', 'ADMIN');
    dbms_output.put_line('Overdue loans');
    for r in (select user_id, full_name, days_overdue, fine_so_far
              from v_overdue_loans) loop
      v_found := v_found + 1;
      dbms_output.put_line('  ' || r.full_name || ' (user ' || r.user_id || '): ' || r.days_overdue || ' days late, fine so far ' || r.fine_so_far);
    end loop;
    if v_found = 0 then
      dbms_output.put_line('  none');
    end if;
  exception
    when others then refused(sqlerrm);
  end;

  procedure demand_report(p_actor_id number) is
  begin
    pkg_security.require_role(p_actor_id, 'LIBRARIAN', 'ADMIN');

    dbms_output.put_line('Loans per weekday');
    for r in (select loan_weekday, loans from v_demand_by_weekday
              order by loans desc) loop
      dbms_output.put_line('  ' || rpad(r.loan_weekday, 10) || r.loans);
    end loop;

    dbms_output.put_line('Loans per borrowing day: exam vs normal');
    for r in (select period_type, loans_per_borrowing_day from v_exam_vs_normal) loop
      dbms_output.put_line('  ' || rpad(r.period_type, 15) || r.loans_per_borrowing_day);
    end loop;
-- only latest saved forecast
    for r in (select target_month, method, predicted from v_forecast
              order by created_at desc
              fetch first 1 rows only) loop
      dbms_output.put_line('Forecast for ' || to_char(r.target_month, 'YYYY-MM') || ': ' || r.predicted || ' loans (' || r.method || ')');
    end loop;
  exception
    when others then refused(sqlerrm);
  end;

end pkg_interface;
/
show errors