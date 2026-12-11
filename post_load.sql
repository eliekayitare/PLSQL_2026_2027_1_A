-- 1. did the load land in the right tables?
select 'app_users' as tbl, count(*) as n from app_users
union all select 'books', count(*) from books
union all select 'book_copies',  count(*) from book_copies
union all select 'loans',  count(*) from loans
union all select 'stg_rejected_rows', count(*) from stg_rejected_rows;

-- 2. exam periods: a new period starts when the exam-flagged dates have a gap of more than 7 days
insert into exam_periods (start_date, end_date)
with d as (

    select distinct
           case when validate_conversion(borrow_date as date, 'MM/DD/YYYY') = 1
                then to_date(borrow_date, 'MM/DD/YYYY') end as dt
    from ext_borrowing
    where exam_period = '1'
),
g as (
    select dt,
           case when dt - lag(dt) over (order by dt) > 7 then 1 else 0 end as new_grp
    from d
    where dt is not null
),
s as (
    
    select dt, sum(new_grp) over (order by dt) as grp from g
)
select min(dt), max(dt) from s group by grp;


commit;

select period_id, start_date, end_date from exam_periods order by start_date;