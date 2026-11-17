# AUCA – Adventist University of Central Africa

**Student Name:** Mutangana Joseph  
**Student ID:** 29061  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Assignment:** Assignment 5 – Registrar Module 2.0 (Packages)

---

## Phase 0: Setup and SQL Baseline

### 0.1 Setup

The `REGISTRAR_LOG` table and `REGISTRAR_LOG_SEQ` sequence were already created and used in Assignment 4. Therefore, I did not create them again in this assignment.

### 0.2 SQL Baseline

In this phase, I prepared three SQL queries to get the baseline information before creating the packages.

1. **Tuition Baseline:** This query calculates the active enrollments, total credits, and tuition for students from 1001 to 1010. The tuition rate used is RWF 150,000 per credit.

2. **Computer Science Grade Distribution:** This query uses `CASE` statements to count the number of students with grades A, B, C, D, and F in Computer Science courses. It also counts enrollments that do not have scores yet.

3. **Current Standalone Objects:** This query lists the existing standalone functions and procedures in the database. I will use this information later when checking the package implementation and removing the old standalone objects.

These queries provide the baseline information that will help me compare the results with the new package implementation in the following phases.


## Phase 1: Constants Package (`reg_constants_pkg`)

In this phase, I created the `reg_constants_pkg` package specification. Its purpose is to keep fixed values used across the Registrar Module in one place.

The package contains constants for:

- Grade boundaries.
- Score limits and rounding step.
- GPA rules.
- Tuition rate.
- Student and enrollment statuses.
- Log action names.

### Why does this package need no body?

The package does not need a body because it only contains constants. Each constant is declared and assigned a value directly in the package specification. There are no functions or procedures that need implementation.

### What happens if the tuition rate changes?

If the tuition rate changes, I only need to update `c_tuition_per_credit` in `reg_constants_pkg`.

Packages that depend on this constant, such as `report_pkg`, may need recompilation because they use the package specification. This keeps the tuition rate in one place instead of changing it in different parts of the system.

### Test Result

The package compiled successfully without errors.

The status query returned:

| Object Name | Object Type | Status |
|---|---|---|
| REG_CONSTANTS_PKG | PACKAGE | VALID |