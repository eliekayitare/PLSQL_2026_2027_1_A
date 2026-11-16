**0.1 REGISTRAR_LOG and REGISTRAR_LOG_SEQ**

Assignment 4 already created them, so they are kept. On a fresh database they are missing and are created here. EXECUTE IMMEDIATE is needed because DDL cannot be written directly inside PL/SQL, and because a static reference to a table that does not exist yet would stop the block from compiling.

**0.2**

Tuition baseline, students 1001-1010 (R10: 150,000 per credit, Active enrollments only). LEFT JOIN keeps students
with no enrollments; the 'Active' filter sits in the ON clause so it does not turn the outer join into an inner join.
NVL turns their NULL credits into 0.

Grade distribution for every Computer Science course (R6). The letter is calculated from the score with CASE, not
read from the stored grade column. COUNT(e.score) skips NULLs, so enrollments minus graded = ungraded. 


**Script2**
A body is only needed for code (procedure and function bodies) or private elements. This package only declares values, so there’s nothing to put in a body. Changing c_tuition_per_credit means changing the specification. Every object that references reg_constants_pkg becomes INVALID: reg_util_pkg, registrar_pkg and report_pkg. Oracle recompiles them automatically on their next call, or you can recompile them yourself. No line of code in those packages has to be edited, which is the whole point of the constants package.


