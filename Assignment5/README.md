# Registrar Module 2.0 - Packages (INSY 8311, Assignment 5)

**Author:** Irakoze Nicole Promesse | **ID:** 29185
**Branch:** 29185_Irakoze_Nicole_Promesse_Assignment5
**Database:** Oracle XEPDB1, user `lecturer`

> Status: Phase 0 done. Phases 1-5 will be added as the project progresses.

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

## Lessons learned
- A setup script must work on a fresh and on an existing database. Checking the data dictionary first and using `EXECUTE IMMEDIATE` for DDL inside PL/SQL makes this possible. Quotes inside the dynamic SQL must be doubled.
- Filtering Computer Science by the `department` column is more reliable than guessing from the `CS` course-code prefix.

## Challenges faced
- The Script Output was too long for one screenshot, so each query was run separately and captured from its own result.
- The schema also contains unrelated functions and procedures, so the objects to retire in Phase 5 must be listed by name, not by object type alone.