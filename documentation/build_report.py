#!/usr/bin/env python3
"""Builds documentation/reports/HumanCare_Africa_Technical_Report.pdf. Re-run after the pipeline: it includes real results when present."""
import pathlib, re, json, datetime as dt
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import cm
from reportlab.lib import colors
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, Image, PageBreak, Preformatted
ROOT = pathlib.Path(__file__).resolve().parents[1]; DOC = ROOT / "documentation"
ss = getSampleStyleSheet(); B = ParagraphStyle("b", parent=ss["BodyText"], fontSize=9.5, leading=13); H1 = ss["Heading1"]; H2 = ss["Heading2"]
C = ParagraphStyle("c", parent=ss["Code"], fontSize=7.5, leading=9)
esc = lambda t: t.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
def P(t): return Paragraph(t, B)
def tbl(rows, widths=None, head=True, fs=8):
    t = Table([[Paragraph(esc(str(c)), ParagraphStyle("t", fontSize=fs, leading=fs + 2)) for c in r] for r in rows], colWidths=widths, repeatRows=1 if head else 0)
    st = [("GRID", (0, 0), (-1, -1), 0.3, colors.grey), ("VALIGN", (0, 0), (-1, -1), "TOP")]
    if head: st.append(("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#dbe9f4")))
    t.setStyle(TableStyle(st)); return t
def read(p):
    f = ROOT / p; return f.read_text() if f.exists() else None
story = []; n = [0]
def sec(title):
    n[0] += 1; story.append(Paragraph(f"{n[0]}. {title}", H1))
def pend(what): return P(f"<b>Pending real execution:</b> {what}")

story += [Paragraph("HumanCare Africa", ParagraphStyle("T", parent=ss["Title"], fontSize=26)), Paragraph("Integrated Humanitarian Health and Social Assistance Platform", ss["Heading2"]),
  P("Technical report - INSY 8311 Database Development with PL/SQL<br/>Adventist University of Central Africa (AUCA), Department of Software Engineering<br/>"
    f"Student: Mahamat Adam Hassan (ID 27667) | Branch: 27667_Mahamat_Hassan_finalproject | Generated {dt.date.today()}"), Spacer(1, 10),
  P("<b>Honesty note.</b> This report distinguishes between what was verified by execution and what is pending. The build environment had no Oracle database and no internet. "
    "SQL/PL/SQL has not been compiled; real UNHCR data has not been downloaded; no real statistics, findings, forecasts or Oracle test outcomes are claimed. "
    "Sections marked 'Pending real execution' are filled automatically when you re-run this script after executing the pipeline."), PageBreak()]

sec("Introduction")
story.append(P("HumanCare Africa is a governed Oracle database that joins health and social assistance for displaced and vulnerable people so that organisations and coordinators can track needs, referrals and assistance, avoid duplicated help, and plan with evidence. The prototype starts with the Great Lakes region (BDI, COD, KEN, RWA, SSD, TZA, UGA); new countries are reference rows, not schema changes."))
sec("Background")
story.append(P("Families affected by displacement need several services at once (vaccination, food, water, shelter, education), yet health and social records are held in separate places. Fragmented records cause duplicated distributions, missed referrals and poor visibility of unmet needs."))
sec("Problem Statement")
story.append(P("Humanitarian actors lack one trustworthy record that connects health and social assistance, protects sensitive information, prevents duplicate assistance and highlights where unmet needs concentrate or may grow."))
sec("Project Objectives")
story.append(tbl([["#", "Objective", "Where addressed"]] + [[str(i + 1), a, b] for i, (a, b) in enumerate([
  ("Centralise humanitarian and health information", "27-table schema"), ("Improve coordination", "regional views, alerts (Trigger 4)"), ("Manage beneficiaries and requests", "pkg_assist"),
  ("Monitor medical and social needs", "health_needs, assistance_requests, views"), ("Reduce duplicate assistance", "Rule 5, Trigger 2, unique index"), ("Track completed vs pending", "Trigger 3, v_an_requests_summary"),
  ("Identify unmet-need regions", "v_an_unmet_by_region, alerts"), ("Reliable statistics and charts", "analytics/scripts"), ("Evidence-based decisions", "findings, forecasting"), ("Transparency and accountability", "audit triggers, rejected_records")])], [1 * cm, 8 * cm, 8 * cm]))
sec("Scope and Limitations")
story.append(P("Academic prototype for coordination and planning; it does not replace official refugee registration, hospital records or case-management systems. Public data are aggregates; operational records are synthetic. Forecasts are estimates. Password hashing uses salted SHA-256 (production should use a slow KDF or external identity provider). See STATUS_AND_NEXT_STEPS.md."))
sec("Functional Requirements")
story.append(P("Modules: Beneficiary management; Healthcare management (needs, facilities, referrals, closure); Social assistance (requests, distributions, follow-up); Organisation management (programmes, locations, activities); Monitoring and reporting (regional statistics, unmet needs, trends, forecasting); six roles with distinct dashboards; Ask Your System."))
sec("Non-Functional Requirements")
story.append(P("Security (least privilege accounts, database-enforced rules, audit); integrity (constraints, referential integrity, triggers); auditability; privacy (pseudonymous beneficiaries, de-identified analytics); performance (indexes, bulk processing with LIMIT 5000); portability (Oracle 19c+); maintainability (rule-to-code map); usability (role dashboards)."))
sec("System Architecture")
import textwrap
story.append(Preformatted("\n".join(w for l in (DOC / "ARCHITECTURE_AND_SECURITY.md").read_text().split("```")[1].splitlines() for w in (textwrap.wrap(l, 105, subsequent_indent="      ") or [""])), C))
sec("Database Design")
dd = read("documentation/data_dictionary.md"); nt = len(re.findall(r"^## ", dd, re.M)) if dd else 0
story.append(P(f"{nt} tables in four groups (security/reference, operations, audit/alerts, UNHCR data pipeline) with primary keys, foreign keys, unique, NOT NULL and CHECK constraints, identity keys, function-based unique index for Rule 5, and 22 supporting indexes. Households link to beneficiaries; beneficiaries to needs, referrals, requests and distributions; programmes belong to organisations; locations belong to regions and countries. Normalised to 3NF: reference data (categories, units, roles) are separate; audit and pipeline tables are intentionally denormalised text for traceability."))
sec("Entity Relationship Diagram")
story.append(Image(str(DOC / "diagrams/erd.png"), width=17 * cm, height=17 * cm * 2.0 / 1.4, kind="proportional")); story.append(PageBreak())
sec("Data Dictionary")
story.append(P("Full dictionary: documentation/data_dictionary.md (generated from the DDL). Condensed below."))
if dd:
    for blk in dd.split("\n## ")[1:]:
        name = blk.split("\n")[0]; cols = [l.split("|")[1].strip().strip("*") for l in blk.split("\n") if l.startswith("| ") and not l.startswith("| Column") and not l.startswith("|---")]
        story.append(P(f"<b>{name}</b>: {', '.join(cols)}"))
sec("Database Implementation")
story.append(P("Order of creation (database/master_setup.sql): tables -> indexes -> reference data -> packages -> procedures/functions -> triggers -> views -> demo users -> grants -> compile check. Run as schema owner HCA_OWNER; application accounts HCA_APP and HCA_ASK_RO receive only EXECUTE/SELECT grants."))
sec("Business Rules")
story.append(tbl([["#", "Rule", "Enforced in"]] + [[r[0], r[1], r[2]] for r in [
 ("1", "Authenticated, active users only", "pkg_security.authenticate / require_auth"), ("2", "Role and organisation/country validation", "require_permission, require_scope, guard triggers"),
 ("3", "Registered organisation, valid location, approved programme", "pkg_assist.validate_context"), ("4", "Positive quantity, defined unit", "record_distribution + CHECK"),
 ("5", "Duplicate assistance blocked unless documented exception", "trg_dist_duplicate + unique index"), ("6", "Sensitive data protected, de-identified analysis", "gated views, grants"),
 ("7", "Referral closure needs outcome and date", "close_referral, trg_ref_closure, CHECK"), ("8", "Invalid imports kept with reasons", "pkg_data_clean -> rejected_records")]], [1 * cm, 7 * cm, 9 * cm]))
story.append(P("Details and live-change guidance: documentation/BUSINESS_RULES_MAP.md."))
sec("User Roles and Permissions")
story.append(tbl([["Role", "Permissions"], ["System Administrator", "USER_MANAGE, REF_DATA_MANAGE (approve programmes), AUDIT_READ"], ["Organisation Officer", "PROGRAMME_WRITE, ACTIVITY_WRITE, ANALYTICS_READ (aggregates)"],
  ["Medical Officer", "HEALTH_READ, HEALTH_WRITE, ACTIVITY_WRITE, ANALYTICS_READ (no social write)"], ["Social Worker", "SOCIAL_READ, SOCIAL_WRITE, DUPLICATE_EXCEPTION, ACTIVITY_WRITE (no medical read)"],
  ["Regional Coordinator", "REGION_REPORT, SOCIAL_READ, ANALYTICS_READ"], ["Data Analyst", "ANALYTICS_READ (de-identified views only)"]], [5 * cm, 12 * cm]))
sec("PL/SQL Procedures and Functions")
story.append(P("pkg_assist (add_location, add_programme, approve_programme, record_request, record_distribution, record_health_need, open_referral, close_referral, record_activity, validate_context, refresh_unmet_alerts); standalone sp_print_audit_trail, sp_unmet_needs_report, sp_mark_alerts_read; functions fn_age_group, fn_is_valid_unit, fn_pending_in_region, pkg_reports.completion_rate, pkg_security.in_scope_location/perm_flag."))
sec("Packages and Cursors")
story.append(P("Packages: pkg_exceptions, pkg_security, pkg_audit, pkg_assist, pkg_reports, pkg_data_clean, pkg_session, pkg_synth. Explicit cursor: completion_by_category. Parameterised cursors: regional_summary, sp_print_audit_trail. Cursor FOR loops: regional_summary, print_report, pkg_synth. BULK COLLECT: run_cleaning (LIMIT 5000), top_host_countries, sp_unmet_needs_report. FORALL: MERGE countries, INSERT production with SAVE EXCEPTIONS, INSERT rejects, UPDATE staging. Custom exceptions ORA-20001..20010."))
sec("Database Triggers")
story.append(tbl([["Trigger", "Table / event", "Result"], ["1 Audit (8 triggers)", "key tables, AFTER I/U/D", "audit_log row (user, op, key, time, values)"], ["2 trg_dist_duplicate", "distributions, BEFORE INSERT", "duplicate blocked / exception needs reason"],
  ["3 trg_dist_update_request", "distributions, AFTER INSERT", "request -> ADDRESSED"], ["4 trg_req_unmet_alert", "requests, AFTER INSERT stmt", "alert when unmet > threshold"], ["guards + trg_ref_closure", "health/social tables", "role and closure enforcement"]], [5 * cm, 6 * cm, 6 * cm]))
sec("Data Collection and Cleaning")
story.append(P(esc(read("documentation/DATA_SOURCES.md").split("## Cleaning operations")[1].split("## Dataset 2")[0][:1900])))
meta = sorted((ROOT / "data/raw").glob("unhcr_population_metadata_*.json"))
rep = sorted((ROOT / "data_processing/reports").glob("cleaning_report_batch_*.txt"))
if meta and rep:
    story.append(Preformatted(rep[-1].read_text()[:2500], C))
else:
    story.append(pend("download the UNHCR data and run the Oracle pipeline; the retrieval date, original/accepted/rejected row counts and rejection reasons will appear here."))
sec("Analytical Queries")
story.append(P("Questions Q1-Q6 are answered by approved views: v_an_population_by_country/type, v_an_origin_by_asylum (Q1, Q2); v_an_location_needs, v_an_health_needs_summary (Q3); v_an_activities_summary (Q4); v_an_requests_summary (Q5); forecasting (Q6)."))
sec("Charts and Statistical Findings")
charts = sorted((ROOT / "analytics/charts").glob("*.png")); fnd = read("analytics/forecasting/findings.md")
if charts and fnd:
    for c in charts[:8]: story.append(Image(str(c), width=14 * cm, height=8 * cm, kind="proportional"))
    for ln in fnd.splitlines():
        if ln.startswith("## "): story.append(Paragraph(esc(ln[3:]), H2))
        elif ln.strip() and not ln.startswith("#") and not ln.startswith(">"): story.append(P(esc(ln.replace("**", ""))))
else:
    story.append(pend("run analytics/scripts/analysis.py. Findings are computed from the loaded data, so no numbers are claimed here. Operational charts (4-7) use synthetic data and are labelled as such."))
sec("Prediction Methodology")
story.append(P("Series: yearly displaced population (REF+ASY+IDP+OIP) per country of asylum. Methods: 3-year moving average (flat) vs OLS linear regression on the last 10 years. Evaluation: rolling-origin one-year-ahead backtest over the last 8 years (MAE, RMSE, MAPE, WAPE), no look-ahead. Horizon: 3 years after the last well-covered year. Estimates, not certainties. Limitations: conflict shocks, few annual points, no covariates, stock not flow."))
fs = read("analytics/forecasting/forecast_summary.md")
if fs: story.append(Preformatted(fs[:3500], C))
else: story.append(pend("run analytics/scripts/forecast.py to obtain the method comparison and the locations where demand may increase."))
sec("Ask Your System Feature")
story.append(P("Read-only natural-language Q&A: DB account with SELECT on 8 approved de-identified views only; authenticated session; pre-written SELECT templates selected by intent (keyword scoring or optional local model returning an intent label only); SQL guard; answers composed by code; empty result reported as unavailable. Supports the five example questions."))
sec("User Interface")
story.append(P("Option A: Flask website (login, access-denied page, six role dashboards, generic read views, action forms, charts, Ask page). The UI contains no business logic; it calls PL/SQL packages and shows database error messages. Screenshots: add to documentation/screenshots/ (pending: run the application)."))
sec("Testing and Validation")
story.append(P("<b>Executed:</b> 32 Python tests passed (cleaning rules, forecasting, read-only AI guard, interface role gating). Output: testing/evidence/python_tests_output.txt."))
story.append(pend("run testing/plsql_tests.sql on Oracle (T-01..T-16: authentication, inactive user, wrong role, geography, duplicates, quantities, referral closure, rejected records, triggers, audit, views, read-only AI). Results go in documentation/TEST_RESULTS.md."))
sec("Security Considerations")
story.append(P("Least-privilege accounts; rules enforced in the database; guard triggers against UI bypass; salted password hashes and lockout; session tokens with expiry; pseudonymous beneficiaries; clinical notes excluded from audit; de-identified analytics; read-only AI with five layers; secrets in environment variables. Limitations: demo passwords, SHA-256 (not a slow KDF), TLS and backups depend on deployment."))
sec("Conclusion")
story.append(P("The design, code, documentation and tests for a complete Oracle/PL/SQL humanitarian coordination platform are delivered. Final validation requires executing the SQL on Oracle and running the real-data pipeline, after which this report regenerates with actual evidence."))
sec("Future Improvements")
story.append(P("HDX health/needs datasets; Oracle VPD/Real Application Security; slow-KDF or SSO; offline field data capture; spatial analysis; richer forecasting with covariates (conflict events, funding); mobile interface; multilingual support (French, Kinyarwanda, Swahili)."))
sec("References")
for r in ["UNHCR Refugee Data Portal. https://refugeedata.unhcr.org/", "UNHCR API documentation. https://api-data.unhcr.org/docs", "UNHCR Population Statistics API. https://api.unhcr.org/population/v1/",
          "Humanitarian Data Exchange. https://data.humdata.org/", "Oracle Database PL/SQL Language Reference (19c/23ai)."]: story.append(P("- " + esc(r)))
out = DOC / "reports" / "HumanCare_Africa_Technical_Report.pdf"
def foot(c, d): c.setFont("Helvetica", 7); c.drawString(2 * cm, 1 * cm, f"HumanCare Africa - M. A. Hassan (27667) - page {d.page}")
SimpleDocTemplate(str(out), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=2 * cm, bottomMargin=1.8 * cm, title="HumanCare Africa Technical Report", author="Mahamat Adam Hassan").build(story, onFirstPage=foot, onLaterPages=foot)
print("built", out, out.stat().st_size, "bytes,", n[0], "sections")
