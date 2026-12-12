"""Plain-text chatbot for the retail system.

How it works (easy to explain):
  1. The question is matched to ONE of a fixed list of questions using keywords.
  2. The answer comes from a prepared Oracle view or table, run with the ASKING
     USER'S OWN Oracle account, so Oracle itself decides what that role may see.
  3. The user's text is never put into SQL: values are passed as bind variables.
If it does not understand, it lists what it can answer.
"""
import re

import oracledb

import db
from config import SCHEMA as S

ALL = {"RETAIL_CASHIER", "RETAIL_MANAGER", "RETAIL_ANALYST", "RETAIL_ADMIN"}
ANALYTIC = {"RETAIL_MANAGER", "RETAIL_ANALYST", "RETAIL_ADMIN"}
MGR_ADMIN = {"RETAIL_MANAGER", "RETAIL_ADMIN"}
ADMIN = {"RETAIL_ADMIN"}

MONTHS = {"january": 1, "february": 2, "march": 3, "april": 4, "may": 5, "june": 6,
          "july": 7, "august": 8, "september": 9, "october": 10, "november": 11, "december": 12}


def n(x):
    return "-" if x is None else f"{x:,.0f}"


def n1(x):
    return "-" if x is None else f"{x:,.1f}"


def fetch(conn, queries, params=None):
    """Try each query in turn (a role may only be allowed the second one)."""
    last = None
    for sql in queries:
        try:
            return db.rows(conn, sql, params)
        except oracledb.DatabaseError as exc:
            last = exc
    raise last


def parse_month(q):
    m = re.search(r"\b(20\d\d)-(\d{1,2})\b", q)
    if m:
        return f"{m.group(1)}-{int(m.group(2)):02d}"
    for name, num in MONTHS.items():
        m = re.search(rf"\b{name}\b(?:\s+(20\d\d))?", q)
        if m:
            return f"{m.group(1) or '2011'}-{num:02d}"
    return None


CODE_RE = re.compile(r"\b(\d{5}[a-z]{0,2}|[a-z]{2,6}\d{2,5}[a-z]?)\b", re.I)
STOP = set("""what is the stock of for how many do we have in a an are there left
level levels product item items please show me tell about much of many when will run out
days units unit on hand available""".split())


# ------------------------------------------------------------------ answers
def low_stock(conn, role, q):
    view = f"SELECT stock_code, description, qty_on_hand, reorder_level, shortfall " \
           f"FROM {S}v_low_stock ORDER BY shortfall DESC FETCH FIRST 5 ROWS ONLY"
    tbl = f"SELECT p.stock_code, p.description, s.qty_on_hand, p.reorder_level, " \
          f"p.reorder_level - s.qty_on_hand AS shortfall FROM {S}product p " \
          f"JOIN {S}stock_level s ON s.product_id = p.product_id " \
          f"WHERE s.qty_on_hand < p.reorder_level ORDER BY shortfall DESC FETCH FIRST 5 ROWS ONLY"
    rows = fetch(conn, [view, tbl])
    total = fetch(conn, [f"SELECT COUNT(*) AS n FROM {S}v_low_stock",
                         f"SELECT COUNT(*) AS n FROM {S}stock_level s JOIN {S}product p "
                         f"ON p.product_id = s.product_id WHERE s.qty_on_hand < p.reorder_level"])[0]["n"]
    if not rows:
        return "No product is below its reorder level."
    lines = [f"{n(total)} products are below their reorder level. The 5 most short:"]
    for i, r in enumerate(rows, 1):
        lines.append(f"{i}. {r['stock_code']} {r['description']}: {n(r['qty_on_hand'])} in stock, "
                     f"reorder at {n(r['reorder_level'])} (short by {n(r['shortfall'])})")
    return "\n".join(lines)


def product_stock(conn, role, q):
    code = None
    m = CODE_RE.search(q)
    if m:
        code = m.group(1).upper()
        where, params = "p.stock_code = :code", {"code": code}
        vwhere = "stock_code = :code"
    else:
        words = [w for w in re.findall(r"[a-z]{3,}", q.lower()) if w not in STOP][:2]
        if not words:
            return "Which product? Give a stock code (for example 85123A) or part of its name."
        where = " AND ".join(f"UPPER(p.description) LIKE '%' || :w{i} || '%'" for i in range(len(words)))
        vwhere = " AND ".join(f"UPPER(description) LIKE '%' || :w{i} || '%'" for i in range(len(words)))
        params = {f"w{i}": w.upper() for i, w in enumerate(words)}
    view = f"SELECT stock_code, description, qty_on_hand, reorder_level FROM {S}v_product_stock " \
           f"WHERE {vwhere} FETCH FIRST 5 ROWS ONLY"
    tbl = f"SELECT p.stock_code, p.description, s.qty_on_hand, p.reorder_level FROM {S}product p " \
          f"JOIN {S}stock_level s ON s.product_id = p.product_id WHERE {where} FETCH FIRST 5 ROWS ONLY"
    rows = fetch(conn, [view, tbl], params)
    if not rows:
        return "I found no product matching that."
    lines = []
    for r in rows:
        state = "BELOW the reorder level" if r["qty_on_hand"] < r["reorder_level"] else "OK"
        lines.append(f"{r['stock_code']} {r['description']}: {n(r['qty_on_hand'])} in stock, "
                     f"reorder level {n(r['reorder_level'])} ({state})")
    if len(rows) == 1 and role in ANALYTIC:        # add the sales-rate forecast when allowed
        try:
            f = db.rows(conn, f"SELECT avg_daily_units, days_of_stock_left, suggested_order_qty "
                              f"FROM {S}v_stockout_forecast WHERE stock_code = :c",
                        {"c": rows[0]["stock_code"]})
            if f and f[0]["days_of_stock_left"] is not None:
                lines.append(f"At the recent rate ({n1(f[0]['avg_daily_units'])} units/day) it lasts about "
                             f"{n1(f[0]['days_of_stock_left'])} days; suggested order: {n(f[0]['suggested_order_qty'])}.")
        except oracledb.DatabaseError:
            pass
    return "\n".join(lines)


def top_products(conn, role, q):
    month = parse_month(q)
    rows = fetch(conn, [f"SELECT month, rank_in_month, stock_code, description, units, revenue "
                        f"FROM {S}v_top_products_month WHERE month = NVL(:m, (SELECT MAX(month) "
                        f"FROM {S}v_sales_by_month WHERE complete_month = 'Y')) "
                        f"ORDER BY rank_in_month FETCH FIRST 5 ROWS ONLY"], {"m": month})
    if not rows:
        return f"There are no sales for {month}. The data covers 2010-12 to 2011-12."
    lines = [f"Top 5 products in {rows[0]['month']} by sales value:"]
    for r in rows:
        lines.append(f"{r['rank_in_month']}. {r['stock_code']} {r['description']}: "
                     f"{n(r['units'])} units, sales {n(r['revenue'])}")
    return "\n".join(lines)


def countries(conn, role, q):
    rows = fetch(conn, [f"SELECT country_name, invoices, revenue, pct_of_revenue FROM {S}v_revenue_by_country "
                        f"ORDER BY revenue DESC FETCH FIRST 5 ROWS ONLY"])
    lines = ["Top 5 countries by sales:"]
    for i, r in enumerate(rows, 1):
        lines.append(f"{i}. {r['country_name']}: {n(r['revenue'])} ({n1(r['pct_of_revenue'])}% of sales, "
                     f"{n(r['invoices'])} invoices)")
    return "\n".join(lines)


def customers(conn, role, q):
    rows = fetch(conn, [f"SELECT customer_id, country_name, invoices, revenue FROM {S}v_top_customers "
                        f"ORDER BY rank_no FETCH FIRST 5 ROWS ONLY"])
    lines = ["Top 5 registered customers by sales (guest sales are not included):"]
    for i, r in enumerate(rows, 1):
        lines.append(f"{i}. Customer {r['customer_id']} ({r['country_name']}): {n(r['revenue'])}, "
                     f"{n(r['invoices'])} invoices")
    return "\n".join(lines)


def returns(conn, role, q):
    rows = fetch(conn, [f"SELECT stock_code, description, sold_units, returned_units, return_lines, "
                        f"return_rate_pct FROM {S}v_return_rate WHERE return_lines >= 3 "
                        f"ORDER BY return_rate_pct DESC FETCH FIRST 5 ROWS ONLY"])
    lines = ["Products with the highest return rate (at least 3 return lines):"]
    for i, r in enumerate(rows, 1):
        lines.append(f"{i}. {r['stock_code']} {r['description']}: {n1(r['return_rate_pct'])}% "
                     f"({n(r['returned_units'])} of {n(r['sold_units'])} units, {n(r['return_lines'])} returns)")
    lines.append("Note: a few very large cancelled orders can push a rate up, so check the number of returns.")
    return "\n".join(lines)


def monthly(conn, role, q):
    rows = fetch(conn, [f"SELECT month, invoices, revenue, complete_month FROM {S}v_sales_by_month "
                        f"ORDER BY month DESC FETCH FIRST 6 ROWS ONLY"])
    lines = ["Sales for the last 6 months in the data:"]
    for r in reversed(rows):
        part = "" if r["complete_month"] == "Y" else " (month not complete)"
        lines.append(f"{r['month']}: {n(r['revenue'])} from {n(r['invoices'])} invoices{part}")
    return "\n".join(lines)


def weekday(conn, role, q):
    rows = fetch(conn, [f"SELECT weekday, invoices, revenue FROM {S}v_sales_by_weekday ORDER BY revenue DESC"])
    lines = ["Sales by day of the week, best day first:"]
    for r in rows:
        lines.append(f"{r['weekday'].title()}: {n(r['revenue'])} ({n(r['invoices'])} invoices)")
    lines.append("There are no sales on Saturdays in this data.")
    return "\n".join(lines)


def slow(conn, role, q):
    total = fetch(conn, [f"SELECT COUNT(*) AS n FROM {S}v_slow_moving"])[0]["n"]
    rows = fetch(conn, [f"SELECT stock_code, description, qty_on_hand, days_since_last_sale "
                        f"FROM {S}v_slow_moving ORDER BY days_since_last_sale DESC NULLS LAST "
                        f"FETCH FIRST 5 ROWS ONLY"])
    lines = [f"{n(total)} products had no sale in the 90 days before the end of the data. The 5 longest:"]
    for i, r in enumerate(rows, 1):
        days = "no sales at all" if r["days_since_last_sale"] is None else f"{n(r['days_since_last_sale'])} days"
        lines.append(f"{i}. {r['stock_code']} {r['description']}: {days}, {n(r['qty_on_hand'])} in stock")
    return "\n".join(lines)


def forecast(conn, role, q):
    rows = fetch(conn, [f"SELECT month, trend_value, same_month_last_year FROM {S}v_sales_forecast "
                        f"WHERE kind = 'FORECAST' ORDER BY month"])
    lines = ["Trend forecast of sales for the next 3 months:"]
    for r in rows:
        lines.append(f"{r['month']}: about {n(r['trend_value'])} (same month last year: {n(r['same_month_last_year'])})")
    lines.append("This is a straight-line trend on 12 months of data. It does not model seasonality, "
                 "so treat it as an upper estimate for the quiet months.")
    return "\n".join(lines)


def stockout(conn, role, q):
    rows = fetch(conn, [f"SELECT stock_code, description, qty_on_hand, avg_daily_units, days_of_stock_left, "
                        f"suggested_order_qty FROM {S}v_stockout_forecast WHERE days_of_stock_left IS NOT NULL "
                        f"ORDER BY days_of_stock_left FETCH FIRST 5 ROWS ONLY"])
    lines = ["Products that will run out first at the recent sales rate:"]
    for i, r in enumerate(rows, 1):
        lines.append(f"{i}. {r['stock_code']} {r['description']}: {n1(r['days_of_stock_left'])} days left "
                     f"({n(r['qty_on_hand'])} in stock), suggested order {n(r['suggested_order_qty'])}")
    return "\n".join(lines)


def audit(conn, role, q):
    rows = fetch(conn, [f"SELECT table_name, action, changed_by, "
                        f"TO_CHAR(changed_at, 'YYYY-MM-DD HH24:MI') AS changed_at, "
                        f"SUBSTR(NVL(new_value, old_value), 1, 60) AS detail "
                        f"FROM {S}audit_log ORDER BY audit_id DESC FETCH FIRST 5 ROWS ONLY"])
    if not rows:
        return "The audit log is empty."
    lines = ["The 5 most recent changes:"]
    for r in rows:
        lines.append(f"{r['changed_at']}  {r['changed_by']}  {r['action']} on {r['table_name']}: {r['detail']}")
    return "\n".join(lines)


def rejected(conn, role, q):
    rep = fetch(conn, [f"SELECT rows_staged, rows_sales, rows_returns, rows_rejected, rows_guest "
                       f"FROM {S}load_report ORDER BY report_id DESC FETCH FIRST 1 ROW ONLY"])[0]
    reasons = fetch(conn, [f"SELECT reject_reason, COUNT(*) AS total FROM {S}rejected_rows "
                           f"GROUP BY reject_reason ORDER BY total DESC"])
    lines = [f"Last load: {n(rep['rows_staged'])} rows read, {n(rep['rows_sales'])} sales lines and "
             f"{n(rep['rows_returns'])} returns loaded, {n(rep['rows_rejected'])} rejected "
             f"({n(rep['rows_guest'])} sale lines are guest sales).", "Why rows were rejected:"]
    for r in reasons:
        lines.append(f"- {r['reject_reason']}: {n(r['total'])}")
    return "\n".join(lines)


# ------------------------------------------------------------------ matching
# (name, keywords, roles allowed, function, example question)
INTENTS = [
    ("help", ["help", "what can you", "what can i ask", "commands", "options"], ALL, None, None),
    ("low_stock", ["low stock", "low on stock", "low-stock", "running low", "running out", "reorder", "below", "shortage", "need to order"], ALL,
     low_stock, "Which products are low on stock?"),
    ("product_stock", ["stock of", "in stock", "stock for", "stock level", "do we have", "how many"], ALL,
     product_stock, "How much stock of 85123A do we have?"),
    ("top_products", ["top product", "best sell", "best-sell", "bestsell", "top selling", "top 10", "most sold"],
     ANALYTIC, top_products, "Top products in November 2011"),
    ("countries", ["country", "countries", "which market", "where do"], ANALYTIC, countries,
     "Which countries bring the most sales?"),
    ("customers", ["customer", "buyers", "biggest client"], MGR_ADMIN, customers, "Who are the top customers?"),
    ("returns", ["return", "refund", "cancel"], ANALYTIC, returns, "Which products are returned the most?"),
    ("monthly", ["monthly", "per month", "by month", "each month", "month sales", "revenue", "sales trend"],
     ANALYTIC, monthly, "Show sales by month"),
    ("weekday", ["weekday", "day of the week", "busiest day", "which day"], ANALYTIC, weekday,
     "Which day of the week sells most?"),
    ("slow", ["slow", "not sold", "unsold", "dead stock", "90 days", "clearance"], ANALYTIC, slow,
     "Which products have not sold for 90 days?"),
    ("forecast", ["forecast", "predict", "next month", "future", "expect"], ANALYTIC, forecast,
     "What is the sales forecast?"),
    ("stockout", ["days of stock", "stock left", "run out", "days left", "suggested order", "how much should we order"],
     ANALYTIC, stockout, "Which products will run out first?"),
    ("audit", ["audit", "who changed", "who did", "recent changes", "history"], ADMIN, audit,
     "Show the recent changes"),
    ("rejected", ["rejected", "bad rows", "load report", "data quality", "cleaning"], ADMIN, rejected,
     "Why were rows rejected?"),
]


def examples(role):
    return [ex for (_, _, roles, _, ex) in INTENTS if ex and role in roles]


def help_text(role):
    lines = ["I answer from the Oracle database. You can ask, for example:"]
    lines += [f"- {e}" for e in examples(role)]
    return "\n".join(lines)


def match_intent(q, role):
    """Return (intent, allowed). Longer matching keywords count more."""
    text = q.lower()
    best, best_score = None, 0
    for intent in INTENTS:
        name, keywords = intent[0], intent[1]
        score = sum(len(k) for k in keywords if re.search(r"\b" + re.escape(k), text))
        if name == "product_stock" and CODE_RE.search(q):
            score += 12                      # a stock code means "tell me about this product"
        if score > best_score:
            best, best_score = intent, score
    if best is None:
        return None, True
    return best, role in best[2]


def answer(conn, role, question):
    q = question.strip()
    intent, allowed = match_intent(q, role)
    if intent is None:
        return "I did not understand that.\n" + help_text(role)
    name, _, _, func, _ = intent
    if name == "help":
        return help_text(role)
    if not allowed:
        return "Your role is not allowed to see that. Ask a manager or an analyst.\n" + help_text(role)
    try:
        return func(conn, role, q.lower() if name in ("top_products",) else q)
    except oracledb.DatabaseError as exc:
        text = str(exc)
        if "ORA-00942" in text or "ORA-01031" in text:
            return "Your role is not allowed to see that data."
        return "Oracle says: " + db.clean_error(exc)
