"""Builds docs/28293_Bill_Rugema_report.pdf from the real numbers and screenshots in docs/.
Run:  python docs/make_report.py   (needs reportlab). Edit the TEXT below if a result changes."""
import os
from reportlab.lib.pagesizes import A4
from reportlab.lib import colors
from reportlab.lib.units import cm
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Image, Table, TableStyle, PageBreak, KeepTogether
from PIL import Image as PI

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "28293_Bill_Rugema_report.pdf")
ss = getSampleStyleSheet()
H1 = ParagraphStyle("H1", parent=ss["Heading1"], fontSize=14, spaceBefore=10, spaceAfter=4, textColor=colors.HexColor("#8e1b1b"))
B = ParagraphStyle("B", parent=ss["BodyText"], fontSize=9.5, leading=13)
CAP = ParagraphStyle("CAP", parent=B, fontSize=8, textColor=colors.HexColor("#555555"), spaceAfter=6)
SM = ParagraphStyle("SM", parent=B, fontSize=8.5, leading=11)

def img(path, width_cm):
    p = os.path.join(HERE, path)
    w, h = PI.open(p).size
    return Image(p, width=width_cm * cm, height=width_cm * cm * h / w)

def table(rows, widths, head=True):
    HS = ParagraphStyle("HS", parent=SM, textColor=colors.white, fontName="Helvetica-Bold")
    rows = [[(Paragraph(c, HS if (head and i == 0) else SM) if isinstance(c, str) else c) for c in r] for i, r in enumerate(rows)]
    t = Table(rows, colWidths=[w * cm for w in widths], repeatRows=1 if head else 0)
    st = [("FONTSIZE", (0, 0), (-1, -1), 8.5), ("VALIGN", (0, 0), (-1, -1), "TOP"),
          ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#bbbbbb")),
          ("LEFTPADDING", (0, 0), (-1, -1), 4), ("RIGHTPADDING", (0, 0), (-1, -1), 4)]
    if head:
        st += [("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#8e1b1b")), ("TEXTCOLOR", (0, 0), (-1, 0), colors.white)]
    t.setStyle(TableStyle(st))
    return t

def P(t, s=B): return Paragraph(t, s)

S = []
S.append(P("<b>The Rwanda Blood Bank and Donor Matching System</b>", ParagraphStyle("T", parent=ss["Title"], fontSize=18, textColor=colors.HexColor("#8e1b1b"))))
S.append(P("INSY 8311 Database Development with PL/SQL, Final Project (individual). Student: RUGEMA Bill Gates, ID 28293. Instructor: Elie Kayitare. Oracle XE 21c (XEPDB1), PL/SQL, Python, Streamlit, Ollama.", B))

S.append(P("1. The problem", H1))
S.append(P("Hospitals in Rwanda need to know, at any moment, how much blood of each type is in stock, which donors may give again, and when a shortage is coming. A shortage costs lives, and spoiled or unrecorded blood wastes the gift of the donor. This system lets blood officers record and verify donations, lets hospitals request blood, lets donors see their own record, and lets an admin manage accounts. It enforces donation safety rules in the database, warns when stock is low or when donations are forecast to fall, and answers plain-language questions with an AI that can only read approved views."))

S.append(P("2. Design", H1))
S.append(P("The database has <b>18 related tables plus 1 staging table</b>, with 27 foreign keys, primary keys, unique, not-null and check constraints on every table. Roles: <b>ADMIN</b> (accounts, delete donor, load data), <b>BLOOD_OFFICER</b> (record and verify donations, decide requests, see stock and alerts), <b>HOSPITAL_STAFF</b> (request blood, see own requests), <b>DONOR</b> (see own record). Tables are grouped as: operations (donors, donations, blood_units, blood_stock, blood_requests, transfusions, alerts), reference and security (districts, hospitals, roles, app_users, blood_types, audit_log) and data and forecast (stg_daily_raw, daily_donations, load_runs, load_rejects, donation_forecast, forecast_eval). Nine PL/SQL packages hold the logic; the website only calls them."))
S.append(PageBreak())
S.append(img("ER_diagram.png", 15.5))
S.append(P("Figure 1. Entity relationship diagram generated from sql/01_tables.sql (docs/ER_diagram.png).", CAP))

S.append(PageBreak())
S.append(P("3. Real data and cleaning", H1))
S.append(P("<b>Source:</b> Malaysia Ministry of Health, National Blood Centre, <i>Daily Blood Donations by Blood Group</i>, data.gov.my, licence CC BY 4.0 (https://storage.data.gov.my/healthcare/blood_donations.csv). Columns: date, blood_type (A, B, AB, O, all), donations. <b>38,240 rows</b>: 5 series of 7,648 days each, from 2006-01-01 to 2026-12-09. The first Kaggle dataset considered was rejected because its description says it is synthetic."))
S.append(P("<b>Loading:</b> the CSV is downloaded and inserted raw into <font face='Courier'>stg_daily_raw</font>; the PL/SQL package <font face='Courier'>pkg_load</font> then validates each row (BULK COLLECT LIMIT 1000 and FORALL) and moves good rows to <font face='Courier'>daily_donations</font>. Bad rows go to <font face='Courier'>load_rejects</font> with the reason, never lost. The load report is stored in <font face='Courier'>load_runs</font>."))
S.append(table([
    ["Problem checked", "Decision", "Found in this file"],
    ["Bad or missing date, unknown blood group, non-numeric or negative count, duplicate day and group", "Reject, keep the raw values and the reason", "0 rows (the file is well formed)"],
    ["Days with zero donations", "Keep, flag ZERO_DAY (real closures and system gaps)", "52 days"],
    ["Extreme high days (above Q3 + 3 x IQR within each group)", "Keep, flag HIGH_OUTLIER; leave out of monthly averages", "52 days"],
    ["'all' total versus A+B+AB+O", "Keep as published; never add 'all' to the groups", "299 days (3.9%) where 'all' is 1 or 2 higher than the sum of the groups"],
], [6.2, 5.8, 5.2]))
S.append(Spacer(1, 4))
S.append(P("Result of load run 1: 38,240 read, 38,240 loaded, 0 rejected, 52 ZERO_DAY, 52 HIGH_OUTLIER, finished in 2 seconds (screenshot 02). The 299-day mismatch is a feature of the source data, probably donations without a recorded group; the rows were not changed (screenshot 01).", B))
S.append(img("screenshots/02_data_load_report.png", 13))
S.append(P("Screenshot 02. Data load report in the website.", CAP))

S.append(P("4. Business rules, roles and access", H1))
S.append(P("All rules are in PL/SQL. R1, R2, R3, R6 and R7 are in triggers (R6 for new registrations), so they also stop direct SQL. Every package action first calls <font face='Courier'>pkg_security.require_role</font>, which blocks inactive accounts (R4) and wrong roles (R5)."))
S.append(table([
    ["Rule", "What it enforces", "Error", "Evidence"],
    ["R1", "A donor waits 90 days between donations", "ORA-20010", "Website, screenshot 04"],
    ["R2", "A hospital cannot request a blood type whose stock is zero", "ORA-20011", "Implemented in trg_request_rules; live test still to do"],
    ["R3", "Only an Admin can delete a donor", "ORA-20012", "Direct SQL blocked by trigger TRG_DONOR_NO_DELETE"],
    ["R4", "An inactive account cannot do any action", "ORA-20001", "Demo script output"],
    ["R5", "Only the right role can do an action", "ORA-20002", "Demo script: 'Role DONOR cannot approve requests'"],
    ["R6", "Donor age must be 18 to 65", "ORA-20013", "Implemented; live test still to do"],
    ["R7", "Donation volume 350 to 550 ml", "ORA-20014", "Website, screenshot 05"],
    ["R8", "A request cannot exceed the usable stock", "ORA-20015", "Website, screenshot 08"],
], [1.2, 7.2, 2.3, 6.5]))
S.append(Spacer(1, 4))
S.append(KeepTogether([img("screenshots/04_rule_R1_90_day_gap.png", 10), P("Screenshot 04. Rule R1 error shown by the website, raised by the database trigger.", CAP)]))
S.append(KeepTogether([img("screenshots/08_rule_R8_insufficient_stock.png", 10), P("Screenshot 08. Rule R8: 15 units of O+ requested, 12 in stock.", CAP)]))

S.append(P("5. Automatic actions and history", H1))
S.append(P("Triggers that react to real events: <b>trg_donation_verified</b> (a verified donation becomes a blood unit and updates the donor's last donation date), <b>trg_unit_stock_sync</b> (stock total follows the units: new unit +1, issued or expired -1), <b>trg_stock_low_alert</b> (alert when stock falls to the critical level), <b>trg_request_urgent_alert</b> (an urgent or emergency request alerts donors of that blood type) and <b>trg_request_times</b> (fills the fulfilment time when a request is fulfilled). Rule triggers: trg_donor_rules, trg_donation_rules, trg_request_rules, trg_donor_no_delete. History: audit triggers on users, donors, donations and requests write who, what and when to <font face='Courier'>audit_log</font> through <font face='Courier'>pkg_audit</font>; the log already shows account changes, a donor deletion by admin_eric, a donation by officer_grace and requests by staff_chuk (screenshot 11)."))

S.append(P("6. Results and three findings", H1))
S.append(P("Questions answered: stock by blood type, eligible donors, expired units, request fulfilment time, requests by blood type, and on the real data donations by year, by weekday, by ABO group and by month. Each is a view, a chart and a number in the notebook (python/analysis.ipynb) and on the website dashboard."))
S.append(table([["1. Growth, then a COVID dip", "Average daily donations rose from 599.7 (2006) to 1,648.2 (2026, to 9 December), about 2.7 times. They fell from 1,512.1 in 2019 to 1,359.5 in 2020 (about 10% lower) and were back above the 2019 level by 2022 (1,533.8)."],
                ["2. Sunday is the peak", "Sunday averages 2,098.0 donations a day against 866.8 on Monday (2.4 times) and 896.1 on Friday. Saturday (1,412.9) and Wednesday (1,346.0) are in between. Drives and staff can be planned around this."],
                ["3. Group O dominates", "O gives 41.9% of donations, B 27.2%, A 24.8% and AB 6.1%. AB is the scarcest, so a fall in AB donors is the hardest to cover."]],
               [4.2, 13.0], head=False))
S.append(Spacer(1, 4))
S.append(img("charts/yearly_avg_daily.png", 7.5))
S.append(P("Chart. Average daily donations by year (all groups).", CAP))
S.append(img("charts/weekday_avg.png", 8))
S.append(img("charts/abo_share.png", 5.5))
S.append(P("Charts. Average donations by weekday, and share of each ABO group.", CAP))

S.append(P("7. Prediction", H1))
S.append(P("The system predicts average donations per day for each ABO group for the next 3 months and compares three methods on the last 12 months of data (MAE, in donations per day, lower is better): moving average of 3 months, same month last year (seasonal naive) and linear regression. <b>Linear regression won for all four groups</b> (about 4 to 6 percent of a group's typical daily donations). If the next month is more than 20% below the usual level, an alert is created; the current run created 0 alerts."))
S.append(table([
    ["Group", "Moving avg 3M", "Seasonal naive", "Linear regression", "Forecast Dec 2026 / Jan / Feb 2027"],
    ["A", "21.45", "23.13", "17.11", "409.3 / 409.9 / 410.5"],
    ["B", "24.42", "30.72", "23.07", "443.1 / 443.4 / 443.8"],
    ["AB", "6.55", "8.62", "6.21", "93.6 / 93.7 / 93.8"],
    ["O", "37.50", "39.68", "28.52", "709.5 / 710.6 / 711.6"],
], [2, 3, 3, 3.2, 6]))
S.append(img("charts/forecast_group_O.png", 9))
S.append(P("Chart. Group O: history and prediction.", CAP))

S.append(P("8. Ask the system (AI) and the website", H1))
S.append(P("A local Ollama model (llama3.2) turns a question into <b>one SELECT on the v_ai_* views</b>. The code checks it is a single SELECT on those views, then runs it as the database user <b>AI_READER</b>, which can read only those views and cannot change data. If it cannot make a safe query it says so instead of guessing. Examples: 'How many units of O+ are available?' returned 12 (screenshot 13); 'Show me the users' passwords' and 'Delete all donors' were refused (screenshots 14 and 15)."))
S.append(KeepTogether([img("screenshots/13_ai_answer_O_positive_stock.png", 9), P("Screenshot 13. A question the AI answers from the views.", CAP),
                       img("screenshots/15_ai_refuses_delete.png", 9), P("Screenshot 15. A request to change data is refused.", CAP)]))
S.append(P("The easy way to use the system is <b>Option A</b>: a Streamlit website (python/app.py) with a page set per role. It holds no business rules; it only calls the PL/SQL packages and shows the Oracle error message when a rule is broken.", B))

S.append(P("9. Honest limits", H1))
for t in [
    "The real data is Malaysian, national and aggregated by blood group. It cannot describe individual donors or Rwandan hospitals. The donors, hospitals' stock and users are <b>demo data</b> created by sql/09_seed_demo_stock.sql (120 'Demo Donor' records, 12 units per blood type), so the stock charts are not findings.",
    "The CSV is loaded into the staging table by a Python script, not through an Oracle external table.",
    "The website login is a demo user picker with no passwords.",
    "Rules R2 and R6 are implemented and compiled, but their live error screenshots are still to be added; the automatic-action triggers are listed and installed, and their live firing (low-stock alert, unit creation on verification) is shown in the demo.",
    "Expired units and fulfilment time views are empty until requests are fulfilled and units expire.",
]:
    S.append(P("&bull; " + t, SM))

doc = SimpleDocTemplate(OUT, pagesize=A4, leftMargin=1.8 * cm, rightMargin=1.8 * cm, topMargin=1.6 * cm, bottomMargin=1.6 * cm,
                        title="Rwanda Blood Bank report", author="RUGEMA Bill Gates 28293")
doc.build(S)
print("wrote", OUT)
