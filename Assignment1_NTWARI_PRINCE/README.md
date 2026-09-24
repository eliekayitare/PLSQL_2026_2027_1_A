# 20251SEN295 - NTWARI PRINCE - SQL Assignment 1

## Files in this folder

- `20251SEN295_NTWARI_PRINCE_assignment1.sql` - all SQL answers for Sections A-F, with comments before the queries.
- `20251SEN NTWARI PRINCE SQL REPORT.pdf` - the written report explaining the approach, learning points, challenges, and possible improvements.

## Database used

The assignment is designed for the existing Oracle **XEPDB1** schema containing the tables `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS`.

The assignment handout describes the lab data as 50 students, 15 courses, about 90 enrollments, 40 employees, and 6 departments. Use the database account and password supplied for the class; do not put the password inside the SQL file.

## How to run the SQL script

### 1. Open Oracle SQL Developer

Start Oracle SQL Developer and create/open the connection that was prepared for the assignment.

### 2. Connect to XEPDB1

Use the database service **XEPDB1** and the class credentials supplied by the lecturer. Make sure the connection succeeds before opening the assignment script.

### 3. Confirm the main tables exist

Run these checks before running the assignment:

```sql
SELECT COUNT(*) FROM students;
SELECT COUNT(*) FROM courses;
SELECT COUNT(*) FROM enrollments;
SELECT COUNT(*) FROM employees;
SELECT COUNT(*) FROM departments;
```

The counts should match the class dataset approximately described in the assignment.

### 4. Open the SQL script

Open:

`20251SEN295_NTWARI_PRINCE_assignment1.sql`

The script is already arranged in the same order as the assignment:

- Section A - Filtering, Sorting, and Expressions
- Section B - Aggregation and Grouping
- Section C - Joins
- Section D - Subqueries
- Section E - Data Definition and Manipulation
- Section F - Bonus `RANK()`

### 5. Run Sections A-D first

Select each query and use **Run Statement** in SQL Developer. Check the result grid after every query. Do not run the whole file blindly if you are still learning the commands; section-by-section execution makes it easier to identify any error.

### 6. Run Section E carefully

Section E changes the database.

**E1 - ALTER TABLE:** adds `advisor_id` to `STUDENTS`. Run it once. If the column was already added during an earlier attempt, do not add it a second time.

**E2 - UPDATE:** changes Engineering salaries by 5%. This is a data change, so review the target department before running it.

You can check the affected rows with:

```sql
SELECT employee_id, first_name, last_name, salary
FROM employees
WHERE department = 'Engineering';
```

**E3 - DELETE:** the script first runs a `SELECT` with the exact DELETE conditions. Review those rows before executing the DELETE. After the DELETE, run the same SELECT again to confirm that the qualifying rows are gone.

**E4 - VIEW:** creates or replaces the `honor_roll` view and then selects from it. The final ordering is applied in the SELECT statement.

### 7. Save the outputs you need for the report

For each task, keep a note of what happened when the query was executed: whether it ran successfully, the main columns shown, and any useful result such as the number of returned or affected rows. These observations should be based on your own database run.

### 8. Commit data changes

The script includes `COMMIT;` after the UPDATE and DELETE operations. Oracle DDL statements such as `ALTER TABLE` and `CREATE OR REPLACE VIEW` also have transaction effects, so run schema-changing statements only in the database intended for this assignment.

## Git submission steps

The assignment requires a dedicated branch in the class repository, not a new personal repository.

Example branch name:

```text
20251SEN295_NTWARI_PRINCE_assignment1
```

A typical command sequence is:

```bash
git clone <CLASS_REPOSITORY_URL>
cd <CLASS_REPOSITORY_FOLDER>
git checkout -b 20251SEN295_NTWARI_PRINCE_assignment1
```

Create the `Assignment1` folder and put the three files inside it.

Then commit in clear stages:

```bash
git add Assignment1/20251SEN295_NTWARI_PRINCE_assignment1.sql
git commit -m "Add SQL assignment queries"

git add "Assignment1/20251SEN NTWARI PRINCE SQL REPORT.pdf" Assignment1/README.md
git commit -m "Add assignment report and README"
```

Finally push the branch:

```bash
git push -u origin 20251SEN295_NTWARI_PRINCE_assignment1
```

Do not push this work to `main` and do not merge the branch yourself if the lecturer's instructions say the pushed branch is the submission.

## Re-running warnings

E2 changes salaries and E3 deletes records. Re-running those statements on the same database can change the data again. E1 may fail on a second run if `advisor_id` already exists. E4 uses `CREATE OR REPLACE VIEW`, so it is safe to recreate the view definition.
