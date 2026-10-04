# INSY 8311 – Database Development with PL/SQL
## Assignment 2: PL/SQL Fundamentals

| | |
|---|---|
| **Student** | Uwingeli Romeo |
| **Student ID** | 28418 |
| **University** | Adventist University of Central Africa (AUCA) |
| **Database** | Oracle, schema `XEPDB1`, user `LECTURER` |
| **Branch** | `28418_uwingeli_romeo_assignment2` |

## Files

| File | Description |
|---|---|
| `28418_Uwingeli_Romeo_assignment2.sql` | All queries and PL/SQL blocks |
| `28418_Uwingeli_Romeo_Assignment2_.pdf` | Query and output report (code + SQL Developer screenshots) |
| `README.md` | This file |

## Tables Used

`departments`, `employees`, `courses`, `students`, `enrollments`

## How to Run

1. Connect to `XEPDB1` as `LECTURER` (Oracle SQL Developer).
2. Open the `.sql` file.
3. Run as script (**F5**). `set serveroutput on;` is included at the top so `DBMS_OUTPUT` prints.

## Task Summary

| Task | Topic | Result |
|---|---|---|
| A1(a) | Department summary (LEFT JOIN + correlated subquery) | 6 departments; Computer Science has 16 staff, RWF 1,147,000 salary bill, 10 courses |
| A1(b) | Departments over budget | Computer Science, over by 397,000 (budget 750,000) |
| B1 | Variables and `DBMS_OUTPUT` (boolean converted to text) | Course "Database Management Systems", 4 credits, heavy = TRUE |
| B2 | `SELECT INTO` with `%TYPE` | Course 110 (Machine Learning, 20 seats) → "Limited seats available!" |
| B3 | `%ROWTYPE` | Employee 22 (Amy Professor), 12 years worked |
| C1 | Employee commission checker (`IF/ELSIF`) | Employee 1 → High-value manager with commission; total earnings 89,250 |
| C2 | Course availability check | Course 103: 10/25 enrolled → "Open, plenty of seats available" |
| C3 | Student age check | Student 1020 → Traditional student age; joined 2024 |
| D1 | Score → grade (searched `CASE`) | Enrollment 5: score 80, stored B, computed B → match |
| D2 | Department building codes (simple + searched `CASE`) | Computer Science → BLD-CS, Well Funded |
| D3 | Job title rank (`CASE` statement) | Employee 14 (Nina Professor) → Rank 3, not eligible for promotion |
| E1 | Tuition calculator (basic `LOOP`) | 17 credits, RWF 2,550,000, avg 150,000/credit |
| E2 | CS salary report (`WHILE` + explicit cursor) | 16 employees, avg 71,687.50, 5 high / 4 low earners, top: Amy Professor (102,000) |
| E3 | Academic performance table (`FOR` loop) | Students 1001–1010 labelled by GPA and load |
| F1 | Employee profile report (combined) | Employee 5 (Tom Engineer): Senior Staff, pay grade 3, raise recommended → 88,000 |
| G1 | Same as E2 in plain SQL | Matches E2 exactly |

## G1 vs. E2

Both return identical figures. Plain SQL (G1) is shorter, uses the database's optimized aggregates, and has less code to go wrong, so it is the better choice for straight aggregation. The PL/SQL loop (E2) is better when per-row logic is complex or output must be built line by line.

## Notes

- Tuition rate used in E1: RWF 150,000 per credit.
- E3 skips missing student IDs with `CONTINUE` on `NO_DATA_FOUND`.
- Several blocks use `SELECT INTO` on a single ID, so they raise an error if that row doesn't exist.
