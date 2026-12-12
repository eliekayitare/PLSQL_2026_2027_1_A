-- Loads the borrowing CSV (through ext_borrowing) into the real tables.
-- Good rows become archived loans; bad rows are kept in stg_rejected_rows with a reason.

create or replace package pkg_data_load as
    procedure load_borrowing (p_actor_id in number);
    procedure print_report (p_run_id in number default null);
    procedure clear_import (p_actor_id in number);   -- for development only: undoes a load so I can run it again
end pkg_data_load;
/

create or replace package body pkg_data_load as

    type t_num_tab  is table of number         index by pls_integer;
    type t_date_tab is table of date           index by pls_integer;
    type t_text_tab is table of varchar2(200)  index by pls_integer;
    type t_flag_tab is table of boolean        index by varchar2(120);
    type t_map_tab  is table of number         index by varchar2(40);
    type t_raw_tab  is table of ext_borrowing%rowtype;

    -- these two give back null instead of crashing when the text isn't a valid number or date,
    -- so the main loop can decide what to do with the row
    function to_num (p_text in varchar2) return number is
    begin
        return to_number(trim(p_text));
    exception
        when others then return null;
    end to_num;

    function to_dt (p_text in varchar2) return date is
    begin
        return to_date(trim(p_text), 'MM/DD/YYYY');
    exception
        when others then return null;
    end to_dt;

    procedure load_borrowing (p_actor_id in number) is
        cursor c_raw is select * from ext_borrowing;
        l_raw        t_raw_tab;
        l_run        number;
        l_read       pls_integer := 0;
        l_old        number;
        l_cat        number;
        l_loan_days  number;
        l_exam_days  number;
        l_key        varchar2(120);
        l_reason     varchar2(200);
        l_date       date;
        l_user       number;
        l_book       number;
        l_exam       number;
        l_hour       number;
        n            pls_integer;
        l_loaded     pls_integer;
        l_rejected   pls_integer;
        l_seen       t_flag_tab;
        l_seen_u     t_flag_tab;
        l_seen_b     t_flag_tab;
        l_copy_of    t_map_tab;
        -- rows that passed every check
        g_date  t_date_tab;  g_user  t_num_tab;  g_book  t_num_tab;
        g_exam  t_num_tab;   g_hour  t_num_tab;  g_copy  t_num_tab;
        g_ldate t_date_tab;  g_due   t_date_tab;
        -- each user and book once, plus the copy made for each book
        u_id t_num_tab;  b_id t_num_tab;  c_id t_num_tab;
        -- rows that failed: I keep the original text and the reason it was refused
        r_date t_text_tab;  r_user t_text_tab;  r_book  t_text_tab;  r_exam   t_text_tab;
        r_hour t_text_tab;  r_dow  t_text_tab;  r_month t_text_tab;  r_reason t_text_tab;
    begin
        -- loading data is an admin job
        pkg_security.require_role(p_actor_id, 'ADMIN');

        -- don't load the same data twice
        select count(*) into l_old from loans where source = 'IMPORTED';
        if l_old > 0 then
            raise_application_error(-20001,
                'Borrowing data is already loaded. Run clear_import first to load it again.');
        end if;

        -- read the loan lengths from loan_rules instead of hard-coding them
        select rule_value into l_loan_days from loan_rules where rule_key = 'LOAN_DAYS';
        select rule_value into l_exam_days from loan_rules where rule_key = 'EXAM_LOAN_DAYS';
        select category_id into l_cat from categories where category_name = 'Uncategorised';

        insert into load_report (notes) values ('Borrowing load from ext_borrowing')
        returning run_id into l_run;

        -- step 1: read the raw rows 2,000 at a time and check each one.
        -- The first check that fails gives the reason; a row with no reason is good.
        open c_raw;
        loop
            fetch c_raw bulk collect into l_raw limit 2000;
            exit when l_raw.count = 0;

            for i in 1 .. l_raw.count loop
                l_read := l_read + 1;
                l_user := to_num(l_raw(i).user_id);
                l_book := to_num(l_raw(i).book_id);
                l_date := to_dt(l_raw(i).borrow_date);
                l_exam := to_num(l_raw(i).exam_period);
                l_hour := to_num(l_raw(i).hour_of_day);
                l_reason := null;

                if l_raw(i).user_id is null then
                    l_reason := 'Missing user_id';
                elsif l_user is null then
                    l_reason := 'user_id is not a number';
                elsif l_book is null then
                    l_reason := 'Missing or invalid book_id';
                elsif l_date is null then
                    l_reason := 'Missing or invalid borrow_date';
                elsif l_exam is null or l_exam not in (0, 1) then
                    l_reason := 'exam_period must be 0 or 1';
                elsif l_hour is null or l_hour not between 0 and 23 then
                    l_reason := 'hour_of_day must be 0 to 23';
                elsif l_date > sysdate then
                    l_reason := 'borrow_date is in the future';
                else
                    -- same user, book, day and hour as a row I've already seen = duplicate
                    l_key := l_user || '|' || l_book || '|' || to_char(l_date, 'YYYYMMDD') || '|' || l_hour;
                    if l_seen.exists(l_key) then
                        l_reason := 'Duplicate of an earlier row';
                    else
                        l_seen(l_key) := true;
                    end if;
                end if;

                if l_reason is null then
                    n := g_date.count + 1;
                    g_date(n) := l_date;  g_user(n) := l_user;  g_book(n) := l_book;
                    g_exam(n) := l_exam;  g_hour(n) := l_hour;
                else
                    n := r_date.count + 1;
                    r_date(n)  := l_raw(i).borrow_date;  r_user(n)   := l_raw(i).user_id;
                    r_book(n)  := l_raw(i).book_id;      r_exam(n)   := l_raw(i).exam_period;
                    r_hour(n)  := l_raw(i).hour_of_day;  r_dow(n)    := l_raw(i).day_of_week;
                    r_month(n) := l_raw(i).month_no;     r_reason(n) := l_reason;
                end if;
            end loop;
        end loop;
        close c_raw;

        -- step 2: pull out each user and each book only once
        for i in 1 .. g_user.count loop
            if not l_seen_u.exists(to_char(g_user(i))) then
                l_seen_u(to_char(g_user(i))) := true;
                u_id(u_id.count + 1) := g_user(i);
            end if;
            if not l_seen_b.exists(to_char(g_book(i))) then
                l_seen_b(to_char(g_book(i))) := true;
                b_id(b_id.count + 1) := g_book(i);
            end if;
        end loop;

        -- step 3: the dataset only has ids, so create placeholder users and books,
        -- with one copy for every book
        forall i in 1 .. u_id.count
            insert into app_users (user_id, full_name, role_id)
            values (u_id(i), 'Student ' || u_id(i), 1);

        forall i in 1 .. b_id.count
            insert into books (book_id, title, category_id)
            values (b_id(i), 'Book ' || b_id(i), l_cat);

        forall i in 1 .. b_id.count
            insert into book_copies (book_id) values (b_id(i))
            returning copy_id bulk collect into c_id;

        -- remember which copy belongs to which book
        for i in 1 .. b_id.count loop
            l_copy_of(to_char(b_id(i))) := c_id(i);
        end loop;

        -- step 4: for each loan, find its copy, add the hour to the loan date,
        -- and work out the due date (shorter during exam periods)
        for i in 1 .. g_date.count loop
            g_copy(i)  := l_copy_of(to_char(g_book(i)));
            g_ldate(i) := g_date(i) + g_hour(i) / 24;
            g_due(i)   := g_ldate(i) + case when g_exam(i) = 1 then l_exam_days else l_loan_days end;
        end loop;

        -- imported loans are history, so they go in as ARCHIVED
        forall i in 1 .. g_date.count
            insert into loans (copy_id, user_id, loan_date, due_date, status, source)
            values (g_copy(i), g_user(i), g_ldate(i), g_due(i), 'ARCHIVED', 'IMPORTED');

        -- step 5: save the rejected rows with their reason, so nothing disappears quietly
        forall i in 1 .. r_date.count
            insert into stg_rejected_rows
                (run_id, raw_borrow_date, raw_user_id, raw_book_id, raw_exam_period,
                 raw_hour_of_day, raw_day_of_week, raw_month, reject_reason)
            values
                (l_run, r_date(i), r_user(i), r_book(i), r_exam(i),
                 r_hour(i), r_dow(i), r_month(i), r_reason(i));

        -- step 6: fill in the totals on the report and note the load in the audit log
        l_loaded   := g_date.count;
        l_rejected := r_date.count;

        update load_report
           set finished_at = systimestamp, rows_read = l_read,
               rows_loaded = l_loaded, rows_rejected = l_rejected
         where run_id = l_run;

        insert into audit_log (table_name, record_id, action, changed_by, new_value)
        values ('LOANS', to_char(l_run), 'DECISION', sys_context('USERENV', 'SESSION_USER'),
                'Load run ' || l_run || ': ' || l_loaded || ' loaded, ' || l_rejected || ' rejected');

        commit;
        dbms_output.put_line('Load run ' || l_run || ' finished. Run print_report to see the result.');
    exception
        -- if anything goes wrong, undo the whole load and pass the error on
        when others then
            rollback;
            raise;
    end load_borrowing;

    -- prints the report for a given run, or for the latest run if none is given
    procedure print_report (p_run_id in number default null) is
        l_run  number;
        l_row  load_report%rowtype;
    begin
        select nvl(p_run_id, max(run_id)) into l_run from load_report;
        if l_run is null then
            raise_application_error(-20002, 'No load run found. Run load_borrowing first.');
        end if;
        select * into l_row from load_report where run_id = l_run;

        dbms_output.put_line('LOAD REPORT, run ' || l_row.run_id);
        dbms_output.put_line('Rows read     : ' || l_row.rows_read);
        dbms_output.put_line('Rows loaded   : ' || l_row.rows_loaded);
        dbms_output.put_line('Rows rejected : ' || l_row.rows_rejected);
        dbms_output.put_line('Rejected by reason:');
        for r in (select reject_reason, count(*) as n
                    from stg_rejected_rows
                   where run_id = l_run
                   group by reject_reason
                   order by n desc) loop
            dbms_output.put_line('  ' || rpad(r.reject_reason, 35) || r.n);
        end loop;
    end print_report;

    -- for development only: removes the imported loans and everything the load created,
    -- so load_borrowing can be run again from a clean start
    procedure clear_import (p_actor_id in number) is
    begin
        pkg_security.require_role(p_actor_id, 'ADMIN');

        delete from stg_rejected_rows;
        delete from load_report;
        delete from loans where source = 'IMPORTED';
        delete from book_copies where copy_id not in (select copy_id from loans);
        delete from books where book_id not in (select book_id from book_copies);
        delete from app_users where role_id = 1 and user_id not in (select user_id from loans);
        commit;
    end clear_import;

end pkg_data_load;
/
show errors