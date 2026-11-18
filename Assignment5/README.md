# AUCA – Adventist University of Central Africa

**Student Name:** Mutangana Joseph  
**Student ID:** 29061  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Assignment:** Assignment 5 – Registrar Module 2.0 (Packages)

---
## Phase 1: Question 1

**Why does `reg_constants_pkg` need no package body?**

The package does not need a body because it only contains constants. Each constant is declared and assigned its value directly in the package specification. There are no functions or procedures that need implementation.

### Phase 3 – Question 2

**When does the package initialization section run?**

The package initialization section runs automatically the first time the package is referenced in a database session.

**What did you observe?**

- When I called the package a second time in the same session, the initialization section did not run again.
- When I opened a new database session and called the package again, the initialization section ran again. It recorded a new session start time, read the current semester from the COURSES table, and displayed the initialization message.

## Phase 5: Question 3: 

**What happened to the session counters after ROLLBACK?**

After P12, the session counters showed:
- Students Enrolled: 1
- Enrollments Rejected: 5
- Scores Saved: 1
- Scores Rejected: 1
- GPAs Updated: 1

In P13, I called `reset_session`, which changed all counters to zero.

After P15, I called `print_session_summary` again. All counters were still zero.

The counters did not change because `ROLLBACK` only reverses database transactions. The session counters are package variables stored in memory for the current database session. They are not part of the database transaction, so ROLLBACK cannot restore their previous values.


## Phase 5: Question 4

Changing a package body does not normally force dependent objects to recompile because the public specification remains unchanged. Other objects still use the same public procedures, functions, and variables.

However, changing a package specification can force dependent objects to recompile because the specification defines the public interface. Changes to that interface may affect objects that depend on it.

## Phase 5: Package Implementation

### 1. Package Dependencies

The project contains four packages. Each package has a specific responsibility, and some packages depend on others.

The dependency structure is:

| Package | Depends On | Purpose |
|---|---|---|
| REG_CONSTANTS_PKG | None | Stores shared constants used by other packages. |
| REG_UTIL_PKG | REG_CONSTANTS_PKG | Provides reusable utility functions. |
| REGISTRAR_PKG | REG_CONSTANTS_PKG, REG_UTIL_PKG | Handles student enrollment, score recording, GPA calculation, and session management. |
| REPORT_PKG | REG_CONSTANTS_PKG, REG_UTIL_PKG | Handles student transcripts, course reports, and tuition calculations. |

REG_CONSTANTS_PKG is the foundation because it provides shared values. REG_UTIL_PKG uses these constants to perform reusable operations.

REGISTRAR_PKG and REPORT_PKG use both REG_CONSTANTS_PKG and REG_UTIL_PKG. This reduces repeated code and makes the system easier to maintain.

### 2. Public and Private Elements

Each package has a specification and, where needed, a package body. The specification contains public elements that other programs can access, while private elements are kept inside the package body.

**REG_CONSTANTS_PKG**

All constants are declared in the package specification because other packages need to access them. It has no package body because it only stores constant values.

**REG_UTIL_PKG**

Public elements:
- letter_grade()
- round_score()
- student_name() – overloaded function.
- seats_left() – overloaded function.
- format_rwf()

These functions are public because different packages need to reuse them.

Private elements:
- Internal implementation details and supporting logic are kept inside the package body.

**REGISTRAR_PKG**

Public elements:
- enroll_student() – overloaded procedure.
- record_score()
- recalculate_gpa()
- print_session_summary()
- reset_session()

These procedures are public because they provide the main operations used by the registrar system.

Private elements:
- can_enroll()
- log_action()
- Session counters.
- Session start time.
- Current semester variable.

These elements are private because they support the internal operations of the package and do not need to be accessed directly by other programs.

**REPORT_PKG**

Public elements:
- tuition_for_student()
- tuition_for_credits()
- student_transcript()
- course_report()

These elements are public because they provide reporting and tuition services to other programs.

Private elements:
- Internal cursor definitions and supporting implementation logic.

These remain private because users of the package only need the public procedures and functions, not their internal implementation.

### 3. Lessons Learned

- I learned how to organise related procedures, functions, and constants into packages.
- I learned the difference between a package specification and a package body.
- I learned how public and private elements help control access to package operations.
- I learned how package dependencies allow different packages to reuse existing functions and constants.
- I learned how function and procedure overloading works in PL/SQL.
- I learned how package variables can maintain session information.
- I learned how cursors can be used to generate reports.
- I learned that transaction control should remain with the calling program instead of being placed inside reusable packages.

### 4. Challenges Faced

- Identifying the correct dependency between the four packages.
- Organising public and private elements correctly.
- Correcting the 500-level course GPA validation logic.
- Handling overloaded functions and procedures without creating confusion.
- Testing enrollment, score recording, and GPA recalculation together.
- Understanding why ROLLBACK does not restore package variables.
- Understanding the difference between recompiling a package body and changing its specification.
- Making sure that the packages compile successfully and remain VALID.

The project helped me understand how PL/SQL packages can organise a database application and make its code easier to reuse and maintain.