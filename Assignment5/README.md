
NAMES:INEZA Hope
ID:20252SEN107

ASSIGNMENT 5:REGISTAR MODULE 2.0 - PACKAGES

overview
this project focuses on re organizing the registar module developed in assignment 4 into oracle pl/sql packages

the purpose is to make the system easier to manage,mantain,and re use.the project uses four packages to manage constant,utility functions,student registration,scores,gpa calculations and reports

the system follows the ten business rules provided in the assignment instructions

objectives

. store fixed values in one constants package.
. create reusable functions for common operations
. organize registration procedures into a single package
. hide internal routine from external users.
. manage session counters and package initialization
. generate student transicripts and course reports
. calculate tuition using active student enrollments
. test package functionality and manage dependencies

3. database environment

the project was implemented using oracle database 21c and sql developer

the main database tables used include:

-students
-courses
-enrollments
-registar_log

the registar_log table records registration activities,rejected enrollments,score changes and gpa updates

project structure

the assignment5 folder contain the following sql files:


 01_setup_and_baseline.sql :creates/checks the log table and runs baseline queries

02_reg_constants_pkg.sql:creates the constant package

03_reg_until_pkg.sql:creates shared utility functions.

04_registar_pkg.sql:created registrationand academic procedures

05_report_pkd.sql:creates tuition and reporting functions  and procedures

06_integration_test.sql:tests the packages and business rules

07_package_management.sql:check dependencies,recompiles and removes old routine

phase 0:set up and baseline

checks whether registar_log already exist and creates it only when necessary

three sql bqseline queries were prepared:
1.tution baseline for students 1001 to 1010
2.grade distribution for computer science courses
3.existing standalone functions and procedures

these results are used to compare the package implementation with the original databse results

phase 1:reg_consants_pkg

this package stores fixed values used throughout the system

Examples include:

-grade boundaries.
- minimum and maximum score
- score rounding step
- gpa divisor and maximum
- minimum gpa for 500-level courses
-tuition rate per credit
-students and enrollment statuses
-registar log action names

the package contain only a specification because the constants are declared directly in it

phase:reg_util_pkg

this package provides reusable utility functions

the functions include:
- letter_grade
-round_score
-student_name
-seats_left
-format_rwf

overdoing is used for student_name and seats_left so taht they can accept different parameter types 

these functions help avoid repeating the same calculations in different in different parts of the system


phase3:registar_pkg

this package manages the main registration activities

its public procedures include:

-enroll_student
-record_score
-recalculate_gpa
-print_session_summary
-reset_session


it also contains private routines such as can_enroll and log_action

package variables mantain sessions counters for successful enrollments,rejected enrollments,saved scores,rejected score and gpa updates

phase4:report_pkg

this package handles tuition calculations and academic reports

it includes:
-tution_for_student
-tution_for_credits
-student_transcript
-course_report

tuition is calculated using the rate of rwf 150,000 per credit, based on a students's active enrollments

the student transcript displays course information,score,grades,gpa,total credits and tuition


the course report displayes course information,available seats and grade distribution

phase5:intergration testing and package management

the integration test script checks whether the packages enforce the required business rules

the tests include successful enrollment,duplicate enrollment rejection ,gpa restrictions,courseb capacity,score validation,gpa recalculation and tuition calculations

it also demonstrate transaction rollback and session counter management


the package management script checks packages status,source line counts and dependencies.it also recompiles registar_pkg and removes the old standalone assignment4 routines after chaeckin their dependencies

README Questions
1.why does reg_constants_pkg have no body?

because all constants are declared in the package specification so no implementationso  code is needed.

Q2. When does the package initialization section run?

It runs once when the package is first accessed in a database session. It runs again in a new session.

Q3. Why do session counters not roll back?

Because package variables are stored in session memory, not database tables. ROLLBACK only reverses database changes. The reset_session procedure resets the counters.

Q4. Why does changing a package body not normally require recompiling dependent objects?

Because the package body contains implementation details, while the specification contains the public interface. Changing the specification may affect dependent objects.

7. Testing and Verification 
- All four packages compiled successfully and were valid.
- REGISTRAR_PKG was successfully recompiled without errors.
- Testing was done using Oracle SQL Developer.
- Screenshots of execution and integration tests will be included in the report.
8. Conclusion

The project demonstrates how PL/SQL packages organize database operations into reusable components.

The four packages manage constants, utility functions, registration, GPA and tuition calculations, and academic reports.

It also demonstrates important PL/SQL concepts such as package specifications, private routines, overloading, session state, cursors, dependencies and transaction management.


