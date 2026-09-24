# INSY 8311 — Assignment 1: SQL Mastery

**Kwizera Alexis — 28419**
Branch: `28419_alexis_kwizera_assignment1`

## Environment

Oracle Database 21c XE in Docker on macOS, with Colima as the Docker runtime.

- Image `gvenzl/oracle-xe:21-slim`, container `oracle-21c-xe`, port `1521`
- Pluggable database `XEPDB1`, schema owner `lecturer`
- Oracle SQL Developer as the client

After a reboot:

    colima start
    docker start oracle-21c-xe

Oracle needs 30 to 60 seconds before it accepts connections.

## How to run

Connect as `lecturer` on **service name XEPDB1** (not SID `XE`), host `localhost`, port `1521`, role **default**. Open the `.sql` in SQL Developer and press F5, or:

    sqlplus lecturer/<password>@localhost:1521/XEPDB1 @28419_alexis_kwizera_assignment1.sql

Section E changes data (E1 adds a column, E2 raises Engineering salaries 5%, E3 deletes 5 enrolments), so rebuild the schema before a clean rerun.

## Testing

I rebuilt the schema from the course scripts and checked the counts first: 50 students, 15 courses, 75 enrollments, 40 employees, 6 departments. These match the installation guide, not the ~90 enrollments in the brief, so I worked from the guide. Then I ran each query and compared the result against the count I expected, for example 25 rows for A1 and 40 for C3.

## Problems I hit

- **ORA-01017 on connecting.** The role was set to SYSDBA; `lecturer` is a normal user, so it had to be default.
- **honor_roll failed on a rerun** with ORA-00955. Changed to `create or replace view`.
- **C3 showed blanks instead of 'No Manager'.** `NVL()` never fired, because `NULL || ' ' || NULL` gives a space, not a NULL. Fixed with a CASE on the manager's `employee_id`.

## Empty results

C4 and D4 return no rows, which is correct: every student has at least one enrolment and every course has at least one student. B2 still uses a LEFT JOIN and counts from the enrolments side, so a course with no enrolments would show 0 rather than disappear.
