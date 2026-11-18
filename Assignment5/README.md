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
