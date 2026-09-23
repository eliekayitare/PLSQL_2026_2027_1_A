# INSY 8311 – Database Development with PL/SQL
## Assignment 1: SQL Mastering

**Student Name:** Mutangana Benoni  
**Student ID:** 20252SEN412  
**Branch:** `20252SEN412_Mutangana_Benoni_assignment1`

## 1. Overview

This submission contains my SQL solutions for INSY 8311 – Database Development with PL/SQL, Assignment 1: SQL Mastery.

The submitted SQL follows the assignment structure:

- Section A – Filtering, Sorting, and Expressions
- Section B – Aggregation and Grouping
- Section C – Joins
- Section D – Subqueries
- Section E – Data Definition and Manipulation
- Section F – Bonus

The SQL file contains comments before the individual tasks explaining what each statement does.

## 2. Database Testing

I tested the submitted SQL against the Oracle XEPDB1 database environment using the assignment schema on my computer.

### Testing procedure

1. Connected to the Oracle database and the appropriate assignment schema.
2. Executed the queries section by section.
3. Checked the SQL output and confirmed that the requested columns and conditions were being applied.
4. Verified filtering and ordering in Section A.
5. Verified aggregate calculations, grouping, and `HAVING` conditions in Section B.
6. Verified inner joins, left joins, and the employee self-join in Section C.
7. Verified the required subqueries and correlated subqueries in Section D.
8. Tested the DDL and DML statements in Section E.
9. Verified the `honor_roll` view after creation.
10. Tested the bonus `RANK()` query in Section F.
11. Rechecked the completed SQL file after testing.

### Testing result

**All queries in the submitted SQL file were tested successfully. No unresolved SQL errors remained after testing.**

The returned results were reviewed to confirm that the queries followed the requirements of each assignment question.

## 3. Section Verification

### Section A – Filtering, Sorting, and Expressions

- **A1:** GPA filtering and descending GPA ordering tested successfully.
- **A2:** Computer Science courses with 4 credits tested successfully.
- **A3:** GPA classification using `CASE` tested successfully.
- **A4:** `email.com` filtering and the required enrollment-date condition tested successfully.

### Section B – Aggregation and Grouping

- **B1:** Department average salary calculation, rounding, and ordering tested successfully.
- **B2:** Course enrollment counts, including zero-enrollment courses, tested successfully.
- **B3:** `HAVING COUNT(...) > 5` tested successfully.
- **B4:** Student average-score calculation using non-NULL scores tested successfully.
- **B5:** Maximum, minimum, and average GPA calculation tested successfully.

### Section C – Joins

- **C1:** Inner join across `STUDENTS`, `ENROLLMENTS`, and `COURSES` tested successfully.
- **C2:** Left join between courses and departments tested successfully.
- **C3:** Employee-manager self-join tested successfully.
- **C4:** Students without enrollments tested successfully.
- **C5:** Departments, managers, and employee counts tested successfully.

### Section D – Subqueries

- **D1:** Subquery for students enrolled in `CS202` tested successfully.
- **D2:** Correlated subquery comparing course averages with the overall average tested successfully.
- **D3:** Correlated subquery for the highest salary within each department tested successfully.
- **D4:** `IN` with a subquery for courses without enrollments tested successfully.

### Section E – Data Definition and Manipulation

- **E1:** `advisor_id` and the foreign-key constraint to `EMPLOYEES(employee_id)` tested successfully.
- **E2:** 5% Engineering salary update tested successfully.
- **E3:** The required preview `SELECT` and `DELETE` were tested successfully.
- **E4:** `honor_roll` view creation and verification tested successfully.

### Section F – Bonus

- **F1:** `RANK()` partitioned by `enrollment_date` and ordered by GPA tested successfully.

## 4. Submission Structure

The final `Assignment1` folder contain:


Assignment1/
├── 20252SEN412_Mutangana_Benoni_assignment1.sql
├── 20252SEN412_Mutangana_Benoni_assignment1.pdf
└── README.md


## 5. Git Branch

The assignment is prepared on the dedicated branch:


20252SEN412_Mutangana_Benoni_assignment1

The work is kept separate from the `main` branch.

## 6. Conclusion

The assignment was completed and tested against the Oracle XEPDB1 environment. The SQL demonstrates the required techniques in filtering, expressions, aggregation, grouping, joins, subqueries, DDL, DML, views, and window functions.

All submitted SQL tasks were tested successfully before final submission.
