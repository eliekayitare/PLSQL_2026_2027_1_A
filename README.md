# INSY 8311 Assignment 1: SQL Mastery

## 1. Introduction

This assignment demonstrates the use of SQL in Oracle Database. The queries were written and tested using Oracle SQL Developer with the provided database schema.

The main tables used are:

- STUDENTS
- COURSES
- ENROLLMENTS
- EMPLOYEES
- DEPARTMENTS

## 2. Requirements

To run the SQL queries, the following are required:

- Oracle Database
- Oracle SQL Developer
- XEPDB1 database
- Lecturer database connection
- Assignment1.sql file

## 3. How to Run the SQL Queries

### Step 1: Open Oracle SQL Developer

Open Oracle SQL Developer on the computer.

### Step 2: Connect to the Database

Connect using the lecturer database connection provided for the assignment.

The connection should be connected to the `XEPDB1` database.

### Step 3: Open the SQL File

Open the `Assignment1.sql` file in Oracle SQL Developer.

The queries are organized according to the assignment sections:

- A1  A4: Basic Queries
- B1  B5: Aggregation
- C1  C5: Joins
- D1  D4: Subqueries
- E1  E4: Data Definition and Manipulation
- F1: Window Function

### Step 4: Run the Queries

Execute each query separately in the order in which it appears in the SQL file.

For SELECT queries, highlight the query and click the **Run Statement** button or press `Ctrl + Enter`.

The results will appear in the results panel at the bottom of Oracle SQL Developer.

### Step 5: Check the Results

After running each query, check the displayed results and compare them with the requirements of the corresponding question.

The SQL file contains comments before each question explaining the purpose of the query.

## 4. Important Notes for E1–E4

Some questions modify the database, so they should be handled carefully.

### E1

E1 adds the `advisor_id` column and its foreign-key relationship to the `STUDENTS` table.

### E2

E2 increases the salary of employees in the Engineering department by 5%.

### E3

Before executing the `DELETE` statement, run the SELECT statement provided in the SQL file to see which records will be affected.

After confirming the records, execute the DELETE statement.

### E4

E4 creates a view called `honor_roll`. After creating the view, run:

```sql
SELECT * FROM honor_roll