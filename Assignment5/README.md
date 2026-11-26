# Registrar Module 2.0 - Packages (INSY 8311, Assignment 5)

**Author:** Irakoze Nicole Promesse | **ID:** 29185
**Branch:** 29185_Irakoze_Nicole_Promesse_Assignment5
**Database:** Oracle XEPDB1, user `lecturer`

> Status: Phases 0-5 done.

---

## Phase 0 - Setup and SQL Baseline

**Script:** `01_setup_and_baseline.sql`

### 0.1 Log table
The script checks `USER_TABLES` and `USER_SEQUENCES` first. `REGISTRAR_LOG` and
`REGISTRAR_LOG_SEQ` are created with `EXECUTE IMMEDIATE` only when they are
missing, so the script works in both cases. It was run twice: on the second run
it printed `REGISTRAR_LOG already exists - kept.` and
`REGISTRAR_LOG_SEQ already exists - kept.`

### 0.2 SQL baseline
These results are the reference that the packages must reproduce later.

**a) Tuition baseline (students 1001-1010)**

| Student | Name | Active enrollments | Credits | Tuition (RWF) |
|---|---|---|---|---|
| 1001 | Alice Johnson | 4 | 14 | 2,100,000 |
| 1002 | Bob Smith | 3 | 10 | 1,500,000 |
| 1003 | Carol White | 3 | 10 | 1,500,000 |
| 1004 | David Green | 2 | 6 | 900,000 |
| 1005 | Emma Davis | 3 | 10 | 1,500,000 |
| 1006 | Frank Miller | 3 | 11 | 1,650,000 |
| 1007 | Grace Wilson | 3 | 10 | 1,500,000 |
| 1008 | Henry Moore | 3 | 9 | 1,350,000 |
| 1009 | Ivy Taylor | 3 | 10 | 1,500,000 |
| 1010 | Jack Anderson | 0 | 0 | 0 |

**b) Grade distribution, Computer Science (calculated from the score with CASE, rule R6)**

| Course | A | B | C | D | F | Ungraded |
|---|---|---|---|---|---|---|
| CS101 | 2 | 5 | 2 | 0 | 0 | 0 |
| CS201 | 4 | 4 | 0 | 0 | 0 | 0 |
| CS202 | 2 | 5 | 0 | 0 | 0 | 2 |
| CS301 | 1 | 4 | 1 | 0 | 0 | 0 |
| CS302 | 3 | 2 | 1 | 0 | 0 | 0 |
| CS401 | 1 | 2 | 0 | 0 | 0 | 0 |
| CS402 | 0 | 2 | 1 | 0 | 0 | 1 |
| CS403 | 1 | 2 | 1 | 0 | 0 | 0 |
| CS404 | 0 | 1 | 1 | 0 | 0 | 1 |
| CS501 | 2 | 0 | 0 | 0 | 0 | 0 |

**c) Current standalone objects (16 rows in the schema)**
Twelve of them belong to the Registrar Module from Assignment 4 and will be
replaced by the packages and dropped in Phase 5:

- Functions: `FN_CAN_ENROLL`, `FN_LETTER_GRADE`, `FN_SEATS_LEFT`, `FN_STUDENT_AVERAGE`, `FN_STUDENT_NAME`
- Procedures: `PR_COURSE_REPORT`, `PR_ENROLL_STUDENT`, `PR_LOG_ACTION`, `PR_RECALCULATE_ALL_GPAS`, `PR_RECALCULATE_GPA`, `PR_RECORD_SCORE`, `PR_ROUND_SCORE`

The other four (`FUNC_EMPLOYEE_DETAILS`, `FUNC_GREETINGS`, `DISPLAY_EMPLOYEES`,
`PROC_SAL_CATEGORY`) come from earlier exercises, are not part of this module,
and will **not** be dropped.

---

## Phase 1 - reg_constants_pkg

**Script:** `02_reg_constants_pkg.sql`

`reg_constants_pkg` is a package specification only. It defines every fixed
value of the module once, as a `CONSTANT` whose name starts with `c_`.

| Constant | Value | Used for |
|---|---|---|
| `c_grade_a_min`, `c_grade_b_min`, `c_grade_c_min`, `c_grade_d_min` | 90, 80, 70, 60 | Letter grade lower bounds (R6) |
| `c_pass_mark` | 60 | Pass mark |
| `c_score_min`, `c_score_max` | 0, 100 | Allowed score range (R5) |
| `c_score_step` | 0.5 | Score rounding step (R5) |
| `c_gpa_divisor`, `c_gpa_max` | 25, 4 | GPA formula and ceiling (R7) |
| `c_advanced_level` | 500 | First course number counted as advanced (500-level) in `can_enroll` (R4) |
| `c_min_gpa_500_level` | 3.0 | Minimum GPA for 500-level courses (R4) |
| `c_tuition_per_credit` | 150000 | Tuition rate in RWF per credit (R10) |
| `c_student_active`, `c_enroll_active` | 'Active' | Student and enrollment status (R1, R3, R10) |
| `c_act_enroll`, `c_act_enroll_rejected`, `c_act_score`, `c_act_score_rejected`, `c_act_gpa_update` | 'ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE' | Log action names (R8) |

**Test results**
- The package compiled with `No errors.`
- `USER_OBJECTS` shows one row: `REG_CONSTANTS_PKG`, type `PACKAGE`, status `VALID`. There is no `PACKAGE BODY` row.
- An anonymous block read every constant from outside the package and printed the expected values.
- Oracle prints `0.5` as `.5` and `3.0` as `3`. This is only the display format, the stored values are unchanged.

**Public and private elements:** every constant is public, because `reg_util_pkg`,
`registrar_pkg` and `report_pkg` must read them. The package has no private elements
because it has no body.

---

## Phase 2 - reg_util_pkg

**Script:** `03_reg_util_pkg.sql`

`reg_util_pkg` holds the shared helper functions. None of them changes data, so all can be
called from a `SELECT`. Every fixed value comes from `reg_constants_pkg`.

| Function | Parameters | Returns |
|---|---|---|
| `letter_grade` | `p_score NUMBER` | Letter grade (R6), NULL for a NULL score |
| `round_score` | `p_score NUMBER` | Score rounded to the nearest 0.5 (R5) |
| `student_name` (v1) | `p_student_id NUMBER` | First and last name, or `Unknown student` |
| `student_name` (v2) | `p_first_name VARCHAR2, p_last_name VARCHAR2` | Same name from two parts, trimmed, proper case |
| `seats_left` (v1) | `p_course_id NUMBER` | `max_students` minus Active enrollments, NULL if the course does not exist |
| `seats_left` (v2) | `p_course_code VARCHAR2` | Same result by course code, it calls v1 |
| `format_rwf` | `p_amount NUMBER` | Text such as `RWF 1,500,000` |

**Overloading.** Oracle chooses the version at compile time from the number of arguments and the
data type family of each argument. `student_name` differs in the number of parameters and
`seats_left` differs in the parameter type. Two versions that both take one `NUMBER` would have
the same signature (parameter names do not count), so a call such as `seats_left(103)` could match
both and Oracle could not choose. The explanation is also written as a comment in the specification.

**Test results**
- Specification and body compiled with `No errors.`, and `USER_OBJECTS` shows `PACKAGE` and `PACKAGE BODY`, both `VALID`.
- One `SELECT` calls all seven functions on real rows of `ENROLLMENTS`, `STUDENTS` and `COURSES` (8 rows). `seats_by_id` and `seats_by_code` return the same value on every row, and ungraded rows return NULL for the grade.
- Edge cases returned the expected values:

| Call | Result |
|---|---|
| `student_name(9999)` | Unknown student |
| `student_name('  jOhN ', ' smITH  ')` | John Smith |
| `seats_left(999)` and `seats_left('XX999')` | NULL |
| `letter_grade(NULL)` | NULL |
| `letter_grade` of 95, 85, 75, 65, 55 | A, B, C, D, F |
| `round_score(87.3)` and `round_score(87.2)` | 87.5 and 87 |
| `format_rwf(1500000)` | RWF 1,500,000 |

**Dependencies:** `reg_util_pkg` uses `reg_constants_pkg` and reads the tables `STUDENTS`, `COURSES`
and `ENROLLMENTS`. It contains no private elements and does not use any fixed rule value.

---

## Phase 3 - registrar_pkg

**Script:** `04_registrar_pkg.sql`

`registrar_pkg` contains the enrollment, score and GPA logic (R1-R9). It reuses
`reg_util_pkg` and `reg_constants_pkg`, so it contains no fixed rule value. It never
issues `COMMIT` or `ROLLBACK` (R9): the caller decides.

### 3.1 Public interface (exactly six routines)

| Routine | Parameters | Purpose |
|---|---|---|
| `enroll_student` (v1) | `p_student_id IN`, `p_course_id IN`, `p_message OUT` | Enroll by course ID (R1-R4), log (R8) |
| `enroll_student` (v2) | `p_student_id IN`, `p_course_code IN`, `p_message OUT` | Find the course ID, then call v1 |
| `record_score` | `p_enrollment_id IN`, `p_score IN`, `p_message OUT` | Validate and round the score, store score and grade (R5, R6) |
| `recalculate_gpa` | `p_student_id IN`, `p_old_gpa OUT`, `p_new_gpa OUT` | GPA = average score / divisor, capped (R7) |
| `print_session_summary` | none | Print the session counters and the start time |
| `reset_session` | none | Set all counters back to zero |

Messages follow the required forms: `Enrolled: [name] in [course code] ([semester])`,
`Rejected: [reason]`, `Score saved: 87.5 (B)`.

### 3.2 Private elements and why they are private

| Element | Kind | Why it is private |
|---|---|---|
| `can_enroll(p_student_id, p_course_id)` | Function | Internal eligibility check (R1-R4). It returns `'OK'` or the first failing rule in the required order. Nobody outside should bypass `enroll_student` and its logging and counters. |
| `log_action(p_action, p_student_id, p_course_id, p_details)` | Procedure | Writes one row to `REGISTRAR_LOG` (R8). Public access would allow fake log rows that do not match real actions. |
| `reject_enrollment(p_student_id, p_course_id, p_reason, p_message)` | Procedure | Extra helper: builds the `Rejected: ...` message, counts the rejection and logs it. Both `enroll_student` versions reject in the same way, so the code exists once. It is an internal detail, so it is not part of the required public interface. |
| `v_enrolled`, `v_enroll_rejected`, `v_scores_saved`, `v_scores_rejected`, `v_gpa_updates` | Variables | Session counters. Only the public procedures may change them, so the summary cannot be falsified from outside. |
| `v_session_start` | Variable | Session start time, set once by the initialization section. |
| `v_semester` | Variable | Current semester read once from `COURSES`, used in the enrollment message. |

The course-code version of `enroll_student` finds the `course_id` (`COURSE NOT FOUND` if there
is none) and calls the ID version, so the enrollment logic exists only once.

### 3.3 Session state and initialization
Every public procedure updates its counter: enrolled, enrollment rejected, score saved, score
rejected, GPA updated. `print_session_summary` prints the counters and the session start time
without writing to the database. `reset_session` sets the five counters to zero (the start time and
semester are kept).

The initialization section (the last `BEGIN ... END registrar_pkg;` block of the body) records
`SYSTIMESTAMP`, reads `MAX(semester)` from `COURSES` and prints
`registrar_pkg loaded for [semester]`.

### 3.4 Dependencies
`registrar_pkg` uses `reg_constants_pkg` and `reg_util_pkg`, reads and writes the tables
`STUDENTS`, `COURSES`, `ENROLLMENTS` and `REGISTRAR_LOG`, and uses the sequence `REGISTRAR_LOG_SEQ`.
`report_pkg` (Phase 4) will use `reg_constants_pkg` and `reg_util_pkg` but not `registrar_pkg`.

### 3.5 Test results
The test block runs in one transaction and ends with `ROLLBACK`. Results on my database (see the PDF for the screenshots):

| Test | Result |
|---|---|
| P1 `enroll_student(1010, 103, ...)` | `Enrolled: Jack Anderson in CS202 (Fall 2024)` |
| P2 | `Rejected: ALREADY ENROLLED` |
| P3 | `Rejected: GPA TOO LOW` |
| P4 | `Rejected: STUDENT NOT ACTIVE` |
| P5 | `Rejected: COURSE FULL` |
| P6 | `Rejected: COURSE NOT FOUND` |
| P8 | `Score saved: 87.5 (B)` |
| P9 | `Rejected: score must be between 0 and 100 (score unchanged)` |
| P10 | `2.80 -> 3.50` (assignment expects 3.05, see note) |
| Summary | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1; all 0 after `reset_session` |
| After ROLLBACK | 70 enrollments (assignment expects 75, see note) |

**Note.** `recalculate_gpa` follows R7 (average of all graded scores / 25). Student 1010 has only the score 87.5 saved in P8 in my database, so the GPA is 87.5 / 25 = 3.50. My `ENROLLMENTS` table holds 70 rows, not 75, so the values that depend on the lab data differ from the assignment's expected values; the ROLLBACK restores the table to its state before the test.

---

## Phase 4 - report_pkg

**Script:** `05_report_pkg.sql`

`report_pkg` holds the tuition functions and the two reports. It only reads data, so it never
commits or rolls back (R9), and it contains no fixed rule value: the rate and the status come from
`reg_constants_pkg`.

| Routine | Parameters | Purpose |
|---|---|---|
| `tuition_for_credits` | `p_credits IN NUMBER` | `p_credits` times the tuition rate constant (R10) |
| `tuition_for_student` | `p_student_id IN NUMBER` | Credits of the student's Active enrollments, then calls `tuition_for_credits`; 0 if there are none |
| `student_transcript` | `p_student_id IN NUMBER` | Cursor FOR loop: one line per enrollment (code, name, credits, score or `Not graded`, grade), then GPA, total credits and tuition with `format_rwf` |
| `course_report` | `p_department IN VARCHAR2 DEFAULT NULL` | Explicit outer cursor over the courses (all departments when NULL) and an inner cursor with a parameter over each course's enrollments; prints seats left and the grade distribution |

**Design choices**
- `tuition_for_student` calls `tuition_for_credits`, so the tuition rule exists once.
- The transcript lists every enrollment of the student, but total credits and tuition count only Active enrollments (R10).
- `course_report` counts all enrollments of a course, as the Phase 0.2b query does, so the two results can be compared. The grades come from `reg_util_pkg.letter_grade`, not from a second copy of the grade rule.
- **No private elements.** The cursors and counters are local to their procedures, and nothing else in the package needs to be hidden or shared, so the specification contains only the four routines that other programs call.

**Dependencies:** `report_pkg` uses `reg_constants_pkg` (`c_tuition_per_credit`, `c_enroll_active`) and
`reg_util_pkg` (`student_name`, `letter_grade`, `seats_left`, `format_rwf`), and reads `STUDENTS`,
`COURSES` and `ENROLLMENTS`. It does not use `registrar_pkg`.

**Test results**
- Specification and body compiled with `No errors.` and both are `VALID`, together with the other three packages.
- The tuition `SELECT` for students 1001-1010 returned 10 rows. The rows shown in the screenshot (1009: RWF 1,500,000 and 1010: RWF 0) agree with the Phase 0 baseline.
- `student_transcript(1001)` printed four courses, 14 credits and `RWF 2,100,000` (the baseline value); `student_transcript(1010)` printed no courses, 0 credits and `RWF 0`; `student_transcript(9999)` printed `Student 9999 not found.`
- `course_report('Computer Science')` printed the seats left and a grade distribution that is identical to the Phase 0.2b query for all ten courses (for example CS101 2/5/2/0/0/0, CS202 2/5/0/0/0 with 2 ungraded and 16 seats left).
- `ENROLLMENTS` still has 70 rows after the reports, because they only read data.

---

## Phase 5 - Integration Test and Package Management

### 5.1 Integration test - `06_integration_test.sql`

The script prepares the test conditions (student 1049 `Suspended`, course 115 `max_students` 3), runs
P1-P12 in one transaction, prints the session summary, then runs `ROLLBACK` and proves with SQL that
`ENROLLMENTS` and `REGISTRAR_LOG` are back to their earlier state. The enrollment created in P1 is found
with SQL. Order of the end of the script: P12, `ROLLBACK`, P15, the summary again (README question 3),
and only then P13 (`reset_session`), so that question 3 can be answered from non-zero counters.
P14 (the call of the private `can_enroll` from outside) is commented out in the file after the screenshot.

| Test | Call | Expected | Actual result on my database |
|---|---|---|---|
| P1 | `enroll_student(1010, 103, ...)` | Enrolled | `Enrolled: Jack Anderson in CS202 (Fall 2024)` |
| P2 | `enroll_student(1001, 'CS101', ...)` | Rejected: ALREADY ENROLLED | `Rejected: ALREADY ENROLLED` |
| P3 | `enroll_student(1016, 'CS501', ...)` | Rejected: GPA TOO LOW | `Rejected: GPA TOO LOW` |
| P4 | `enroll_student(1049, 104, ...)` | Rejected: STUDENT NOT ACTIVE | `Rejected: STUDENT NOT ACTIVE` |
| P5 | `enroll_student(1020, 'ENG101', ...)` | Rejected: COURSE FULL | `Rejected: COURSE FULL` |
| P6 | `enroll_student(1030, 'XX999', ...)` | Rejected: COURSE NOT FOUND | `Rejected: COURSE NOT FOUND` |
| P7 | `seats_left(103)` and `seats_left('CS202')` | Both return 14 | Both return **15** (see note) |
| P8 | `record_score(P1 enrollment, 87.3, ...)` | Score saved: 87.5 (B) | `Score saved: 87.5 (B)` |
| P9 | `record_score(5, 105, ...)` | Rejected, score unchanged | `Rejected: score must be between 0 and 100 (score unchanged)`; the score of enrollment 5 was 80 before and after |
| P10 | `recalculate_gpa(1010, ...)` | 2.80 -> 3.05 | 2.80 -> **3.50** (see note) |
| P11 | `tuition_for_student(1001)` and `(1010)` | RWF 2,100,000 and RWF 1,500,000 | RWF 2,100,000 and RWF **450,000** (see note) |
| P12 | `print_session_summary` | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 |
| P13 | `reset_session`, then summary | All counters 0 | All counters 0 |
| P14 | `registrar_pkg.can_enroll(1010, 103)` from outside | Compilation error PLS-00302 | `PLS-00302: component 'CAN_ENROLL' must be declared` (followed by `PL/SQL: Statement ignored`): the function is private, so Oracle rejects the call at compile time |
| P15 | After `ROLLBACK` | 75 enrollments, no test rows in `REGISTRAR_LOG` | **70** enrollments before the test and **70** after the `ROLLBACK` (expected 75, see note); no test rows in `REGISTRAR_LOG`; student 1049 `Active`; course 115 `max_students` 35 |

**Note about the data.** On my database `ENROLLMENTS` contains **70 rows, not 75**, and student 1010 has no
enrollment before P1. The tests that depend on the lab data therefore show different numbers, while the logic
of the packages is the same:

- **P7:** course CS202 has one seat less taken than in the assignment's data, so 15 seats are left instead of 14.
- **P10:** the only graded score of student 1010 is the 87.5 saved in P8, so the GPA is 87.5 / 25 = 3.50 (R7) and not 3.05.
- **P11:** student 1010 has only the new enrollment in CS202 (3 credits), so the tuition is 3 x 150,000 = RWF 450,000.
- **P15:** the test proves that the `ROLLBACK` restores the table exactly: 70 enrollments before and 70 after, with no test row left in `REGISTRAR_LOG`. The absolute number is 70 on my database.

### 5.2 Package management - `07_package_management.sql`

Script for the database administrator. It must run after `06_integration_test.sql`.

| Part | What it does |
|---|---|
| 5.2a | Lists the four packages (specification and body) from `USER_OBJECTS` with the status and the number of source lines from `USER_SOURCE` |
| 5.2b | Shows from `USER_DEPENDENCIES` which packages depend on `reg_constants_pkg` and `reg_util_pkg` |
| 5.2c | `ALTER PACKAGE registrar_pkg COMPILE BODY`, then shows that it is still `VALID` |
| 5.2d | Shows from `USER_DEPENDENCIES` that no package uses the old standalone routines (expected: no rows) |
| 5.2e | Drops the 12 old Assignment 4 routines, one by one, and only if no package uses them |
| 5.2f | Lists `USER_OBJECTS` again (functions, procedures and packages) |
| Extra | `ALTER PACKAGE reg_util_pkg COMPILE BODY`, then shows that `registrar_pkg` and `report_pkg` stay `VALID` (for README question 4) |

The 12 routines that are dropped are `FN_CAN_ENROLL`, `FN_LETTER_GRADE`, `FN_SEATS_LEFT`, `FN_STUDENT_AVERAGE`,
`FN_STUDENT_NAME`, `PR_COURSE_REPORT`, `PR_ENROLL_STUDENT`, `PR_LOG_ACTION`, `PR_RECALCULATE_ALL_GPAS`,
`PR_RECALCULATE_GPA`, `PR_RECORD_SCORE` and `PR_ROUND_SCORE`. The four routines of earlier exercises
(`FUNC_EMPLOYEE_DETAILS`, `FUNC_GREETINGS`, `DISPLAY_EMPLOYEES`, `PROC_SAL_CATEGORY`) are not part of the module
and stay. The drop block checks `USER_DEPENDENCIES` for every routine, so it also works on a database where
the old routines do not exist.

**Results of 5.2**

| Package | Specification (lines) | Body (lines) | Status |
|---|---|---|---|
| `REG_CONSTANTS_PKG` | 31 | none (no body) | VALID |
| `REG_UTIL_PKG` | 24 | 98 | VALID, VALID |
| `REGISTRAR_PKG` | 23 | 276 | VALID, VALID |
| `REPORT_PKG` | 11 | 135 | VALID, VALID |

- **5.2b:** `reg_constants_pkg` is used by the bodies of `REGISTRAR_PKG`, `REG_UTIL_PKG` and `REPORT_PKG`, and `reg_util_pkg` by the bodies of `REGISTRAR_PKG` and `REPORT_PKG` (5 rows).
- **5.2c:** `ALTER PACKAGE registrar_pkg COMPILE BODY` printed `Package REGISTRAR_PKG altered.`, and the specification and the body are still `VALID`.
- **5.2d:** `0 rows selected`: no package uses any of the 12 old routines, so they can be dropped.
- **5.2e and 5.2f:** the drop block completed. Before it the schema had 16 standalone routines (Phase 0.2c). After it the list shows 11 objects: the 4 routines of earlier exercises (`FUNC_EMPLOYEE_DETAILS`, `FUNC_GREETINGS`, `DISPLAY_EMPLOYEES`, `PROC_SAL_CATEGORY`) and the 7 package objects (4 specifications and 3 bodies), all `VALID`. The 12 old Registrar routines are gone.
- **Extra check:** `ALTER PACKAGE reg_util_pkg COMPILE BODY` ran without error (`Package REG_UTIL_PKG altered.`).

---

## Package dependencies

```
reg_constants_pkg   (specification only: constants, uses nothing)
      ^        ^        ^
      |        |        |
reg_util_pkg   |        |      uses reg_constants_pkg
      ^   ^    |        |
      |   |    |        |
      |   +--- registrar_pkg    uses reg_constants_pkg and reg_util_pkg
      |            |
      +---------- report_pkg    uses reg_constants_pkg and reg_util_pkg (not registrar_pkg)
```

| Package | Uses (packages) | Tables and sequence |
|---|---|---|
| `reg_constants_pkg` | none | none |
| `reg_util_pkg` | `reg_constants_pkg` | reads `STUDENTS`, `COURSES`, `ENROLLMENTS` |
| `registrar_pkg` | `reg_constants_pkg`, `reg_util_pkg` | reads and writes `STUDENTS`, `ENROLLMENTS`, `REGISTRAR_LOG`; reads `COURSES`; uses `REGISTRAR_LOG_SEQ` |
| `report_pkg` | `reg_constants_pkg`, `reg_util_pkg` | reads `STUDENTS`, `COURSES`, `ENROLLMENTS` |

Compile order: `reg_constants_pkg`, `reg_util_pkg`, then `registrar_pkg` and `report_pkg` (this is also the
order of the script numbers 02-05). No package depends on `registrar_pkg`, so changing it affects nobody.

## Public and private elements

| Package | Public (specification) | Private (body only) and why |
|---|---|---|
| `reg_constants_pkg` | All constants (`c_...`) | Nothing: it has no body. Every constant must be readable by the other three packages. |
| `reg_util_pkg` | `letter_grade`, `round_score`, `student_name` (2), `seats_left` (2), `format_rwf` | Nothing. All seven functions are needed by other packages or by SQL, and they only read data. |
| `registrar_pkg` | `enroll_student` (2), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | `can_enroll`, `log_action`, `reject_enrollment`, the five counters, `v_session_start`, `v_semester`. They protect the rules, the log and the counters from being used or changed outside the package (details in Phase 3.2). |
| `report_pkg` | `tuition_for_credits`, `tuition_for_student`, `student_transcript`, `course_report` | Nothing. The cursors and counters are local to their procedures. |

---

## README questions

**1. Why does `reg_constants_pkg` have no body, and what would have to be recompiled if the tuition rate changed next year?**

A package body is only needed to implement subprograms (and cursors) declared in the
specification. `reg_constants_pkg` declares only constants, and each constant gets its
value in the specification itself (`c_tuition_per_credit CONSTANT NUMBER := 150000;`).
There is nothing left to implement, so a body would be empty and Oracle does not require one.

If the tuition rate changed, only one line of the specification would be edited and the
specification recompiled. The packages that reference `reg_constants_pkg` (`reg_util_pkg`,
`registrar_pkg` and `report_pkg`) depend on that specification, so Oracle marks them INVALID
and they must be recompiled. `report_pkg` is the one that actually uses the tuition rate. No
source code of those packages changes, because they read the constant by name and never
contain the number 150,000.

**2. When does the initialization section run, and what did you observe when you called the package a second time in the same session and then in a new session?**

The initialization section runs once per session, the first time anything in the package is used
in that session (the package is instantiated at that moment). It does not run when the package is
compiled, and it does not run again on later calls in the same session.

- **First call in the session:** the message `registrar_pkg loaded for [semester]` was printed
  before the first result, and the start time and semester were stored in the private variables.
- **Second call in the same session:** no `loaded` message appeared. The counters kept growing and
  the session start time stayed the same, because the package state stays in memory for the whole session.
- **New session** (disconnect and reconnect): the `loaded` message appeared again, the counters
  started at zero and a new start time was recorded, because every session has its own copy of the
  package state.

**3. After the ROLLBACK, `print_session_summary` was run again (before `reset_session`). Why did the counters go back, or not go back, to their earlier values?**

The counters did **not** go back. After the `ROLLBACK` the summary still showed `Enrolled 1, Rejected 5,
Scores saved 1, Scores rejected 1, GPA updates 1`, although the table `ENROLLMENTS` was back to 70 rows and
`REGISTRAR_LOG` had no test rows. A `ROLLBACK` only undoes changes made to database tables in the current
transaction (the `INSERT`, `UPDATE` and the log rows). The counters are private variables of `registrar_pkg`. They
live in the memory of the session, not in a table, so the database does not know about them and the
transaction cannot undo them. They keep their values until `reset_session` is called or the session ends (and
a new session starts with zero, see question 2). That is why the summary counts what the session *did*, not
what was finally kept in the database. After `reset_session` (P13) all counters were 0.

**4. Why does changing a package body not force the objects that call the package to be recompiled, while changing its specification can?**

The callers depend on the **specification**, because it is the interface: the names of the routines, their
parameters, modes and data types, and the constants. A caller is compiled against that interface only and
never against the code in the body. When only the body changes (a better query, a fixed bug, a new private
routine), the interface is the same, so Oracle does not need to invalidate the callers: they stay `VALID`
and call the new code at once. When the specification changes (a parameter added or changed, a routine
removed, a constant changed or added), the interface that the callers were compiled against is different. Oracle
therefore marks the dependent objects `INVALID`, and they are recompiled automatically on their next use or
with `ALTER ... COMPILE`. This is also why `reg_constants_pkg`, which has only a specification, invalidates
`reg_util_pkg`, `registrar_pkg` and `report_pkg` when a constant such as the tuition rate is changed. One more
effect: recompiling a body (or a specification) discards the package state of open sessions, so the
counters of `registrar_pkg` start again from zero. In 07 I recompiled the body of `registrar_pkg` (5.2c: the specification and the body stayed `VALID`) and the body of `reg_util_pkg` (`Package REG_UTIL_PKG altered.`) without any error.

---

## Lessons learned
- A setup script must work on a fresh and on an existing database. Checking the data dictionary first and using `EXECUTE IMMEDIATE` for DDL inside PL/SQL makes this possible. Quotes inside the dynamic SQL must be doubled.
- Filtering Computer Science by the `department` column is more reliable than guessing from the `CS` course-code prefix.
- A constants package with no body is a clean way to keep one single place for every rule value, so a change is made once.
- Overloading depends on the signature (number and type of parameters), not on the parameter names.
- Functions that are called from SQL must not change data, so each helper only reads and returns a value.
- Making `seats_left` by code call `seats_left` by id keeps the calculation in one place.
- A private routine is simply a routine declared in the body only; Oracle then rejects any outside call at compile time (PLS-00302), which protects the business rules.
- Private variables give per-session state without any table. The counters are plain memory, so they are not undone by a `ROLLBACK` and are lost when the session ends.
- Having the code-version of `enroll_student` call the id-version, and having one private `reject_enrollment`, keeps each rule and each message in one place.
- A cursor FOR loop is the shortest way to read all rows; an explicit cursor (OPEN, FETCH, CLOSE) gives more control, and a cursor with a parameter lets one inner cursor be reused for each outer row.
- Reports built on `reg_util_pkg.letter_grade` and `seats_left` give the same numbers as the plain SQL baseline, which proves the packaged rules are the same as the SQL rules.
- An integration test must run in one transaction and end with `ROLLBACK`, so the database is left as it was found. The test must also prove it: the row counts before and after are equal and no test row stays in the log.
- Package variables are not part of the transaction. A `ROLLBACK` restores the tables but not the session counters.
- A package body can be recompiled without touching its callers, but a changed specification invalidates them. Keeping the specification small and stable makes maintenance easier.
- Before dropping old objects, `USER_DEPENDENCIES` shows whether anything still uses them, so the cleanup is safe.

## Challenges faced
- The Script Output was too long for one screenshot, so in Phase 0 each query was run separately and captured from its own result.
- The schema also contains unrelated functions and procedures, so the objects to retire in Phase 5 must be listed by name, not by object type alone.
- Plain SQL cannot read a package constant directly, so the test query in Phase 2 uses a literal value, while the packages themselves always use the constants.
- The wide test output wrapped in the Script Output window, so the figures show the result in several lines.
- The `loaded` message of the initialization section only appears on the first call of a session, so the test had to be arranged (first call, second call, then a new session) to show it.
- R9 forbids `COMMIT` inside the package, so every test had to end with a `ROLLBACK` by the caller to leave the data unchanged.
- In Phase 4 the tuition query returned a very wide name column, so every row wrapped in the Script Output window; `COLUMN ... FORMAT` fixes the width of the columns.
- My database holds 70 enrollments instead of the 75 of the assignment, so the expected values of P7, P10, P11 and P15 depend on data I do not have. I recorded the real results, explained the cause and showed that the logic is correct (for example P15: 70 before and 70 after the `ROLLBACK`).
- The output of the drop block in 07 (5.2e) was long, so the `Dropped ...` lines scrolled out of the screenshot. The list of objects after the cleanup (16 routines before, 4 after) shows that the 12 old routines are gone.
- When the test was run in separate parts, the substitution variables were lost between parts and a second run of P1-P12 in the same session doubled the session counters. Running the whole script once from a clean state solved it.
- The test table runs P13 before P15, but README question 3 needs the summary after the `ROLLBACK` and before `reset_session`. I ran P13 after the question-3 summary, which does not change any data.