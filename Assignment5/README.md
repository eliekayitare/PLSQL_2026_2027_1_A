# Registrar Module 2.0 - Packages (INSY 8311, Assignment 5)

**Author:** Irakoze Nicole Promesse | **ID:** 29185
**Branch:** 29185_Irakoze_Nicole_Promesse_Assignment5
**Database:** Oracle XEPDB1, user `lecturer`

> Status: Phases 0, 1 and 2 done. Phases 3-5 will be added as the project progresses.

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



## Lessons learned
- A setup script must work on a fresh and on an existing database. Checking the data dictionary first and using `EXECUTE IMMEDIATE` for DDL inside PL/SQL makes this possible. Quotes inside the dynamic SQL must be doubled.
- Filtering Computer Science by the `department` column is more reliable than guessing from the `CS` course-code prefix.
- A constants package with no body is a clean way to keep one single place for every rule value, so a change is made once.
- Overloading depends on the signature (number and type of parameters), not on the parameter names.
- Functions that are called from SQL must not change data, so each helper only reads and returns a value.
- Making `seats_left` by code call `seats_left` by id keeps the calculation in one place.

## Challenges faced
- The Script Output was too long for one screenshot, so in Phase 0 each query was run separately and captured from its own result.
- The schema also contains unrelated functions and procedures, so the objects to retire in Phase 5 must be listed by name, not by object type alone.
- Plain SQL cannot read a package constant directly, so the test query in Phase 2 uses a literal value, while the packages themselves always use the constants.
- The wide test output wrapped in the Script Output window, so the figures show the result in several lines.