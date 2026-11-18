# Database Development with PL/SQL — Assignment 5

**Student:** Dushimimana Daniel  
**Student ID:** 29496  
**Course:** Database Development with PL/SQL  
**Course code:** INSY 8311  
**Group:** A  
**Date:** 12 November 2026

## Introduction

This assignment organizes registrar and reporting functionality into PL/SQL packages. It creates a registrar log, defines shared constants and utility functions, provides registrar and reporting APIs, and includes scripts for testing transactions and inspecting package dependencies.

## Package architecture and dependencies

The four packages form a small dependency chain:

```text
REG_CONSTANTS_PKG
        ↓
   REG_UTIL_PKG
        ↓
  REGISTRAR_PKG

REG_CONSTANTS_PKG ──────→ REPORT_PKG
REG_UTIL_PKG ────────────→ REPORT_PKG
```

- **`REG_CONSTANTS_PKG`** is the shared foundation. It defines grade thresholds, score limits, tuition rate, status values, and log action names. It does not depend on the other packages.
- **`REG_UTIL_PKG`** uses constants from `REG_CONSTANTS_PKG` and provides reusable functions for grades, rounding, names, available seats, and currency formatting.
- **`REGISTRAR_PKG`** uses the constants and utility functions to validate enrollment and scores, write log records, and manage registrar session counters.
- **`REPORT_PKG`** uses the constants and utilities to calculate tuition and display transcripts and course reports. It does not need to depend on `REGISTRAR_PKG`.

All four packages also rely on the underlying tables, such as `STUDENTS`, `COURSES`, `ENROLLMENTS`, and `REGISTRAR_LOG`.

### Public and private elements

A package specification defines its public interface: the declarations callers can use. The package body contains implementation details that callers cannot invoke directly.

| Package | Public elements | Private elements |
|---|---|---|
| `REG_CONSTANTS_PKG` | All declared constants | No body is needed for the constants-only design |
| `REG_UTIL_PKG` | The declared `letter_grade`, `round_score`, `student_name`, `seats_left`, and `format_rwf` functions | Local variables and the implementation of those functions |
| `REGISTRAR_PKG` | The declared enrollment and score procedures, GPA recalculation, session summary, and session reset procedures | Session counters, session variables, `log_action`, and `can_enroll` |
| `REPORT_PKG` | The tuition functions, `student_transcript`, and `course_report` | Local variables, cursors, and the implementation of the public routines |

Keeping implementation helpers private prevents callers from depending on internal details. It also lets the package implementation change without changing the public interface, as long as the specification remains compatible.

## Phase-by-phase notes

### Phase 0 — Log table and baseline queries

The log table and sequence provide a place to record enrollment, score, rejection, and GPA-update actions. The baseline queries establish the current tuition and grade-distribution results before package functionality is used.

**Challenges**
- Creating the table and sequence only when they do not already exist.
- Making the log action constraint match the actions used by the package.
- Counting only active enrollments when calculating tuition and grade distributions.

**Lessons**
- Baseline queries make it easier to compare results after changes.
- A sequence is a convenient way to generate log IDs.
- The table constraint helps prevent unexpected action values from entering the log.

### Phase 1 — Shared constants

`REG_CONSTANTS_PKG` centralizes values used throughout the application. This avoids repeating values such as grade thresholds and the tuition rate in multiple routines.

**Challenge:** Keeping shared rules consistent as more packages are added.

**Lesson:** Centralized constants make rule changes easier to find and reduce inconsistent “magic numbers.”

**README question 1 — Why does this package have no body, and what would need recompilation if the tuition rate changed?**

`REG_CONSTANTS_PKG` has no body because it only declares constants in its specification; it contains no function or procedure implementations and needs no package-body logic.

The tuition rate is declared in the specification. If it changes, the specification must be recompiled. Packages and other stored program units that depend on that specification—such as `REPORT_PKG`, which references the tuition constant, and any other dependent units—may be invalidated and need recompilation. Oracle can recompile invalid objects automatically when they are next used, or they can be recompiled explicitly. `REG_UTIL_PKG` does not use the tuition rate in the supplied code, so it is not dependent on that particular constant.

### Phase 2 — Utility package

`REG_UTIL_PKG` groups reusable functions used by registrar and reporting routines. It includes overloaded functions for names and seat counts.

**Challenge:** Handling missing students or courses without allowing expected lookup failures to disrupt the caller.

**Lesson:** Reusable functions provide one consistent implementation of common rules, such as letter-grade boundaries and score rounding.

**README question 2 — How does Oracle select an overloaded function, and why can’t two overloads both take one `NUMBER` argument?**

Oracle resolves an overloaded call using the number of arguments and their declared data types, along with the types of the supplied arguments. In this package, `student_name` has one overload with one `NUMBER` argument and another with two `VARCHAR2` arguments. `seats_left` has a `NUMBER` overload and a `VARCHAR2` overload. The call’s argument count and type identify the intended version.

Two functions with the same name, the same number of parameters, and the same parameter types—for example, two versions that each take one `NUMBER`—would have identical signatures. Oracle would have no basis for choosing between them, so they cannot be declared as distinct overloads.

### Phase 3 — Registrar package

The registrar package exposes procedures for enrollment, score recording, GPA recalculation, session summaries, and session reset. Its body is intended to keep validation, logging, and session counters private.

**Challenges**
- Applying enrollment rules in an intentional order so the caller receives a useful first failure reason.
- Keeping database log changes and in-memory session counters conceptually separate.
- Making sure public procedure calls provide all required arguments, including `OUT` parameters.

**Lessons**
- Package specifications define the API; package bodies hold the implementation.
- Private validation and logging routines can be reused internally without becoming part of the public interface.
- Transaction rollback affects database changes, but does not automatically undo PL/SQL package state held in memory.

**README question 3 — When does package initialization run, and what happens on later calls and in a new session?**

Oracle instantiates a package’s session state when that package is first referenced in a database session. Any package initialization section then runs once for that instantiation. The state remains available for later calls to the package in the same session, unless the code changes it—for example, through `reset_session`. A new database session gets its own package instantiation and its own initial state.

The supplied excerpt declares session variables but does not show an explicit package initialization section or the implementations of `print_session_summary` and `reset_session`. Therefore, the exact output from the assignment run cannot be confirmed from the pasted script alone. With the shown declarations, counters initialized to `0` start at zero when the package is instantiated; uninitialized variables such as `g_start` and `g_semester` start as `NULL`. If the completed package includes an initialization section, it runs at the first package reference in each session.

### Phase 4 — Reporting package

`REPORT_PKG` contains tuition calculations, student transcripts, and course reports. Its public routines combine data access with the utility functions for names, grades, available seats, and currency formatting.

**Challenges**
- Reporting ungraded enrollments separately from graded results.
- Formatting aligned transcript and course-report output.
- Keeping the package specification and body synchronized as procedures are added.

**Lessons**
- A reporting package can reuse utility functions instead of reimplementing formatting and grading rules.
- Maintaining a stable public specification makes it easier for callers to use reporting features consistently.

### Phase 5 — Integration and package management

The integration script is intended to test registrar outcomes in one transaction, inspect package validity and dependencies, and identify unused standalone routines.

**Challenges**
- Preparing test conditions without committing them.
- Verifying database changes separately from package session state.
- Checking package status and dependencies after compiling or changing package code.

**Lessons**
- A rollback restores transactional table changes, but not ordinary package variables in session memory.
- A package body can be changed independently of the public interface.
- Dependency queries and object-status checks help identify invalid objects and understand recompilation impact.

**README question 4 — Why does changing a package body usually not force callers to recompile, while changing its specification can?**

Callers compile against a package specification: its public routine names, parameter lists, and other exposed declarations. Changing only the body leaves that contract unchanged, so dependent callers generally do not need recompilation. The package body itself may need to be recompiled.

Changing the specification can change the contract that callers were compiled against. Oracle therefore tracks dependencies on the specification and may invalidate dependent program units, which then need recompilation. This is why keeping implementation details in the body and minimizing unnecessary specification changes reduces recompilation.

**README question 3 — After `ROLLBACK`, why do the session counters keep their values?**

A `ROLLBACK` undoes transactional database changes, such as enrollment rows, student updates, and registrar log inserts made in the transaction. Package counters are variables held in the database session’s memory; they are not transactional table data. Therefore, if the registrar procedures incremented counters before the rollback, those counter values remain changed. Calling `print_session_summary` again before `reset_session` should report the current in-memory counters, not restore their earlier values. The reset procedure—not a transaction rollback—is responsible for resetting package state.

The supplied Phase 5 excerpt does not include the `ROLLBACK`, the second summary call, or the complete procedure implementations, so the exact counter values and printed output should be filled in from the actual run.

## Implementation and run notes

The pasted script appears to be a working draft rather than a complete, sequentially executable script:

- The shown `REGISTRAR_PKG` body ends after the private `can_enroll` function. The public procedure implementations and package ending are not included.
- Diagnostic `SELECT` statements appear between the package-body section and the later phase headings. Run such queries outside a package body, after the package has been created.
- The Phase 5 calls to `enroll_student` omit the required `p_message OUT VARCHAR2` argument. Each call needs a variable to receive that output argument.
- The pasted Phase 5 section does not show the score/GPA tests, rollback, or the requested second call to `print_session_summary`.

Because of these omissions, the README describes the intended behavior and Oracle package rules; exact run output should be added after completing and executing the full script.

## Overall lessons learned

- Package specifications are public contracts; package bodies are implementation.
- Shared constants and utility functions reduce duplication and keep business rules consistent.
- Overloading depends on distinguishable parameter signatures.
- Oracle package variables are session state, not transactional data.
- Database dependencies explain why specification changes can affect callers more broadly than body-only changes.
- Testing should verify both database effects and session-memory effects, since commit and rollback do not manage them in the same way.

  # END OF REPORT
