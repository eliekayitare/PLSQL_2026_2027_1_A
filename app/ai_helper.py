"""
ai_helper.py - "Ask your system" (used by the notebook and the website)

How it stays safe and honest
  1. It connects as REMIT_AI, a database user that can ONLY run SELECT
     on the question views (granted in 08_views.sql). Even if the model
     wrote a DELETE, Oracle would refuse it.
  2. The SQL written by the model is checked in Python too: one SELECT,
     only the allowed views, no PL/SQL, at most 50 rows.
  3. The model then answers using ONLY the rows that came back. If no
     rows come back, we do not ask the model at all - we say the data
     does not contain the answer, so nothing can be invented.

Needs a free local model:  ollama pull llama3.2
(a stronger SQL model, if your PC has 8 GB+ RAM: ollama pull qwen2.5-coder:7b
 and set OLLAMA_MODEL=qwen2.5-coder:7b)
"""
import json
import os
import re
import urllib.request

import oracledb
import pandas as pd

AI_USER = os.getenv("REMIT_AI_USER", "remit_ai")
AI_PASSWORD = os.getenv("REMIT_AI_PASSWORD", "RemitAI2026")
DB_DSN = os.getenv("REMIT_DB_DSN", "localhost:1521/XEPDB1")
OLLAMA_URL = os.getenv("OLLAMA_URL", "http://localhost:11434/api/chat")
OLLAMA_MODEL = os.getenv("OLLAMA_MODEL", "llama3.2")
OWNER = "REMIT_APP"
MAX_ROWS = 50

ALLOWED_VIEWS = {
    "V_LATEST_PRICES": "today's prices: one row per provider/product on each corridor (latest quarter)",
    "V_Q1_CHEAPEST_PROVIDERS": "East African corridors, last 4 quarters: average cost per provider and channel, cost_rank 1 = cheapest",
    "V_Q1_CHANNEL_COSTS": "East African corridors, last 4 quarters: average cost per channel (CASH, BANK, MOBILE_MONEY, CARD)",
    "V_Q2_AFRICA_QUARTERLY": "corridors into Sub-Saharan Africa: average fee %, FX margin %, total cost % per quarter + change vs previous quarter",
    "V_Q2_CORRIDOR_QUARTERLY": "per corridor into Sub-Saharan Africa, per quarter: average fee %, margin %, total cost %",
    "V_Q3_CORRIDOR_VOLATILITY": "per corridor: average cost, volatility (stddev of quarterly cost), number and share of HIGH_COST quotes",
    "V_Q4_FORECAST_WINDOW": "per corridor: forecast cost for the next 2 quarters with the best method and advice when to send",
    "V_Q4_METHOD_COMPARISON": "LINEAR vs MOVING_AVG forecast methods: average backtest error",
    "V_Q5_REJECTION_REASONS": "data cleaning: rows rejected per reason",
    "V_Q5_PROVIDER_DATA_QUALITY": "per provider: rows loaded, rows rejected, discrepancy rate %",
}

FORBIDDEN = re.compile(
    r"\b(INSERT|UPDATE|DELETE|MERGE|DROP|ALTER|CREATE|GRANT|REVOKE|TRUNCATE|EXECUTE|EXEC|"
    r"BEGIN|DECLARE|CALL|COMMIT|ROLLBACK|DBMS_\w+|UTL_\w+|SYS\.|DUAL)\b", re.I)

GLOSSARY = """
Glossary:
- corridor_code = sending country code + receiving country code, written together with NO dash or space:
  GBRRWA = United Kingdom -> Rwanda, CANRWA = Canada -> Rwanda, KENRWA = Kenya -> Rwanda,
  TZARWA = Tanzania -> Rwanda, RWAKEN = Rwanda -> Kenya.
  Country codes: RWA Rwanda, KEN Kenya, UGA Uganda, TZA Tanzania, BDI Burundi, GBR United Kingdom,
  CAN Canada, USA United States, ZAF South Africa, FRA France, BEL Belgium, DEU Germany.
- total_cost1_pct / avg_total_cost_pct = fee as % of amount + FX margin %, for sending about USD 200.
- is_rwanda_corridor = 'Y' for the 5 Rwanda corridors. is_east_africa = 'Y' for East African corridors.
- channel values: CASH, BANK, MOBILE_MONEY, CARD, OTHER.
- cost_flag values: NORMAL, HIGH_COST (FX margin above 8%), PROMO.
- In V_Q4_FORECAST_WINDOW the columns next_period / following_period hold quarter names like '2025_4Q';
  never filter on them, just select them.
- rows_rejected in V_Q5_REJECTION_REASONS is already a count: select it, do not COUNT(*) it.
"""

# Worked examples (different questions from the demo ones) - they teach a
# small model the right views and Oracle syntax.
EXAMPLES = """
Examples:
Q: What is the cheapest way to send money from Canada to Rwanda today?
SQL: SELECT provider_name, channel, total_cost1_pct FROM REMIT_APP.V_LATEST_PRICES WHERE corridor_code = 'CANRWA' AND cost_flag <> 'HIGH_COST' ORDER BY total_cost1_pct FETCH FIRST 3 ROWS ONLY

Q: From Kenya to Rwanda, which channel costs least?
SQL: SELECT channel, avg_total_cost_pct, quotes FROM REMIT_APP.V_Q1_CHANNEL_COSTS WHERE corridor_code = 'KENRWA' ORDER BY avg_total_cost_pct

Q: Which corridors break the 8% FX threshold most often?
SQL: SELECT corridor_code, high_cost_share_pct, high_cost_quotes FROM REMIT_APP.V_Q3_CORRIDOR_VOLATILITY ORDER BY high_cost_share_pct DESC FETCH FIRST 5 ROWS ONLY

Q: What will it cost to send from the UK to Rwanda next quarter?
SQL: SELECT corridor_code, last_actual_pct, next_period, next_cost_pct, following_period, following_cost_pct, advice FROM REMIT_APP.V_Q4_FORECAST_WINDOW WHERE corridor_code = 'GBRRWA'

Q: How many rows had missing costs?
SQL: SELECT reason_code, rows_rejected FROM REMIT_APP.V_Q5_REJECTION_REASONS WHERE reason_code = 'MISSING_COST'
"""


# ---------------------------------------------------------------------
def _connect():
    return oracledb.connect(user=AI_USER, password=AI_PASSWORD, dsn=DB_DSN)


def schema_text():
    """Columns of every allowed view, read from Oracle itself."""
    with _connect() as con:
        cur = con.cursor()
        cur.execute("""SELECT table_name, column_name, data_type
                         FROM all_tab_columns
                        WHERE owner = :o
                        ORDER BY table_name, column_id""", o=OWNER)
        rows = cur.fetchall()
    lines = []
    for view, desc in ALLOWED_VIEWS.items():
        cols = [f"{c.lower()} ({t.lower()})" for v, c, t in rows if v == view]
        if cols:
            lines.append(f"{OWNER}.{view} -- {desc}\n    columns: " + ", ".join(cols))
    return "\n".join(lines)


def _ollama(messages):
    body = json.dumps({"model": OLLAMA_MODEL, "messages": messages, "stream": False,
                       "options": {"temperature": 0}}).encode()
    req = urllib.request.Request(OLLAMA_URL, data=body, headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            return json.loads(resp.read())["message"]["content"]
    except OSError as exc:
        raise RuntimeError(f"Cannot reach Ollama at {OLLAMA_URL}. Start it with 'ollama serve' "
                           f"and run 'ollama pull {OLLAMA_MODEL}'. ({exc})") from None


def _extract_sql(text):
    """Take the SQL out of the model's reply, even when it forgets to
    close the ``` block or adds words before or after it."""
    text = re.sub(r"```(?:sql)?", "", text, flags=re.I)
    m = re.search(r"\b(SELECT|WITH)\b.*", text, re.S | re.I)
    sql = (m.group(0) if m else text).split(";")[0].strip()
    # Oracle has no LIMIT: translate it if the model used it
    sql = re.sub(r"\bLIMIT\s+(\d+)\s*$", r"FETCH FIRST \1 ROWS ONLY", sql, flags=re.I)
    return sql


def check_sql(sql):
    """Raise ValueError if the SQL is not a single safe SELECT on the views."""
    if not re.match(r"^\s*(SELECT|WITH)\b", sql, re.I):
        raise ValueError("Only SELECT statements are allowed.")
    if ";" in sql:
        raise ValueError("Only one statement is allowed.")
    if FORBIDDEN.search(sql):
        raise ValueError("The query contains a forbidden keyword.")
    used = {t.upper().split(".")[-1]
            for t in re.findall(r"\b(?:FROM|JOIN)\s+([A-Za-z_][\w.$#]*)", sql, re.I)}
    ctes = {c.upper() for c in re.findall(r"\b([A-Za-z_]\w*)\s+AS\s*\(", sql, re.I)}
    bad = used - set(ALLOWED_VIEWS) - ctes
    if bad:
        raise ValueError("Not allowed to read: " + ", ".join(sorted(bad)))
    return sql


def run_sql(sql):
    sql = check_sql(sql)
    with _connect() as con:
        cur = con.cursor()
        cur.execute(f"SELECT * FROM ({sql}) FETCH FIRST {MAX_ROWS} ROWS ONLY")
        cols = [d[0].lower() for d in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)


def _numbers(text):
    """All numbers written in a text, e.g. '1,234.5' -> 1234.5"""
    out = []
    for n in re.findall(r"-?\d[\d,]*(?:\.\d+)?|-?\.\d+", str(text)):
        try:
            out.append(float(n.replace(",", "")))
        except ValueError:
            pass
    return out


def _rows_as_text(rows, limit=10):
    lines = []
    for i, r in enumerate(rows.head(limit).itertuples(index=False), 1):
        lines.append(f"row {i}: " + "; ".join(f"{c} = {v}" for c, v in zip(rows.columns, r)))
    return "\n".join(lines)


def _answer_is_grounded(answer, rows, question):
    """True when every number in the answer comes from the data rows or
    from the question (allowing for rounding)."""
    allowed = [n for v in rows.to_numpy().ravel() for n in _numbers(v)] + _numbers(question)
    # a number is accepted if it equals a data value, or that value
    # rounded to 0, 1 or 2 decimals (e.g. 15.443 may be written 15.4)
    ok = {round(a, d) for a in allowed for d in (0, 1, 2)} | set(allowed)
    for n in _numbers(answer):
        if not any(abs(n - a) < 1e-9 for a in ok):
            return False
    return True


def ask(question, schema=None):
    """Returns dict(answer, sql, rows, checked)."""
    schema = schema or schema_text()
    system = (
        "You translate questions about remittance prices into ONE Oracle SQL SELECT statement.\n"
        f"You may ONLY use these views (always write the owner {OWNER}.):\n{schema}\n{GLOSSARY}\n{EXAMPLES}\n"
        "Rules: Oracle syntax only (use FETCH FIRST n ROWS ONLY, never LIMIT). No semicolon. "
        "Use only columns listed above; do not invent functions. "
        "Return only the SQL inside ```sql ``` and nothing else."
    )
    messages = [{"role": "system", "content": system}, {"role": "user", "content": question}]

    sql, rows, last_error = None, None, None
    for _attempt in range(3):           # up to 2 retries, giving the model the error
        sql = _extract_sql(_ollama(messages))
        try:
            rows = run_sql(sql)
            break
        except (ValueError, oracledb.DatabaseError) as exc:
            last_error = str(exc).split("\n")[0]
            messages += [{"role": "assistant", "content": f"```sql\n{sql}\n```"},
                         {"role": "user", "content": f"That failed: {last_error}. "
                                                     "Write a corrected query using only the listed views and columns."}]
    if rows is None:
        return {"answer": f"I could not build a valid query for this question ({last_error}).",
                "sql": sql, "rows": pd.DataFrame(), "checked": True}

    if rows.empty:
        return {"answer": "The data in this system does not contain an answer to that question.",
                "sql": sql, "rows": rows, "checked": True}

    answer = _ollama([
        {"role": "system", "content":
            "The data rows below were selected from the database specifically to answer the question, so treat them as the answer. "
            "Answer the user's question using ONLY these rows. Copy numbers exactly as they appear. "
            "A column like rows_rejected or quotes is already a count - report its value, do not count rows. "
            "If the rows do not answer the question, say so. Never add facts that are not in the rows. "
            "Costs are percentages of the amount sent. Answer in 2-4 sentences."},
        {"role": "user", "content": f"Question: {question}\n\nData rows:\n{_rows_as_text(rows)}"},
    ]).strip()

    # Safety net against invented information: if the answer contains a
    # number that is not in the data, show the data itself instead.
    if not _answer_is_grounded(answer, rows, question):
        answer = "From the data: " + " | ".join(
            "; ".join(f"{c} = {v}" for c, v in zip(rows.columns, r))
            for r in rows.head(5).itertuples(index=False))
        return {"answer": answer, "sql": sql, "rows": rows, "checked": False}
    return {"answer": answer, "sql": sql, "rows": rows, "checked": True}
