# AUCA Registrar Module — Assignment 5

**Course:** INSY 8311 — Database Development with PL/SQL  
**Name:** David Iyera  
**ID:** 28055  

## 1. Project Overview

Assignment 5 refactors the standalone functions and procedures from Assignment 4 into four PL/SQL packages. Grouping related code into packages gives each piece a clear owner, hides implementation details behind a public interface, and allows private helper routines that callers cannot accidentally call.

## 2. Module Organization

| Phase | File | Main Work |
|---|---|---|
| 1 | `01_setup_and_baseline.sql` | Confirm Assignment 4 objects exist; baseline capacity and GPA queries. |
| 2 | `02_reg_constants_pkg.sql` | Constants for grades, scores, GPA divisor, status literals, and log action codes. |
| 3 | `03_reg_util_pkg.sql` | Utility functions: `letter_grade`, `round_score`, `student_name` (overloaded), `seats_left` (overloaded), `student_average`, `can_enroll`. |
| 4 | `04_registrar_pkg.sql` | Core package: `enroll_student` (overloaded by ID/code), `record_score`, `recalculate_gpa`, `batch_recalculate_gpas`, session counters, `print_session_summary`. |
| 5 | `05_report_pkg.sql` | Reporting: `course_report` (filtered by department), `gpa_summary`, `department_summary`. |
| 6 | `06_integration_test.sql` | End-to-end test using all four packages; rolls back at the end. |
| 7 | `07_package_management.sql` | Validity check via `user_objects` and `user_errors`; commented GRANT statements. |

## 3. Design Decisions

### Why a constants package instead of hardcoded literals

Using `reg_constants_pkg` means every threshold (grade boundary, GPA divisor, minimum GPA for 500-level courses) is defined in exactly one place. If the grading scale changes, I update one constant rather than searching every procedure for the number 90 or 25. It also makes the business rules readable — `reg_constants_pkg.c_gpa_500_min` is self-documenting in a way that the literal `3.0` is not.

### Package-level session counters in `registrar_pkg`

I added private package-level variables (`g_enrolled`, `g_rejected`, `g_scores_saved`, etc.) that accumulate across calls within the same session. `print_session_summary` reads them and `reset_session` zeroes them. This gives the caller a lightweight audit of what happened during a session without querying `registrar_log`. Because they are package-level (not procedure-level), they persist for the life of the database session.

### Overloading `enroll_student` and `seats_left`

The two overloads of `enroll_student` (by `course_id` vs `course_code`) and `seats_left` (by `course_id` vs `course_code`) let callers use whichever identifier is most natural in context — a registration form might have the course code, while a batch script works with IDs. The course-code overload simply resolves the code to an ID and delegates to the ID overload, so the core logic lives in one place.

### Keeping `log_action` private

`log_action` inside `registrar_pkg` is declared only in the package body, not in the spec. This means callers cannot log directly to `registrar_log` through the package — all logging goes through the package's own procedures, which ensures the action codes and format are always consistent.

## 4. Challenges and Lessons Learned

**Package spec vs body compilation order:** Oracle compiles the spec first; the body depends on it. I learned this the hard way when I tried to compile the body before the spec and got a "referenced package does not exist" error. The correct order is spec then body, and because `registrar_pkg` calls `reg_util_pkg`, `reg_util_pkg` must be compiled before `registrar_pkg`.

**Overloading and type resolution:** Oracle resolves overloaded calls at compile time by matching parameter types. When I added the `seats_left(VARCHAR2)` overload alongside `seats_left(NUMBER)`, I had to make sure callers that pass a course code use a `VARCHAR2` variable — passing a string literal works, but a `NUMBER` variable would silently pick the wrong overload.

**Package-level variables and session scope:** I initially assumed the session counters would reset between calls. They do not — they persist until the session ends or `reset_session` is called explicitly. This is actually the desired behaviour (accumulating a session total), but I had to remember to call `reset_session` at the start of the integration test to get a clean baseline.

**`LEAST` for GPA cap:** Without `LEAST(4.00, ...)`, students with an average above 100 (impossible with valid data, but possible with test data) would produce a GPA above 4.00. Keeping the cap in the constant `c_gpa_max` and applying it consistently in both `recalculate_gpa` and `gpa_summary` ensures the two procedures always agree.
