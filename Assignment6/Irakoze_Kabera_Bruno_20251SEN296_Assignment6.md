# Assignment 6 — Registrar Database Validation and Audit Report

**Name:** Irakoze Kabera Bruno  
**ID:** 20251SEN296  


## 1. Audit setup and baseline checks

The setup output confirms:

- `ENROLLMENT_AUDIT` table created.
- `ENROLLMENT_AUDIT_SEQ` sequence created.
- Setup PL/SQL block completed successfully.

Baseline checks reported:

| Check | Actual result |
|---|---|
| Stored grade mismatches | 13 rows |
| Course capacity violations | No rows |
| Student formatting violations | No rows |

## 2. Package validation

The output confirms that `TRG_SUPPORT_PKG` and its package body compiled, and the `REPORT_PKG` package body compiled.

Tests produced:

| Test | Actual output |
|---|---|
| Invalid student data | `-20101 ORA-20101: Invalid student data: test` |
| Invalid score | `-20104 ORA-20104: Score must be between 0 and 100: test` |
| Grade for 87.3 | `B` |
| Rounded score for 87.3 | `87.5` |

The test PL/SQL block completed successfully.

## 3. Trigger compilation and status

Compilation messages confirmed these triggers compiled:

- `TRG_STUDENTS_VALIDATE`
- `TRG_ENROLLMENTS_BEFORE_INSERT`
- `TRG_ENROLLMENTS_SCORE`
- `TRG_COURSES_PROTECT`

The final trigger status query showed eight triggers enabled:

| Trigger | Table | Timing/event | Status |
|---|---|---|---|
| `TRG_COURSES_PROTECT` | COURSES | Before each row; update/delete | Enabled |
| `TRG_ENROLLMENTS_AUDIT` | ENROLLMENTS | After each row; insert/update/delete | Enabled |
| `TRG_ENROLLMENTS_BEFORE_INSERT` | ENROLLMENTS | Before each row; insert | Enabled |
| `TRG_ENROLLMENTS_CAPACITY` | ENROLLMENTS | After statement; insert/update | Enabled |
| `TRG_ENROLLMENTS_MAINTENANCE` | ENROLLMENTS | Before statement; insert/update/delete | Enabled |
| `TRG_ENROLLMENTS_SCORE` | ENROLLMENTS | Before each row; insert/update | Enabled |
| `TRG_STUDENTS_STATUS_CASCADE` | STUDENTS | After each row; update | Enabled |
| `TRG_STUDENTS_VALIDATE` | STUDENTS | Before each row; insert/update | Enabled |

## 4. Integration test results

The supplied test output showed:

| Test | Actual result |
|---|---|
| G1 | 71 rows updated; grade mismatches = 0 |
| G2 | Normalized student inserted; output asks to inspect the inserted row |
| G3 | PASS |
| G4 | PASS |
| G5 | Enrollment ID 104; date `2026-12-01`; status `Active` |
| G6 | PASS |
| G7 | Student 1049 updated; cascade output requested for inspection |
| G8 | PASS |
| G9 | Capacity update to 3 allowed |
| G10 | PASS |
| G11 | PASS |
| G12 | G5 enrollment score changed; expected score 87.5 / grade B |
| G13 | PASS |
| G14 | PASS |
| G15 | PASS |
| G16 | PASS |
| G17 | Audit totals I=1, U=73, D=0 |
| G18 | Caller rollback completed |

The output explicitly marks G3, G4, G6, G8, G10–G11, and G13–G16 as PASS. The other tests are recorded using the output messages/results shown, not by assuming an unprinted PASS.

### Grade correction

The output states: `G1 rows updated=71; grade mismatches=0`. The baseline query showed 13 mismatches; the later correction check reported zero remaining.

## 5. Audit report

The audit output showed these totals:

| Action | Count |
|---|---:|
| Insert (I) | 1 |
| Update (U) | 73 |
| Delete (D) | 0 |

Enrollment 104 was shown as an insert, followed by a score update to 87.5 and grade B. The report printed totals `I=1 U=73 D=0`.

## 6. Rollback verification

After the caller rollback, the output showed:

| Verification | Actual value |
|---|---:|
| Enrollments | 75 |
| Students | 50 |
| Course `MAX_STUDENTS` | 35 |
| Audit rows | 0 |

The rollback completed successfully. The verification values show the test changes were rolled back and the database returned to the shown baseline counts and capacity.

## 7. Final object validation

The final object-status query showed:

| Object | Type | Status |
|---|---|---|
| `REPORT_PKG` | Package | VALID |
| `REPORT_PKG` | Package body | VALID |
| `TRG_SUPPORT_PKG` | Package | VALID |
| `TRG_SUPPORT_PKG` | Package body | VALID |

The final trigger status query showed all eight triggers enabled.

