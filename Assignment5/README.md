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