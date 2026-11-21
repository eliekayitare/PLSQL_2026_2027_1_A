# ADVENTIST UNIVERSITY OF CENTRAL AFRICA(AUCA)
#Course Code and Name: INSY 8311 – Database Development with PL/SQL 
##Assignment 5 (Project): Registrar Module 2.0 – Packages 
Names:Gashemeza James | 20252SEN062

# Assignment 5 -- Registrar Module 



## 1. Project introduction

The registrar project is used to help a university manage student registration, 
courses, marks, GPA, tuition fees and academic reports using an Oracle database.

## 2. Packages created

  -----------------------------------------------------------------------
  Package                             Main responsibility
  ----------------------------------- -----------------------------------
  `REG_CONSTANTS_PKG`                 Stores shared constants used by the
                                      other packages. It has a
                                      specification and no body.

  `REG_UTIL_PKG`                      Provides reusable utility functions
                                      and overloaded routines.

  `REGISTRAR_PKG`                     Handles student enrollment, score
                                      recording, GPA recalculation, and
                                      session information.

  `REPORT_PKG`                        Provides tuition calculations,
                                       student transcripts, and course
                                      reports.
  -----------------------------------------------------------------------


## 3. Package dependencies

The package dependency structure established during the project is:

-   `REG_CONSTANTS_PKG`: no package dependencies.
-   `REG_UTIL_PKG`: depends on `REG_CONSTANTS_PKG`.
-   `REGISTRAR_PKG`: depends on `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`.
-   `REPORT_PKG`: depends on `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`.


## 4. Public and private elements

Describe the public elements declared in each package specification and
the private elements kept inside package bodies.


-   `REG_CONSTANTS_PKG`: constants are declared in the specification;
    there is no package body.
-   `REG_UTIL_PKG`: public utility functions include letter-grade and
    score-rounding functions, overloaded student-name and seats-left
    functions, and currency formatting. Internal implementation details
    remain in the body.
-   `REGISTRAR_PKG`: public routines include the enrollment overloads,
    score recording, GPA recalculation, session summary, and session
    reset. Internal routines include `can_enroll` and `log_action`;
    session counters and session information are also kept private.
-   `REPORT_PKG`: public routines include tuition calculations, student
    transcript, and course report. Cursor and implementation details are
    private.


## 5. Integration testing (Phase 5)

enrollment rejection. - Low-GPA rejection for a 500-level course. -
Inactive-student rejection. - Course-capacity rejection. -
Course-not-found rejection. - Checking available seats by course ID and
course code. - Recording a score and rounding it to the nearest 0.5. -
Rejecting an invalid score without changing the stored score. -
Recalculating a student's GPA. - Tuition calculations. - Printing and
resetting session counters. - Confirming that private routines cannot be
called directly. - Rolling back the test data and checking the database
state.


**Session-state note:** Package variables are held in the database
session. `ROLLBACK` undoes transactional database changes; it does not
itself reset package variables. The package's `reset_session` routine
resets the counters. Describe the exact order in which you ran these
checks and what you actually observed. Do not say that you checked
counters immediately after `ROLLBACK` if you had already called
`reset_session`.

## 6. Package management (Phase 5)

Record the results of your package-management checks:

-   The four Assignment 5 packages and their bodies were shown as
    `VALID` in your final object listing.
-   The final listing also contained unrelated standalone coursework
    objects. Do not describe those unrelated objects as Assignment 4
    registrar routines.
-   The old standalone registrar routines were retired as part of the
    package migration. Use your final `USER_OBJECTS` output to state
    exactly which ones were removed and whether any old registrar
    routine remains.

## 7. Answers to the README questions

### Phase 1 -- Why does `REG_CONSTANTS_PKG` have no body?

REG_CONSTANTS_PKG has no package body because it only stores constant values that are declared in its package specification. It does not contain functions, procedures, or executable code that needs implementation.

### Phase 3 -- How does package initialization work?
thecode that runs once.



### Phase 5 -- What is the difference between a package specification and a package body?

the difference btn package spacification and body the spacification is used to 
declare the function and procedure used in body part
while body is where the task you want to perform are done

### Phase 5 -- What happens to session counters after `ROLLBACK`?

after the roll back the enrollment will come back to the current data
but before enrollment will 76 rows

## 8.  the Lessons learned in Package
In the package i learned different thing such as overloading, but first of the
package is used to store different procedure and function in on 
single block of code so the package make work easier when you are going to
write the different task of code you  write in one block code 
called package
.the other thing i learned in package have two different part but
but the tasks of package are written in the body part.




## 9. Challenges I faced in the package
first one is the how can different the private and the public
 



## 10. Final verification checklist

-   [ ] All four package specifications compile successfully.
-   [ ] All required package bodies compile successfully.
-   [ ] The package status query shows the expected packages as `VALID`.
-

