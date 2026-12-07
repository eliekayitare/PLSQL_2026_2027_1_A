"""Builds docs/report.pdf (python make_report.py)."""
import os
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import cm
from reportlab.platypus import (SimpleDocTemplate, Paragraph, Spacer, Image, Table, TableStyle,
                                PageBreak, KeepTogether)

BASE = os.path.join(os.path.dirname(__file__), "..", "docs")
CH = os.path.join(BASE, "charts")
ss = getSampleStyleSheet()
H1 = ParagraphStyle("h1", parent=ss["Heading1"], fontSize=14, spaceBefore=10, spaceAfter=4,
                    textColor=colors.HexColor("#1f3864"))
H2 = ParagraphStyle("h2", parent=ss["Heading2"], fontSize=11.5, spaceBefore=6, spaceAfter=3)
B = ParagraphStyle("b", parent=ss["BodyText"], fontSize=10.5, leading=14, spaceAfter=5)
SM = ParagraphStyle("sm", parent=B, fontSize=9, leading=11.5)
CAP = ParagraphStyle("cap", parent=B, fontSize=8.5, textColor=colors.grey, alignment=1)
W = A4[0] - 4 * cm


def p(t, s=B):
    return Paragraph(t, s)


def img(name, width=W, caption=None):
    from reportlab.lib.utils import ImageReader
    path = os.path.join(CH, name)
    iw, ih = ImageReader(path).getSize()
    out = [Image(path, width=width, height=width * ih / iw)]
    if caption:
        out.append(p(caption, CAP))
    return KeepTogether(out)


def tbl(rows, widths, head=True):
    data = [[Paragraph(str(c), SM) for c in r] for r in rows]
    t = Table(data, colWidths=widths, repeatRows=1 if head else 0)
    st = [("GRID", (0, 0), (-1, -1), .4, colors.HexColor("#b0b0b0")),
          ("VALIGN", (0, 0), (-1, -1), "TOP"),
          ("TOPPADDING", (0, 0), (-1, -1), 2), ("BOTTOMPADDING", (0, 0), (-1, -1), 2)]
    if head:
        st.append(("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#dce6f2")))
    t.setStyle(TableStyle(st))
    return t


def footer(c, d):
    c.saveState()
    c.setFont("Helvetica", 8)
    c.setFillColor(colors.grey)
    c.drawString(2 * cm, 1.2 * cm, "INSY 8311 Final Project - MUTAMU KEZA Belinda (28774)")
    c.drawRightString(A4[0] - 2 * cm, 1.2 * cm, f"Page {d.page}")
    c.restoreState()


s = []
s += [p("Rwanda Cross-Border Remittance and Foreign Exchange Corridor Decision System", ss["Title"]),
      p("INSY 8311 Database Development with PL/SQL - Final Project Report<br/>"
        "MUTAMU KEZA Belinda - ID 28774 - Adventist University of Central Africa", CAP),
      Spacer(1, 8)]

s += [p("1. The problem and who it is for", H1),
      p("Rwandans who send money to family or suppliers abroad, and the diaspora who send money home, "
        "pay two prices: a visible fee and a hidden exchange-rate margin above the interbank rate. Both change "
        "from provider to provider and from quarter to quarter, and nobody gives senders one place to compare "
        "them, see which prices are unusually expensive, or check regulatory limits before a transfer. "
        "This system loads the World Bank's price survey into Oracle, enforces the rules in PL/SQL, and helps "
        "three kinds of users decide: <b>Senders</b> compare providers, log transfer requests and set target-rate "
        "alerts; <b>Compliance & FX Officers</b> approve over-limit transfers, watch provider spreads and audit "
        "data; <b>Administrators</b> manage accounts, limits, data loads and forecasts."),
      p("<b>Data:</b> The World Bank, Remittance Prices Worldwide (RPW), available at "
        "http://remittanceprices.worldbank.org - sheet 'Dataset (from Q2 2016)': <b>204,469 rows</b>, "
        "367 corridors, 48 sending and 105 receiving countries, 2016 Q2 to 2025 Q3. Each row is the price one "
        "provider charged on one corridor in one quarter for sending the equivalent of USD 200 and USD 500."),
      p("<b>Scope note.</b> The dataset contains no Rwanda-to-Europe corridor. Rwanda appears in five corridors: "
        "Rwanda to Kenya (out), and United Kingdom, Canada, Kenya and Tanzania to Rwanda (in). Analytics use all "
        "corridors with Rwanda and East Africa as the focus; transfer requests are allowed on the five Rwanda "
        "corridors, converted to RWF so the RWF limits of the proposal apply unchanged.")]

s += [p("2. Database design", H1),
      p("23 tables (21 project tables plus 2 staging tables), all with primary keys, foreign keys and CHECK, "
        "UNIQUE and NOT NULL constraints. Market data is normalised into countries, currencies (ISO 4217), "
        "periods, providers and corridors around the 204k-row <i>price_quotes</i> table. Limits and thresholds "
        "live in <i>rule_settings</i> and permissions in <i>role_permissions</i>, so the administrator can change "
        "a rule live without changing code."),
      img("erd.png", caption="Figure 1 - Entity relationship diagram (crow's foot = many side)"),
      p("PL/SQL code is organised in packages: <b>err_pkg</b> (custom exceptions), <b>sec_pkg</b> (login, role "
        "and active-account check), <b>rules_pkg</b>, <b>audit_pkg</b>, <b>etl_pkg</b> (loading and cleaning with "
        "cursors, BULK COLLECT and FORALL ... SAVE EXCEPTIONS), <b>forecast_pkg</b>, and one package per role: "
        "<b>sender_pkg</b>, <b>officer_pkg</b>, <b>admin_pkg</b>. Every procedure starts with "
        "<i>sec_pkg.check_access(user, action)</i>, so the role and account status are checked whether the call "
        "comes from the website or from SQL Developer.")]

s += [p("3. Loading and cleaning the real data", H1),
      p("The Excel sheet is only converted to text (no cleaning) and read through the external table "
        "<i>stg_rpw_ext</i>, copied as-is into <i>stg_rpw_raw</i>, then <i>etl_pkg</i> checks every row. Bad rows "
        "are never lost: they go to <i>rejected_rows</i> with a reason, and every correction is counted in "
        "<i>cleaning_log</i>. Result: <b>204,084 rows loaded, 385 rejected</b>."),
      tbl([["Problem found", "Rows", "Decision"],
           ["Exact duplicate rows (only the id differs)", "190", "Reject DUPLICATE - first copy kept"],
           ["FX margin below -20% (parallel-market rates, mostly Malawi and Nigeria 2021-22)", "81",
            "Reject OUTLIER_MARGIN - not comparable with official rates"],
           ["Total cost above 100% of the amount", "33", "Reject OUTLIER_COST"],
           ["Fee% + margin% differs from published total by > 0.5 pts", "31", "Reject COST_MISMATCH"],
           ["Empty fee / rate / margin / total (USD 200 tier)", "28", "Reject MISSING_COST"],
           ["Amount typed in USD instead of local currency (e.g. 200 RWF instead of 150,000)", "21",
            "Reject UNIT_MISMATCH (> 5x from corridor median)"],
           ["Exchange rate of zero", "1", "Reject INVALID_FX"],
           ["2024 Q4 'corridor' column holds an Excel formula (=C191162&I191162)", "6,728",
            "Fix - corridor rebuilt from country codes"],
           ["Two date formats (14/Jun/2021 and 2025-08-14)", "13,091", "Fix - both read into DATE"],
           ["Small negative FX margins (promotions)", "9,074", "Keep, flagged PROMO by trigger"],
           ["Kosovo coded both KSV and XKX", "1,406", "Fix - XKX"],
           ["USD 500 tier missing", "1,069", "Keep, tier-2 left NULL"],
           ["Provider names with extra spaces; 'Yes/yes', 'Low/low', 'Next Day'", "463 +",
            "Fix - trimmed / standardised"],
           ["'CFA' is not an ISO currency code", "335", "Fix - country's own code (XOF/XAF)"],
           ["'..' used for unknown region / income", "179,258", "Fix - stored as NULL"]],
          [8.2 * cm, 1.6 * cm, W - 9.8 * cm]),
      Spacer(1, 6),
      img("q5_data_quality.png", caption="Figure 2 - Question 5: rejected and fixed rows")]

s += [p("4. Business rules, roles and automatic actions", H1),
      tbl([["Rule (proposal)", "Where it is enforced"],
           ["1 Active account", "sec_pkg.check_access at the start of every procedure; INACTIVE/SUSPENDED raise -20001"],
           ["2 Daily 2,000,000 / monthly 10,000,000 RWF ceiling",
            "sender_pkg.create_request sends over-limit requests to PENDING_APPROVAL; trigger trg_requests_guard "
            "blocks SUBMITTED/APPROVED without an officer review record, even from a manual UPDATE"],
           ["3 FX margin > 8% = HIGH_COST", "trigger trg_quotes_cost_flag sets the flag on every insert/update; "
            "compare_providers never ranks HIGH_COST as PRIMARY CHOICE"],
           ["4 Segregation of duties", "officer_pkg.review_request + trigger trg_reviews (no self-approval); "
            "triggers trg_quotes_protect / trg_fx_protect stop senders changing fees or FX rates"],
           ["5 Minimum 10,000 RWF", "create_request raises e_below_minimum (-20010); trigger repeats the check"],
           ["6 Immutable history", "audit triggers write user, old value, new value, time to audit_log; "
            "trg_audit_immutable blocks UPDATE/DELETE"]],
          [4.5 * cm, W - 4.5 * cm]),
      Spacer(1, 4),
      p("<b>Automatic actions (triggers):</b> calculated total cost and HIGH_COST/PROMO flag; rate alert fires "
        "when a cheaper price appears (compound trigger); every active officer is notified of an over-limit "
        "request; a review automatically updates the request status and tells the sender; suspending a corridor "
        "warns its users; a rising forecast warns users following the corridor; account status changes are "
        "time-stamped. Script 11_demo_tests.sql runs each rule and prints PASS/FAIL.")]

s += [PageBreak(), p("5. Answers to the questions", H1),
      p("Q1 - Cheapest providers and channels (Rwanda and East Africa)", H2),
      img("q1_channels.png", caption="Figure 3 - last 4 quarters of each Rwanda corridor; dashed line = SDG 10.c target of 3%"),
      p("On East African corridors over the last four quarters, mobile money averaged <b>6.0%</b>, cash "
        "<b>7.3%</b> and bank transfers <b>24.2%</b>. The cheapest services in 2025 Q3 were Ecobank Rapidcash "
        "(2.38%) on Rwanda to Kenya, MoneyGram and Remitly online (1.8%) from the UK, WorldRemit mobile money "
        "(1.94%) from Canada and Dahabshiil (2.85%) from Kenya."),
      p("Q2 - Quarter-over-quarter change into Africa", H2),
      img("q2_africa_trend.png", W * .9,
          "Figure 4 - average fee %, FX margin % and total cost % for corridors into Sub-Saharan Africa"),
      p("Average total cost into Sub-Saharan Africa fell from 9.57% (2016 Q2) to a low near 8% in 2023 and is "
        "8.46% in 2025 Q3. The fall came from fees (7.3% to 5.7%); the FX margin actually rose from 2.27% to "
        "2.76%, so the hidden part of the price grew."),
      p("Q3 - Volatility and 8% threshold breaches", H2),
      img("q3_volatility.png", W * .9, "Figure 5 - most volatile corridors and their share of HIGH_COST quotes"),
      p("Tanzania's outgoing corridors are the most volatile in the world: TZA to Kenya (std. dev. 15.4 points, "
        "31% HIGH_COST quotes), TZA to Uganda and TZA to Rwanda (9.7 points, 27.7% HIGH_COST, 7th highest breach "
        "share of 367 corridors). Sub-Saharan Africa has the largest share of HIGH_COST quotes of all regions "
        "(6.2% against 2.3-3.6% elsewhere)."),
      p("Q5 is answered in section 3 (Figure 2); MoneyGram (63) and Western Union (35) have the most rejected "
        "rows in absolute terms because they have the most rows; the view v_q5_provider_data_quality ranks "
        "providers by discrepancy rate.")]

s += [p("6. Three findings", H1),
      p("<b>1. Sending money out of Rwanda became much more expensive while money coming in became cheaper.</b> "
        "Rwanda to Kenya rose from 6.7% (2016 average) to 21.4% (2025) and Tanzania to Rwanda from 16.6% to "
        "44.7%, driven by bank transfers with high flat fees (BPR Bank Rwanda 45.8%, NMB 73.8%). In the same "
        "period UK to Rwanda fell from 13.4% to 7.5% and Canada to Rwanda from 8.2% to 5.6%."),
      p("<b>2. The channel matters more than the brand.</b> On East African corridors mobile money (6.0%) is "
        "cheaper than cash (7.3%) and four times cheaper than bank transfer (24.2%). Even one provider can differ: on Rwanda to "
        "Kenya, Ecobank Rapidcash charges 2.38% for one bank-account product and 34.9% for another, so comparing "
        "products, not brands, is what saves money."),
      p("<b>3. The hidden FX margin is where Africa loses.</b> Fees into Sub-Saharan Africa fell by 1.6 points "
        "since 2016 but FX margins rose by 0.5 points, and 6.2% of African quotes break the 8% margin threshold - "
        "the highest of any region. A tool that only compares fees misses this; Rule 3 exists for it.")]

s += [p("7. Prediction", H1),
      p("For each of the 367 corridors <i>forecast_pkg</i> predicts the average total cost for the next two "
        "quarters (2025 Q4 and 2026 Q1) with two methods: a <b>least-squares linear trend</b> and a <b>4-quarter "
        "moving average</b>. Each method is tested by hiding the last four known quarters (backtest) and "
        "measuring the mean absolute error. The moving average won on 246 corridors (average error 1.28 "
        "points) and the linear trend on 121 (1.79 points); it also won on all five Rwanda corridors. The "
        "notebook recomputes the backtest with NumPy to confirm the PL/SQL result."),
      img("q4_forecast.png", caption="Figure 6 - Rwanda corridors: actual cost and both forecasts"),
      p("The prediction is used inside the system: the trigger <i>trg_forecasts_warning</i> notifies users who "
        "follow a corridor when the best forecast is above the last actual cost (UK, Canada and Tanzania to "
        "Rwanda), the view <i>v_q4_forecast_window</i> turns the two forecasts into advice (send now / wait), and "
        "the Trends page plots both forecasts next to the history.")]

s += [p("8. Ask your system (AI) and the user interface", H1),
      p("A user types a question in normal words. <i>ai_helper.py</i> asks a free local Ollama model (llama3.2) "
        "to write one SELECT on ten question views, checks it in Python (SELECT only, allowed views only, "
        "50 rows maximum), runs it as <b>remit_ai</b> - a database user with SELECT on those views only, so "
        "Oracle itself refuses any change - and then asks the model to answer using only the returned rows. If "
        "no rows come back the system answers that the data does not contain it, without asking the model, "
        "and every number in the model's answer is checked against the rows (if one is not in the data, the data "
        "rows are shown instead), so nothing is invented. It runs from the notebook and from the website's 'Ask the data' page."),
      p("The interface is a Streamlit website (Option A). Each page calls a PL/SQL package procedure and "
        "shows its result or its PL/SQL error message; the website has no business rules of its own. Senders "
        "compare providers (HIGH_COST rows in red, the primary choice in green), create and cancel requests, set "
        "alerts and see trends; officers approve requests, monitor spreads, suspend corridors, override fees and "
        "read the load report and history; the administrator manages users, limits, providers, FX rates and "
        "forecasts.")]

SS = os.path.join(BASE, "screenshots")


def shot(name, caption, width=W / 2 - 0.3 * cm):
    from reportlab.lib.utils import ImageReader
    path = os.path.join(SS, name)
    iw, ih = ImageReader(path).getSize()
    return [Image(path, width=width, height=width * ih / iw), p(caption, CAP)]


def pair(a, b):
    t = Table([[shot(*a), shot(*b)]], colWidths=[W / 2, W / 2])
    t.setStyle(TableStyle([("VALIGN", (0, 0), (-1, -1), "TOP"),
                           ("LEFTPADDING", (0, 0), (-1, -1), 2), ("RIGHTPADDING", (0, 0), (-1, -1), 2)]))
    return t


s += [PageBreak(), p("9. The system running", H1),
      p("Screenshots of the Streamlit website connected to the Oracle database. Every message shown in red or "
        "yellow comes from a PL/SQL package or trigger, not from the website."),
      pair(("02_compare.png", "Sender compares providers on Rwanda to Kenya: green = primary choice, "
                              "red = HIGH_COST (Rule 3)"),
           ("03_pending.png", "Rule 2: a 2,500,000 RWF request goes to a Compliance Officer")),
      pair(("04_self_approval.png", "Rule 4: an officer cannot approve her own request (ORA-20012)"),
           ("05_suspended.png", "Rule 1: a suspended account cannot log in (ORA-20001)")),
      pair(("06_load_report.png", "Load report: 204,469 read, 204,084 loaded, 385 rejected with reasons"),
           ("10_history.png", "Rule 6: history of who changed what and when")),
      pair(("09_trends.png", "Tanzania to Rwanda: quarterly cost and both forecasts"),
           ("06c_rejected_rows.png", "Rejected rows are kept with their reason")),
      pair(("08_ai_answers.png", "Ask your system: answers from the views only; a number not in the data is "
                                 "replaced by the data rows; Bitcoin question refused; Oracle blocks the AI user"),
           ("11_notebook_forecast_check.png", "The notebook re-computes the forecast backtest: Python and "
                                              "PL/SQL give the same errors")),
      p("<b>Automated tests.</b> The script 11_demo_tests.sql calls every rule through the packages and through "
        "direct SQL, and checks that the system blocks or allows it: <b>21 passed, 0 failed</b> "
        "(full output in docs/screenshots/07_tests_output.txt).")]

doc = SimpleDocTemplate(os.path.join(BASE, "report.pdf"), pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm,
                        topMargin=1.8 * cm, bottomMargin=1.8 * cm,
                        title="INSY 8311 Final Project Report - Belinda Mutamu", author="MUTAMU KEZA Belinda")
doc.build(s, onFirstPage=footer, onLaterPages=footer)
print("report written")
