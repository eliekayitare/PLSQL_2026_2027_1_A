#!/usr/bin/env python3
"""Concatenates all SQL files into ONE_CLICK/HCA_2_FULL_SETUP.sql (no @includes) for copy/paste or F5 in SQL Developer."""
import pathlib, re
R = pathlib.Path(__file__).resolve().parent; out = R / "ONE_CLICK"; out.mkdir(exist_ok=True)
order = ["tables/01_create_tables.sql", "indexes/01_indexes.sql", "tables/02_seed_reference_data.sql",
 "packages/01_pkg_exceptions.sql", "packages/02_pkg_security.sql", "packages/03_pkg_audit.sql", "packages/04_pkg_assist.sql",
 "packages/05_pkg_reports.sql", "packages/06_pkg_data_clean.sql", "packages/07_pkg_session.sql", "packages/08_pkg_synth.sql",
 "procedures/01_procedures.sql", "functions/01_functions.sql",
 "triggers/01_trg_audit.sql", "triggers/02_trg_access_guards.sql", "triggers/03_trg_duplicate_assistance.sql",
 "triggers/04_trg_request_status.sql", "triggers/05_trg_unmet_alert.sql", "triggers/06_trg_referral_closure.sql",
 "views/01_views.sql", "views/02_admin_views.sql", "tables/03_seed_demo_users.sql", "security/02_object_grants.sql"]
hdr = """-- =====================================================================
-- HumanCare Africa - HCA_2_FULL_SETUP.sql  (ONE FILE, no includes)
-- HOW TO RUN in SQL Developer: connect as HCA_OWNER (service FREEPDB1) -> open this file -> press F5 (Run Script).
-- Builds: 27 tables, indexes, reference data, 8 packages, procedures, functions, 16 triggers, views, demo users, grants.
-- To re-run: first run HCA_1_RESET_run_as_HCA_OWNER.sql. At the end it prints compile errors (must be none).
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR CONTINUE
"""
body = [hdr]
for i, f in enumerate(order, 1):
    t = (R / f).read_text().strip()
    t = re.sub(r"(?im)^\s*(SET SERVEROUTPUT ON|SET DEFINE OFF)\s*$", "", t)
    body.append(f"\nPROMPT ===== [{i}/{len(order)}] {f} =====\n{t}\n")
body.append("""
PROMPT ===== COMPILE CHECK (the two queries below must return NO ROWS) =====
SELECT name, type, line, text FROM user_errors ORDER BY name, type, sequence;
SELECT object_name, object_type, status FROM user_objects WHERE status <> 'VALID';
PROMPT ===== COUNTS (expected: 27 tables, 16 triggers) =====
SELECT (SELECT COUNT(*) FROM user_tables) AS tables_, (SELECT COUNT(*) FROM user_triggers) AS triggers_,
       (SELECT COUNT(*) FROM user_views) AS views_, (SELECT COUNT(*) FROM user_objects WHERE object_type='PACKAGE BODY') AS packages_ FROM dual;
PROMPT Setup finished.
""")
(out / "HCA_2_FULL_SETUP.sql").write_text("\n".join(body))
print("built", (out / "HCA_2_FULL_SETUP.sql").stat().st_size, "bytes")
