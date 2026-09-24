# INSY 8311 – Assignment 1: SQL Queries

| | |
|---|---|
| **Name** | Cedrick Rukundo |
| **Student ID** | 27946 |
| **Course** | Database Development with PL/SQL |
| **Group** | A |
| **Branch** | `27946_cedrick_rukundo_assignment1` |

## What is in this folder

| File | What it contains |
|---|---|
| `27946_cedrick_rukundo_assignment1.sql` | All the queries for Sections A to F. Each query has a comment above it explaining what it does. |
| `27946_cedrick_rukundo_assignment1.pdf` | My report: my approach to each question, the results and screenshots, what I learned, the challenges I faced, and what I would do better. |
| `README.md` | This file: how to run the queries. |

---

## How to run my SQL queries

### Step 1: Make sure you have the software

You need:

- **Oracle Database 21c XE** installed and running
- **Oracle SQL Developer**
- The **lecturer** user and the five tables (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS) created from the course installation guide

### Step 2: Get the files

Clone the class repository and switch to my branch:

```bash
git clone https://github.com/eliekayitare/PLSQL_2026_2027_1_A.git
cd PLSQL_2026_2027_1_A
git checkout 27946_cedrick_rukundo_assignment1
```

The `.sql` file is inside the `Assignment1` folder.

### Step 3: Connect to the database in SQL Developer

1. Open SQL Developer.
2. Click the green **+** icon in the Connections panel to create a new connection.
3. Fill in these details:

| Field | Value |
|---|---|
| Connection Name | any name, e.g. `lecturer` |
| Username | `lecturer` |
| Password | your lecturer password |
| Hostname | `localhost` |
| Port | `1521` |
| Connection type | **Service name** (not SID) |
| Service name | `XEPDB1` |

4. Click **Test**. You should see *Status: Success*.
5. Click **Connect**.

> **Why Service name and not SID?** The lecturer user and the tables were created inside the `XEPDB1` pluggable database. If you connect with SID `XE`, you land in the root container, where the lecturer user does not exist, and you get *ORA-01017: invalid username/password*.

### Step 4: Check that the data is loaded

Before running my file, run this in a worksheet to make sure your data matches mine:

```sql
SELECT COUNT(*) AS students_count FROM students;
SELECT COUNT(*) AS courses_count FROM courses;
SELECT COUNT(*) AS enrollments_count FROM enrollments;
SELECT COUNT(*) AS employees_count FROM employees;
SELECT COUNT(*) AS departments_count FROM departments;
```

You should get:

| Table | Rows |
|---|---|
| STUDENTS | 50 |
| COURSES | 15 |
| ENROLLMENTS | 75 |
| EMPLOYEES | 40 |
| DEPARTMENTS | 6 |

If your numbers are different, the results below will not match.

### Step 5: Open and run the file

1. In SQL Developer, go to **File → Open** and select `27946_cedrick_rukundo_assignment1.sql`.
2. At the top right of the worksheet, choose the **lecturer** connection.
3. Then either:
   - **Run everything:** press **F5** (Run Script). All results appear in the **Script Output** tab, in order.
   - **Run one query:** click anywhere inside that query and press **Ctrl + Enter** (Run Statement). The result appears in the **Query Result** tab.

### ⚠️ Important: Section E changes the data

The queries in Section E **permanently change** the database:

- **E1** adds a new column to STUDENTS. Running it a second time fails with *ORA-01430: column being added already exists*.
- **E2** raises Engineering salaries by 5%. Every extra run raises them again.
- **E3** deletes 5 enrollments. After that, queries like C1 return 70 rows instead of 75.
- **E4** creates a view. Running it a second time fails with *ORA-00955: name is already used by an existing object*.

So please:

1. Run the file **once, from top to bottom**, on a fresh schema. Sections A to D come first in the file, so they run on the original data and give the results listed below.
2. If you want to test Section E without keeping the changes, run `ROLLBACK;` straight after E2 and E3. (E1 and E4 are DDL statements, and Oracle commits those automatically, so they cannot be rolled back.)
3. To run the whole file again from the start, first recreate the tables from the installation guide.

---

## Expected results

If everything is set up correctly, you should get these results:

| Task | Expected result |
|---|---|
| A1 | 25 rows |
| A2 | 5 rows |
| A3 | 50 rows |
| A4 | 25 rows |
| B1 | 5 rows (English has no employees, so it does not appear) |
| B2 | 15 rows |
| B3 | 5 rows |
| B4 | 50 rows |
| B5 | 1 row: 3.9 / 2.7 / 3.39 |
| C1 | 75 rows |
| C2 | 15 rows |
| C3 | 40 rows |
| C4 | **no rows selected** (correct: every student has an enrollment) |
| C5 | 6 rows |
| D1 | 10 rows |
| D2 | 9 rows |
| D3 | 5 rows |
| D4 | **no rows selected** (correct: every course has an enrollment) |
| E1 | Table STUDENTS altered. |
| E2 | 6 rows updated. |
| E3 | SELECT returns 5 rows, then 5 rows deleted. |
| E4 | View HONOR_ROLL created, then 17 rows |
| F1 | 50 rows |

---

## How I tested the queries

I ran every query with **Ctrl + Enter** in SQL Developer and checked the row count and values against what the task asked for before moving on. My main checks were:

- **Filters and sorting (Section A):** I scrolled through each result to confirm the filter was respected, for example that no GPA below 3.5 appeared in A1, and I checked the CASE boundaries in A3 by hand (3.9 is Honors, 3.0 is Good, 2.9 is Probation).
- **Counts and groups (Section B):** I compared results against each other. For example, the 5 courses in B3 match the courses with more than 5 enrollments in B2.
- **Empty results (C4 and D4):** "no rows selected" looked like an error at first, so I confirmed it against the data. B2 shows every course has at least 2 enrollments, and every student appears in ENROLLMENTS, so an empty result is the correct answer.
- **Changing data (E2 and E3):** before running the UPDATE or DELETE, I ran a SELECT with the same WHERE clause to see exactly which rows would change. Afterwards I ran it again to confirm the change: salaries went up by exactly 5%, and the deleted rows were gone.
- **Structure changes (E1 and E4):** I checked `user_tab_columns` to confirm the new `advisor_id` column, and queried the view with `SELECT * FROM honor_roll`.

Screenshots of every result are in the PDF report.
