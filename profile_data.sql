-- counts the data problems in the raw CSV before any cleaning
with p as (
    select e.*,
           case when validate_conversion(borrow_date as date, 'MM/DD/YYYY') = 1
                then to_date(borrow_date, 'MM/DD/YYYY') end as d
    from ext_borrowing e
)

select 'missing user_id' as issue, count(*) as n from p where user_id is null
union all
select 'non-numeric user_id', count(*) from p
 where user_id is not null and validate_conversion(user_id as number) = 0
union all
select 'missing or non-numeric book_id', count(*) from p
 where book_id is null or validate_conversion(book_id as number) = 0
union all
select 'bad or missing date', count(*) from p where d is null
union all
select 'exam_period not 0 or 1', count(*) from p
 where nvl(exam_period, 'x') not in ('0', '1')
union all
select 'hour not 0-23', count(*) from p
 where nvl(case when validate_conversion(hour_of_day as number) = 1
                then to_number(hour_of_day) end, -1) not between 0 and 23
union all
select 'day_of_week differs from date', count(*) from p
 where d is not null and upper(trim(day_of_week)) <> upper(trim(to_char(d, 'FMDay', 'nls_date_language=english')))
union all
select 'month differs from date', count(*) from p
 where d is not null  and nvl(case when validate_conversion(month_no as number) = 1
        then to_number(month_no) end, -1) <> extract(month from d)
union all
select 'dated in the future', count(*) from p where d > sysdate
union all

select 'extra duplicate rows', nvl(sum(c - 1), 0)
from (select count(*) as c from ext_borrowing
      group by borrow_date, user_id, book_id, exam_period, hour_of_day, day_of_week, month_no
      having count(*) > 1);