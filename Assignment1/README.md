# INSY 8311 – Database Development with PL/SQL
## Assignment 1: SQL Mastery

**Student Name:** Mutangana Benoni  
**Student ID:** 20252SEN412  
**Git Branch:** `20252SEN412_Mutangana_Benoni_assignment1`

## How to Run the SQL Queries

This README explains how another person can run the submitted SQL file.

### 1. Requirements

Use an **Oracle Database** environment and an Oracle SQL client such as **Oracle SQL Developer** or SQL*Plus.

The script is intended for the assignment's **XEPDB1** environment and expects these tables:

```text
STUDENTS
COURSES
ENROLLMENTS
EMPLOYEES
DEPARTMENTS
```

### 2. Connect to the Database

1. Start Oracle Database.
2. Make sure the **XEPDB1** pluggable database is available.
3. Open Oracle SQL Developer.
4. Connect using the lecturer-provided assignment schema/user for XEPDB1.
5. Confirm that the connection is to the correct assignment schema before executing the script.

### 3. Open the SQL File

Open:

```text
20252SEN412_Mutangana_Benoni_assignment1.sql
```

### 4. Run Section A

Run the statements under **SECTION A: FILTERING, SORTING, AND EXPRESSIONS**.

Review each result after execution.

### 5. Run Section B

Run **SECTION B: AGGREGATION AND GROUPING** and review the aggregate and grouped results.

### 6. Run Section C

Run **SECTION C: JOINS** and review the inner joins, left joins, self-join, and missing-enrollment query.

### 7. Run Section D

Run **SECTION D: SUBQUERIES** and review the nested and correlated subquery results.

### 8. Run Section E Carefully

Run **SECTION E: DATA DEFINITION AND MANIPULATION** in order.

This section changes the database by:
- adding `advisor_id` to `STUDENTS`;
- creating a foreign key;
- increasing Engineering salaries by 5%;
- deleting selected enrollment records;
- creating/replacing the `honor_roll` view.

**Important:** E3 deliberately performs a `SELECT` before the `DELETE` so the affected rows can be reviewed. Do not repeatedly execute Section E on the same database unless the assignment schema has been reset.

### 9. Run Section F

Run the **SECTION F: BONUS** query. It uses `RANK()` to rank students by GPA within each `enrollment_date` cohort.

### 10. Verify the Results

After execution:
- check each result set against the question;
- confirm there are no unresolved Oracle SQL errors;
- confirm joins return the required records;
- confirm aggregate calculations and ordering;
- confirm the Section E changes were applied only to the intended assignment schema.

### 11. Submission Files

```text
Assignment1/
├── 20252SEN412_Mutangana_Benoni_assignment1.sql
├── 20252SEN412_Mutangana_Benoni_assignment1.pdf
└── README.md
```

The SQL statements should be executed in the order presented in the SQL file.
