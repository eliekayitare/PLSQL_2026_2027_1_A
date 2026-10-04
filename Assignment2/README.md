# INSY 8311: PL/SQL Assignment 2 Report

* **Student Name:** MUTAMU KEZA Belinda
* **Student ID:** 28774
* **Git Branch:** `28774_belinda_mutamu_keza_assignment2`
* **Institution:** Adventist University of Central Africa (AUCA)
* **Environment:** Oracle XE database via Oracle SQL Developer (`Lecture_XE` connection, schemas owned by `SYSTEM`)

---

## Overview
Assignment 2 of INSY 8311 covers comprehensive PL/SQL development spanning Sections A through G. The tasks range from plain SQL queries and procedural anchor variables (`%TYPE` and `%ROWTYPE`) to conditional logic (`IF-THEN-ELSIF` and `CASE`), all three iteration loop structures (Basic, WHILE, and FOR loops), and multi-table employee/student reporting across five core tables (`STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`).

---

## Approach Used
The project followed a structured, modular development approach across all assignment sections:
* **Declarative SQL Foundations (Section A):** Built summary and aggregation queries incorporating multi-table joins, `LEFT JOIN` operations, and `NVL` functions to accurately handle departments and entities without corresponding records.
* **Procedural Variable Binding (Section B):** Leveraged `%TYPE` and `%ROWTYPE` attributes to dynamically bind PL/SQL variables to underlying database columns and table rows, ensuring schema independence and type safety.
* **Conditional Control Flow (Sections C & D):** Implemented complex decision-making logic using nested `IF-THEN-ELSIF-ELSE` structures, simple `CASE` statements, and searched `CASE` expressions to classify data such as course availability, student age groups, employee commissions, and job ranks.
* **Iterative Loop Structures (Section E):** 
  * Utilized **Basic Loops** with `EXIT WHEN` clauses for incremental tuition fee calculations.
  * Implemented **WHILE Loops** with explicit cursors (`OPEN`, `FETCH`, `CLOSE`) to generate departmental salary reports and aggregate metrics.
  * Deployed **FOR Loops** (both numeric range and cursor loops) to process academic performance tables and evaluate student GPA distributions.
* **Comprehensive Reporting & SQL Parity (Sections F & G):** Combined multi-step procedural logic into unified executive profile reports (`DBMS_OUTPUT`), and subsequently demonstrated database optimization by writing equivalent declarative SQL aggregation queries with conditional expressions (`CASE` inside `SUM`/`COUNT`) to cross-validate metrics.

---

## Challenges Faced
* **Handling NULL Values in Logical Comparisons:** Managing missing values (such as employee commission percentages or unassigned grades) presented challenges since direct comparisons like `NULL = NULL` always evaluate to false. This required explicitly using `IS NULL`, `IS NOT NULL`, and `NVL` wrappers.
* **Explicit Cursor Lifecycle Management:** Managing `WHILE` loops with explicit cursors required careful placement of the initial `FETCH` operation before the loop and the trailing `FETCH` inside the loop to avoid infinite loops or missing row iterations.
* **Date Arithmetic and Fractional Precision:** Calculating exact years of service or student ages required precision. Direct subtraction yielded fractional numbers, which were successfully resolved by combining `MONTHS_BETWEEN` with division by 12 and wrapping expressions in `TRUNC`.

---

## Lessons Learned
* **Type Safety with Anchored Declarations:** Utilizing `%TYPE` and `%ROWTYPE` significantly reduced maintenance overhead, as any underlying table schema modifications automatically propagated to the PL/SQL blocks without breaking variable definitions.
* **Procedural vs. Declarative Trade-offs:** Building both procedural loop reports (Section E2) and pure SQL equivalents (Section G1) highlighted how declarative SQL aggregation handles set-based operations efficiently, whereas PL/SQL excels at sequential validation, formatting, and rich narrative reporting.
* **Debugging and Output Buffering:** Mastering `SERVEROUTPUT` buffer sizing (`SET SERVEROUTPUT ON SIZE 20000`) and formatting strings via `DBMS_OUTPUT.PUT_LINE` proved crucial for cleanly presenting complex multi-line executive profiles and diagnostic logs.