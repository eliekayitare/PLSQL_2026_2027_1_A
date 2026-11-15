# Assignment 4 – Registrar Module (PL/SQL, Chapter 4)

**Author:** \[Your Name]  **ID:** \[Your ID]  **Branch:** `\[student\_id]\_\[firstname]\_\[lastname]\_assignment4`

> \*\*STARTER — rewrite in your own words before you submit.\*\* The assignment says the
> README and the PDF report must describe \*your own\* testing and observations.
> The sections marked ✍️ are placeholders that only you can fill in honestly.

## 1\. How the module is organised

The scripts are run in order of their numbers, each building on the previous one:

|Script|Phase|What it creates / does|
|-|-|-|
|`01\_setup\_and\_baseline.sql`|0|`REGISTRAR\_LOG` table (CHECK on `action`, defaults `USER`/`SYSDATE`) and `REGISTRAR\_LOG\_SEQ`; three baseline SQL queries (capacity overview, GPA check, waiting for grades). Drops the log table/sequence first so it can be re-run.|
|`02\_functions.sql`|1|`fn\_letter\_grade`, `fn\_student\_name`, `fn\_seats\_left`, `fn\_student\_average`, `fn\_can\_enroll` + a SELECT that calls every function on real rows.|
|`03\_procedures.sql`|2|`pr\_log\_action`, `pr\_round\_score`, `pr\_enroll\_student`, `pr\_record\_score`, `pr\_recalculate\_gpa` + the 87.3 → 87.5 test block and a small smoke test (rolled back).|
|`04\_batch\_and\_reports.sql`|3|`pr\_recalculate\_all\_gpas` (cursor FOR loop) and `pr\_course\_report` (explicit outer cursor + parameterised inner cursor), with the required calls. The GPA batch is rolled back so Phase 4 starts from the original data.|
|`05\_registration\_day\_test.sql`|4|One transaction: steps 1–6 (T1–T14), then `ROLLBACK` and the T15 check.|

Dependency chain (reuse instead of duplicated logic):

```
pr\_log\_action  <── pr\_enroll\_student, pr\_record\_score, pr\_recalculate\_gpa
fn\_seats\_left  <── fn\_can\_enroll, pr\_course\_report
fn\_can\_enroll  <── pr\_enroll\_student
fn\_student\_name<── pr\_enroll\_student
pr\_round\_score <── pr\_record\_score
fn\_letter\_grade<── pr\_record\_score, pr\_course\_report
fn\_student\_average <── pr\_recalculate\_gpa <── pr\_recalculate\_all\_gpas
```

## 2\. Design decisions

* **`fn\_can\_enroll` returns VARCHAR2, not BOOLEAN.** A BOOLEAN can only say yes/no, but
the Registrar needs to know *which* rule failed so it can be shown to the user and written
to `REGISTRAR\_LOG` (`'Rejected: COURSE FULL'`). More importantly, in Oracle 21c and earlier
BOOLEAN is a PL/SQL-only type: SQL has no BOOLEAN column type, so a function that returns
BOOLEAN cannot be used in a SELECT. Trying it gives `ORA-00902: invalid datatype`
(`SELECT fn\_bool\_demo FROM dual` failed exactly like that in testing). A VARCHAR2 result
works in both SQL and PL/SQL. (Oracle 23ai added a SQL BOOLEAN type, but the lab uses XE.)
* **Functions never change data** (R9 + needed to call them from SQL). They only SELECT and use
`NO\_DATA\_FOUND` handlers to return `NULL` / `'Unknown student'` / `'STUDENT NOT FOUND'`.
* **No COMMIT/ROLLBACK in any subprogram (R9).** Only the test scripts end with `ROLLBACK`.
* **All parameters/variables holding column values use `%TYPE`**; `CREATE OR REPLACE` everywhere;
standalone objects only (no packages).
* **`pr\_record\_score` and `SQL%ROWCOUNT`:** the old score/student/course are read with
`SELECT MAX(...)` (which always returns one row, so no exception), then the UPDATE's
`SQL%ROWCOUNT = 0` is what detects a non-existent enrollment ID.
* **Range check before rounding** so 105 is rejected and the stored score is untouched (T10).
* **R4** uses `REGEXP\_SUBSTR(course\_code, '\[0-9]') = '5'` (first digit of the number in the code);
a NULL GPA counts as too low.
* **R2** treats any existing row for the same student and course as "already enrolled".
* **R7** = `LEAST(ROUND(fn\_student\_average / 25, 2), 4)`; GPA is only updated and logged when it
actually changes.
* **Phase 4 log counts** use the highest `log\_id` before the test, so only rows of this run are
counted, and T15 can show that none remain after `ROLLBACK`.
* **Schema assumption:** the code expects `courses.department` (department name),
`courses.instructor\_id → employees.employee\_id`, `enrollments(score, grade, status, enrollment\_date)` and the sequence `ENROLLMENT\_SEQ`. ✍️ *Check this against your own lab
schema and adjust if your column names differ.*

## 3\. Phase 3 vs Phase 0 comparison ✍️

*Fill in from your own database:* how many students the Phase 0 GPA check listed, the
`changed / unchanged` numbers from `pr\_recalculate\_all\_gpas` (default and `p\_min\_graded => 3`),
and why the numbers differ (the batch also changes GPAs that are off by less than 0.5, it
skips non-Active students, and the `=> 3` run skips students with fewer than 3 graded courses).

## 4\. Lessons learned ✍️

*Your own words.*

## 5\. Challenges faced ✍️

*Your own words (errors you hit, how you fixed them).*

## 6\. How to run

```sql
-- in SQL\*Plus / SQL Developer as LECTURER on XEPDB1
@01\_setup\_and\_baseline.sql
@02\_functions.sql
@03\_procedures.sql
@04\_batch\_and\_reports.sql
@05\_registration\_day\_test.sql
```

