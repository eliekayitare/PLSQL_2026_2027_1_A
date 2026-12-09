# AUCA Registrar Module — Assignment 6

**Course:** INSY 8311 — Database Development with PL/SQL  
**Name:** David Iyera  
**ID:** 28055  

## 1. Project Overview

Assignment 6 adds PL/SQL triggers to the registrar module, enforcing data integrity, auditing changes, and cascading business rules automatically at the database level.

## 2. Module Organization

| Phase | Module | Main Work |
|---|---|---|
| 1 | Setup and baseline | Baseline data inspection and audit table creation. |
| 2 | trg_support_pkg | Support package for trigger helpers (logging, error formatting). |
| 3 | Validation triggers | BEFORE triggers enforcing enrollment and score business rules. |
| 4 | Audit and cascade triggers | AFTER triggers for audit trail and cascading GPA updates. |
| 5 | report_pkg_audit | Extended reporting package with audit trail queries. |
| 6 | Go-live test | Integration test for all triggers under realistic scenarios. |
| 7 | Trigger management | Enable/disable triggers; verify trigger validity. |

## 3. Design Decisions

<!-- Document your key design choices here -->

## 4. Challenges and Lessons Learned

<!-- Document what you learned and challenges you faced -->
