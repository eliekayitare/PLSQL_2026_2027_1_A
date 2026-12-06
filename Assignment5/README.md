# Assignment 5: Registrar Module 2.0

**Name:** Benitha Uwituze Rutagengwa  
**Student ID:** 20253SEN054

## 1. Files and Run Order

Run the SQL scripts in this order:

1. `01_setup_and_baseline.sql` – checks the existing tables, log table, sequence and baseline results.
2. `02_reg_constants_pkg.sql` – creates the shared constants package.
3. `03_reg_util_pkg.sql` – creates the utility functions.
4. `04_registrar_pkg.sql` – creates the registrar package for enrollment, scores and GPA updates.
5. `05_report_pkg.sql` – creates the reporting package.
6. `06_integration_test.sql` – tests the package functions and procedures together.
7. `07_package_management.sql` – checks package information and dependencies, recompiles the package body and removes the old Assignment 4 objects.

Run the scripts in the same database schema that contains the assignment tables.

## 2. Package Dependencies

- **`reg_constants_pkg`** stores shared values such as grade thresholds, score limits, GPA settings, tuition rates, status values, log types and formatting rules. It has no package body because it only contains constant declarations.
- **`reg_util_pkg`** uses `reg_constants_pkg` for grade calculations, score rounding and formatting. It provides helper functions such as `letter_grade`, `round_score`, `student_name`, `seats_left` and `format_rwf`.
- **`registrar_pkg`** uses the constants and utility functions from the other packages. It handles student enrollment, score recording, GPA recalculation and session counters.
- **`report_pkg`** uses the constants and utility functions to produce tuition summaries, student transcripts and course reports.

## 3. Public and Private Elements

Public elements are declared in a package specification and can be called from outside the package. They are used when other scripts or packages need access to a function, procedure or constant.

Private elements are declared only inside the package body. They support the package's internal operations and cannot be called directly from outside.

For example, `can_enroll` is a private procedure in `registrar_pkg`. Calling `registrar_pkg.can_enroll` from outside the package produced `PLS-00302: CAN_ENROLL must be declared`. This confirms that the procedure is not part of the public specification.

## 4. Questions

### Q1. Why use a constants package?

The constants package keeps fixed values in one place instead of repeating them throughout the code. This makes the packages easier to maintain because a shared value can be updated in one location.

### Q2. Why use utility functions?

Utility functions avoid repeating common operations. For example, `letter_grade` calculates a letter grade, `round_score` rounds a score to the nearest 0.5, and `format_rwf` formats an amount in Rwandan francs. The overloaded `student_name` and `seats_left` functions also allow calls using different parameter types.

### Q3. What happens to package variables after a rollback?

A rollback reverses database changes, but it does not reset package variables stored in the current session. In the test, the session counters remained at 1 enrolled, 5 rejected, 1 score saved, 1 score rejected and 1 GPA update after the rollback. Calling `reset_session` cleared the counters.

### Q4. What happens when a package body is changed?

Changing only a package body does not change its public interface. In the test, recompiling the `registrar_pkg` body left its public specification unchanged, so packages that depended on its public routines remained valid. Changing a package specification can affect dependent objects and may require recompilation.

## 5. Integration Test Results

The integration tests checked enrollment, rejection cases, score recording, GPA updates, tuition calculations, session counters, package privacy and rollback behaviour.

| Test | Expected result                                     | Actual result                                     |
| ---- | --------------------------------------------------- | ------------------------------------------------- |
| P1   | Enrollment successful                               | Jack Anderson enrolled in CS202                   |
| P2   | Already enrolled                                    | Rejected: ALREADY ENROLLED                        |
| P3   | GPA too low                                         | Rejected: GPA TOO LOW                             |
| P4   | Student not active                                  | Rejected: STUDENT NOT ACTIVE                      |
| P5   | Course full                                         | Rejected: COURSE FULL                             |
| P6   | Course not found                                    | Rejected: COURSE NOT FOUND                        |
| P7   | 14 seats left                                       | 15 seats returned                                 |
| P8   | Score saved as 87.5 (B)                             | Saved as 87.5 (B)                                 |
| P9   | Score rejected and unchanged                        | Rejected; score stayed at 80                      |
| P10  | GPA changes from 2.80 to 3.05                       | GPA changed from 2.80 to 3.50                     |
| P11  | Tuition: 1001 = RWF 2,100,000; 1010 = RWF 1,500,000 | 1001 = RWF 2,100,000; 1010 = RWF 450,000          |
| P12  | Session counters: 1, 5, 1, 1, 1                     | Counters matched                                  |
| P13  | All counters reset to 0                             | All counters were 0                               |
| P14  | Private procedure cannot be called externally       | `PLS-00302: CAN_ENROLL must be declared`          |
| P15  | 75 enrollments and no test log rows                 | 70 enrollments and 0 test rows in `REGISTRAR_LOG` |

The actual results showed a few differences from the expected values. P7 returned 15 seats instead of 14. P10 updated the GPA to 3.50 instead of 3.05. P11 returned RWF 450,000 for student 1010 instead of RWF 1,500,000. For P15, the output showed 70 enrollments after the rollback, not 75. These values are kept as shown in the test output.

## 6. Lessons Learned

- Packages help organize related procedures, functions and constants.
- Package specifications control which elements can be accessed from outside.
- Overloading allows functions to use the same name with different parameter types.
- A rollback reverses database changes but does not clear package session variables.
- Package dependencies help Oracle track which objects may need recompilation after changes.

## 7. Challenges

One challenge was understanding the difference between package specifications and package bodies, especially when deciding which elements should be public or private.

Another challenge was testing session counters because their values remained after a rollback. I used `reset_session` to clear them.

I also had to compare the expected results with the actual integration test output. Some values differed, so I recorded the actual results rather than changing them to match the expected values.
