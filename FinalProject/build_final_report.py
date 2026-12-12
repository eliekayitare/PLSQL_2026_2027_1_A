import os
from reportlab.lib.pagesizes import A4
from reportlab.lib.units import cm
from reportlab.lib import colors
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.enums import TA_JUSTIFY
from reportlab.platypus import (BaseDocTemplate, PageTemplate, Frame, Paragraph, Spacer,
                                Table, TableStyle, Flowable)
from pypdf import PdfReader

SHOTS_DIR = os.path.join("FinalProject", "screenshots")
CHARTS_DIR = os.path.join("FinalProject", "notebooks", "charts")
OUT_DIR = "FinalProject"
OUT_FILE = os.path.join(OUT_DIR, "final_report.pdf")

NAME, STUDENT_ID = "Inema Marie Merveille", "29137"

FIGURES = {
    "same_day_pct": "4.65",
    "over30_pct": "33.03",
    "top_lost_hood": None,
    "top_lost_hours": None,
    "winner_model": None,
    "mae_ma": None,
    "mae_lr": None,
    "test_points": "8",
}

def shot(folder, *names):
    for n in names:
        p = os.path.join(folder, n)
        if os.path.exists(p):
            return p
    return os.path.join(folder, names[0])

S = {
    "erd": shot(SHOTS_DIR, "02_erd_diagram.png"),
    "constraints": shot(SHOTS_DIR, "03_user_constraints.png"),
    "etl": shot(SHOTS_DIR, "04_etl_report.png"),
    "rules": shot(SHOTS_DIR, "05_rules_blocked.png", "05_rules_valid.png", "05_rules_test.png"),
    "alerts": shot(SHOTS_DIR, "07_triggers_alerts.png"),
    "audit": shot(SHOTS_DIR, "08_audit_logs.png"),
    "lead": shot(CHARTS_DIR, "01_leadtime_noshow.png"),
    "sms": shot(CHARTS_DIR, "02_sms_by_age.png"),
    "lost": shot(CHARTS_DIR, "03_lost_doctor_hours.png"),
    "ml": shot(SHOTS_DIR, "09_ml_comparison.png"),
    "live": shot(SHOTS_DIR, "11_live_rule_edit.png"),
    "ai": shot(SHOTS_DIR, "10_ai_chat.png"),
}
WEB_TESTED = os.path.exists(S["live"])
AI_TESTED = os.path.exists(S["ai"])

BASE = ParagraphStyle("base", fontName="Helvetica", fontSize=8.8, leading=11.2, alignment=TA_JUSTIFY, spaceAfter=3)
H1 = ParagraphStyle("h1", parent=BASE, fontName="Helvetica-Bold", fontSize=15, leading=18, spaceAfter=2, alignment=0)
H2 = ParagraphStyle("h2", parent=BASE, fontName="Helvetica-Bold", fontSize=10.5, leading=13, spaceBefore=5, spaceAfter=2,
                    textColor=colors.HexColor("#1f3b5c"), alignment=0, keepWithNext=1)
META = ParagraphStyle("meta", parent=BASE, alignment=0, spaceAfter=0, leading=11)
BUL = ParagraphStyle("bul", parent=BASE, leftIndent=11, bulletIndent=2, spaceAfter=1.5)
CAP = ParagraphStyle("cap", parent=BASE, fontSize=7, leading=8.5, alignment=1, textColor=colors.HexColor("#555555"), spaceAfter=0)
CELL = ParagraphStyle("cell", parent=BASE, fontSize=8.2, leading=10, alignment=0, spaceAfter=0)

missing = []

class Picture(Flowable):
    def __init__(self, path, w, h):
        super().__init__()
        self.path, self.bw, self.bh = path, w, h
        self.width, self.height = w, h
        if os.path.exists(path):
            from reportlab.lib.utils import ImageReader
            iw, ih = ImageReader(path).getSize()
            k = min(w / iw, h / ih)
            self.width, self.height = iw * k, ih * k
        else:
            missing.append(os.path.basename(path))

    def draw(self):
        c = self.canv
        if os.path.exists(self.path):
            c.drawImage(self.path, 0, 0, self.width, self.height, preserveAspectRatio=True)
            c.setStrokeColor(colors.HexColor("#bbbbbb")); c.setLineWidth(0.4)
            c.rect(0, 0, self.width, self.height)
        else:
            c.setFillColor(colors.HexColor("#eeeeee")); c.setStrokeColor(colors.HexColor("#999999"))
            c.setDash(3, 2); c.rect(0, 0, self.bw, self.bh, fill=1)
            c.setFillColor(colors.HexColor("#666666")); c.setFont("Helvetica", 8)
            c.drawCentredString(self.bw / 2, self.bh / 2, "MISSING: " + os.path.basename(self.path))

def pics(items, w=8.6 * cm, h=4.1 * cm):
    rows = []
    for i in range(0, len(items), 2):
        chunk = items[i:i + 2]
        row = []
        for path, cap in chunk:
            row.append([Picture(path, w, h), Paragraph(cap, CAP)])
        while len(row) < 2:
            row.append("")
        rows.append(row)
    t = Table(rows, colWidths=[8.9 * cm, 8.9 * cm])
    t.setStyle(TableStyle([("VALIGN", (0, 0), (-1, -1), "TOP"), ("ALIGN", (0, 0), (-1, -1), "CENTER"),
                           ("LEFTPADDING", (0, 0), (-1, -1), 2), ("RIGHTPADDING", (0, 0), (-1, -1), 2),
                           ("TOPPADDING", (0, 0), (-1, -1), 2), ("BOTTOMPADDING", (0, 0), (-1, -1), 3)]))
    return t

def bullets(lines):
    return [Paragraph(l, BUL, bulletText="\u2022") for l in lines]

def P(t, st=BASE):
    return Paragraph(t, st)

F = FIGURES
story = []

story += [P(NAME, H1),
          P(f"Student ID: {STUDENT_ID} &nbsp;|&nbsp; Course: INSY 8311 \u2014 Database Development with PL/SQL (AUCA)", META),
          P("Project Title: Clinic Appointment No-Show Management System", META),
          Spacer(1, 3)]

story += [P("1. Problem Statement and System Roles", H2),
          P("When patients book a clinic appointment and do not come, the doctor's consultation time is lost and other "
            "patients wait longer for a slot. This project builds an Oracle PL/SQL system on real appointment data "
            "(110,527 historical appointments) that records bookings, finds where and why no-shows happen, and warns "
            "staff about risky bookings. Business rules live inside PL/SQL packages and triggers, so an invalid booking "
            "or unauthorized action is stopped with a clear error message whether it comes from the web app or SQL Developer."),
          P("The system has four roles:")]
story += bullets([
    "<b>Patient:</b> books and views their own appointments.",
    "<b>Receptionist:</b> manages bookings, cancellations and attendance.",
    "<b>Doctor:</b> manages and completes their assigned appointments.",
    "<b>Admin:</b> manages system rules, user statuses and audit records."])

story += [P("2. Database Design", H2),
          P("The database is created in the <b>CLINIC_APPOINTMENT</b> schema with 12 core tables, each with a primary key, "
            "foreign keys and CHECK constraints (for example, an appointment status can only be SCHEDULED, COMPLETED, "
            "NO_SHOW, CANCELLED or LATE_CANCEL). Tables are grouped by purpose:")]
t = Table([[P("<b>Group</b>", CELL), P("<b>Tables</b>", CELL)],
           [P("Security", CELL), P("ROLES, PERMISSIONS, USERS", CELL)],
           [P("Clinical operations", CELL), P("NEIGHBORHOODS, DEPARTMENTS, DOCTORS, PATIENTS, APPOINTMENTS", CELL)],
           [P("Automation and governance", CELL), P("APPOINTMENT_ALERTS, DEPARTMENT_STATS, NOSHOW_PREDICTIONS, AUDIT_LOGS", CELL)]],
          colWidths=[4.2 * cm, 13.4 * cm])
t.setStyle(TableStyle([("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#999999")),
                       ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#e8eef5")),
                       ("TOPPADDING", (0, 0), (-1, -1), 2), ("BOTTOMPADDING", (0, 0), (-1, -1), 2)]))
story += [t, Spacer(1, 3),
          P("Separately, BUSINESS_RULES stores the adjustable rule values (such as MAX_NOSHOWS, MAX_LEAD_DAYS and "
            "ALERT_RISK_PCT), and the ETL tables STG_APPOINTMENTS_RAW, LOAD_LOG and REJECTED_ROWS support the data load."),
          pics([(S["erd"], "Entity-relationship diagram"),
                (S["constraints"], "Keys and constraints per table (USER_CONSTRAINTS)")])]

story += [P("3. Bulk ETL Pipeline and Data Quality", H2),
          P("The raw Kaggle CSV is first loaded into STG_APPOINTMENTS_RAW so that no row can fail on import. The package "
            "PKG_ETL reads staging in batches of 1,000 rows with BULK COLLECT, validates every row and inserts accepted "
            "records with FORALL ... SAVE EXCEPTIONS. Invalid ages, reversed dates, invalid flags, and duplicate IDs "
            "are quarantined in REJECTED_ROWS with exact reasons logged in LOAD_LOG."),
          pics([(S["etl"], "ETL report: rows read, loaded and rejected by reason")], w=17 * cm, h=3.6 * cm)]

story += [P("4. PL/SQL Rules, Security, Triggers and Audit Trail", H2),
          P("The rules are enforced in PL/SQL packages (PKG_RULES, PKG_SECURITY and PKG_APPOINTMENTS), never in Python:")]
story += bullets([
    "<b>R1</b> appointment date cannot be in the past; <b>R2</b> no booking more than MAX_LEAD_DAYS ahead.",
    "<b>R3</b> no second scheduled appointment for the same patient, department and day.",
    "<b>R4</b> a patient with RESTRICTED status or MAX_NOSHOWS no-shows is blocked; <b>R5</b> late cancellations count like no-shows.",
    "<b>R6</b> daily department capacity cannot be exceeded; doctor and department must be active.",
    "<b>R7, R8</b> inactive users and unauthorized roles are blocked; patients act only on their own records.",
    "<b>R9, R10</b> visits can only be completed or marked no-show on or after their scheduled date within capacity."])
story += [P("Triggers automate enforcement: <b>T1</b> calculates lead_time_days; <b>T2</b> raises HIGH_RISK_NOSHOW alerts "
            "when predicted risk exceeds ALERT_RISK_PCT; <b>T3</b> increments patient no-shows and sets RESTRICTED status; "
            "<b>T4</b> updates DEPARTMENT_STATS; and audit triggers <b>T5\u2013T7</b> log old/new values and application user names in AUDIT_LOGS."),
          pics([(S["rules"], "Business rule validation in action"),
                (S["alerts"], "Trigger-created high-risk alerts"),
                (S["audit"], "Audit log: application user, old/new values, timestamp")], h=3.5 * cm)]

story += [P("5. Analytical Findings and Forecasting", H2),
          P("All analytical figures come from read-only Oracle views and Python visualizations.")]
f1 = (f"<b>Lead time.</b> Same-day bookings had {F['same_day_pct']}% no-shows, compared with "
      f"{F['over30_pct']}% for bookings made more than 30 days ahead: the earlier a visit is booked, the more likely it is missed.")
