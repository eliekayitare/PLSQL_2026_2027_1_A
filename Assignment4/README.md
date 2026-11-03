# ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)

## ASSIGNMENT 4 – REGISTRAR MODULE

**Course Name:** INSY 8311 – Database Development with PL/SQL  
**Student ID:** 29061  
**Student Name:** Mutangana Joseph  

---

# PHASE 0: SETUP AND BASELINE 

## 1. Introduction

This phase prepares the database for the Registrar Module. It also uses SQL queries to check the existing courses, student GPAs, and enrollments.

## 2. The registra Log Table Setup (P0.1)

Two database objects were created:

- **REGISTRAR_LOG:** A table used to keep records of activities performed in the Registrar Module.
- **REGISTRAR_LOG_SEQ:** A sequence used to generate unique IDs for the log records.

The log table includes constraints to make sure that only allowed action types are recorded.

## 3. Course Capacity Overview (P0.2.1)

A query was created to show the capacity of each course.

It displays the maximum number of students, active enrollments, remaining seats, and fill rate.

A `LEFT JOIN` was used to include courses even when they have no enrollments.

## 4. Student GPA Check (P0.2.2)

A query was created to compare students' stored GPAs with newly calculated GPAs.

The calculation uses graded scores, divides their average by 25, rounds the result to two decimal places, and limits the GPA to 4.00.

`ABS()` was used to find the difference between the two GPAs, regardless of which one is higher.

Only students with a difference greater than 0.5 are displayed.

## 5. Students Waiting for Grades (P0.2.3)

A query was created to find students who have enrollments without recorded scores.

It uses a subquery to find the student IDs and displays their names and IDs.

## 6. Conclusion

Phase 0 prepared the logging structure and helped us understand the existing database records. The queries will provide useful information for the next phases of the Registrar Module.