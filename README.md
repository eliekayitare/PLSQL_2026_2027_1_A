# Assignment 6 — Enrollment Triggers and Audit Reporting

**Student:** Dushimimana Daniel  
**Student ID:** 29496  
**Course:** Database Development with PL/SQL  
**Course code:** INSY 8311  
**Group:** A  
**Assignment:** 6  
**Date:** 12 November 2026

## 1. Introduction

This assignment uses Oracle PL/SQL triggers and packages to enforce enrollment rules, clean and validate student data, maintain an enrollment audit trail, protect course capacity, support maintenance mode, and report audit activity.

The implementation has eight triggers:

| Trigger | Timing and event | Purpose |
|---|---|---|
| `TRG_STUDENTS_VALIDATE` | Before each student insert or update | Trims and formats student names and e-mail addresses, defaults the status, and validates the e-mail and status. |
| `TRG_ENROLLMENTS_BEFORE_INSERT` | Before each enrollment insert | Defaults the enrollment date and status, checks that the student is Active, and checks the GPA requirement for 500-level courses. |
| `TRG_ENROLLMENTS_SCORE` | Before each enrollment insert or update of score or grade | Validates scores, prevents a grade-only change, rounds scores, and derives the grade using `REG_UTIL_PKG`. |
| `TRG_COURSES_PROTECT` | Before a course delete or update of `MAX_STUDENTS` | Prevents deletion of a course that has enrollments and prevents lowering its capacity below its current Active enrollment count. |
| `TRG_ENROLLMENTS_AUDIT` | After each enrollment insert, update, or delete | Writes the old and new enrollment values to `ENROLLMENT_AUDIT`. |
| `TRG_STUDENTS_STATUS_CASCADE` | After a student's status changes from Active to another status | Changes that student's Active enrollments to Dropped. |
| `TRG_ENROLLMENTS_CAPACITY` | After an enrollment insert or update of status, once per statement | Checks the final Active enrollment count against each course's capacity. |
| `TRG_ENROLLMENTS_MAINTENANCE` | Before an enrollment insert, update, or delete, once per statement | Rejects enrollment changes while maintenance mode is on. |

## 2. How the triggers work together

The triggers divide the work into validation, row-level changes, and whole-statement checks:

1. **Statement-level maintenance check:** Before an enrollment statement runs, `TRG_ENROLLMENTS_MAINTENANCE` checks the package's maintenance-mode flag. If the flag is on, it raises error `-20108`.
2. **Row-level validation and derivation:** For each inserted enrollment, `TRG_ENROLLMENTS_BEFORE_INSERT` supplies defaults and checks the student status and the GPA requirement. `TRG_ENROLLMENTS_SCORE` validates and derives the score and grade.
3. **Row-level auditing:** After each enrollment row is inserted, updated, or deleted, `TRG_ENROLLMENTS_AUDIT` records the change.
4. **Statement-level capacity check:** After all rows in the statement have been processed, `TRG_ENROLLMENTS_CAPACITY` checks whether any course now exceeds its maximum number of Active enrollments. If it finds an over-capacity course, it raises error `-20103`.
5. **Related student-status changes:** When a student changes from Active to another valid status, `TRG_STUDENTS_STATUS_CASCADE` drops that student's Active enrollments.

Oracle defines the general timing order as **BEFORE STATEMENT → BEFORE EACH ROW → AFTER EACH ROW → AFTER STATEMENT**. The script has multiple BEFORE EACH ROW triggers on `ENROLLMENTS`; it does not explicitly specify an ordering between those triggers. Therefore, the design should not rely on `TRG_ENROLLMENTS_BEFORE_INSERT` always running before or after `TRG_ENROLLMENTS_SCORE`. They enforce separate rules, so an order between them is not required by the intended design.

The audit trigger writes audit rows as part of the same transaction as the enrollment change. Consequently, a rollback also rolls back the corresponding audit rows. This is demonstrated by the Go-Live test, which checks the audit activity before rolling back and then checks that the original audit-table count is restored.

## 3. Order of triggers for an `INSERT` on `ENROLLMENTS`

For an insert statement, including an `INSERT ... SELECT`, the relevant timing sequence is:

1. **`TRG_ENROLLMENTS_MAINTENANCE` — BEFORE STATEMENT**  
   Runs once before the statement processes rows. It rejects the operation if maintenance mode is on.
2. **`TRG_ENROLLMENTS_BEFORE_INSERT` — BEFORE EACH ROW**  
   Runs for each row being inserted. It sets defaults and checks the student's status and, for a 500-level course, the GPA requirement.
3. **`TRG_ENROLLMENTS_SCORE` — BEFORE EACH ROW**  
   Runs for each row being inserted. It checks and rounds a non-null score and derives the grade. Oracle does not guarantee the order between this trigger and the other BEFORE EACH ROW trigger because the script does not declare an explicit ordering.
4. **`TRG_ENROLLMENTS_AUDIT` — AFTER EACH ROW**  
   Runs for each successfully processed row and writes its insert details to `ENROLLMENT_AUDIT`.
5. **`TRG_ENROLLMENTS_CAPACITY` — AFTER STATEMENT**  
   Runs once after the statement has processed all its rows. It checks the resulting Active enrollment totals and raises `-20103` if a course is over capacity.

If a trigger raises an error, the statement fails. The effects of that failed statement, including audit rows written by its row trigger, are rolled back as part of the statement's transaction behavior.

## 4. Design decisions, lessons learned, and challenges

### Design decisions

- **Centralized errors in `TRG_SUPPORT_PKG`:** Named error-code constants make the triggers easier to read and help the test script check the expected error codes.
- **Package-controlled maintenance mode:** The maintenance flag is private to the package body and is changed through `SET_MAINTENANCE_MODE`. This avoids exposing the flag for arbitrary direct modification. The flag is in package state for the current database session; it is not a persistent database setting.
- **Automatic score and grade consistency:** The score trigger derives the grade from the rounded score so that an enrollment cannot store a score and a grade that disagree through ordinary inserts or updates.
- **Statement-level capacity validation:** Capacity is an aggregate rule about the final set of enrollment rows affected by a statement. It is checked once after the statement rather than once for each row.
- **Audit rows share the transaction:** This makes an audit record correspond to a committed enrollment change. If the change is rolled back, its audit row is rolled back too.
- **Separate trigger management from Go-Live testing:** Disabling and enabling triggers are DDL operations, which have transaction effects explained in Question 2 below.

### Lessons learned

- Trigger timing matters. A row-level trigger and a statement-level trigger see different stages of a DML operation and are suitable for different kinds of rules.
- Aggregate checks involving the table currently being changed need special care. A row trigger cannot safely query that mutating table.
- A trigger that raises an error can reject a multi-row statement, so testing with `INSERT ... SELECT` is important.
- A successful test should verify both the expected error or data change and the state after rollback.
- Triggers are useful as a database-wide enforcement layer, but they should not be treated as a replacement for clear application-level feedback.

### Challenges faced

- The capacity rule applies to the combined result of all rows in a statement. Checking it row by row can fail with a mutating-table error or make the logic depend on intermediate row processing.
- Tests that deliberately cause errors need to capture `SQLCODE` and restore package state in their exception handlers. The maintenance test resets maintenance mode even when the expected error is raised.
- DDL and DML behave differently in Oracle. Trigger enable/disable operations cannot safely be treated like ordinary transactional test steps.
- The report package source contains placeholders for the Assignment 5 package declarations and implementation. Those Assignment 5 declarations and routines must be retained in the actual package if they are still required; replacing them with placeholders would not preserve them.

## 5. README questions

### Question 1 — Why does the row-level capacity check fail, and why does the statement-level trigger solve the problem?

#### First attempt: check capacity in the row-level insert trigger

The capacity rule, R4, concerns the total number of Active enrollments in a course. A tempting first attempt is to add a query like this to `TRG_ENROLLMENTS_BEFORE_INSERT`:

```sql
SELECT COUNT(*)
INTO   v_active
FROM   enrollments
WHERE  course_id = :NEW.course_id
AND    status = 'Active';

IF v_active >= v_max_students THEN
    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        'course is already at capacity');
END IF;
```

Then test it with a multi-row statement such as:

```sql
INSERT INTO enrollments (enrollment_id, student_id, course_id)
SELECT 90000 + ROW_NUMBER() OVER (ORDER BY s.student_id),
       s.student_id,
       115
FROM   students s
WHERE  s.student_id IN (1020, 1021);
```

Use IDs and student rows that are valid for your database and do not already conflict with existing enrollment IDs or constraints.

#### Screenshot of the error

**Add a screenshot of the actual Oracle error produced by your test here.** Do not use a recreated or guessed screenshot; capture the error from your own database session.

Suggested location:

```text
images/question-1-mutating-table-error.png
```

For example, after adding the screenshot to that location, include it in this README with:

```markdown
![Oracle mutating-table error from the row-level capacity-check test](images/question-1-mutating-table-error.png)
```

#### What the error means

Oracle may report a mutating-table error, commonly `ORA-04091: table ... is mutating, trigger/function may not see it`, when a row-level trigger queries `ENROLLMENTS` while the same DML statement is changing `ENROLLMENTS`.

The table is “mutating” because Oracle is still processing the statement's rows. During that row-level processing, the complete final set of rows affected by the statement is not yet available for a reliable aggregate check. With `INSERT ... SELECT`, the statement may insert several rows, so checking the count before each row cannot reliably validate the final total.

#### Why the statement-level trigger solves the problem

`TRG_ENROLLMENTS_CAPACITY` is an AFTER STATEMENT trigger. It runs once the row-level work for the statement is complete, so it can query `ENROLLMENTS` and check the resulting Active enrollment counts without querying the table from a row-level trigger while it is mutating.

If any course is over capacity, it raises `-20103`. The statement is then rejected rather than leaving the over-capacity insert committed. This approach also checks the combined effect of all rows inserted by the statement, not just one row at a time.

The supplied trigger checks all courses with a non-null `MAX_STUDENTS` value. A null capacity is not treated as a limit by the `COUNT(*) > c.max_students` condition.

### Question 2 — What does it mean that `ALTER TRIGGER` is DDL, and why is trigger management outside the Go-Live test?

`ALTER TRIGGER ... DISABLE` and `ALTER TRIGGER ... ENABLE` are DDL statements. In Oracle, DDL implicitly commits outstanding transaction work before it runs; a successful DDL operation also commits. Therefore, if the session has uncommitted DML, running `ALTER TRIGGER` can commit that work. A later `ROLLBACK` cannot undo a transaction that has already been committed.

The Go-Live test intentionally makes changes and then rolls them back to prove that the starting data is restored. Putting trigger-management DDL inside that test could commit changes before the final rollback and invalidate that test. For this reason, trigger management is kept in a separate script. The separate script also explicitly re-enables the audit trigger after its test.

### Question 3 — Which `registrar_pkg` checks are redundant after triggers enforce R3, R4, and R11?

The trigger script enforces the rules described in the supplied code, including student eligibility for enrollment, course capacity, and score/grade validation. The README question identifies R3, R4, and R11, but the Assignment 5 `registrar_pkg` source and the full rule-to-number mapping are not included in the material provided here. Therefore, the exact `registrar_pkg` checks for R3 and R11 cannot be identified confidently from this script alone.

For each of R3, R4, and R11, compare the corresponding `registrar_pkg` check with the trigger implementation:

- If the package check duplicates a rule now enforced by a trigger, it is redundant as a **database-integrity check**. The trigger will still protect the data if another application, script, or user performs DML without calling `registrar_pkg`.
- The package check can still be useful as an **early validation** that returns a clearer message before attempting DML.
- I would keep useful package-level checks for user-friendly feedback, but treat the triggers as the authoritative enforcement layer. I would avoid maintaining two implementations of complex rule logic unless there is a clear benefit, because duplicated logic can drift out of sync.
- For R4 specifically, the capacity rule is enforced by `TRG_ENROLLMENTS_CAPACITY`. Any corresponding `registrar_pkg` capacity pre-check is therefore not the only protection required. It may still provide an early, friendly response, but the trigger must remain to protect the database from callers that bypass the package.

To make this answer exact, add the relevant `registrar_pkg` code and rule definitions from Assignment 5, then name each duplicated check and explain whether it supplies early feedback or duplicates database enforcement.

## 6. Baseline data-quality queries and row counts

The following three queries check the database state. Run them against the database after the project changes have been rolled back, and record the actual number of rows returned by each query below.

**The SQL source provided does not include the result sets or a database connection. The row counts must therefore be filled in from your own query run. Do not report a guessed count.**

| Baseline check | Rows returned |
|---|---:|
| Grade mismatches | 13 rows selected |
| Capacity violations |  0 rows selected |
| Student formatting issues |  0 rows selected |

### 6.1 Grade mismatches

This query returns graded enrollments whose stored grade is missing or differs from the grade calculated using the R5 score bands.

```sql
SELECT x.enrollment_id,
       x.student_name,
       x.course_code,
       x.score,
       x.stored_grade,
       x.correct_grade
FROM (
    SELECT e.enrollment_id,
           s.first_name || ' ' || s.last_name AS student_name,
           c.course_code,
           e.score,
           e.grade AS stored_grade,
           CASE
               WHEN e.score >= 90 THEN 'A'
               WHEN e.score >= 80 THEN 'B'
               WHEN e.score >= 70 THEN 'C'
               WHEN e.score >= 60 THEN 'D'
               ELSE 'F'
           END AS correct_grade
    FROM   enrollments e
    JOIN   students s ON s.student_id = e.student_id
    JOIN   courses c ON c.course_id = e.course_id
    WHERE  e.score IS NOT NULL
) x
WHERE  x.stored_grade IS NULL
   OR  x.stored_grade <> x.correct_grade
ORDER BY x.enrollment_id;
```

**Rows returned:13 rows selected. .** If this query returns no rows, no graded enrollment has a missing or incorrect stored grade under the R5 bands.

### 6.2 Capacity violations

This query returns courses whose Active enrollment count is greater than `MAX_STUDENTS`.

```sql
SELECT c.course_id,
       c.course_code,
       c.max_students,
       COUNT(*) AS active_enrollments
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
WHERE  e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(*) > c.max_students
ORDER BY c.course_code;
```

**Rows returned: 0 rows selected.** An empty result is a valid result: it means the query found no course whose Active enrollment count exceeded its non-null capacity.

### 6.3 Student formatting issues

This query returns students whose e-mail is not lower case or whose first or last name differs from `INITCAP` proper case.

```sql
SELECT s.student_id,
       s.first_name,
       s.last_name,
       s.email,
       CASE
           WHEN s.email <> LOWER(s.email) THEN 'EMAIL'
       END AS email_issue,
       CASE
           WHEN s.first_name <> INITCAP(s.first_name) THEN 'FIRST_NAME'
       END AS first_name_issue,
       CASE
           WHEN s.last_name <> INITCAP(s.last_name) THEN 'LAST_NAME'
       END AS last_name_issue
FROM   students s
WHERE  s.email      <> LOWER(s.email)
   OR  s.first_name <> INITCAP(s.first_name)
   OR  s.last_name  <> INITCAP(s.last_name)
ORDER BY s.student_id;
```

**Rows returned: 0 rows selected..** If this query returns no rows, it found no students with a formatting mismatch under these comparisons.

## 7. Testing and rollback

The Go-Live test checks successful validation and expected errors for the assignment's test cases. It records audit activity, runs the audit report, and then rolls back the DML test changes. After the rollback it checks that the enrollment, student, course-capacity, and audit-table state is restored.

The final proof query in the script checks the expected starting totals:

- Enrollments: **75**
- Students: **50**
- Course 115 capacity: **35**
- Audit rows: **0**

These are the expected values stated in the supplied test script. Confirm them against the actual output from your database before submitting.

## 8. Conclusion

The triggers provide database-level enforcement for the enrollment rules while the packages centralize error handling, maintenance mode, score/grade utilities, and audit reporting. The most important design lesson was matching each rule to the appropriate trigger timing: row triggers handle per-row validation and auditing, while the statement-level capacity trigger handles an aggregate rule after all rows in a statement have been processed.

# END OF REPORT
