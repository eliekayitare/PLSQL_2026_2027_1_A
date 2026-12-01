# AUCA Registrar Module 2.0 – Packages

**Student:** Gusenga Arnold | **ID:** 29820
**Course:** INSY 8311 – Database Development with PL/SQL
**Assignment:** 5 – Registrar Module 2.0

## About this project

The Registrar Module is a set of four PL/SQL packages that handle the everyday work of a registrar's office: enrolling students, checking the enrollment rules, recording scores and letter grades, updating GPAs, calculating tuition, and printing transcripts and course reports.

| Package | What it does |
|---|---|
| `REG_CONSTANTS_PKG` | Holds fixed values (tuition per credit, status names, score limits) |
| `REG_UTIL_PKG` | Small helper functions (student name, seats left, rounding, letter grade) |
| `REGISTRAR_PKG` | Enrollment, scores, GPA, logging and session counters |
| `REPORT_PKG` | Tuition, transcripts and course reports |

---

## Question 1: Why does the constants package have no body, and what must be recompiled if the tuition rate changes?

**Why no body:** A package body exists to hold code, meaning the working parts of procedures and functions. `REG_CONSTANTS_PKG` only declares values such as `c_tuition_per_credit`, so there is nothing to write inside a body. Oracle only asks for a body when the specification declares something that needs one.

**If the tuition rate changes next year:** I would change the value in the specification and recompile it. Oracle then marks every program that uses the constants package as INVALID. In this project that means:

- `REPORT_PKG` body (it uses `c_tuition_per_credit`)
- `REGISTRAR_PKG` body (it uses the status, score and GPA constants)
- `REG_UTIL_PKG`, if its body uses any constants

I would recompile them with `ALTER PACKAGE ... COMPILE BODY` and check that `user_objects` shows them as VALID. Oracle would also recompile them automatically on the next call, but doing it myself avoids a surprise at run time. The benefit of this design is that a rate change means editing one line in one place.

---

## Question 2: When does the initialization section run?

The initialization section is the block at the bottom of the package body, between `BEGIN` and `END`. It runs **once per session**, the first time anything in the package is used. In `REGISTRAR_PKG` it records the session start time, finds the current semester, and prints `registrar_pkg loaded for <semester>`.

**What to expect (and what I should see when I test):**

- **First call:** the "registrar_pkg loaded" message appears.
- **Second call in the same session:** no message appears. The package is already loaded, so the section does not run again.
- **New session:** the message appears again, because every session has its own copy of the package and starts fresh.

---

## Question 3: Why did the counters not go back after ROLLBACK?

After the `ROLLBACK`, `print_session_summary` still shows the same counter values as before (for example, 1 enrolled, 5 rejected, 1 score saved, 1 score rejected, 1 GPA updated).

`ROLLBACK` only undoes **database changes**: the new enrollment, the log rows, the saved score, the updated GPA, the suspended student and the reduced course capacity. The counters are **package variables** kept in the session's memory, and they are not part of any transaction. The database can't roll them back because it doesn't know they changed.

The only way to zero them is `registrar_pkg.reset_session`, which sets the variables back to 0 by code. To see this clearly, run `print_session_summary` after the rollback and before calling `reset_session`.

---

## Question 4: Why doesn't changing a body force callers to recompile, but changing a specification can?

Other programs depend on the **specification**, because that is the contract: the names, parameters and return types they are allowed to call. They never depend on the code inside the body.

- **Change the body only:** the contract stays the same, so callers still work and stay VALID. For example, I can fix a bug inside `record_score` without touching `REPORT_PKG`.
- **Change the specification:** the contract changes (a parameter is added, a constant is changed, a procedure is renamed), so Oracle can no longer assume the callers are correct. It marks them INVALID and they must be recompiled.

One catch is that a session already holding package state may get error `ORA-04068` after a body is recompiled. Reconnecting fixes it.