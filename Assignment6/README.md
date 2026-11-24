\# INSY 8311 – Assignment 6

\## Guarding the Registrar Data – Triggers



\*\*Student Name:\*\* MUTWARE Shammah  

\*\*Student ID:\*\* 20253SEN015  

\*\*Course:\*\* INSY 8311 – Database Development with PL/SQL  

\*\*Institution:\*\* Adventist University of Central Africa (AUCA)  

\*\*Assignment:\*\* Assignment 6 – Guarding the Registrar Data: Triggers



\---



\## 1. Project Overview



This assignment focuses on implementing database triggers to protect the integrity and consistency of registrar data in an Oracle database.



The solution implements validation, automatic data handling, enrollment capacity control, audit logging, cascading status updates, and maintenance-mode protection.



The assignment builds on the packages and database objects developed in the previous assignments.



\## 2. Technologies Used



\- Oracle Database 21c XE

\- Oracle SQL Developer

\- PL/SQL

\- Visual Studio Code

\- Git and Git Bash



\## 3. Project Files



The Assignment6 folder contains the following SQL scripts:



| File | Description |

|---|---|

| 01\_setup\_and\_baseline.sql | Creates the enrollment audit table and sequence and performs baseline checks. |

| 02\_trg\_support\_pkg.sql | Creates the trigger support package containing error constants and maintenance-mode procedures. |

| 03\_validation\_triggers.sql | Creates the student, enrollment, score, and course validation triggers. |

| 04\_audit\_cascade\_triggers.sql | Creates enrollment audit, student status cascade, capacity, and maintenance triggers. |

| 05\_report\_pkg\_audit.sql | Extends REPORT\_PKG with the enrollment audit reporting procedure. |

| 06\_go\_live\_test.sql | Executes the Go-Live tests G1–G18. |

| 07\_trigger\_management.sql | Tests trigger disabling, enabling, and final database verification. |

| README.md | Provides project documentation and answers to the assignment questions. |

| 20253SEN015\_mutware\_shammah\_assignment6.pdf | Contains the assignment report, SQL code, explanations, and execution screenshots. |



\## 4. Execution Instructions



Connect to the Oracle database using the LECTURER schema and the XEPDB1 pluggable database.



Execute the SQL scripts in the following order:



1\. 01\_setup\_and\_baseline.sql

2\. 02\_trg\_support\_pkg.sql

3\. 03\_validation\_triggers.sql

4\. 04\_audit\_cascade\_triggers.sql

5\. 05\_report\_pkg\_audit.sql

6\. 06\_go\_live\_test.sql

7\. 07\_trigger\_management.sql



Run the scripts in SQL Developer using F5 (Run Script).



The Go-Live tests use a transaction that is rolled back at the end to restore the original database state.



\## 5. Testing Summary and Actual Results



The implementation was tested using Oracle Database 21c XE.



The following results were observed:



\- The enrollment audit table and sequence were created successfully.

\- The trigger support package compiled successfully and its error-handling functions were tested.

\- All four validation triggers compiled successfully.

\- All four audit, cascade, capacity, and maintenance triggers compiled successfully.

\- REPORT\_PKG was extended successfully and its package specification and body were VALID.

\- All Go-Live tests G1–G18 passed.

\- The audit report recorded enrollment INSERT, UPDATE, and DELETE activities during the Go-Live test.

\- The Go-Live transaction was rolled back successfully, restoring the original database state.

\- The trigger management test confirmed that disabling the audit trigger prevented a new audit record from being created for the test update.

\- The audit trigger was re-enabled successfully.

\- All eight assignment triggers were verified as ENABLED.

\- TRG\_SUPPORT\_PKG, REG\_UTIL\_PKG, and REPORT\_PKG specifications and bodies were verified as VALID.



The final baseline verification returned:

\- Grade mismatches: 5

\- Course capacity violations: 0

\- Student formatting violations: 0

\- Total enrollments: 31

\- Total audit records: 0



The five grade mismatches were present in the original baseline data and were restored after the Go-Live transaction rollback.



\## 6. Assignment Questions



\### Q1. Why does checking capacity inside a row-level trigger cause a mutating-table error? How does the statement-level trigger solve the problem?



A mutating-table error occurs when a row-level trigger attempts to query or modify the same table that is currently being changed by a DML statement.



During the demonstration, a temporary BEFORE INSERT FOR EACH ROW trigger queried the ENROLLMENTS table while an INSERT...SELECT statement was executing. Oracle raised ORA-04091 because the table was mutating.



The solution is to perform the capacity validation in an AFTER STATEMENT trigger. At statement level, the DML operation has completed its row-level processing, allowing the trigger to query the ENROLLMENTS table safely.



The demonstration produced the expected ORA-04091 error. The temporary trigger was removed, and the original TRG\_ENROLLMENTS\_CAPACITY trigger remained enabled as an AFTER STATEMENT trigger.



\### Q2. Why must ALTER TRIGGER statements be kept outside the Go-Live transaction?



ALTER TRIGGER is a Data Definition Language (DDL) statement. Oracle performs an implicit commit around DDL operations.



Therefore, executing ALTER TRIGGER inside a transaction containing test DML operations could commit pending changes unexpectedly and interfere with the intended rollback.



For this reason, trigger disabling and enabling were performed separately from the Go-Live transaction.



\### Q3. Are the Assignment 5 registrar\_pkg validations redundant after implementing database triggers?



Some validations may overlap because both the application package and database triggers enforce business rules.



However, they serve different purposes. Application-level validations can provide early and understandable feedback to users, while database triggers enforce data integrity regardless of which application or SQL statement modifies the database.



Keeping both layers provides stronger protection, provided that their business rules remain consistent.



\## 7. Conclusion



The assignment successfully implemented database triggers to strengthen the integrity and security of registrar data.



The testing confirmed the functionality of validation rules, enrollment capacity control, audit logging, cascading status updates, maintenance-mode protection, and trigger management.



The mutating-table demonstration also confirmed why statement-level triggers are necessary when performing aggregate checks on the same table being modified.



All recorded results in this documentation are based on the actual execution outputs obtained during testing.gyg

