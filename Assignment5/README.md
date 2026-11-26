# Registrar Module 2.0 – PL/SQL Assignment 5
**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Alaa Faheem Saeed Balhusn  
**Student ID:** 28530  
**Group:** A  
**Database:** Oracle Database  
**Tool:** Oracle SQL Developer  
**Schema:** ALAA  


## 1. Project Overview

Registrar Module 2.0 is a database application developed using Oracle PL/SQL packages to manage important university registrar activities. The purpose of this project is to organize and simplify student enrollment, score recording, GPA calculation, tuition calculation, and academic reporting.

The system uses four PL/SQL packages to separate responsibilities, reduce code repetition, and make the application easier to maintain. It also includes validation rules to ensure that students meet the requirements before enrolling in courses.

## 2. Package Dependencies

The project contains four packages that work together:

- **reg_constants_pkg:** Stores shared constants representing fixed business rules, such as GPA limits, tuition rates, and other required values.
- **reg_util_pkg:** Provides reusable utility functions, including grade calculation, score rounding, student name retrieval, available seat calculation, and currency formatting. It uses constants from `reg_constants_pkg`.
- **registrar_pkg:** Handles student enrollment, score recording, GPA recalculation, and session activity tracking. It uses `reg_constants_pkg` and `reg_util_pkg` to apply business rules and reuse common functions.
- **report_pkg:** Generates student transcripts, course reports, and tuition calculations. It uses `reg_constants_pkg` and `reg_util_pkg` for shared values and utility operations.

The dependency structure allows each package to focus on a specific responsibility while using functions and constants provided by other packages.

## 3. Public and Private Elements

Public elements are declared in a package specification and can be accessed by other PL/SQL programs. Private elements are declared only inside the package body and are used internally.

### reg_constants_pkg
The constants are declared in the package specification because other packages need to access the shared business rules.

### reg_util_pkg
Its public functions include:
- `letter_grade`
- `round_score`
- `student_name` (overloaded versions)
- `seats_left` (overloaded versions)
- `format_rwf`

These functions are public because they provide reusable operations needed by other packages.

### registrar_pkg
Its public procedures include:
- `enroll_student` (two overloaded versions)
- `record_score`
- `recalculate_gpa`
- `print_session_summary`
- `reset_session`

Its private elements include:
- `can_enroll`
- `log_action`
- Session counters
- Session start time and current semester variables

The private elements are kept inside the package body because they support internal validation, logging, and session tracking. Other programs do not need to access them directly.

### report_pkg
Its public elements include:
- `tuition_for_student`
- `tuition_for_credits`
- `student_transcript`
- `course_report`

These elements are public because they provide reports and tuition information that can be requested by other programs.

Keeping internal routines and variables private protects the package implementation and prevents unnecessary access from outside the package.

## 4. Lessons Learned

During this assignment, I learned how to create and use PL/SQL packages to organize database programs.

I learned the difference between package specifications and package bodies, and how public elements are declared in specifications while private elements remain inside package bodies.

I also learned how to use constants to centralize business rules, how to overload functions, and how to reuse functions across different packages.

Another important lesson was understanding package initialization and session state. I learned that package variables can maintain information during a database session and that package initialization runs when a package is first loaded in a session.

Finally, I learned how to test package integration, manage package dependencies, and recompile packages using Oracle SQL commands.

## 5. Challenges Faced

During the development and testing of the project, I encountered several challenges.

One challenge was dealing with SQL errors caused by differences between column names in my database and the column names used in the code. For example, I had to use the correct column names in the products and enrollment-related operations instead of assuming that the names were identical.

Another challenge was implementing the enrollment validation rules correctly. I had to test different situations, including students who were already enrolled, students with insufficient GPA, inactive students, full courses, and courses that did not exist.

I also faced differences between the expected test results and the data available in my database. For example, the assignment expected 75 enrollment records after rollback, but my database contained 70 records before testing. After rollback, the count returned to 70, confirming that the test changes had been reversed.

I solved these problems by checking the database structure, correcting the SQL statements, testing the package procedures individually, and verifying the final results using SQL queries.

## 6. Phase 1 – README Question 1: Constants Package

The `reg_constants_pkg` package has no package body because it only contains constant declarations in its specification. The constants can be declared and initialized directly in the specification, so a separate body is not necessary.

If the tuition rate changes next year, I would update the tuition constant in the `reg_constants_pkg` specification. Since the specification is part of the public interface, packages that depend on it may become invalid and need recompilation. This includes the dependent packages that use the changed constant, such as `report_pkg`.

Centralizing constants makes the system easier to maintain because a fixed business rule can be changed in one place instead of modifying several package bodies.

## 7. Phase 3 – README Question 2: Package Initialization

The initialization section of `registrar_pkg` runs automatically when the package is first loaded in a database session.

In my test, the message `registrar_pkg loaded for Fall 2024` appeared when I first called the package. The session start time was displayed as `26-NOV-2026 17:44:37`, and all session counters were initialized to zero.

When I called `registrar_pkg.print_session_summary` again in the same session, the initialization message did not appear again. The original session start time remained unchanged, and the counters remained at zero.

I also attempted to check the behavior using another SQL Developer worksheet. The same session start time was displayed, and the initialization message did not appear again. This indicated that the worksheet was still using the same database session.

In a genuinely new database session, Oracle creates a separate package instance. The initialization section runs again, records a new session start time, retrieves the semester, and initializes the session variables for that session.

## 8. Phase 5 – README Question 3: ROLLBACK and Session Counters

After running the integration tests, I executed `ROLLBACK` to reverse the uncommitted database changes. The enrollment records and log entries created during testing were removed, and the database returned to its original state.

However, when I called `registrar_pkg.print_session_summary` before calling `reset_session`, the counters did not return to their earlier values. They remained as follows:

- Students enrolled: 1
- Enrollments rejected: 5
- Scores saved: 1
- Scores rejected: 1
- GPAs updated: 1

This happened because package variables are stored in session memory. A database `ROLLBACK` reverses uncommitted database changes, but it does not automatically restore package variables to their previous values.

To reset the counters, I had to call `registrar_pkg.reset_session` separately. After that, all counters returned to zero.

## 9. Phase 5 – README Question 4: Package Body and Specification Recompilation

A package specification defines the public interface of a package, including the procedures, functions, and declarations that other programs can use. A package body contains the implementation of those elements and any private routines.

When only the package body is changed, the public interface remains unchanged. Therefore, objects that call the package do not necessarily need to be recompiled because the declarations they depend on have not changed.

However, changing the package specification can affect dependent objects because it changes the public interface. Oracle may invalidate those dependent objects, meaning they may need recompilation before they can be used again.

This is why changes to a package body generally have less impact on dependent objects than changes to a package specification.

## Conclusion

This project helped me understand how PL/SQL packages can be used to build organized, reusable, and maintainable database applications. By separating constants, utility functions, registrar operations, and reporting functions into different packages, the Registrar Module 2.0 becomes easier to manage and extend.

The integration tests also helped me understand transaction management, package dependencies, private and public elements, and session-level package variables.