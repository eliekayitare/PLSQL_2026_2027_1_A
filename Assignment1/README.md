# Database Development with PL/SQL (INSY 8311) - Assignment 1

**Student Name:** Benitha Uwituze Rutagengwa  
**Student ID:** 20253SEN054  
**Course:** INSY 8311 - Database Development with PL/SQL
**Branch:** `20253SEN054_benitha_uwituze_assignment1`
**Database Instance:** XEPDB1 (`lecturer` schema)

## Environment Setup

First, I cloned the class repo and created my branch named `20657_benitha_uwituze_assignment1`. Everything for this project was placed inside the `Assignment1` directory. All queries were run directly on my local `XEPDB1` database connected to the `lecturer` schema.

## Testing & Verification Process

### Section A: Filtering, Sorting, and Expressions

- Ran tasks A1 to A4 to double-check basic filtering and sorting rules.
- Checked that `where gpa >= 3.5` only returned high GPAs, while `like '%email.com'` filtered the right domains.
- Verified that the `case` statement correctly grouped students into 'Honors', 'Good', or 'Probation'.

### Section B: Aggregation and Grouping

- Tested summary functions like `avg()`, `count()`, `max()`, and `min()` combined with `group by`.
- Confirmed that `having count(e.enrollment_id) > 5` dropped courses with low student counts.
- Used `round()` to keep average scores clean and limited to specified decimal places.

### Section C: Joins

- Linked students, enrollments, and courses together using inner joins for task C1.
- Used `left join` on tasks C2 and C4 so missing values like students without enrollments wouldn't get dropped.
- Combined employees with their managers using a self-join and wrapped missing manager IDs with `nvl()`.

### Section D: Subqueries

- Checked subqueries by executing the inner queries first to see what values were returned.
- Verified `in` and `not in` logic in tasks D1 and D4 against course and enrollment lists.
- Tested correlated subqueries in D2 and D3 by matching row-level data against calculated group averages.

### Section E: Data Definition & Manipulation

- Tested `alter table` in E1 to add the foreign key column without table errors.
- Ran a `select` statement prior to deleting rows in E3 to confirm which active 'C' grade records would be affected.
- Created the `honor_roll` view and queried it with `select * from honor_roll` to confirm output.

### Section F: Bonus

- Tested `dense_rank()` with `partition by enrollment_date` to rank students by GPA within each cohort date.

---

## Challenges Faced & Solutions

- **Syntax Mistakes:** I run into a lot of syntax errors. I did basic syntax wrong; like missing commas or putting `where` after `group by`. Reading the Oracle error codes helped fix these quickly.
- **Missing Data:** Realized some query results looked empty because I missed loading part of the initial data. Re-running the lecturer's setup script restored all missing records.
- **Confusing Subqueries:** Sections D and F were tough to wrap my head around. Breaking down subqueries and testing inner parts separately made it much easier to understand how everything tied together.
