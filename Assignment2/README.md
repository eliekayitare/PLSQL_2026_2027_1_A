# Assignment 2 - PL/SQL Documentation
## Ishimwe Divin | ID: 29524

This document outlines my technical approach, key takeaways, and the obstacles encountered during the execution of each task in Assignment 2.

---

### Section A: Database Queries & Summaries

1. **Task A1a**
   * **Implementation:** I wrote a standard SQL select query utilizing aggregate functions alongside `NVL()` to replace any `NULL` values with zeros. Instead of performing a direct join with the `courses` table—which would have created a Cartesian product issue where employee rows artificially duplicated course counts—I embedded a scalar subquery inside the `SELECT` clause to accurately count department courses.
   * **Key Takeaway:** Mastered `NVL()` for cleanly handling missing/null data without breaking math calculations.
   * **Challenge:** Resolving inaccurate row counts caused by initial multi-table joins.

2. **Task A1b**
   * **Implementation:** Executed a standard aggregation using `GROUP BY` and filtered department salary budgets using a `HAVING` clause to pull only those exceeding their limit.
   * **Key Takeaway:** Solidified standard grouping and post-aggregation filtering practices.
   * **Challenge:** Straightforward task with no major roadblocks.

---

### Section B: PL/SQL Fundamentals (%TYPE and %ROWTYPE)

1. **Task B1**
   * **Implementation:** Designed a basic conditional block where an `IF-ELSE` construct assigns a `BOOLEAN` flag based on credit count. Since Oracle PL/SQL cannot directly print boolean types, I used an inline `CASE` expression inside `DBMS_OUTPUT.PUT_LINE` to render string output.
   * **Key Takeaway:** Learned how to format boolean variables into readable strings using inline `CASE` expressions.

2. **Task B2**
   * **Implementation:** Used `SELECT INTO` to pull details for Machine Learning (ID 110). Declared all target variables using `%TYPE` anchors to match table column types dynamically. Added a conditional check to flag courses with low seat capacity (25 or fewer).
   * **Key Takeaway:** Gained hands-on experience anchoring variable types dynamically with `%TYPE`.
   * **Challenge:** Initially forgot to match the precise variable structure required by the assignment guidelines.

3. **Task B3**
   * **Implementation:** Leveraged `%ROWTYPE` to fetch a complete employee record into a single structure. Calculated duration of employment using `TRUNC(MONTHS_BETWEEN(SYSDATE, hire_date))/12` and extracted the hiring year with `EXTRACT(YEAR FROM ...)`.
   * **Key Takeaway:** Understood how composite `%ROWTYPE` variables function like objects/dictionaries and practiced date arithmetic functions.
   * **Challenge:** Figuring out the exact formula to compute exact years worked without messy rounding errors.

---

### Section C: Control Structures & Conditional Logic

1. **Task C1**
   * **Implementation:** Evaluated commission ratios and base compensation using multi-branch `IF-ELSIF-ELSE` blocks. Enclosed numeric arithmetic in explicit parentheses to avoid implicit string conversion errors.
   * **Key Takeaway:** Learned proper variable expression grouping during string concatenation.

2. **Task C2**
   * **Implementation:** Checked course capacity for course 103 by combining a `LEFT JOIN` and dynamic threshold calculations to output availability warnings.
   * **Key Takeaway:** Recognized when to filter rows using `WHERE` vs. post-group filtering with `HAVING`.
   * **Challenge:** Fixed an initial issue where a `HAVING` clause was incorrectly applied to a specific `course_id` instead of a `WHERE` clause.

3. **Task C3**
   * **Implementation:** Combined date math and conditional checks on student age groups and enrollment cohorts.
   * **Key Takeaway:** Reaffirmed nested logic structure and date handling learned from previous sections.

---

### Section D: Advanced Branching (CASE Statements)

1. **Task D1**
   * **Implementation:** Evaluated student scores through a searched `CASE` block to compute letter grades, then verified them against database values.
   * **Key Takeaway:** Learned to build inline grading logic using searched `CASE` constructs.

2. **Task D2**
   * **Implementation:** Used `%ROWTYPE` to capture department information, then applied two distinct `CASE` evaluations—one for building locations and another directly inside the output statement for budget categories.
   * **Key Takeaway:** Discovered that embedding `CASE` statements inside print functions significantly reduces boilerplate code.
   * **Challenge:** Structuring inline `CASE` syntax without syntax errors.

3. **Task D3**
   * **Implementation:** Used pattern matching (`LIKE`) inside a `CASE` expression to map staff titles to numeric ranks and text roles, followed by an eligibility evaluation for promotions.
   * **Key Takeaway:** Learned to combine string matching (`LIKE`) inside `CASE` evaluation rules.

---

### Section E: Iterative Processing (Loops & Cursors)

1. **Task E1**
   * **Implementation:** Created a simple `LOOP` with an `EXIT WHEN` terminator to increment course credits and aggregate total tuition fees until reaching a 15-credit threshold.
   * **Key Takeaway:** Gained a better understanding of loop termination controls and iterator incrementation.
   * **Challenge:** Debugging unexpected execution loops caused by targeting a non-existent starting `course_id`.

2. **Task E2**
   * **Implementation:** Built an explicit `CURSOR` (`c_report`) to step through Computer Science department records. Used `OPEN`, `FETCH`, `WHILE c_report%FOUND`, and `CLOSE` commands to manually manage row processing and keep running statistics.
   * **Key Takeaway:** Understood the full lifecycle and memory mechanics of explicit PL/SQL cursors.
   * **Challenge:** Managing manual cursor fetches both before and inside the loop structure to prevent double-processing or missing records.

3. **Task E3**
   * **Implementation:** Utilized a bounded numerical `FOR` loop (1001 to 1010) to iterate through student IDs, run summary queries, and print formatted workload and honor reports.
   * **Key Takeaway:** Learned how `FOR` loops simplify index incrementation compared to basic loops.
   * **Challenge:** Managing multiple inline `CASE` conditions without variable naming mistakes.

---

### Section F: Comprehensive Integration

1. **Task F1**
   * **Implementation:** Built a complete profile script that brings together cursor loops, `%ROWTYPE` variables, date math, salary tiering with `CASE`, and `TO_CHAR` number formatting (`'999,999'`) to generate a full departmental review.
   * **Key Takeaway:** Applied numeric formatting masks (`TO_CHAR`) and combined procedural logic into a single cohesive report script.

---

### Section G: SQL vs. PL/SQL Analysis

1. **Task G1**
   * **Implementation:** Constructed a set-based SQL query using `COUNT()`, `AVG()`, `CASE`, and `KEEP (DENSE_RANK FIRST ORDER BY ...)` to match the exact output of the procedural PL/SQL cursor from Task E2.
   * **Analytical Reflection:** While PL/SQL gives procedural control, pure SQL is far superior for data aggregation. PL/SQL requires manual loop handling, fetch management, and state tracking, whereas SQL performs set-based operations directly in memory with optimized query execution plans. SQL requires far fewer lines of code, is easier to maintain, and performs better at scale.
   * **Conclusion:** SQL is the preferred choice for analytical summarization, while PL/SQL is best reserved for complex business logic and procedural tasks.

---

**Submitted by:** Ishimwe Divin (ID: 29524)  
**Date:** October 02, 2026
