# Assignment 5: Registrar Module 2.0

**Packages**

Benitha Uwituze Rutagengwa
ID: 20253SEN054
Branch: 20253SEN054_benitha_uwituze_assignment5

## 1. Files and run order

Run the scripts in this order on the lab database:

| # | File | Phase | What it does |
|---|------|-------|--------------|
| 1 | `01_setup_and_baseline.sql` | 0 | Creates `REGISTRAR_LOG` and its sequence if missing, runs the three baseline queries |
| 2 | `02_reg_constants_pkg.sql` | 1 | `reg_constants_pkg` (spec only) |
| 3 | `03_reg_util_pkg.sql` | 2 | `reg_util_pkg` and the query that calls every function |
| 4 | `04_registrar_pkg.sql` | 3 | `registrar_pkg` |
| 5 | `05_report_pkg.sql` | 4 | `report_pkg`, tuition comparison, transcripts, course reports |
| 6 | `06_integration_test.sql` | 5 | Tests P1 to P15 in one transaction, then `ROLLBACK` |
| 7 | `07_package_management.sql` | 5 | Package status, dependencies, recompile, drop of the Assignment 4 objects |

## 2. How the packages depend on each other

```
reg_constants_pkg  <--  reg_util_pkg  <--  registrar_pkg
        ^                    ^
        |                    |
        +---- report_pkg ----+
```

- `reg_util_pkg` uses: _[write: which constants, for what]_
- `registrar_pkg` uses: _[write: which reg_util_pkg functions and constants]_
- `report_pkg` uses: _[write]_

_[Write 2–3 sentences in your own words about why the module is split this way.]_

## 3. Public and private elements

### reg_constants_pkg
All constants are public. _[Write: why everything here has to be public.]_

### reg_util_pkg
| Element | Public / Private | Why |
|---------|------------------|-----|
| `letter_grade` | Public | _[write]_ |
| `round_score` | Public | _[write]_ |
| `student_name` (ID and names) | Public | _[write]_ |
| `seats_left` (ID and code) | Public | _[write]_ |
| `format_rwf` | Public | _[write]_ |

### registrar_pkg
| Element | Public / Private | Why |
|---------|------------------|-----|
| `enroll_student` (ID and code) | Public | _[write]_ |
| `record_score` | Public | _[write]_ |
| `recalculate_gpa` | Public | _[write]_ |
| `print_session_summary` | Public | _[write]_ |
| `reset_session` | Public | _[write]_ |
| `can_enroll` | Private | _[write: why outsiders must not call it (link to P14)]_ |
| `log_action` | Private | _[write]_ |
| `g_enrolled`, `g_enroll_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates` | Private | _[write]_ |
| `g_session_start` | Private | _[write]_ |
| `g_semester` | Private | _[write]_ |

### report_pkg
| Element | Public / Private | Why |
|---------|------------------|-----|
| `tuition_for_student` | Public | _[write]_ |
| `tuition_for_credits` | Public | _[write]_ |
| `student_transcript` | Public | _[write]_ |
| `course_report` | Public | _[write]_ |
| cursors `c_courses`, `c_enrollments` | Private (local to `course_report`) | _[write]_ |

## 4. Answers to the questions

### Q1: Why does reg_constants_pkg have no body, and what must be recompiled if the tuition rate changes?
_[write your answer. Tip: check USER_DEPENDENCIES from 07 to see which objects depend on it.]_

### Q2: When does the initialization section run? What happened on a second call in the same session, and in a new session?
_[write what you saw: did "registrar_pkg loaded for ..." print once or twice? What happened after you reconnected?]_

### Q3: After the ROLLBACK, did the counters go back?
_[write what print_session_summary showed after the ROLLBACK in 06, and why.]_

### Q4: Why does changing a package body not force callers to recompile, while changing the spec can?
_[write your answer. Tip: compare the STATUS and LAST_DDL_TIME you saw in 07 after ALTER PACKAGE ... COMPILE BODY.]_

## 5. Test results summary

| Test | Expected | Actual |
|------|----------|--------|
| P1 | Enrolled | _[fill]_ |
| P2 | Rejected: ALREADY ENROLLED | _[fill]_ |
| P3 | Rejected: GPA TOO LOW | _[fill]_ |
| P4 | Rejected: STUDENT NOT ACTIVE | _[fill]_ |
| P5 | Rejected: COURSE FULL | _[fill]_ |
| P6 | Rejected: COURSE NOT FOUND | _[fill]_ |
| P7 | Both return 14 | _[fill]_ |
| P8 | Score saved: 87.5 (B) | _[fill]_ |
| P9 | Rejected, score unchanged | _[fill]_ |
| P10 | 2.80 -> 3.05 | _[fill]_ |
| P11 | RWF 2,100,000 and RWF 1,500,000 | _[fill]_ |
| P12 | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 | _[fill]_ |
| P13 | All counters 0 | _[fill]_ |
| P14 | PLS-00302 compile error | _[fill]_ |
| P15 | 75 enrollments, no test rows in REGISTRAR_LOG | _[fill]_ |

## 6. Lessons learned
- _[write]_

## 7. Challenges
- _[write]_
