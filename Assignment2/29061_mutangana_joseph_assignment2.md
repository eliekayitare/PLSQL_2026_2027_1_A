# PL/SQL ASSIGNMENT 2 APPROACH

---

## TASK A: SQL RECAP


I used the `select` command to specify the columns I need as output. I used different functions: `count()` helped to count total items, ``
`sum()` helped to get total salary, `avg()` helped to get average salary of employees, `round()` helped to make 2 decimal places, `nvl()` to provide 0 as value where result were null, `LEFT JOIN` to keep all `departments`, a `SUBQUERY` in select section to provide total count of courses, then `ORDER BY DESC` to sort total salary in descending order. I used `departments`, `courses`, and `employees` tables to fetch aquired data.

I also used `GROUP BY` and `HAVING` clause on `Task A: (b)`, to filter group and filter groups.


### Challenges I faced on TASK A

I struggled to know where I would put correlated subquery, because I didn't know I can even decide what coulmn I want in select sesction.

#### Lesson I learned

I learned that suquery can even go in select section to aliase a new column.

### Why joining `EMPLOYEES` and `COURSES` to `DEPARTMENTS` in the same query would give wrong counts?


Joining those tables results in wrong counts because the tables have many to many relation ship, and more you combine them, more repeatdly data being counted.

That is why counting, summing up and average from those three combined tabels would give wrong number output, especially a higher output because that were duplicated and counted.










