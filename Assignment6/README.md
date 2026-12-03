Phase 0: Setup and SQL Baseline
Created the database tables, inserted initial data, and established the SQL baseline for testing.

Phase 1: TRG_SUPPORT_PKG – Error Codes and Maintenance Mode
Created a support package containing reusable error codes, validation messages, and maintenance mode control.

Phase 2: Row-Level Validation Triggers (BEFORE)
Implemented BEFORE triggers to validate student information, enrollment rules, scores, and course requirements before changes are saved.

Phase 3: Audit, Cascade and Statement-Level Triggers
Implemented triggers to record enrollment changes, update related records automatically, and enforce database rules.

Phase 4: Audit Report in REPORT_PKG
Created the REPORT_PKG package to generate audit reports showing enrollment changes and their details.

Phase 5: Go-Live Test and Trigger Management
Tested the triggers using different SQL operations, verified their results, and checked transaction rollback and trigger management.