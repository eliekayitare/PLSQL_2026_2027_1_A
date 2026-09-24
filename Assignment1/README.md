# INSY 8311 – Database Development with PL/SQL
## Assignment 1: SQL Mastery

**Student:** Mutangana Benoni  
**Student ID:** 20252SEN412  
**Branch:** `20252SEN412_Mutangana_Benoni_assignment1`

## How to Run the SQL Queries

This README gives the steps needed to run the submitted SQL in the lecturer-provided Oracle environment.

### 1. Requirements
- Oracle Database with the lecturer-provided **XEPDB1** environment/schema.
- Oracle SQL Developer, SQL*Plus, or another Oracle-compatible SQL client.
- The assignment tables: `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`.

### 2. Connect
1. Start Oracle Database.
2. Make sure XEPDB1 is available.
3. Open Oracle SQL Developer.
4. Connect with the lecturer-provided assignment schema/user.
5. Confirm the connection is the intended assignment schema.

### 3. Open the SQL file
Open:
```text
20252SEN412_Mutangana_Benoni_assignment1.sql
```

### 4. Execute Sections A–D
Run the sections in order and review the result after each question:
- **A:** Filtering, Sorting, and Expressions
- **B:** Aggregation and Grouping
- **C:** Joins
- **D:** Subqueries

### 5. Execute Section E carefully
Section E modifies the database. It adds `advisor_id`, creates a foreign key, updates Engineering salaries, previews/deletes selected enrollment rows, and creates/replaces the `honor_roll` view.

**Do not repeatedly run Section E on the same database unless the schema has been reset.** For E3, review the preview `SELECT` before the `DELETE`.

### 6. Execute Section F
Run the bonus `RANK()` query and review the ranking by `enrollment_date`.

### 7. Verify
Check that every question returns the requested columns/results and that there are no unresolved Oracle SQL errors.

### 8. SQL Developer execution
For individual questions, highlight the statement and choose **Run Statement**. For the complete script, use **Run Script** after confirming the correct connection.

### 9. Submission structure
```text
Assignment1/
├── 20252SEN412_Mutangana_Benoni_assignment1.sql
├── 20252SEN412_Mutangana_Benoni_assignment1.pdf
└── README.md
```
