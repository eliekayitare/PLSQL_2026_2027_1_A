# Assignment 5 – Registrar Module 2.0 (Packages)

- **Student:** Rutaro Ngabonziza Didace
- **ID:** 26591
- **Course:** INSY 8311 – Database Development with PL/SQL
- **Branch:** `26591_rutaro_ngabonziza_didace_assignment5`
- **Database:** Oracle Database 21c XE, pluggable database XEPDB1, schema DIDACE

---

## 1. Project layout

| Script | Phase | Contents |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | Keeps or creates `REGISTRAR_LOG` / `REGISTRAR_LOG_SEQ` (checks USER_TABLES / USER_SEQUENCES, then EXECUTE IMMEDIATE), then runs the baseline queries: tuition, CS grade distribution and current objects |
| `02_reg_constants_pkg.sql` | 1 | `reg_constants_pkg` (a specification only) |
| `03_reg_util_pkg.sql` | 2 | `reg_util_pkg`, plus a SELECT that calls every function |
| `04_registrar_pkg.sql` | 3 | `registrar_pkg`, plus tests of the initialization section and session state |
| `05_report_pkg.sql` | 4 | `report_pkg`, plus tuition, transcript and course report tests |
| `06_integration_test.sql` | 5.1 | Integration test P1–P15 (one transaction that ends with ROLLBACK) |
| `07_package_management.sql` | 5.2 | Status, source lines, dependencies, recompiling, and retiring the Assignment 4 objects |
| `26591_rutaro_ngabonziza_didace_assignment5.pdf` | – | Report |

## 2. How the four packages depend on each other

```
                 reg_constants_pkg   (spec only - every fixed value)
                 ^        ^        ^
                 |        |        |
        reg_util_pkg      |        |      (letter_grade, round_score,
         ^       ^        |        |       student_name x2, seats_left x2,
         |       |        |        |       format_rwf)
         |       +---- registrar_pkg       (enroll, scores, GPA, session)
         |                         |
         +---------------- report_pkg      (tuition, transcript, course report)
```

- `reg_constants_pkg` depends on nothing.
- `reg_util_pkg` uses `reg_constants_pkg`.
- `registrar_pkg` and `report_pkg` use both. They do not use each other.
- Only the package **bodies** reference other packages. The specifications use only standard types (NUMBER and VARCHAR2), so no specification depends on another package. Script 07, section 2, shows this from USER_DEPENDENCIES.
- **Install order:** 02 → 03 → 04 → 05.

## 3. Public and private elements

| Package | Public (specification) | Private (body only) |
|---|---|---|
| `reg_constants_pkg` | All `c_` constants: grade bounds and letters, pass mark, score range and step, GPA divisor, max and decimals, 500-level minimum GPA and digit, tuition per credit, currency, status values, the five log actions | – (no body) |
| `reg_util_pkg` | `letter_grade`, `round_score`, `student_name` (2 versions), `seats_left` (2 versions), `format_rwf` | – |
| `registrar_pkg` | `enroll_student` (by ID and by code), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | `can_enroll`, `log_action`, `student_average`, the five session counters, `g_session_start`, `g_semester` |
| `report_pkg` | `tuition_for_student`, `tuition_for_credits`, `student_transcript`, `course_report` | – (the cursors are local to `course_report`, as is a local helper that prints the department total) |

### Why each private element is private

- **`can_enroll` and `log_action`:** These are internal helpers. If they were public, anyone could call `log_action` and write fake log rows, or call `can_enroll` and skip the rules that `enroll_student` applies. Keeping them private means the only way in is through the public procedures. P14 gave PLS-00302 when I tried to compile a call to the private function, which proves it is hidden.
- **Session counters:** If the counters were public, any code could change them directly and make the numbers wrong. Making them private, with only `print_session_summary` (read) and `reset_session` (reset) public, controls exactly how they can be read and changed.
- **`student_average`:** `reg_util_pkg` didn't need it as a public function because nothing outside the package called it. It is only a helper for the calculations inside `registrar_pkg`, so it stays private. This keeps the public interface small and lets me change it later without breaking other code.
- **`g_session_start` and `g_semester`:** These are set by the initialization section and are only read by `print_session_summary` and by the enrollment message.

## 4. How to run

```bash
git checkout 26591_rutaro_ngabonziza_didace_assignment5
cd Assignment5
```

Connect as the schema owner (SQL Developer F5, or SQL*Plus) with autocommit OFF, then run:

```sql
@01_setup_and_baseline.sql
@02_reg_constants_pkg.sql
@03_reg_util_pkg.sql
@04_registrar_pkg.sql
@05_report_pkg.sql
@06_integration_test.sql
@07_package_management.sql
```

- **Script 01** works whether or not `REGISTRAR_LOG` already exists.
- **Scripts 04, 05 and 06** do not keep any data changes. Script 04 and the integration test end with ROLLBACK, and script 05 only reads data and prints reports.
- **P14 (calling a private routine):** in script 06 the direct call to `registrar_pkg.can_enroll` is commented out. The same call is compiled through `EXECUTE IMMEDIATE`, so the PLS-00302 error appears in the output without stopping the script.
- **Script 07** drops the Assignment 4 standalone objects that exist, and does nothing on a database that never had them.

---

## 5. README questions

### Question 1 – Why `reg_constants_pkg` has no body, and what recompiles if the tuition rate changes

A package that only holds constants has nothing to execute, so it needs no body. The values live entirely in the specification. If the tuition rate changed from 150,000, the specification would have to be edited, and every object that depends on it would be invalidated and need recompiling. Section 2 of the script 07 output lists those dependents: the bodies of reg_util_pkg, registrar_pkg and report_pkg.

### Question 2 – When the initialization section runs

The code at the bottom of registrar_pkg runs once per session, the first time anything in the package is called. The first call printed "registrar_pkg loaded for Fall 2024". The second call in the same session did not print it, and the Rejected counter went from 0 to 1, which shows the package state was kept between calls. After DBMS_SESSION.RESET_PACKAGE, which acts like a new session, the message printed again and the counters were back to 0. The reset also turned DBMS_OUTPUT off, so I had to switch SERVEROUTPUT on again.

### Question 3 – Counters after ROLLBACK

ROLLBACK only undoes changes to table data. Package variables live in the session's memory, not in the database, so the rollback never touches them. The database went back to 75 enrollments and 0 test log rows, but the counters still showed 1/5/1/1/1. Only reset_session sets them back to 0.

### Question 4 – Changing a body vs changing a specification

Callers depend on the specification, which is the interface (names, parameters, return types). The body is only the implementation behind that interface, so changing it does not change anything callers rely on. After ALTER PACKAGE registrar_pkg COMPILE BODY, only the body's timestamp changed. The specification kept its old time and both stayed VALID. USER_DEPENDENCIES also showed that the other packages depend on the specifications, not on the bodies. Changing a specification can break callers, so Oracle invalidates them.

## 6. Testing notes

- **Phase 0:** 1001 has the highest tuition at 14 credits (RWF 2,100,000) and 1010 the lowest at 7 credits (RWF 1,050,000). There are no D or F scores in any Computer Science course, and CS202, CS402 and CS404 have ungraded enrollments (2, 1 and 1).
- **Phase 2:** student_name('ALICE ', 'johnson') returned "Alice Johnson", and missing rows were handled (seats_left('XX999') gave NULL, student_name(9999) gave 'Unknown student').
- **Phase 4:** The course report matched the Phase 0 grade distribution (CS202: A=2, B=5, C=1, 2 ungraded), and the transcript for 1001 shows CS202 as "Not graded".
- **Phase 5:** All 15 tests gave the expected result, and P6 ('XX999') was logged with an empty course_id because that course doesn't exist.

## 7. Lessons learned

- Package state is per session and is not transactional. ROLLBACK undid the table data but not the counters, and only RESET_PACKAGE (or reset_session) cleared them.
- The specification is the contract and the body is the implementation. That is why recompiling a body leaves the callers valid, and why private helpers can be hidden safely.
- Constants can be used inside PL/SQL but not directly in plain SQL, and overloading lets Oracle choose the right version from the argument type, as it did with seats_left(103) versus seats_left('CS202').

## 8. Challenges faced

- **Constant in a SELECT:** My first test query used reg_constants_pkg.c_tuition_per_credit inside a SELECT, and Oracle rejected it. Constants only work inside PL/SQL or through a function.
- **Counters after ROLLBACK:** I was surprised that the data went back to normal but the counters didn't.
- **RESET_PACKAGE side effect:** It also switched off DBMS_OUTPUT, so output disappeared until I turned SERVEROUTPUT back on.
- **Different IDs between databases:** P8 used enrollment 81 on the fresh schema but 82 on DIDACE, because earlier runs had used up IDs. That is why the test finds the ID with SQL instead of typing it.
- **Drop order on DIDACE:** The older objects depended on each other (for example PR_ENROLL_STUDENT used FN_CAN_ENROLL), so the script has to drop the procedures first and then the functions. One older object, FUMC_EMPLOYEE_DETAILS, was also INVALID.
