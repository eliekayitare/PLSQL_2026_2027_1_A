# Assignment 1 - SQL Report

Name: Cyomoro Kenny Ruzigana
Student ID: 29323
Branch: 29323_cyomoro_kenny_ruzigana_assignment2
Database: Oracle XE 21c (Docker), schema LECTURER, service XEPDB1

## What this assignment covers

Sections A up to F:

- Section A - SQL Recap (10 pts): plain SQL queries. 
    (a) department summary
  showing name, location, employee count, total salary, average salary, and
  course count, using LEFT JOIN for employees and a correlated subquery for
  courses. 
  
  (b) GROUP BY + HAVING to find departments whose salary bill exceeds
  their budget.
- Section B - Variables, %TYPE, %ROWTYPE, DBMS_OUTPUT (15 pts): anonymous
  blocks that declare and print variables, fetch rows with SELECT INTO, use
  %TYPE and %ROWTYPE.
  
- Section C - IF/ELSIF/ELSE (15 pts): employee commission check, course
  availability check, student age check.
- Section D - CASE statements and expressions (15 pts): score-to-grade
  conversion, department building codes, job title rank.
- Section E - Loops (25 pts): basic LOOP for a tuition calculator, WHILE loop
  for a department salary report, FOR loop for an academic performance table.
- Section F - Combined challenge (20 pts): one anonymous block that combines
  %ROWTYPE, MONTHS_BETWEEN, IF/ELSIF/ELSE, CASE, and a FOR loop to print an
  employee profile report.

## How I tested my queries

For each query I ran it in SQL Developer, checked the row count, and
spot-checked a few rows by hand. Below is what I did for each section.

### Section A

A1 - I Ran every single query on my laptop and when something was broken and I couldnt solve on my own, I would check
    The whatapp group for previous commands

### Section F
This one was bit challenging especially with everything combined, but I was successfully able to handle it after watching couple of youtube tutorials

## Problems I ran into and how I fixed them

- Question 2 Section A used double quotes around 'Computer Science'. Oracle treated
  them as a column name. I changed to single quotes and it worked.
- Question 2 Section B used an INNER JOIN so courses with zero enrollments disappeared.
  I changed to a LEFT JOIN and they showed up with a count of 0.
- Question 3 Section C needed NVL because NULL || NULL returns NULL. Without it the manager
  column showed blank instead of 'No Manager'.


## What I learned

- I got much more comfortable with joins, especially knowing when to use a
  LEFT JOIN versus an INNER JOIN.
- I had never used a CASE expression inside a SELECT before.
- I learned to check my work with a second query that returns the same
  numbers a different way.
