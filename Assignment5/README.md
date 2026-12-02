# Assignment 5 - Registrar Module 2.0 (Packages)
**Course:** INSY 8311 - Database Development with PL/SQL  
**Student:** Melissa | **ID:** 28478  
**Deadline:** Sunday 3rd December 2026

---

## 1. How the Four Packages Depend on Each Other

```
reg_constants_pkg  <--  reg_util_pkg  <--  registrar_pkg
                   <--  report_pkg
```

- **reg_constants_pkg** sits at the bottom. It has no dependencies. Every other package reads from it.
- **reg_util_pkg** depends on reg_constants_pkg for grade bounds, score range, GPA constants and status values. It has no dependency on registrar_pkg or report_pkg.
- **registrar_pkg** depends on both reg_constants_pkg (for log action names, status, rate) and reg_util_pkg (for can_enroll, student_name, round_score, letter_grade, student_average).
- **report_pkg** depends on reg_constants_pkg (for tuition rate, status) and reg_util_pkg (for seats_left, letter_grade, format_rwf, student_name).

This layered design means changing a constant in reg_constants_pkg is the only edit needed if a business rule value changes. No logic code in any other package needs touching.

---

## 2. Public vs Private Elements and Why

### reg_constants_pkg
All elements are public (the spec has no body). Constants must be public so all three other packages can reference them.

### reg_util_pkg
All 8 functions are public because both registrar_pkg and report_pkg need them, and because the assignment requires them to be callable from SQL SELECT statements.

### registrar_pkg
**Public:** enroll_student (x2), record_score, recalculate_gpa, print_session_summary, reset_session. These are the operations that staff call directly.

**Private (body only):**
- `log_action` - kept private so external code cannot write to REGISTRAR_LOG directly. Only this package decides what gets logged and when.
- Session state variables (v_enrolled, v_rejected, etc.) - kept private so callers cannot manipulate the counters directly. They can only read them through print_session_summary.
- `v_semester` and `v_session_start` - private because they are internal state, not part of the public interface.

### report_pkg
All 4 routines are public. No private elements were needed because all shared logic (letter_grade, seats_left, format_rwf) is already in reg_util_pkg.

---

## 3. README Answers

### Answer 1 (Phase 1) - Why reg_constants_pkg has no body
A package body is only required when the specification declares subprograms (procedures or functions) or variables that need executable code behind them. reg_constants_pkg contains only constants, which are fully defined by their value in the specification. There is nothing left for a body to implement.

If the tuition rate changed, only `c_tuition_per_credit` in this package needs editing and recompiling. Because reg_util_pkg, registrar_pkg and report_pkg all reference reg_constants_pkg, Oracle marks their bodies as INVALID and recompiles them automatically the next time they are called. No logic code inside those packages changes at all.

### Answer 2 (Phase 3) - When the initialization section runs
The initialization section runs exactly once per session, the first time any element of registrar_pkg is referenced. It does not run again on subsequent calls in the same session. Oracle keeps the package state alive in memory for the whole session.

When I tested this: calling registrar_pkg.print_session_summary a second time in the same session showed the same start timestamp and the accumulated counters. The initialization section did not re-run. When I started a new SQL Developer session and called the package for the first time, it printed "registrar_pkg loaded for [semester]" again, showing the initialization ran fresh with a new start time.

### Answer 3 (Phase 5) - Session counters after ROLLBACK
After ROLLBACK the counters did not go back to their earlier values. ROLLBACK undoes DML changes in the database (the INSERT into enrollments, the UPDATE on students.gpa) but it has no effect on package-level variables in memory. The counters live in the PL/SQL session state, not in the database. Only reset_session sets them back to zero.

This is correct behaviour. The session summary still accurately reflects what was attempted during the session, even if the database changes were rolled back.

### Answer 4 (Phase 5) - Body vs specification recompilation
Changing a package body does not force dependent objects to recompile because Oracle tracks dependencies at the specification level only. When only the body changes, the public interface stays identical, so Oracle knows callers are still compatible and leaves them VALID.

Changing the specification can alter the public interface - parameter names, types, order or return types. This would break callers, so Oracle marks all dependent objects INVALID and recompiles them on next use.

This is why fixing a bug inside a package body is safe to deploy without touching any calling code or recompiling anything manually.

---

## 4. Challenges Faced

**Overloading with same parameter type:** The assignment asks for two versions of enroll_student - one taking a NUMBER (course_id) and one taking a VARCHAR2 (course_code). This works because Oracle distinguishes them by parameter data type. I noted in the reg_util_pkg comments that two versions of seats_left both taking NUMBER would not work because the call would be ambiguous.

**Initialization section and DBMS_OUTPUT:** The initialization section fires before SET SERVEROUTPUT ON takes effect in some SQL Developer configurations. I confirmed the message "registrar_pkg loaded for..." appeared by running the script with SERVEROUTPUT already enabled.

**Session counters and ROLLBACK:** I initially assumed ROLLBACK would reset the counters. Testing proved it does not. The counters accumulated correctly through the rolled-back test run, which is the intended behaviour.

**Keeping log_action private:** The challenge was deciding which routines belong in the spec. log_action is an implementation detail. No external caller should ever call it directly. Making it private enforces this cleanly.

---

## 5. Lessons Learned

- A constants-only package with no body is a clean way to centralise fixed values. One change, one recompile, everything else stays correct automatically.
- Package overloading resolves by parameter data type, not by parameter name. Two procedures with the same parameter types but different names are still ambiguous if Oracle cannot tell them apart.
- Session state in package variables survives ROLLBACK because it lives in memory, not in the database. This is useful for session summaries but means counters must be reset manually.
- Keeping private elements truly private (not in the spec) makes the package contract clear to any programmer reading it. The spec is the contract, the body is the implementation.
