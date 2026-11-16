**0.1 REGISTRAR_LOG and REGISTRAR_LOG_SEQ**

Assignment 4 already created them, so they are kept. On a fresh database they are missing and are created here. EXECUTE IMMEDIATE is needed because DDL cannot be written directly inside PL/SQL, and because a static reference to a table that does not exist yet would stop the block from compiling.

**0.2**

Tuition baseline, students 1001-1010 (R10: 150,000 per credit, Active enrollments only). LEFT JOIN keeps students
with no enrollments; the 'Active' filter sits in the ON clause so it does not turn the outer join into an inner join.
NVL turns their NULL credits into 0.

Grade distribution for every Computer Science course (R6). The letter is calculated from the score with CASE, not
read from the stored grade column. COUNT(e.score) skips NULLs, so enrollments minus graded = ungraded. 
