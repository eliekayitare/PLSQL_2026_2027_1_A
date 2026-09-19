-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1: SQL Mastery
-- Student: Kelly TUYISENGE (ID 28417)
-- Branch: 28417_kelly_tuyisenge_assignment1
-- Schema: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS
-- ============================================================

-- ------------------------------------------------------------
-- SECTION A: Filtering, Sorting, and Expressions
-- ------------------------------------------------------------

-- A1: List the first name, last name and email of all students with a
-- GPA of 3.5 or higher. WHERE gpa >= 3.5 keeps only those students
-- (>= so a GPA of exactly 3.5 is included) and ORDER BY gpa DESC sorts
-- from the highest GPA to the lowest.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;