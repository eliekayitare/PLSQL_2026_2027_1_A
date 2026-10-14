 Assignment 3: Cursors and Advanced Data Processing

Course: INSY 8311 -- Database Development with PL/SQL
--NAMES: Gashemeza James (20252SEN062) $     Dushimimana Gisele   (26710)
-- Adventist University of Central Africa (AUCA)

- 
--Section A --- Recap of Previous Chapters

-   A1: Lists students with graded enrollments, calculates average
    and highest scores, ranks students by average, and orders the
    results by rank.this returns 39 row selected;

-   A2: Processes course IDs 101--115, calculates enrollment fill
    rates, assigns demand labels, and counts courses in each demand
    category.here also can use cursor_for_loop; 

 Section B --- Implicit Cursors

-   B1: Updates the status of graded enrollments in Mathematics
    courses and uses `SQL%FOUND` and `SQL%ROWCOUNT` to report the
    result. The block rolls back the change.

-   B2: Attempts to delete an enrollment matching a student ID and
    course ID, reports whether a row was deleted, and rolls back the
    change.and %isopen return false becouse is used before opening the cursor so thats why return false when cursor are opened here returns true;

-- Section C --- Explicit Cursors and Cursor Attributes

-   C1: Fetches students in the 1 September 2024 cohort, orders them
    by GPA, and prints a numbered list.

-   C2: Checks cursor open/closed states and displays the five
    highest-paid employees using cursor attributes. here becouse %rowcount comes after the working of loop this couse %rowcount to become as cursor rowcount;

--Section D --- Cursor FOR Loops and Parameterized Cursors

-   D1: Prints rosters and score summaries for courses 101, 103, and
    110.
-   D2: Lists employees earning more than their department's average
    salary and counts the employees listed.

Section E --- Cursor Variables

-   E1: Uses a `SYS_REFCURSOR` to select a student report based on
    the report type: honours, probation, or new intake.

 Section F --- `FOR UPDATE` and `WHERE CURRENT OF`

-   F1: Applies the approved score curve to graded enrollments in
    course 101, recalculates letter grades, reports the changes, and
    rolls back the updates.

 Section G --- Combined Challenge

-   G1: Produces a Computer Science course performance report,
    including enrollment and score statistics, performance labels,
    below-average students, and a final summary.

 


