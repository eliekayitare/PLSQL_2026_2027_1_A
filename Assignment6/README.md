
# ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)

**Department:** Information Technology

**Course:** INSY 8311 – Database Development with PL/SQL

**Assignment:** Assignment 6 – Guarding the Registrar Data: Triggers

**Student Name:** MUTANGANA Joseph

**Student ID:** 29061

---

## Phase 0: Setup and SQL Baseline

### 0.1 Audit Table and Sequence

Created the `ENROLLMENT_AUDIT` table to store the history of changes made to the `ENROLLMENTS` table.

Also created the `ENROLLMENT_AUDIT_SEQ` sequence to generate unique audit IDs.

### 0.2 SQL Baseline Results

Executed three SQL queries to check the existing data before implementing triggers.

| Query | Description | Rows Returned |
|---|---|---:|
| 1 | Grade mismatches | 13 |
| 2 | Capacity violations | 0 |
| 3 | Student formatting issues | 0 |

### Observations

- **Grade mismatches:** 13 rows were returned, showing that some stored letter grades did not match their corresponding scores.
- **Capacity check:** No rows were returned, meaning no course exceeded its maximum number of active enrollments.
- **Formatting check:** No rows were returned, meaning all checked student names and email addresses were correctly formatted.

---
### Phase 3 – Question 1: Course Capacity Validation

When we put the capacity check in a row-level trigger, Oracle can return the error `ORA-04091` when we run an `INSERT ... SELECT`.

This happens because the trigger tries to read the `ENROLLMENTS` table while Oracle is still changing that same table.

A statement-level trigger solves this problem because it runs after the whole SQL statement has finished.

That is why I used an AFTER STATEMENT trigger for `trg_enrollments_capacity`.