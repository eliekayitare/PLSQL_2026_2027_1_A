select t.table_name,
       count(case when c.constraint_type = 'P' then 1 end) as primary_keys,
       count(case when c.constraint_type = 'R' then 1 end) as foreign_keys,
       count(case when c.constraint_type = 'U' then 1 end) as unique_keys,
       count(case when c.constraint_type = 'C' and c.search_condition_vc not like '%IS NOT NULL' then 1 end) as check_rules
from user_tables t
left join user_constraints c on c.table_name = t.table_name
group by t.table_name
order by t.table_name;
