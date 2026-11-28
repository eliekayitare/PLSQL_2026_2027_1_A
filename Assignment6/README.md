# Assignment 6 -- PL/SQL Triggers and Reporting

  ## Adventist University of Central Africa (AUCA)
-   **Course:** INSY 8311 -- Database Development with PL/SQL
-   **Assignment:** Assignment 6
-   **Names:** Gashemeza James | ID:** 20252SEN062

##  explaination of this triggers and package

This assignment demonstrates how PL/SQL packages and database triggers
can help protect data and support the work of a registrar system.

### Phase 0 -- Inspect the existing data

In this phase, I inspected the existing database tables and records
before making changes.

The checks included:

-   Reviewing the students, courses, and enrollments.
-   Checking existing grade and score information.
-   Checking course capacity and enrollment information.
-   Checking the formatting of student information.

These checks helped me understand the starting condition of the database
and identify data that needed attention.


### Phase 1 -- Create the support package

I created `TRG_SUPPORT_PKG` to keep common trigger support functions in
one place.

The package includes:

-   Error constants, which provide consistent error codes.
-   `raise_error`, which raises an error when a rule is broken.
-   Maintenance-mode support, which allows selected trigger actions to
    be controlled during maintenance.

Using a package avoids repeating the same support code in several
triggers.

### Phase 2 -- Create validation triggers

In this phase, I created `BEFORE` triggers to check information before
it is inserted or updated.

The triggers cover these areas:

1.  **Student information:** formats student information consistently.
2.  **Enrollments:** checks enrollment rules and applies required
    defaults.
3.  **Scores and grades:** validates score and grade information.
4.  **Courses:** protects course information from changes that are not
    allowed.

These triggers help prevent invalid information from entering the
database.

### Phase 3 -- Create database maintenance triggers

This phase adds triggers that respond to changes in database records.
###the trigger handles:

-   **Audit records:** record important changes for later review.
-   **Student status changes:** update related enrollment information
    when a student's status changes.
-   **Course capacity:** check enrollment capacity after an enrollment
    statement completes.
-   **Maintenance mode:** control trigger behavior during maintenance
    operations.

These triggers help keep related information consistent and make
important database actions traceable.

### Phase 4 -- Create the reporting package

I created `REPORT_PKG` with the procedure `audit_report`.

The procedure uses an outer explicit cursor and an inner parameterized
cursor to retrieve and display audit information.

This makes it possible to review recorded changes and understand what
happened in the database.

### Phase 5 -- Test the solution

In the final phase, I ran the assignment tests identified as G1--G18.

The tests are intended to check that the triggers and packages behave as
expected. I also checked rollback behavior and trigger management.


## 3. README question 1 -- Why can a row-level capacity trigger cause a mutating-table error?

A row-level trigger runs while Oracle is processing each row affected by
an `INSERT`, `UPDATE`, or `DELETE`.

If a row-level trigger on the `ENROLLMENTS` table tries to query the
same `ENROLLMENTS` table, Oracle may raise a mutating-table error. This
happens because the table is still being changed, so Oracle does not
allow the trigger to query it in that way.


## 4. README question 3 -- Why keep validation in both the registrar package and triggers?


Keeping these checks in the registrar package helps the application give
an early and understandable message to the user.

The database triggers provide another level of protection. They enforce
important rules at database level, including when someone changes data
directly with SQL instead of using the registrar package.

Therefore, the two layers have different purposes:

-   **Registrar package:** checks rules early and can provide
    user-friendly feedback.
-   **Database triggers:** protect the database and help ensure that
    invalid changes are rejected regardless of how the data is changed.




