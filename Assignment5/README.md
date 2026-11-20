# Assignment 5: Registrar Module 2.0 (Packages)
# Database Development with PL/SQL
# Name: Cedrick Rukundo
# ID: 27946
# Branch: 27946_cedrick_rukundo_assignment5



## What this project is about


In Assignment 4 I built the Registrar Module as 12 separate functions and procedures. It worked, but it was hard to manage. Fixed values like 25 and 150,000 were typed in several places, and internal helpers like the eligibility check could be called by anyone.

In this project I rebuilt the module as 4 packages. Every fixed value is now written once, the internal routines are hidden, a student can be enrolled by course ID or by course code, and the Registrar can see a summary of a working session without anything extra written to the database. At the end, the old standalone objects are removed.

## Files in the Assignment5 folder and what's inside them

`01_setup_and_baseline.sql:` Log table check (keeps the Assignment 4 table if it exists) and 3 baseline queries: tuition, grade distribution, current objects

`02_reg_constants_pkg.sql:` reg_constants_pkg (specification only)

`03_reg_util_pkg.sql:` reg_util_pkg: shared functions with overloading
`04_registrar_pkg.sql:` registrar_pkg: enrollment, scores, GPA, session counters

`05_report_pkg.sql:` report_pkg: tuition, student transcript, course report
`06_integration_test.sql:` The integration test P1 to P15, ending with ROLLBACK
`07_package_management.sql:` Package list, dependencies, recompile, and removal of the old objects
`README.md:` This file
`27946_cedrick_rukundo_assignment5.pdf:` The report with all the code and the screenshots
# How to run them

Run the scripts as `lecturer` in XEPDB1, in the order of their numbers, with Run Script (F5). Script 01 keeps `REGISTRAR_LOG` if it exists (it did, from Assignment 4) and creates it only when it is missing. Script 06 changes data but ends with a ROLLBACK. Script 07 drops the 12 old Assignment 4 objects, so it is run last.

One thing I noticed: if a package body is recompiled while my session is using it, the next call in that session gives `ORA-04068` once (the package state was discarded). Running the call again works.

## How the four packages depend on each other

```
reg_constants_pkg            (no dependency: it only holds values)
      ^        ^        ^
      |        |        |
reg_util_pkg   |        |        uses the constants (grade limits, step, status)
      ^        |        |
      |        |        |
registrar_pkg -+        |        uses reg_util_pkg and the constants
report_pkg -------------+        uses reg_util_pkg and the constants
```

I checked this with `USER_DEPENDENCIES` in script 07:

| Referenced package | Used by |
|-|-|
| REG_CONSTANTS_PKG | the bodies of REG_UTIL_PKG, REGISTRAR_PKG and REPORT_PKG |
| REG_UTIL_PKG | the bodies of REGISTRAR_PKG and REPORT_PKG (the list also shows its own body depending on its own specification, which is normal) |

`registrar_pkg` and `report_pkg` do not use each other. No package uses the old standalone objects (the check in script 07 gave 0).

Inside the packages, the routines call each other, so each piece of logic is written only once:

```
registrar_pkg.enroll_student (course code) -> enroll_student (course ID)
registrar_pkg.enroll_student (course ID)   -> can_enroll -> reg_util_pkg.seats_left
                                           -> log_action
                                           -> reg_util_pkg.student_name
registrar_pkg.record_score                 -> reg_util_pkg.round_score, letter_grade; log_action
registrar_pkg.recalculate_gpa              -> log_action
reg_util_pkg.seats_left (course code)      -> seats_left (course ID)
reg_util_pkg.student_name (ID)             -> student_name (first name, last name)
report_pkg.tuition_for_student             -> tuition_for_credits
report_pkg.student_transcript              -> reg_util_pkg.letter_grade, format_rwf; tuition_for_student
report_pkg.course_report                   -> reg_util_pkg.seats_left, letter_grade
```

## Where each business rule is enforced

| Rule | Where |
|---|---|
| R1 Only Active students can enroll | registrar_pkg.can_enroll (private) |
| R2 No double enrollment | registrar_pkg.can_enroll |
| R3 Seats limit | reg_util_pkg.seats_left, used by can_enroll |
| R4 500-level courses need GPA 3.0 | registrar_pkg.can_enroll |
| R5 Score 0 to 100, rounded to 0.5 | registrar_pkg.record_score and reg_util_pkg.round_score |
| R6 Letter grades | reg_util_pkg.letter_grade |
| R7 GPA = average / 25, maximum 4.00 | registrar_pkg.recalculate_gpa |
| R8 Everything is logged | registrar_pkg.log_action (private), used by the 3 public procedures that change data |
| R9 No COMMIT or ROLLBACK | none of the 4 packages has one; only the test script has a ROLLBACK |
| R10 Tuition RWF 150,000 per credit | report_pkg.tuition_for_credits and tuition_for_student |

No fixed value of the rules table is typed inside `reg_util_pkg`, `registrar_pkg` or `report_pkg`. They all come from `reg_constants_pkg`. The only places where I typed 150000 are my test queries in plain SQL (the Phase 0 baseline and the proof queries of scripts 03 and 05), because a package constant cannot be read directly in a plain SELECT.

## Public and private elements, and why

I put in a specification only what other programs need. Everything else is private in the body.

| Package | Public (in the specification) | Private (body only) |
|---|---|---|
| reg_constants_pkg | the 20 constants (all public) | none (there is no body) |
| reg_util_pkg | letter_grade, round_score, student_name (2 versions), seats_left (2 versions), format_rwf | none |
| registrar_pkg | enroll_student (2 versions), record_score, recalculate_gpa, print_session_summary, reset_session | can_enroll, log_action, the 5 session counters, g_session_start, g_semester, c_nls |
| report_pkg | tuition_for_credits, tuition_for_student, student_transcript, course_report | c_nls, fmt_number |

**reg_constants_pkg.** The constants must be public because the other packages read them. They are: the grade limits (`c_grade_a_min` to `c_grade_d_min`), `c_pass_mark`, the score range (`c_min_score`, `c_max_score`), `c_round_step`, the GPA formula (`c_gpa_divisor`, `c_gpa_max`), `c_min_gpa_500`, the status values, `c_tuition_per_credit` and the 5 log action names. I added `c_advanced_level_digit` ('5') because "500-level" is also a fixed value of rule R4.

**reg_util_pkg.** Everything is public because `registrar_pkg`, `report_pkg` and the SELECT queries all need these functions. I have no private element in this package, because I did not need one.

**Why each private element is private**

- **can_enroll** (registrar_pkg): it is an internal rule check. If it was public, someone could use its answer and skip the logging. The rules must only be used through `enroll_student`. In test P14 I call it from outside and Oracle refuses it with PLS-00302.
- **log_action** (registrar_pkg): if it was public, anyone could write a false row into REGISTRAR_LOG. Rule R8 says every action is logged, so only my procedures write the log.
- **The 5 counters** (g_enrolled, g_enroll_rejected, g_scores_saved, g_scores_rejected, g_gpa_updates): if they were public, any program could change them and the summary would no longer be true. They change only when a public procedure does a real action, and `reset_session` sets them to zero.
- **g_session_start and g_semester**: they are set once by the initialization section. Nobody else should change them.
- **c_nls** (in registrar_pkg and in report_pkg): a small constant with the text `NLS_NUMERIC_CHARACTERS='.,'`, so that numbers are always written with a point (3.5 and not 3,5). It is only a formatting detail of the body.
- **fmt_number** (report_pkg): writes a score without useless zeros (87.5 and 91, not 91.00). It is a helper used only by the transcript.
- **fmt** (inside record_score): the same idea as a local function that exists only inside that one procedure.

## Design decisions

- **The order of the checks in can_enroll** follows the assignment: STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND, ALREADY ENROLLED, COURSE FULL, GPA TOO LOW. ALREADY ENROLLED looks at every status, because the table has a UNIQUE rule on student and course. COURSE FULL uses "seats left <= 0". For R4 I take the first digit found in the course code (CS501 gives 5).
- **Enroll by course code.** The code version finds the course ID with `MAX(course_id)` (it gives NULL and not an error when the code does not exist). If there is no course it logs a rejection and answers 'Rejected: COURSE NOT FOUND'. If the course exists, it calls the ID version, so the enrollment logic exists only once.
- **The counters.** Every public procedure that changes data updates its counter on every path, also when it rejects. The GPA counter goes up only when the GPA really changed, because only then a log row is written.
- **The summary writes nothing.** `print_session_summary` only prints the counters, the start time and the semester. `reset_session` sets only the 5 counters back to zero; it keeps the start time and the semester.
- **The semester** is read in the initialization section with `MAX(semester)` from COURSES. All my courses are Fall 2024, so the message is 'Enrolled: Jack Anderson in CS202 (Fall 2024)'.
- **Functions never change data**, so they can be called from a SELECT. I proved it with one query that calls every function of `reg_util_pkg` on real rows.
- **Same behaviour as Assignment 4.** I kept the same order of checks, and the same `MAX(...)` trick in `record_score`, so a wrong enrollment ID can still be logged.
- **The older objects of other assignments** (the PROC_* procedures and FUNC_EMPLOYEE_CATEGORIES) are not part of this module. Script 07 drops only the 12 objects of Assignment 4, by name.

## How I tested

I ran every script after writing it and checked the result before going to the next one.

| Phase | What I checked | Result |
|---|---|---|
| 0 | Log table, 3 baseline queries | The table already existed, so it was kept (0 rows). Tuition for 1001 to 1010 (1001 = 2,100,000 ... 1010 = 1,050,000), CS distribution (CS202: A=2, B=5, C=1, 2 ungraded), 21 objects listed |
| 1 | Constants printed from a PL/SQL block | All values correct, package VALID, no errors |
| 2 | One SELECT that calls every function, plus edge cases (90, 80, 70, 60, 59.5, NULL, unknown ID, lowercase code) | All correct; both versions of `student_name` and `seats_left` agree |
| 3 | Compile check (the real tests are in script 06) | Specification and body VALID, no errors |
| 4 | Tuition compared with the baseline, 2 transcripts, 3 course reports | SAME for all 10 students; the CS report agrees with the Phase 0 distribution |
| 5 | Integration test P1 to P15 and the management script | See below |

### Phase 0 compared with Phase 4

The tuition from `report_pkg.tuition_for_student` is the same as my Phase 0 baseline for all 10 students. The Computer Science course report agrees with the Phase 0 grade distribution for every course (for example CS202: A=2, B=5, C=1 and 2 ungraded; CS402: B=2, C=1 and 1 ungraded).

### Integration test results (script 06)

| Test | Call | Expected | Actual |
|---|---|---|---|
| P1 | enroll_student(1010, 103) | Enrolled | Enrolled: Jack Anderson in CS202 (Fall 2024) |
| P2 | enroll_student(1001, 'CS101') | Rejected: ALREADY ENROLLED | Rejected: ALREADY ENROLLED |
| P3 | enroll_student(1016, 'CS501') | Rejected: GPA TOO LOW | Rejected: GPA TOO LOW |
| P4 | enroll_student(1049, 104) | Rejected: STUDENT NOT ACTIVE | Rejected: STUDENT NOT ACTIVE |
| P5 | enroll_student(1020, 'ENG101') | Rejected: COURSE FULL | Rejected: COURSE FULL |
| P6 | enroll_student(1030, 'XX999') | Rejected: COURSE NOT FOUND | Rejected: COURSE NOT FOUND |
| P7 | seats_left(103) and seats_left('CS202') | Both return 14 | 14 and 14 |
| P8 | record_score(P1 enrollment, 87.3) | Score saved: 87.5 (B) | Score saved: 87.5 (B) (the enrollment found by SQL had ID 163) |
| P9 | record_score(5, 105) | Rejected, score unchanged | Rejected: score must be between 0 and 100 (stored score 80 before, 80 after) |
| P10 | recalculate_gpa(1010) | 2.80 -> 3.05 | 2.80 -> 3.05 |
| P11 | tuition_for_student(1001) and (1010) | RWF 2,100,000 and RWF 1,500,000 | RWF 2,100,000 and RWF 1,500,000 |
| P12 | print_session_summary | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 |
| P13 | reset_session, then print_session_summary | All counters 0 | All 5 counters 0 |
| P14 | registrar_pkg.can_enroll(1010, 103) from outside | Compilation error PLS-00302 | PLS-00302 (screenshot in the report; the call is commented out in the script) |
| P15 | After ROLLBACK | 75 enrollments, no test rows in the log | 75 enrollments, 0 log rows; student 1049 Active again; course 115 has max 35 again; GPA of 1010 is 2.8 again |

The log before the ROLLBACK had exactly: ENROLL 1, ENROLL_REJECTED 5, GPA_UPDATE 1, SCORE 1, SCORE_REJECTED 1.

### Package management results (script 07)

- The 4 packages are listed with their size in lines (specification and body): `reg_constants_pkg` 38 (no body), `reg_util_pkg` 20 + 145, `registrar_pkg` 25 + 379, `report_pkg` 16 + 249. All are VALID.
- `ALTER PACKAGE registrar_pkg COMPILE BODY` worked and the package is still VALID.
- Before the drop, no package used any of the 12 old objects (count = 0). Then I dropped the 5 functions and the 7 procedures of Assignment 4. After that only the older FUNC_ and PROC_ objects of earlier assignments are left, and the 4 packages are still VALID.

## README questions

**Question 1: Why does reg_constants_pkg have no body, and what would have to be recompiled if the tuition rate changed next year?**

A constant gets its value in the specification (`c_tuition_per_credit CONSTANT NUMBER := 150000;`). A body is only needed for code that runs: procedures, functions or an initialization section. This package has none of these, so a body would be empty. If the rate changes, I change the number in the specification and recompile the specification. Then the packages that depend on it must be recompiled. From script 07 these are the bodies of `reg_util_pkg`, `registrar_pkg` and `report_pkg`. Only `report_pkg.tuition_for_credits` really uses the rate, so that is the code whose results change. Oracle can recompile the other bodies by itself the next time they are used, or I can do it with `ALTER PACKAGE ... COMPILE BODY`. No other code needs to be edited, which is the advantage of having the value in one place.

**Question 2: When does the initialization section run, and what did I observe when I called the package a second time in the same session and then in a new session?**

The initialization section runs one time per session, the first time something of the package is used in that session. I observed this in two ways:

- In script 06 the line `registrar_pkg loaded for Fall 2024` was printed only at the first call (P1). The later calls (scores, summary, summary after the ROLLBACK) did not print it again, and the session start time stayed 2026-11-13 15:02:58 in all the summaries.
- I also ran `print_session_summary` twice in a session. The message was printed before the first summary only, and both summaries showed the start time 2026-11-14 11:27:16. Then I disconnected and connected again (a new session) and ran it twice again. The message was printed again before the first summary only, and the start time was now 2026-11-14 11:29:23 in both summaries. All the counters were 0.

So the section runs again in every new session, but never twice in the same session. Each session has its own copy of the package variables.

**Question 3: After the ROLLBACK, why did the counters not go back to their earlier values?**

After the ROLLBACK I ran `print_session_summary` before `reset_session`, and the counters were still Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1, the same as before. The reason is that the ROLLBACK undoes only the changes made to the tables (the enrollment, the scores, the GPA and the log rows). The counters are package variables in the memory of my session, so they are not part of the transaction and the ROLLBACK does not touch them. They go back to zero only with `reset_session` or when the session ends. This also means that the summary says what the session did, and not what is saved in the database.

**Question 4: Why does changing a package body not force the callers to be recompiled, but changing the specification can?**

A program that calls a package depends on its specification, because the specification is the public interface: the names, the parameters and their types. The body is only the hidden implementation. If I change only the body, the interface is the same, so the callers stay VALID. I saw this in script 07: after `ALTER PACKAGE registrar_pkg COMPILE BODY` all the packages were still VALID. If I change the specification (for example a parameter, a name or a constant), the callers may no longer match it, so Oracle marks the objects that depend on it INVALID and they must be recompiled. This is why I keep the specifications small and stable. One more thing: recompiling a body discards the state of the package in the sessions that were using it (the `ORA-04068` that I mentioned above).

## Challenges I faced

1. **Overloading needs different types.** I had to understand how Oracle chooses between routines with the same name: it compares the number and the types of the arguments. Two versions with one NUMBER parameter each would have the same signature, so I made `seats_left` take a NUMBER in one version and a VARCHAR2 in the other (explained in a comment in script 03).
2. **Package constants cannot be used directly in a plain SELECT.** They work inside PL/SQL only. In my proof queries I wrote 150000 as a plain number, and I kept the packages themselves free of fixed values.
3. **Private routines must be written before they are used.** In the body of `registrar_pkg`, `log_action` and `can_enroll` are not in the specification, so they are written above the routines that call them.
4. **The test P14 gives an error on purpose.** The script must run without errors, but P14 needs a compile error. I wrote the call as a comment, removed the comment to take the screenshot, then put it back.
5. **The counters do not come back after a ROLLBACK.** The tables go back, but the counters are package variables. This is why script 06 prints the summary again after the ROLLBACK, and why `reset_session` exists.
6. **DROP ends the transaction.** In script 07 the DROP statements are DDL and commit by themselves, so the retirement of the old objects is a separate script, run after the integration test.
7. **Wide output in SQL Developer.** A function that returns VARCHAR2 gives a very wide column in Script Output, so for the screenshots of some queries I used the result grid.

## What I learned

- A package separates what other programs can use (the specification) from how it works (the body). I can change the body freely as long as the specification stays the same.
- Putting every fixed value in one constants package means that a rule change is done in one place.
- Private routines protect the module: nobody can call the eligibility check or write false rows in the log by hand.
- Overloading lets staff use the same name with an ID or a course code, and the code version can simply call the ID version.
- Package variables belong to the session, not to the transaction. They keep their value between calls, a ROLLBACK does not undo them, and every new session starts again with a new initialization.
- `USER_OBJECTS`, `USER_DEPENDENCIES` and `USER_SOURCE` show how the objects depend on each other, and I can check the dependencies before I drop an object.
- Testing each phase before the next one, and ending the test with a ROLLBACK, let me repeat the integration test and always get the same result.
