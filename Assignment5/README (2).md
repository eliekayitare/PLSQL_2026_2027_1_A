# Assignment 5 - Registrar Module 2.0 (Packages)

**Student:** KEZA NTIRIVAMUNDA Belyse | **ID:** 28953
**Course:** INSY 8311 - Database Development with PL/SQL
**Branch:** 28953_belyse_keza_ntirivamunda_assignment5

> HOW TO USE THIS FILE: the facts below come from my real runs. Every section marked
> **[WRITE]** must be finished in your own words, based on what you saw. Delete the
> hints and this note before submitting.

## 1. Folder contents

| File | Phase | What it does |
|---|---|---|
| 01_setup_and_baseline.sql | 0 | Keeps REGISTRAR_LOG, three baseline queries |
| 02_reg_constants_pkg.sql | 1 | Constants package (specification only) |
| 03_reg_util_pkg.sql | 2 | Shared read-only functions, overloaded |
| 04_registrar_pkg.sql | 3 | Enrollment, scores, GPA, session counters |
| 05_report_pkg.sql | 4 | Tuition functions, transcript, course report |
| 06_integration_test.sql | 5 | Integration test in one transaction, then ROLLBACK |
| 07_package_management.sql | 5 | DBA script: status, dependencies, recompile, drop old routines |

## 2. Phase 0 baseline

Row counts of my baseline queries: **[WRITE: Q1 = ?, Q2 = ?, Q3 = ?]**

My database has **70 enrollments** (highest enrollment_id 75), not the 75 mentioned in the
handout. Before recording the baseline I deleted a leftover enrollment (id 82) and restored
a few values (GPAs of students 1001 and 1010, status of student 1049, max_students of
course 115) that my Assignment 4 tests had committed. **[WRITE: say in your own words why
you did this and how you checked it.]**

## 3. How the four packages depend on each other

```
reg_constants_pkg   (no dependencies)
      ^
reg_util_pkg        (uses reg_constants_pkg)
      ^
registrar_pkg       (uses reg_util_pkg, reg_constants_pkg)
report_pkg          (uses reg_util_pkg, reg_constants_pkg)
```

**[WRITE: confirm this with your USER_DEPENDENCIES output from 07 and describe it.]**

## 4. Public and private elements

| Package | Public | Private |
|---|---|---|
| reg_constants_pkg | all constants | none |
| reg_util_pkg | letter_grade, round_score, student_name (2), seats_left (2), format_rwf | none |
| registrar_pkg | enroll_student (2), record_score, recalculate_gpa, print_session_summary, reset_session | can_enroll, log_action, five counters, g_start_time, g_semester |
| report_pkg | tuition_for_credits, tuition_for_student, student_transcript, course_report | none |

Every private element must be justified. **[WRITE one reason each, in your own words, for:
can_enroll, log_action, the counters, g_start_time, g_semester.]**
Hint: think about who should be allowed to change them, and what could go wrong if anyone
could call them directly (test P14 shows what happens).

## 5. README questions

**Q1 (Phase 1). Why has reg_constants_pkg no body, and what must be recompiled if the tuition rate changes next year?**
**[WRITE]** Points to cover: what a body contains; which objects depend on the specification;
what Oracle does with invalid dependents.

**Q2 (Phase 3). When does the initialization section run? What did you observe on a second call in the same session, and in a new session?**
**[WRITE]** Describe what YOU saw: was "registrar_pkg loaded for ..." printed each time?
When did the session start time and the counters get set?

**Q3 (Phase 5). After the ROLLBACK, why did the session counters stay the same?**
**[WRITE]** My output after the ROLLBACK still showed Enrolled 1, Rejected 5, Scores saved 1,
Scores rejected 1, GPA updates 1, and only reset_session set them to 0. Explain why, in terms
of where the counters live and what ROLLBACK undoes.

**Q4 (Phase 5). Why does changing a package body not force callers to be recompiled, while changing the specification can?**
**[WRITE]** Points to cover: what a caller depends on; what the dependency tracking records.

## 6. Test results that differ from the handout

| Test | Handout | My result | Reason |
|---|---|---|---|
| P7 | both 14 | both 15 | **[WRITE]** |
| P10 | 2.80 -> 3.05 | 2.80 -> 3.50 | **[WRITE]** |
| P11 (1010) | RWF 1,500,000 | RWF 450,000 | **[WRITE]** |
| P15 | 75 enrollments | 70 before and after | **[WRITE]** |

Facts for the explanations: my dataset has 70 enrollments; student 1010's only graded course
in the test is the one enrolled in P1 (87.5); the code gives the handout's values whenever the
data is the same.

## 7. Design decisions

**[WRITE your own decisions. Examples of real decisions in my code: the course-code version of
enroll_student calls the course-id version; seats_left(code) calls seats_left(id); log_action is
private; the semester comes from MAX(semester) in COURSES; no COMMIT/ROLLBACK in any package.]**

## 8. Lessons learned

**[WRITE]**

## 9. Challenges faced

Real problems I met (describe how you solved each one in your own words):
- Leftover committed test data from Assignment 4 made P1 fail (student already enrolled).
- My dataset has 70 enrollments, so several expected numbers differ.
- PLS-00103 on the first compile of reg_util_pkg: only part of the script ran.
- The integration test first asked for bind-variable values, so the snapshot was moved into the PL/SQL block.
