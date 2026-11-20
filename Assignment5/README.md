\# Registrar Module 2.0 – Packages



**## 1. Project Overview**

The Registrar Module 2.0 project aims to improve the university's student registration system using Oracle PL/SQL. It provides a structured way to manage student enrollment, record academic scores, calculate GPA, track registration activities and generate academic reports.



The system is organized into PL/SQL packages to make the code easier to maintain, understand and reuse. Packages group related procedures, functions and constants together. They also help separate public operations from internal implementation details, reducing code duplication and improving organization.



The project consists of four main packages:



1\. REG\_CONSTANTS\_PKG – Stores shared constants used throughout the registration system, such as tuition rates and other fixed values.



2\. REG\_UTIL\_PKG – Provides reusable utility functions for operations such as calculating letter grades, rounding scores, retrieving student names, checking available course seats and formatting currency.



3\. REGISTRAR\_PKG – Handles the main registration operations, including enrolling students, recording scores, recalculating GPA, logging activities and tracking session information.



4\. REPORT\_PKG – Generates academic and financial reports, including student transcripts, course reports and tuition calculations.



**## 2. Project Structure**

The Assignment5 folder contains seven SQL scripts, each responsible for a specific stage of developing and testing the Registrar Module 2.0 system.

File	Purpose

01\_setup\_and\_baseline.sql	Checks the database environment, existing tables and initial records to establish the starting point before implementing the packages.

02\_reg\_constants\_pkg.sql	Creates the REG\_CONSTANTS\_PKG specification, which stores shared constants used by other packages.

03\_reg\_util\_pkg.sql	Creates the REG\_UTIL\_PKG specification and body, containing reusable functions for grade calculation, score rounding, student information, available seats and currency formatting.

04\_registrar\_pkg.sql	Creates the REGISTRAR\_PKG specification and body, implementing student enrollment, score recording, GPA recalculation, activity logging and session management.

05\_report\_pkg.sql	Creates the REPORT\_PKG specification and body, providing tuition calculations, student transcripts and course reports.

06\_integration\_test.sql	Tests how the packages work together and verifies registration rules, score validation, GPA updates, tuition calculations and other operations.

07\_package\_management.sql	Checks package compilation and validity, examines dependencies, demonstrates recompilation and manages the package objects.



Additional project documents

\- PDF report (20253SEN015\_mutware\_shammah\_assignment5.pdf): Contains the assignment documentation, package implementation code and screenshots/evidence of testing and execution.

\- README.md: Explains the project, folder organization, package dependencies, public and private elements, testing results, answers to the lecturer's questions, lessons learned and challenges encountered.



**## 3. Package Dependencies**

The four packages are connected through dependencies, meaning some packages use constants and functions provided by other packages to perform their operations.



\- REG\_CONSTANTS\_PKG is the foundation of the system because it provides shared constants, such as tuition rates and other fixed values. Other packages can access these constants instead of declaring the same values separately.



\- REG\_UTIL\_PKG depends on REG\_CONSTANTS\_PKG and provides reusable utility functions. These functions perform common tasks such as calculating letter grades, rounding scores, retrieving student names, checking available seats and formatting currency.



\- REGISTRAR\_PKG uses constants from REG\_CONSTANTS\_PKG and functions from REG\_UTIL\_PKG to perform registration activities. For example, it uses utility functions when validating enrollment requirements, recording scores and recalculating students' GPA.



\- REPORT\_PKG also uses shared constants and utility functions to generate reports and calculate tuition fees. It supports operations such as producing student transcripts and course reports.



Why shared constants and reusable functions are important



Using shared constants ensures that the same values are used consistently throughout the system. For example, if the tuition rate changes, it can be updated in one central location rather than manually changing it in several packages.



Reusable functions also reduce code duplication because a common operation can be implemented once and called whenever it is needed. This makes the system easier to maintain, test, understand and update.

**## 4. Public and Private Package Elements**



4.1 REG\_CONSTANTS\_PKG

The REG\_CONSTANTS\_PKG stores shared constants that are needed by other packages in the registration system. These constants are declared in the package specification so that other packages can access and use them.



It has no package body because its purpose is only to declare and provide constant values. It does not require separate procedures or functions to implement. Keeping constants in one place also makes the system easier to maintain because a value can be updated centrally.

4.2 REG\_UTIL\_PKG

The REG\_UTIL\_PKG provides reusable utility functions that perform common operations in the registration system.



Its public functions include:

\- LETTER\_GRADE – Converts a numerical score into a letter grade.

\- ROUND\_SCORE – Rounds a student's score according to the required scoring rules.

\- STUDENT\_NAME – Retrieves a student's full name using the available student information.

\- SEATS\_LEFT – Calculates the number of available seats in a course.

\- FORMAT\_RWF – Formats monetary values using Rwandan francs (RWF).

These functions are declared in the package specification to make them accessible to other packages and programs. Their actual SQL and PL/SQL implementations are written in the package body. This separation allows other packages to use the functions without needing to know how they are implemented.

4.3 REGISTRAR\_PKG

The REGISTRAR\_PKG manages the main student registration operations.



Its public operations include:

\- Enrollment: Registers eligible students in courses and checks registration requirements.

\- Recording scores: Records and validates students' academic scores.

\- Recalculating GPA: Updates students' Grade Point Average based on their academic results.

\- Printing session summaries: Displays registration activities and session statistics.

\- Resetting session counters: Resets the internal counters used to track activities during a session.

The package also contains private implementation elements, including:

\- CAN\_ENROLL – Checks whether a student satisfies the requirements for enrolling in a course.

\- LOG\_ACTION – Records registration activities in the system log.

\- Internal counters and session variables – Keep track of accepted and rejected operations and other session information.

\- Package initialization logic – Initializes package session information when the package is first referenced in a database session.

The private elements are kept inside the package body because they support the public operations but are not intended to be called directly by external programs. For example, external programs should use the public enrollment procedure rather than directly accessing the internal eligibility-checking or logging routines. This protects the package's internal implementation and makes it easier to maintain.

4.4 REPORT\_PKG

The REPORT\_PKG is responsible for producing academic and financial information about students and courses.



Its public routines include:

\- TUITION\_FOR\_STUDENT – Calculates the tuition amount for a particular student.

\- TUITION\_FOR\_CREDITS – Calculates tuition based on the number of academic credits.

\- STUDENT\_TRANSCRIPT – Displays a student's academic information, including grades, GPA and tuition information.

\- COURSE\_REPORT – Generates a report showing course information, enrollment details and academic statistics.

The package specifications declare these public routines, while their implementations are placed in the package body. Internal cursors and other implementation details are also kept in the body because they are only needed to generate the reports.



**## 5. Testing and Verification**

Testing was performed using Oracle SQL Developer and the Oracle database to verify that the four packages compiled correctly and that their functions and procedures produced the expected results.

5.1 Database Baseline Verification

Before testing the packages, the existing database records were checked to establish the initial state.



The actual baseline results were:

Database item	Actual result

Total students	50

Total courses	15

Total enrollments	31

Registrar log records	38



These values represent the actual database used during implementation and testing.

5.2 Package Compilation and Validity

The package specifications and bodies were compiled and checked using Oracle's object information.



The packages were successfully created and their statuses showed VALID. The REG\_CONSTANTS\_PKG contained only a specification, while the other three packages had both specifications and bodies.

5.3 Utility Function Testing

The functions in REG\_UTIL\_PKG were tested with different inputs.

Function	Test input	Actual result

LETTER\_GRADE	87.5	B

ROUND\_SCORE	87.3	87.5

STUDENT\_NAME	1021	Alice Johnson

STUDENT\_NAME	alice, johnson	Alice Johnson

SEATS\_LEFT	103	21

SEATS\_LEFT	CS202	21

FORMAT\_RWF	1,500,000	RWF 1,500,000



These tests confirmed that the utility functions could perform their intended operations.

5.4 Enrollment Testing

Different enrollment situations were tested to verify that the registration rules were correctly enforced.

\- A valid enrollment for Bob Smith (student ID 1022) in CS101 was successful.

\- An attempt to enroll the same student in the same course again was rejected with ALREADY ENROLLED.

\- Frank Miller (student ID 1026) was rejected from CS501 because his GPA was below the required level.

\- Chloe Lopez (student ID 1049) was rejected after her status was temporarily changed to Suspended.

\- A course-capacity test confirmed that an additional student could not enroll after the available seats were filled. The system returned COURSE FULL.

\- An invalid course code, XX999, was rejected with COURSE NOT FOUND.

These tests demonstrated that the enrollment procedure checked student eligibility, existing enrollments, course capacity and course validity.

5.5 Score Recording and Validation

The score-recording procedure was tested using valid and invalid scores.



A score of 87.3 was accepted and rounded to 87.5, producing letter grade B.



An invalid score of 105 was rejected. The test also confirmed that the previously stored score and grade remained unchanged after the rejected operation.

5.6 GPA Recalculation

The GPA recalculation procedure was tested using Bob Smith (student ID 1022).



His GPA changed from 3.24 to 3.37 after recalculation. This confirmed that the procedure updated the student's GPA using the available academic records.

5.7 Tuition Calculation Testing

The tuition routines in REPORT\_PKG were tested with different students and credit values.



During the reporting tests:

\- Tuition for 3 credits returned RWF 450,000.

\- Tuition for student 1021 initially returned RWF 1,500,000.

\- Tuition for student 1023 returned RWF 0.

During the later integration tests, after temporary enrollment changes, the tuition results were RWF 1,950,000 for Alice Johnson and RWF 1,350,000 for Bob Smith.

5.8 Transcript and Course Report Testing

The STUDENT\_TRANSCRIPT procedure was tested using Alice Johnson (student ID 1021). It displayed her student information, GPA of 3.54, course information, available grades and tuition amount.



The COURSE\_REPORT procedure was also tested using the Computer Science department. It displayed 10 courses, their available seats and grade statistics.

5.9 Session Summary and Reset Testing

The session summary procedure was tested to check the activities performed during the integration tests.



The summary displayed:

Activity	Count

Accepted operations	4

Rejected operations	7

Scores saved	1

Scores rejected	1

GPAs updated	1



The RESET\_SESSION procedure was then executed. A subsequent summary showed that the session counters had returned to zero.

5.10 Private Procedure Accessibility

The private CAN\_ENROLL procedure was called directly from outside REGISTRAR\_PKG.



Oracle returned the error PLS-00302, indicating that the component must be declared. This confirmed that the procedure was private and could not be accessed directly by external programs.

5.11 Package Dependencies and Management

The package management script was used to check package validity and examine dependencies between the package objects.



The dependency checks confirmed that:

\- The registrar package body depends on the constants and utility packages.

\- The utility package body depends on the constants package and its own package specification.

\- The reporting package body depends on the constants and utility packages.

The package management exercises also covered recompilation and management of standalone routines.

5.12 Rollback Verification

The rollback test was used to verify that database changes could be reversed.



The attempt to roll back to the savepoint returned ORA-01086 because the specified savepoint was not available. A full ROLLBACK was then executed successfully.



After the rollback, the database returned to the original baseline values:

\- Enrollments: 31

\- Registrar log records: 38

\- Student 1049 status: Active

\- Course 115 capacity: 35

\- Student 1022 GPA: 3.24

The session counters were zero at the time of the post-rollback check because RESET\_SESSION had already been executed earlier.



\## 6. Answers to the Lecturer's README Questions



Question 1: Why does REG\_CONSTANTS\_PKG have no body?

The REG\_CONSTANTS\_PKG does not require a package body because its main purpose is to declare and provide shared constants to other packages in the registration system. These constants are declared in the package specification, making them accessible to other database objects.



Unlike packages that contain procedures and functions requiring implementation, this package only provides constant values and does not need separate executable code in a body.



If the tuition rate changes in the future, the constant in the package specification must be updated. Since other packages depend on this specification, dependent packages may also need recompilation to ensure they use the updated value.

Question 2: When does package initialization run?

Package initialization runs when a package is first referenced in a database session. It executes once for that package instance during the session. Subsequent calls to the package in the same session do not execute the initialization section again.



When a new database session is started, Oracle creates a new package instance. Its initialization section executes again when the package is first referenced in that new session.



During implementation, we observed the message:



registrar\_pkg loaded for Fall 2024



This confirmed that the initialization section was executed when the package was first accessed. Our observed session start time was 2026-11-20 09:24:04.

Question 3: What happens to package counters after ROLLBACK?

A database ROLLBACK reverses uncommitted database changes made during a transaction. However, PL/SQL package variables are stored in session memory rather than as transactional database records.



Therefore, rolling back a transaction does not automatically restore package counters to their previous values. Changes to package variables remain until they are changed, reset or the session ends.



In our testing, we executed RESET\_SESSION before performing the rollback verification. Consequently, the counters were already zero when we checked the session summary after rollback. The database records returned to their original baseline values, but our test sequence did not demonstrate nonzero package counters remaining after rollback.

Question 4: Why can a package body change without recompiling callers?

A package specification defines the public interface, including the procedures, functions and other elements that external programs can access. The package body contains the actual implementation of those operations.



When only the package body is changed without modifying the public interface, dependent programs can normally continue calling the package without requiring recompilation.



However, changing the package specification may change the public interface. This can affect dependent objects and cause them to become invalid, requiring recompilation.



7\. Lessons Learned

The development of Registrar Module 2.0 provided practical experience in organizing database programs using PL/SQL packages.



The main lessons learned include:



1\. Package specifications and bodies: I learned that the specification defines what other programs can access, while the body contains the implementation of the declared operations.



2\. Public and private elements: I learned that public elements allow other programs to use package functionality, while private elements keep internal operations hidden within the package.



3\. Reusable functions: I learned how utility functions can be developed once and reused by different packages, reducing duplicated code and improving consistency.



4\. Package dependencies: I learned how packages depend on one another and why the order of compilation is important when developing a system with multiple packages.



5\. Package initialization and session state: I learned that package initialization runs once when the package is first referenced in a session and that package variables maintain their values in session memory.



6\. Transactions and rollback: I learned that database rollback reverses transactional changes but does not automatically reverse changes made to PL/SQL package variables.



7\. Testing and package management: I gained experience compiling packages, checking their validity, examining dependencies and testing procedures and functions using actual database records.

8\. Challenges Faced

During the development and testing of the project, several challenges were encountered.



Differences in database records: The existing database did not contain exactly the same records and totals as the lecturer's sample database. For example, our database initially contained 50 students, 15 courses, 31 enrollments and 38 registrar log records. I addressed this by checking the actual database records and adapting the integration tests to use existing students and courses.



Adjusting test cases: Some sample student IDs, course IDs and enrollment IDs did not exist in our database. I had to identify valid records and adjust the test cases accordingly. For example, an existing enrollment ID was used when testing score recording.



Understanding package dependencies: Understanding how the constants, utility, registrar and reporting packages depend on one another required careful examination of their specifications, bodies and dependency information. Compiling the packages in the correct order helped address this challenge.



Savepoint and rollback testing: During the rollback test, the attempt to roll back to phase5\_start returned ORA-01086, indicating that the savepoint was not available. I then performed a full ROLLBACK and verified that the database returned to its original baseline values.



Package compilation and validity: Checking whether package specifications and bodies were correctly created required using Oracle's object information and compilation status. This helped identify whether the database objects were valid before proceeding with further tests.



These challenges improved my understanding of how to work with real database environments, adapt test cases and verify PL/SQL package behavior.

9\. Conclusion

The Registrar Module 2.0 project involved developing four interconnected PL/SQL packages to organize the university registration system. The packages provide shared constants, reusable utility functions, registration operations and academic reporting functionality.



Through implementation and testing, I gained practical experience with package specifications and bodies, public and private elements, package dependencies, enrollment validation, score recording, GPA recalculation, tuition calculations and report generation.



The project also improved my understanding of package initialization, session variables, transaction rollback, compilation and package management. It demonstrated the importance of modular programming in developing database applications that are easier to organize, maintain and test.

