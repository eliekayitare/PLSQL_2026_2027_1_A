# MUGISHA INTWALI PRINCE
# 20263SEN036

Project Overview
===

The AUCA Registrar Module is a PL/SQL-based database application developed to manage student enrollment, scores, GPA calculations, tuition calculations, and academic reports.

The project is organized into the following phases:

1. Setup and database baseline
2. Constants package
3. Utility package
4. Registrar package
5. Reports and tuition package
6. Testing, rollback, and verification

---

# Phase 0 – Setup and Database Baseline

### Purpose

This phase prepares the database environment for the Registrar Module and establishes the initial database state against which later changes can be tested.

### Main database objects

- `STUDENTS` – stores student information, including student IDs, names, status, and GPA.
- `COURSES` – stores course information, including course IDs, codes, names, credits, departments, and maximum capacity.
- `ENROLLMENTS` – stores student course registrations, scores, grades, and enrollment status.
- `REGISTRAR_LOG` – records important activities performed by the Registrar Module.
- `REGISTRAR_LOG_SEQ` – generates unique log IDs.


The initial database state is important because it allows us to verify whether the module correctly performs enrollment, score updates, and logging.

The database tables are reused throughout the project.

---

# Phase 1 – REG_CONSTANTS_PKG

### Purpose

This phase introduces the constants package, which centralizes important values used throughout the Registrar Module.

Instead of repeating values in different procedures and functions, the package provides a single location where these values can be accessed.

### Testing the package

The following anonymous PL/SQL block was used to verify that the constants can be accessed:

```sql
SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE(reg_constants_pkg.c_grade_a_min);
    DBMS_OUTPUT.PUT_LINE(reg_constants_pkg.c_pass_mark);
    DBMS_OUTPUT.PUT_LINE(reg_constants_pkg.c_tuition_per_credit);
    DBMS_OUTPUT.PUT_LINE(reg_constants_pkg.c_log_enroll);
END;
/
```

`reg_constants_pkg` does not require a package body because it contains public constant declarations and does not need separate executable implementations.

The constants are declared in the package specification and can be accessed directly by other database objects.

---

# Phase 2 – REG_UTIL_PKG

### Purpose

This phase creates a utility package containing reusable functions that perform common calculations and return useful information.

The package reduces duplicated code because other packages can call these functions instead of implementing the same logic repeatedly.

### Main functions and parameters

| Function | Main parameter(s) | Purpose |
|---|---|---|
| `round_score` | `p_score NUMBER` | Rounds a score to the nearest 0.5. |
| `student_name` – Version 1 | `p_student_id NUMBER` | Returns a student's name using their ID. |
| `student_name` – Version 2 | `p_first_name VARCHAR2`, `p_last_name VARCHAR2` | Combines a first name and last name. |
| `seats_left` – Version 1 | `p_course_id NUMBER` | Calculates available seats using the course ID. |
| `seats_left` – Version 2 | `p_course_code VARCHAR2` | Calculates available seats using the course code. |
| `format_rwf` | `p_amount NUMBER` | Formats a monetary amount in Rwandan francs. |

### Testing the package

**1. Testing score rounding**

```sql
SELECT reg_util_pkg.round_score(85.3)
FROM DUAL;
```

**2. Testing student name using first and last names**

```sql
SELECT reg_util_pkg.student_name('mugisha', 'prince')
FROM DUAL;
```

**3. Testing student name using student ID**

```sql
SELECT reg_util_pkg.student_name(1001)
FROM DUAL;
```

**4. Testing available seats using course ID**

```sql
SELECT reg_util_pkg.seats_left(101)
FROM DUAL;
```

**5. Testing available seats using course code**

```sql
SELECT reg_util_pkg.seats_left('CS101')
FROM DUAL;
```

**6. Testing currency formatting**

```sql
SELECT reg_util_pkg.format_rwf(1500000)
FROM DUAL;
```

### lesson I learned: Function overloading

Function overloading allows multiple functions to have the same name but different parameter lists.

In this package, `student_name` and `seats_left` are overloaded. Oracle determines which version to execute based on the arguments supplied.

---

# Phase 3 – REGISTRAR_PKG

### Purpose

This phase implements the main business logic of the Registrar Module.

The package handles student enrollment, score recording, GPA recalculation, session tracking, and activity logging.It brings together the constants and utility functions created in the previous phases.

### Main procedures and parameters

| Procedure | Important parameters | Purpose |
|---|---|---|
| `enroll_student` – Version 1 | `p_student_id`, `p_course_id`, `p_message OUT` | Enrolls a student using a course ID. |
| `enroll_student` – Version 2 | `p_student_id`, `p_course_code`, `p_message OUT` | Enrolls a student using a course code. |
| `record_score` | `p_enrollment_id`, `p_score`, `p_message OUT` | Validates and records a student's score. |
| `recalculate_gpa` | `p_student_id`, `p_old_gpa OUT`, `p_new_gpa OUT` | Calculates and updates a student's GPA. |
| `print_session_summary` | No parameters | Displays the current session counters. |
| `reset_session` | No parameters | Resets the session counters to zero. |

### Testing the package

**1. Testing the session summary**

```sql
SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE('Session summary:');
    registrar_pkg.print_session_summary;
END;
/
```

**2. Testing session counter reset**

```sql
SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.reset_session;
END;
/
```

**3. Testing student enrollment**

```sql
SET SERVEROUTPUT ON;

DECLARE
    message VARCHAR2(100);
BEGIN
    registrar_pkg.enroll_student(1001, 101, message);
    DBMS_OUTPUT.PUT_LINE(message);
END;
/
```

The procedure returns a message indicating whether the enrollment was successful or rejected.

**4. Testing score recording**

```sql
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.record_score(
        1001,
        87.8,
        v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
```

The first argument is an enrollment ID, while the second is the score being recorded. The procedure validates and rounds the score before storing it and calculating its letter grade.

### Important concepts

**Lesson learnt: Package initialization**

The package contains an initialization section that executes automatically when the package is first instantiated in a database session.


**Session variables**

The package maintains private counters for:

- Students successfully enrolled.
- Enrollment requests rejected.
- Scores successfully saved.
- Scores rejected.
- GPAs updated.

These variables track activity within the current database session.

---

# Phase 4 – REPORT_PKG: Reports and Tuition

### Purpose

This phase introduces reporting and tuition calculation functionality.

The package provides functions for calculating student tuition and procedures for generating student transcripts and course reports.

### Main functions and parameters

| Function | Parameter | Purpose |
|---|---|---|
| `tuition_for_credits` | `p_credits NUMBER` | Calculates tuition based on the number of credits. |
| `tuition_for_student` | `p_student_id NUMBER` | Calculates tuition for a student's active enrollments. |

The tuition calculation uses the rate defined in `reg_constants_pkg`.

The `tuition_for_student` function calls `tuition_for_credits`, avoiding duplicated tuition calculation logic.

### Main procedures and parameters

| Procedure | Parameter | Purpose |
|---|---|---|
| `student_transcript` | `p_student_id IN NUMBER` | Prints a student's courses, credits, scores, grades, GPA, and tuition. |
| `course_report` | `p_department IN VARCHAR2 DEFAULT NULL` | Generates reports for courses belonging to a department or all departments. |

### Testing tuition calculations

**1. Testing tuition for credits**

```sql
SELECT report_pkg.tuition_for_credits(5) AS TUITION
FROM DUAL;
```

**2. Testing tuition for a student**

```sql
SELECT report_pkg.tuition_for_student(1001) AS TUITION
FROM DUAL;
```

### Testing the student transcript

```sql
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.student_transcript(1001);
END;
/
```

The transcript displays:

- Course code and course name.
- Course credits.
- Score or "Not graded".
- Letter grade.
- Student GPA.
- Total credits.
- Tuition formatted using `reg_util_pkg.format_rwf`.

### Testing the course report

**1. Report for a specific department**

```sql
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.course_report('Computer Science');
END;
/
```

**2. Report for all departments**

```sql
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.course_report;
END;
/
```

The course report uses an explicit outer cursor to retrieve courses and a parameterized inner cursor to retrieve the enrollments belonging to each course.

---

# Phase 5 – Transaction Rollback and Verification

### Purpose

This phase verifies transaction management and demonstrates the difference between database changes and PL/SQL package session variables.

The `ROLLBACK` statement is used to undo database changes made during the test transaction.

### 1. Rollback

```sql
ROLLBACK;
```

This reverses uncommitted database operations performed during the transaction, such as:

### 2. Checking the enrollment count

```sql
SELECT COUNT(*) AS ENROLLMENT_COUNT
FROM ENROLLMENTS;
```

The expected result after rollback is 75 enrollment records.

### 3. Checking the registrar log

```sql
SELECT *
FROM REGISTRAR_LOG
ORDER BY LOG_ID DESC
FETCH FIRST 10 ROWS ONLY;
```

This query checks the log table after rollback to verify that the uncommitted test log entries have been removed.

### 4. Checking the session summary after rollback

```sql
SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.print_session_summary;
END;
/
```

### Observation: Why the counters did not return to zero

After executing `ROLLBACK`, the session counters did not return to their initial values.

This happens because package variables are stored in the session's PL/SQL package state, not in database tables. A database `ROLLBACK` reverses transactional changes to database data, but it does not reverse changes made to ordinary PL/SQL package variables. Therefore, the counters retain their values until `reset_session` is executed or the database session ends.

---

# Phase 6 – Package Dependencies and Recompilation

### Purpose

This phase examines package dependencies, recompilation, and the difference between package specifications and package bodies.

### Package body recompilation

The following command recompiles the body of `registrar_pkg`:

```sql
ALTER PACKAGE registrar_pkg COMPILE BODY;
```

The package status can then be checked using:

```sql
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG';
```

### Understanding package dependencies

A package specification defines its public interface, including the procedures, functions, parameters, and return types that other database objects can use.

The package body contains the internal implementation of those declarations. Changing the package body does not normally force dependent objects to recompile because the public interface remains unchanged.

However, changing the package specification can invalidate dependent objects because it may change the declarations or parameter definitions that those objects rely on.

---

# Overall Conclusion

The Registrar Module demonstrates how Oracle PL/SQL packages can be used to organize database functionality into reusable and maintainable components. The project combines constants, utility functions, business procedures, reporting functionality, transaction management, and package dependency management.

The project also demonstrates the importance of separating database transactions from session-level package state when designing database applications.