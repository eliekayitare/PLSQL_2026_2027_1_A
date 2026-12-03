**0.1 REGISTRAR_LOG and REGISTRAR_LOG_SEQ**

Assignment 4 already created these two, so I keep them. On a fresh database they don't exist yet, so the script creates them. I use EXECUTE IMMEDIATE because DDL can't be written straight inside PL/SQL, and because pointing at a table that doesn't exist yet would stop the block from compiling at all.

**0.2**

Tuition baseline for students 1001-1010 (R10: 150,000 per credit, Active enrollments only). I used LEFT JOIN so students with no enrollments still show up, and the 'Active' filter is in the ON clause so the outer join doesn't quietly turn into an inner join. NVL changes their NULL credits into 0.

Grade distribution for every Computer Science course (R6). The letter comes from the score using CASE, not from the stored grade column. COUNT(e.score) ignores NULLs, so enrollments minus graded gives the ungraded ones.


**Script 2**

A body is only needed when a package has code (procedure and function bodies) or private elements. This package only declares values, so there is nothing to put in a body. If I change c_tuition_per_credit, I change the specification. Every object that references reg_constants_pkg then becomes INVALID: reg_util_pkg, registrar_pkg and report_pkg. Oracle recompiles them automatically the next time they are called, or I can recompile them myself. No line of code in those packages has to be edited, and that is the whole point of the constants package.


**Script 3: how Oracle picks an overloaded version**

At compile time Oracle looks at the call and compares it with every version that has the same name. It picks the one whose parameters match in number, order and datatype family.

* student_name(1001)            -> 1 parameter        -> version 1
* student_name('Ann', 'Lee')    -> 2 parameters       -> version 2
* seats_left(103)               -> NUMBER family      -> version 1
* seats_left('CS202')           -> character family   -> version 2

Two versions that both take one NUMBER (even NUMBER vs INTEGER, which are the same family) can't be told apart by a normal call. Oracle sees two equally good matches and raises PLS-00307 "too many declarations of ... match this call".
