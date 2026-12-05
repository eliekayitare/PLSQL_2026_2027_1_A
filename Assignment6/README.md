Names:Ntwari Bukombe Fiston

Student\_id:29703

course: Database Development PL/SQL



&nbsp;          Assignment 6



**Run Order**

The scripts are in order basing on how assignment rules are like:

01\_setup\_and\_baseline.sql

02\_trg\_support\_pkg.sql

03\_validation\_triggers.sql

04\_audit\_cascade\_triggers.sql

05\_report\_pkg\_audit.sql

06\_go\_live\_test.sql

07\_trigger\_management.sql





**Q1) capacity check in the BEFORE INSERT trigger**

         **Answer**



CREATE OR REPLACE TRIGGER trg\_q1\_test

BEFORE INSERT ON enrollments FOR EACH ROW

DECLARE v\_n PLS\_INTEGER;

BEGIN

SELECT COUNT(\*) INTO v\_n FROM enrollments

WHERE course\_id = :NEW.course\_id AND status = 'Active';

END;

/

INSERT INTO enrollments (enrollment\_id, student\_id, course\_id)

SELECT 900 + ROWNUM, student\_id, 115 FROM students WHERE student\_id IN (1020, 1021);

-- ORA-04091: table ... ENROLLMENTS is mutating, trigger/function may not see it

ROLLBACK;

DROP TRIGGER trg\_q1\_test;

&nbsp;     



Meaning. ORA-04091 means a row-level trigger tried to read the table that its own statement is changing.

During INSERT ... SELECT the table is half-updated, so the count would depend on the order in which rows are inserted. 

Oracle forbids the read. A one-row INSERT ... VALUES is a special case that is allowed, so a single-row test would wrongly look fine.

Why the statement-level trigger works. trg\_enrollments\_capacity fires once, AFTER the whole statement has finished.

The table is then stable and can be queried. One GROUP BY ... HAVING query checks all courses, and raising the error undoes the entire statement.





**Q2) ALTER TRIGGER is DDL**



&nbsp;            **Answer**



Oracle issues an implicit COMMIT before and after every DDL statement, so all uncommitted changes of the session are made 

permanent and cannot be rolled back. The Go-Live test depends on one transaction and a final ROLLBACK that restores the data (G18).

An ALTER TRIGGER inside it would commit the test data and make the ROLLBACK prove nothing. 

That is why trigger management is in a separate script (07), where the disable/update/rollback/enable steps are ordered so that nothing is left uncommitted when the DDL runs.





**Question 3: redundant checks in registrar\_pkg**



&nbsp;                 **Answer**



The checks for R3 (student must be Active), R4 (capacity) and R11 (GPA for 500-level courses) 

in registrar\_pkg are now redundant for correctness: the triggers enforce them for every statement, including those that bypass the package.

I would keep them, for three reasons: they fail early with a clear message before any row work is done

they still protect the data while a DBA has a trigger disabled (script 07 does exactly that);

and removing them means rewriting a tested Assignment 5 module for no functional gain. The package should not duplicate the rules, though: it should reuse the trg\_support\_pkg error codes so the same error is raised in both layers, and the triggers remain the single source of truth.

