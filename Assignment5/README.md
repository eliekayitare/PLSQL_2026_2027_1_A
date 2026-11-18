# AUCA – Adventist University of Central Africa

**Student Name:** Mutangana Joseph  
**Student ID:** 29061  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Assignment:** Assignment 5 – Registrar Module 2.0 (Packages)

---
## Phase 1: Constants Package

**Why does `reg_constants_pkg` need no package body?**

The package does not need a body because it only contains constants. Each constant is declared and assigned its value directly in the package specification. There are no functions or procedures that need implementation.

### Phase 3.4 – Question 2

**When does the package initialization section run?**

The package initialization section runs automatically the first time the package is referenced in a database session.

**What did you observe?**

- When I called the package a second time in the same session, the initialization section did not run again.
- When I opened a new database session and called the package again, the initialization section ran again. It recorded a new session start time, read the current semester from the COURSES table, and displayed the initialization message.