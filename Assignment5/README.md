# Assignment 5 — Registrar Module 2.0

**Author:** Karengera Fred  
**Student ID:** 28372  
**Branch:** `28372_karengera_fred_assignment5`

## Overview
The module reorganises student enrollment, score recording, GPA calculation and tuition reporting into four Oracle PL/SQL packages. It uses the existing lab schema and REGISTRAR_LOG. Run the seven numbered scripts in order in SQL Developer (F5), using the lecturer schema in XEPDB1. Run the management script only after checking dependencies and finishing transactions.

## Package dependencies and interfaces
- `reg_constants_pkg`: public `c_` constants for grades, score limits, GPA, tuition, statuses and log actions. The supplied source also exposes `tuition_per_credit`, a SQL-callable getter.
- `reg_util_pkg`: depends on constants; public `letter_grade`, `round_score`, both versions of `student_name`, both versions of `seats_left`, and `format_rwf`. These are reusable read-only functions. The course-code seat lookup delegates to the ID version.
- `registrar_pkg`: depends on constants and utilities; public `enroll_student` (ID and code), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session`. Private `can_enroll` centralises eligibility checks; private `log_action` prevents callers from bypassing the public operations to write logs. Private counters `g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates` protect session statistics from direct modification. Private `g_start_time` and `g_semester` preserve initialization context.
- `report_pkg`: depends on constants and utilities; public `tuition_for_student`, `tuition_for_credits`, `student_transcript`, `course_report`. Report cursors and working variables are local implementation details, not public interfaces.

## README questions
### 1. Constants and recompilation
A constants-only specification needs no body because it declares values without routines requiring implementation. The supplied ZIP differs: it declares a SQL-callable tuition getter and therefore includes a body. The final screenshot instead shows a specification only. To change the tuition constant, replace the specification and check/recompile invalid dependent objects, including the utility, registrar and report packages as necessary. The getter must also be reconciled with the specification-only requirement.

### 2. Initialization and session state
Initialization normally runs on the first reference to the package in each database session. It records SYSTIMESTAMP, obtains the semester and prints a loading message. Subsequent calls in the same session retain the counters; a new session starts with new state. The screenshots show retained counters after rollback and the same start time after reset. A separate new-session observation is not supplied, so that behavior is explained rather than claimed as tested.

### 3. Rollback and counters
ROLLBACK undoes transactional table changes, not PL/SQL package variables. The screenshot after rollback shows 1 enrollment, 5 rejections, 1 saved score, 1 rejected score and 1 GPA update. The database verification shows 75 enrollments and 0 log rows. reset_session clears the counters explicitly; the screenshot shows the first two reset counters at zero, with the rest cropped.

### 4. Specification versus body changes
A body-only change normally preserves the public interface and does not invalidate callers that depend on the specification. Changing the specification can invalidate dependent objects because their compiled references may no longer match. Recompiling a stateful package can also discard existing session state.

## Lessons and challenges
The code illustrates centralised constants, overload resolution by argument count/type, encapsulation, session state versus transactional data, and cursor-based reporting. Technical challenges visible in the supplied materials include using a constant in plain SQL, reconciling the specification-only requirement, and safely handling already absent standalone objects. These are observations from the supplied materials, not invented personal experiences.

## Verification and outstanding checks
The screenshots show valid package objects, P1–P12 output, rollback restoration, and package management output. P9 does not visibly prove the score remained unchanged; P13 is partially cropped; P14 (PLS-00302) is missing. The ZIP integration script uses different tests from the screenshots and ends with rollback without the required final SQL verification. The ZIP constants package includes a body, unlike the final seven-object screenshot. Reconcile these differences and capture missing evidence before submission. The management script lists dependencies before dropping old routines but does not automatically stop if dependencies exist; inspect the result before executing drops. No Oracle execution was performed while preparing this documentation.

## Submission
Keep the files in Assignment5 on the dedicated class-repository branch. Commit incrementally, push that branch only, and do not merge into main. Include this README and the branch-named PDF.
