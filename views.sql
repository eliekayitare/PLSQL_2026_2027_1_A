-- one row per loan, with some parts of analysis needs
create or replace view v_loan_detail as
select l.loan_id, l.user_id, bc.book_id, l.copy_id,
       l.loan_date, l.due_date, l.return_date, l.status, l.source,
       to_number(to_char(l.loan_date, 'HH24'))                           as loan_hour,
       trim(to_char(l.loan_date, 'Day', 'nls_date_language=english'))    as loan_weekday,
       mod(trunc(l.loan_date) - date '2000-01-03', 7)                    as loan_dow_no,  -- 0 = Monday
       trunc(l.loan_date, 'MM')                                          as loan_month,
       case when exists (select 1 from exam_periods e
                          where trunc(l.loan_date) between e.start_date and e.end_date)
            then 1 else 0 end                                            as in_exam_period
  from loans l
  join book_copies bc on bc.copy_id = l.copy_id;

-- q1: which days and hours are busiest
create or replace view v_demand_by_weekday as
select loan_dow_no, loan_weekday, count(*) as loans,
       round(100 * count(*) / sum(count(*)) over (), 2) as pct_of_loans
  from v_loan_detail
 where source = 'IMPORTED'
 group by loan_dow_no, loan_weekday;

create or replace view v_demand_by_hour as
select loan_hour, count(*) as loans,
       round(100 * count(*) / sum(count(*)) over (), 2) as pct_of_loans
  from v_loan_detail
 where source = 'IMPORTED'
 group by loan_hour;

-- q2, exam periods compared with normal periods
create or replace view v_exam_vs_normal as
select case in_exam_period when 1 then 'Exam period' else 'Normal period' end as period_type,
       count(*)                                                   as loans,
       count(distinct trunc(loan_date))                           as borrowing_days,
       round(count(*) / count(distinct trunc(loan_date)), 1)      as loans_per_borrowing_day
  from v_loan_detail
 where source = 'IMPORTED'
 group by in_exam_period;

-- q3: most borrowed books
create or replace view v_top_books as
select book_id, count(*) as loans,
       dense_rank() over (order by count(*) desc) as rank_no
  from v_loan_detail
 group by book_id;

-- q4 who has overdue books now and what the fine is so far
create or replace view v_overdue_loans as
select l.loan_id, l.user_id, u.full_name, l.copy_id, l.due_date,
       trunc(sysdate) - trunc(l.due_date) as days_overdue,
       least((trunc(sysdate) - trunc(l.due_date))
               * (select rule_value from loan_rules where rule_key = 'FINE_PER_DAY'),
             (select rule_value from loan_rules where rule_key = 'FINE_CAP')) as fine_so_far
  from loans l
  join app_users u on u.user_id = l.user_id
 where l.source = 'SYSTEM'
   and l.status in ('ACTIVE', 'OVERDUE')
   and l.return_date is null
   and l.due_date < sysdate;

-- for q5 loans per month and base for prediction
create or replace view v_monthly_loans as
select loan_month, count(*) as loans
  from v_loan_detail
 where source = 'IMPORTED'
 group by loan_month;