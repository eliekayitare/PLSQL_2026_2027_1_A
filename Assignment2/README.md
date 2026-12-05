# INSY 8311 – Assignment 2: PL/SQL Fundamentals

**Student:** Desiree Monconjay Jacobs  
**Student ID:** 25902  
**Group:** A  
**Schema:** `DESIREE`  
**Database:** `XEPDB1`

## Overview

In this assignment, I used SQL and PL/SQL to query the registrar database and produce reports. Tasks A–G cover joins and aggregation, variables, conditional statements, loops, a combined PL/SQL report, and a SQL comparison.

## Approach and choice of constructs

For Task A, I used a `LEFT JOIN` so departments remain in the result even when they have no employees. I used a correlated subquery to count courses separately, because joining employees and courses together can multiply rows and distort employee counts and salary totals. I used `GROUP BY` to summarize each department and `HAVING` to filter departments whose salary bill is above budget.

For Tasks B–D, I used variables and `SELECT INTO` to retrieve individual records. `%TYPE` keeps a variable consistent with a table column's datatype, and `%ROWTYPE` holds a complete employee row. I used `IF`/`ELSIF`/`ELSE` and `CASE` for the required decisions and classifications.

For Task E, I used a basic `LOOP` to add course credits until the target was reached, a cursor with a `WHILE` loop to process Computer Science employees while rows were available, and a numeric `FOR` loop to process the specified student ID range. Task F combines several of these ideas in one employee profile report. Task G uses a grouped SQL query to produce the same salary summary as the PL/SQL report in E2.

## What I learned about joins and counts

I learned that joining two child tables can multiply rows. For example, if a department has 5 employees and 3 courses, joining both tables can produce 15 rows (5 × 3). Each employee's salary can then appear three times, and a simple row count can overstate the number of employees. I kept the course count in a correlated subquery so it would be calculated separately from the employee rows.

## Testing and cross-checking

When I ran A1(a), I saw six departments in the result, including English with zero employees. The `LEFT JOIN` kept English in the report, and `NVL` displayed zero for its employee salary total and average. When I ran A1(b), only Computer Science appeared as over budget: its salary bill was RWF 1,147,000 against a budget of RWF 750,000, a difference of RWF 397,000.

I compared the Computer Science figures from E2 with A1(a) and G1. When I ran those reports, the results agreed: 16 employees, a total salary bill of RWF 1,147,000, an average salary of RWF 71,687.50, five high earners, and four low earners. The highest-paid employee shown was Amy Professor, with a salary of RWF 102,000. In G1, I used `employee_id ASC` to make the selection deterministic when more than one employee has the same highest salary.

## Execution notes and lessons learned

I had `SET SERVEROUTPUT ON` at the top of my script, and when I ran the PL/SQL blocks, their output appeared in SQL Developer. While working on E3, I encountered `ORA-01481` when formatting a number. I checked the number format model, corrected the formatting, and reran the block until the GPA and course-load classifications displayed. I also compared E2 with A1(a) and G1 to check that the employee count, salary total, and average agreed. These checks helped me catch formatting and query-result issues before preparing the final evidence.

## Files

- `25902_desiree_jacobs_assignment2.sql` – SQL and PL/SQL code for Tasks A1(a) through G1.
- `25902_desiree_jacobs_assignment2.pdf` – task code and corresponding SQL Developer execution evidence.
- `README.md` – assignment overview, approach, testing notes, and lessons learned.
