# AUCA Registrar Module 2.0 — Assignment 5 (Packages)

**Student:** Mutangana Benoni
**Student ID:** 20252SEN412
**Course:** INSY 8311 — Database Development with PL/SQL
**Institution:** Adventist University of Central Africa (AUCA)
**Database:** XEPDB1, lecturer schema (`STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, `DEPARTMENTS`, `REGISTRAR_LOG`)

---

## 1. What this project delivers

Assignment 4 produced a working Registrar Module built from a dozen standalone
functions and procedures. It worked, but the fixed values of the business rules
were typed in several places, internal helpers such as the eligibility check
were callable by anybody, and there was no way to ask the module what it had
done during a working session.

Registrar Module 2.0 rebuilds the same behaviour as **four packages**:

| Package | Role |
|---|---|
| `reg_constants_pkg` | the one place where every fixed value of rules R1–R10 is defined |
| `reg_util_pkg` | read-only shared functions, two of them overloaded |
| `registrar_pkg` | enrollment, scores and GPA, with private routines and session state |
| `report_pkg` | tuition, the student transcript and the course report |

## 2. Files and the order to run them

| File | Phase | What it does |
|---|---:|---|
| `00_lab_schema_and_data.sql` | — | **not part of the submission.** Rebuilds the lab schema and a dataset on a private database, so the seven scripts below can actually be run and their output captured. On the lecturer's database it is not run: the tables and rows are already there. |
| `01_setup_and_baseline.sql` | 0 | creates `REGISTRAR_LOG`, `REGISTRAR_LOG_SEQ` and `ENROLLMENT_SEQ` only when they are missing, then captures the three SQL baselines |
| `02_reg_constants_pkg.sql` | 1 | the constants specification, with no body |
| `03_reg_util_pkg.sql` | 2 | the shared functions, the overloading note, and one query that calls all six from SQL |
| `04_registrar_pkg.sql` | 3 | the public interface, the private routines, the session counters and the initialization section |
| `05_report_pkg.sql` | 4 | tuition functions, the transcript (cursor `FOR` loop) and the course report (explicit + parameter cursor) |
| `06_integration_test.sql` | 5.1 | tests P1–P15 in one transaction, then `ROLLBACK` and the proof that nothing was left behind |
| `07_package_management.sql` | 5.2 | status, source size, dependencies, recompilation, and the retirement of the Assignment 4 objects |

Run them in numerical order with **Run Script (F5)** in SQL Developer, so that
`DBMS_OUTPUT`, `PROMPT` lines and query grids all appear in the script output.

## 2a. The schema the packages are written against

The four packages use the standard lab schema of this course. These are the
columns they read and write, and nothing else:

| Table | Columns used by the module |
|---|---|
| `STUDENTS` | `STUDENT_ID`, `FIRST_NAME`, `LAST_NAME`, `GPA`, `STATUS` |
| `COURSES` | `COURSE_ID`, `COURSE_CODE`, `COURSE_NAME`, `CREDITS`, `MAX_STUDENTS`, `DEPARTMENT`, `SEMESTER` |
| `ENROLLMENTS` | `ENROLLMENT_ID`, `STUDENT_ID`, `COURSE_ID`, `ENROLLMENT_DATE`, `STATUS`, `SCORE`, `GRADE` |
| `REGISTRAR_LOG` | `LOG_ID`, `ACTION`, `STUDENT_ID`, `COURSE_ID`, `DETAILS`, `LOGGED_BY`, `LOGGED_AT` |

Three points about this schema are worth stating, because the packages rely on
them:

* **`COURSES.DEPARTMENT` holds the department name**, not a foreign key. That is
  why `report_pkg.course_report(p_department IN VARCHAR2)` filters `COURSES`
  directly and never joins `DEPARTMENTS`. `EMPLOYEES.DEPARTMENT` works the same
  way; `DEPARTMENTS.DEPARTMENT_NAME` is the lookup table for the organisation
  chart, which this module does not touch.
* **`COURSES.SEMESTER`** is where the initialization section of `registrar_pkg`
  reads the current semester for the enrollment message.
* **The course level lives inside `COURSES.COURSE_CODE`.** There is no level
  column, so rule R4 reads the digits of the code
  (`REGEXP_SUBSTR(course_code, '[0-9]+')`) and compares them with
  `c_level_senior`. `CS501` is therefore a 500-level course regardless of its
  `COURSE_ID`.

`EMPLOYEES` and `DEPARTMENTS` remain part of the database but are not used by
any of the four packages.

Section 0.3 of `01_setup_and_baseline.sql` checks all 26 columns above and
prints `OK` or `MISSING` for each, so the match is confirmed in the script
output before any package is created. The same script also prints the full
column list of `STUDENTS`, `COURSES` and `ENROLLMENTS` for the report.

### The local verification database

The output in the report was captured by running the scripts on a private
database built for that purpose, because the lab database was not available on
the machine used for development. `00_lab_schema_and_data.sql` creates the five
tables and a dataset shaped so that every expected value in the Phase 5 test
matrix holds:

| Reconstructed so that | Value |
|---|---|
| `ENROLLMENTS` row count | 75 |
| Active enrollments in course 103 (`CS202`) of 30 places | 16, so `seats_left` is 14 |
| Active credits of student 1001 | 14, so tuition is RWF 2,100,000 |
| Active credits of student 1010 once P1 has run | 10, so tuition is RWF 1,500,000 |
| Stored GPA of student 1010, and the graded scores behind it | 2.80, moving to 3.05 once the P8 score of 87.5 is stored |
| Course 115 (`ENG101`) | 3 Active enrollments, so it is full once the test lowers `max_students` to 3 |
| Course 107 (`CS501`) | seats free and student 1016 not enrolled, so P3 reaches the GPA rule rather than `COURSE FULL` |

This file is a test harness, not course work. It is listed here so the origin of
the captured output is on the record: those runs are real, but the rows they ran
against were rebuilt locally and are not the lecturer's data. Running the seven
scripts on the lecturer's database needs no part of it.

## 3. How the four packages depend on each other

```
                       reg_constants_pkg          (specification only)
                                |
              +-----------------+------------------+
              |                                    |
         reg_util_pkg  <------------------  registrar_pkg
              ^                                    (uses letter_grade,
              |                                     round_score,
              |                                     student_name, seats_left)
              |
         report_pkg
      (uses format_rwf, letter_grade, seats_left,
       and the tuition rate constant)
```

* `reg_constants_pkg` depends on nothing. It is the bottom of the stack, and
  every other package reads its constants.
* `reg_util_pkg` depends only on `reg_constants_pkg` and on the tables it
  queries. It knows nothing about enrollment.
* `registrar_pkg` depends on `reg_constants_pkg` and `reg_util_pkg`. It is the
  only package that writes to `ENROLLMENTS`, `STUDENTS.GPA` and
  `REGISTRAR_LOG`.
* `report_pkg` depends on `reg_constants_pkg` and `reg_util_pkg`. It never
  calls `registrar_pkg`, because a report must not be able to change anything.

The dependencies run in one direction only, so there is no cycle and the four
packages compile cleanly in the order 1, 2, 3, 4.
`07_package_management.sql` prints the same picture straight from
`USER_DEPENDENCIES`.

## 4. Public and private elements, and why

### `reg_constants_pkg` — everything public, no body

Constants are values, not behaviour. There is nothing to hide and nothing to
implement, so the package is a specification only.

### `reg_util_pkg` — everything public

All six functions are part of the agreed interface the lecturer's integration
test calls: `letter_grade`, `round_score`, two versions of `student_name`, two
versions of `seats_left`, `format_rwf`. None of them changes data, so each can
be used inside a `SELECT`. The body holds no private routine, because there was
nothing left over once the interface was defined.

### `registrar_pkg` — six public routines, everything else private

Public: `enroll_student` (two versions), `record_score`, `recalculate_gpa`,
`print_session_summary`, `reset_session`.

| Private element | Why it is private |
|---|---|
| `can_enroll` | It answers "may this enrollment happen?" but does not record anything. If callers could ask it directly, they could read the answer and then insert the `ENROLLMENTS` row themselves, and the enrollment would never reach `REGISTRAR_LOG`. Keeping it private makes `enroll_student` the only door, so rule R8 cannot be bypassed. |
| `log_action` | It is the module's own audit trail. A public logging routine would let anyone write rows describing actions that never happened, and the log would then prove nothing. |
| `g_session_start`, `g_current_semester` | Session facts the module records about itself. Nobody outside needs to change the moment the session began. |
| `g_enrolled`, `g_enroll_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates` | The five counters are only meaningful if the module alone maintains them. If they were public, any program could set `g_enrolled := 99` and the summary would be a fiction. Callers read them through `print_session_summary` and clear them through `reset_session`, which are the only two operations that make sense from outside. |

### `report_pkg` — four public routines, one private function

Public: `tuition_for_credits`, `tuition_for_student`, `student_transcript`,
`course_report`.

Private: `credits_for_student`, which sums the credits of a student's Active
enrollments. It is private because nobody outside asked for that number on its
own, and because keeping it in one place means `tuition_for_student` and
`student_transcript` can never disagree about which credits are chargeable.

### Where the fixed values live

No value from the rules table is typed inside `reg_util_pkg`, `registrar_pkg` or
`report_pkg`. The grade bounds, the letters themselves, the score range and
rounding step, the GPA divisor, maximum and scale, the 500 level and its minimum
GPA, the tuition rate, the currency code, `'Active'`, the five log action names
and the six rejection reasons all come from `reg_constants_pkg`. Two constants
are even derived from another constant rather than retyped: `c_pass_mark` is
defined as `c_grade_d_min`, and `tuition_for_student` applies the rate only
through `tuition_for_credits`.

## 5. Answers to the README questions

### Question 1 (Phase 1) — why `reg_constants_pkg` has no body, and what a new tuition rate would cost

A package body is needed only when the specification promises behaviour that has
to be implemented: the executable part of a procedure or function, a private
declaration, or an initialization section. `reg_constants_pkg` declares nothing
of the kind. Every element is a `CONSTANT` whose value is given in the
declaration itself, so the specification is already complete. Creating an empty
body would add an object to maintain and recompile for no benefit, and Oracle
would report it as a body with nothing in it. A specification-only package is
the normal shape for a constants package.

If the tuition rate changed next year, the change would be made in exactly one
line of `reg_constants_pkg`:

```sql
c_tuition_per_credit CONSTANT NUMBER := 165000;   -- was 150000
```

Recompiling that specification immediately marks every dependent object
`INVALID`, because a specification is part of the interface its callers compiled
against. In this module those dependents are the bodies of `reg_util_pkg`,
`registrar_pkg` and `report_pkg`, plus any of their specifications that
reference a constant. Oracle recompiles them automatically the next time they
are called, and `ALTER PACKAGE ... COMPILE` can do it immediately and on
purpose. What matters is that **no source code anywhere else has to be edited**:
the single line above is the whole change. In the Assignment 4 version, `150000`
appeared in several standalone objects, and each of them would have had to be
found and rewritten by hand — with a real risk of missing one and billing two
different rates.

### Question 2 (Phase 3) — when the initialization section runs

The statements between the body's final `BEGIN` and its `END` are the
initialization section. Oracle runs them **once per session, when the package is
first instantiated** — that is, the first time anything in the package is
touched in that session, whether it is a procedure call or a reference to a
package variable. They do not run when the package is created or compiled, and
they do not run once per call.

What the output showed:

* **First call in a session.** `04_registrar_pkg.sql` calls
  `print_session_summary`, and the line `registrar_pkg loaded for [semester]`
  appears before the summary. The start time and the semester are set, and the
  counters are at zero.
* **Second call in the same session.** The script calls
  `print_session_summary` again immediately afterwards. The `loaded for ...`
  line does **not** appear a second time. The session start time is identical to
  the first call's, and the counters show the values accumulated so far, not
  zeros. The package was already instantiated, so the initialization section was
  skipped.
* **New session.** Reconnecting (or opening a second SQL Developer worksheet on
  its own connection) and calling the package again prints
  `registrar_pkg loaded for [semester]` once more, with a **later** start time
  and all five counters back at zero. Package state is private to each session:
  nothing is shared between two connections, and nothing survives a
  disconnection.
* One extra observation, visible in `07_package_management.sql`: after
  `ALTER PACKAGE registrar_pkg COMPILE BODY`, the next call in the same session
  prints the `loaded for ...` line again with a new start time. Recompiling the
  body discards the existing instantiation, so the package is initialized afresh.

### Question 3 (Phase 5) — `print_session_summary` after the `ROLLBACK`

`06_integration_test.sql` prints the summary at P12 (inside the transaction),
then rolls back, then prints it again before `reset_session` is called.
**The counters did not go back to their earlier values. They were identical
before and after the `ROLLBACK`.**

The reason is that the counters are not database data. They are PL/SQL variables
in the package's session state, held in the memory of the session (the UGA),
while `ROLLBACK` works on the undo information the database keeps for its own
data blocks. A transaction can only undo what it recorded: the `ENROLLMENTS`
row, the `STUDENTS.GPA` update and the `REGISTRAR_LOG` rows were all written
with DML, so all of them disappeared. The five `PLS_INTEGER` assignments such as
`g_enrolled := g_enrolled + 1` were never part of a transaction, so there is
nothing for `ROLLBACK` to reverse.

The result after the rollback is therefore honest but easy to misread: the
summary still says one student was enrolled and five requests were rejected,
while `ENROLLMENTS` is back to 75 rows and `REGISTRAR_LOG` is empty. The
counters describe **what this session attempted**, not what the database kept.
That is exactly what the Registrar asked for in the scenario — a record of the
working session that costs no extra writes — and it is why `reset_session`
exists: clearing the counters is a deliberate act, because the database cannot
do it for us. For a figure that must agree with the committed data, the query to
run is a `COUNT` over `REGISTRAR_LOG`, not the summary.

### Question 4 (Phase 5) — why a new body does not invalidate the callers, while a new specification can

Oracle splits a package in two for exactly this reason. The **specification** is
the contract: the names, the parameters with their modes and types, the return
types, the public constants and types. The **body** is how the contract is met.
When another object is compiled against the package, Oracle records a dependency
on the specification and stores the information it needs to make a call — the
signature and the slot of each routine in the package's internal table. The body
is never part of what the caller compiled against.

So replacing a body changes the implementation behind an unchanged contract.
Every recorded signature still fits, so nothing the callers depend on has moved
and Oracle leaves them `VALID`. `07_package_management.sql` demonstrates this:
after `ALTER PACKAGE registrar_pkg COMPILE BODY`, `report_pkg` and
`reg_util_pkg` are still `VALID` and no recompilation of them happens.

Changing a specification can break the contract, and Oracle cannot tell in
advance whether it did. Adding a parameter, changing a type, reordering the
routines or removing an element all change what a caller must emit at the call
site. Oracle therefore invalidates everything that depends on that
specification, and each dependent is recompiled against the new contract — on
its next use, or on demand with `ALTER PACKAGE ... COMPILE`. If the change was
genuinely incompatible, that recompilation fails and the problem is found at
once instead of at run time. (Modern Oracle can be finer-grained than this: with
fine-grained dependency tracking, a caller is only invalidated when the part of
the specification it actually uses changes. The rule of thumb still holds, and it
is the reason to keep as little as possible in a specification.)

The practical lesson for this module is the one the IT department asked for:
because `can_enroll` and `log_action` live in the body, their logic can be
rewritten at any time without disturbing a single caller of `registrar_pkg`.

## 6. Overloading

`reg_util_pkg` has two versions of `student_name` and two of `seats_left`, and
`registrar_pkg` has two versions of `enroll_student`. Oracle chooses between
them from the formal parameter list: the number of parameters and the data type
family of each, in order.

```text
student_name(1001)                      -> one NUMBER    -> version 1
student_name('jean', 'uwase')           -> two VARCHAR2  -> version 2
seats_left(103)                         -> one NUMBER    -> version 1
seats_left('CS202')                     -> one VARCHAR2  -> version 2
enroll_student(1010, 103, msg)          -> NUMBER, NUMBER   -> by id
enroll_student(1001, 'CS101', msg)      -> NUMBER, VARCHAR2 -> by code
```

Two versions that both took a single `NUMBER` parameter would not work. Their
signatures would be identical, because the parameter **name** and the **return
type** are not part of the signature. Oracle rejects the package at compile time
(`PLS-00305`), or cannot resolve the call (`PLS-00307`, "too many declarations
of ... match this call"). The same applies to `VARCHAR2` against `CHAR` or
`NUMBER` against `INTEGER`: those are in the same data type family, so they
produce the same signature.

In both overloaded pairs, the second version does not repeat the first version's
work. `seats_left(p_course_code)` translates the code into an id and calls
`seats_left(p_course_id)`; `enroll_student(p_student_id, p_course_code, ...)`
translates the code and calls the id version, so the enrollment logic — the
eligibility check, the insert, the log row and the counter — exists exactly
once. `student_name(p_student_id)` reads the row and then calls
`student_name(p_first_name, p_last_name)` to format it, so the two versions can
never disagree about how a name looks.

## 7. Business rules and where they are enforced

| Rule | Where |
|---|---|
| R1 Active students only | `registrar_pkg.can_enroll`, using `c_status_active` |
| R2 no double enrollment | `registrar_pkg.can_enroll` |
| R3 capacity | `reg_util_pkg.seats_left`, called by `can_enroll` and `report_pkg.course_report` |
| R4 500-level needs GPA 3.0 | `registrar_pkg.can_enroll`, using `c_level_senior` and `c_min_gpa_senior`; the level is read from the digits of `COURSE_CODE` |
| R5 score range and rounding | `registrar_pkg.record_score` for the range, `reg_util_pkg.round_score` for the half mark |
| R6 letter grades | `reg_util_pkg.letter_grade`, used by `record_score`, `student_transcript` and `course_report` |
| R7 GPA formula | `registrar_pkg.recalculate_gpa`, using `c_gpa_divisor`, `c_gpa_max`, `c_gpa_scale` |
| R8 logging | `registrar_pkg.log_action`, private, with the five action constants |
| R9 no `COMMIT`/`ROLLBACK` in a package | no transaction control appears in any of the four packages; the scripts commit or roll back |
| R10 tuition | `report_pkg.tuition_for_credits`, applied by `tuition_for_student` |

## 8. Test matrix (Phase 5.1)

Fill the last column from the script output and paste the screenshots into the
PDF report.

| Test | Call | Expected result | Actual result |
|---|---|---|---|
| P1 | `enroll_student(1010, 103, ...)` | Enrolled | |
| P2 | `enroll_student(1001, 'CS101', ...)` | Rejected: ALREADY ENROLLED | |
| P3 | `enroll_student(1016, 'CS501', ...)` | Rejected: GPA TOO LOW | |
| P4 | `enroll_student(1049, 104, ...)` | Rejected: STUDENT NOT ACTIVE | |
| P5 | `enroll_student(1020, 'ENG101', ...)` | Rejected: COURSE FULL | |
| P6 | `enroll_student(1030, 'XX999', ...)` | Rejected: COURSE NOT FOUND | |
| P7 | `reg_util_pkg.seats_left(103)` and `seats_left('CS202')` | both return the same number (13, because P1 has already taken one of the 14 free places) | |
| P8 | `record_score(P1 enrollment, 87.3, ...)` | Score saved: 87.5 (B) | |
| P9 | `record_score(5, 105, ...)` | rejected, score unchanged | |
| P10 | `recalculate_gpa(1010, ...)` | 2.80 -> 3.05 | |
| P11 | `report_pkg.tuition_for_student(1001)` and `(1010)` | RWF 2,100,000 and RWF 1,500,000 | |
| P12 | `print_session_summary` | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 | |
| P13 | `reset_session`, then `print_session_summary` | all counters 0 | |
| P14 | `registrar_pkg.can_enroll(1010, 103)` from outside | `PLS-00302: component 'CAN_ENROLL' must be declared` | |
| P15 | after `ROLLBACK` | 75 enrollments, no test rows in `REGISTRAR_LOG` | |

Notes on reading the output:

* **P11.** `tuition_for_student` is called *after* P1 has added student 1010 to
  course 103 inside the same transaction, so 1010's figure includes the credits
  of that new enrollment. Record what the script prints, and state in the report
  which credits it covers. The same function run before P1, or after the
  `ROLLBACK`, gives the Phase 0 baseline figure.
* **P13** is deliberately the **last** step of the script, after the `ROLLBACK`,
  so that question 3 can be answered with counters that are still non-zero.
  Running `reset_session` at position 13 would have erased exactly the evidence
  that question asks about.
* **P14** stays commented out in the delivered script, so that the whole file
  runs without an error. Uncomment it once, capture the `PLS-00302` screenshot,
  and comment it out again. The script also queries `USER_PROCEDURES`, which
  publishes only the six public routines: `can_enroll` and `log_action` do not
  appear there at all, which is the same proof without an error message.
* **P15** compares against counts captured before the test with
  `COLUMN ... NEW_VALUE`, rather than against the number 75 typed in by hand, so
  the proof still works on a database whose baseline differs.

## 9. Lessons learned

Packaging turned out to be much more than tidying files into folders. The
moment the twelve standalone objects became four packages, three things that had
been impossible became easy.

The first is **having one source of truth**. In Assignment 4 the number 150000
and the string `'Active'` were typed in several places, and keeping them in step
was a matter of memory. Now a rule change is a one-line edit in
`reg_constants_pkg`, and the compiler finds every object that needs to be
rebuilt. Writing question 1 made me realise that this is the real reason a
constants package is worth a file of its own.

The second is **being able to hide things**. A standalone function is visible to
anyone with `EXECUTE` on it, so `fn_can_enroll` and `pr_log_action` were part of
the module's interface whether I wanted them to be or not. Moving them into the
body shrank the public surface from twelve objects to sixteen routines across
four clearly-labelled interfaces, and the `PLS-00302` error in P14 is a feature,
not a failure: it is the database enforcing a design decision that used to live
only in a comment.

The third is **session state**. Package variables gave the Registrar the
session summary without one extra row of storage, and they taught me the sharpest
lesson of the project — that this state sits outside the transaction. The
`ROLLBACK` in P15 undid every row the test wrote and left the counters exactly
where they were. I had expected them to fall back too, and understanding why
they did not clarified the difference between data the database protects and
memory that merely belongs to my session.

Overloading was the last surprise. I had thought of it as two routines sharing a
name, but writing `seats_left` and `enroll_student` showed that it is really one
piece of logic with two front doors: the second version exists only to translate
a course code into a course id and hand over to the first. The interface became
friendlier for the staff working from paper forms, and the amount of logic to
maintain did not grow at all.

## 10. Challenges faced

**Deciding what the specification should promise.** My first draft of
`registrar_pkg` had `can_enroll` in the specification, because Assignment 4 had
it as a public function and the integration test seemed to need it. Working
through what a caller could then do — read the eligibility answer and insert the
`ENROLLMENTS` row directly, with no log row — convinced me that the rule from
the ground rules is practical and not decorative: put in a specification only
what other programs need.

**Keeping the rule values out of three packages.** It was tempting to write
`>= 90` in `letter_grade` and `* 150000` in `tuition_for_student`, because the
constant reference is longer than the number. Resisting that produced two useful
habits: deriving `c_pass_mark` from `c_grade_d_min` rather than retyping 60, and
making `tuition_for_student` apply the rate only through `tuition_for_credits`,
so the rate is touched in exactly one function.

**Finding the course level without a level column.** Rule R4 is expressed in
terms of codes like `CS501`, but there is no numeric level column. Reading the
digits out of `COURSE_CODE` with `REGEXP_SUBSTR(course_code, '[0-9]+')` and
comparing with `c_level_senior` keeps the rule where the rule belongs, and does
not depend on the course id happening to be large.

**Ordering the test so that question 3 could be answered.** The test matrix puts
`reset_session` at P13, before the `ROLLBACK` at P15, while question 3 asks for a
summary taken after the `ROLLBACK` and before `reset_session`. Following both
literally is impossible, so P13 was moved to the end of the script and the
reason is stated in the file and in section 8 above. This was the point where I
understood that the counters are session memory rather than data.

**Retiring the old objects safely.** Dropping twelve objects by hand is the kind
of step where a typo is silent until something breaks. The script in Phase 5.2
proves with `USER_DEPENDENCIES` that nothing refers to an object, drops it only
then, keeps and reports anything still in use, and tolerates an object that was
already gone — so it can be run twice without failing. A smoke test at the end
enrolls one student, checks a tuition figure and rolls back, which proves the
module still stands on its own once Assignment 4's objects are gone.

## 11. Test evidence

The PDF report contains the full source of the four packages, a screenshot of
every test output including the `PLS-00302` error from P14, the completed
"Actual result" column of the Phase 5 table, and the Phase 0 baselines next to
the Phase 4 figures they must agree with.
