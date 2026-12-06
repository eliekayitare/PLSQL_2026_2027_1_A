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
- corridor_code = sending country ISO3 + receiving country ISO3, e.g. GBRRWA = United Kingdom -> Rwanda,
  RWAKEN = Rwanda -> Kenya, CANRWA, KENRWA, TZARWA. Country codes: RWA Rwanda, KEN Kenya, UGA Uganda,
  TZA Tanzania, BDI Burundi, GBR United Kingdom, CAN Canada, USA United States.
- total cost % = fee as % of amount + FX margin %. It is the cost of sending about USD 200.
- is_rwanda_corridor = 'Y' for the 5 Rwanda corridors. is_east_africa = 'Y' for East African corridors.
- channel values: CASH, BANK, MOBILE_MONEY, CARD, OTHER.
- period_code looks like 2025_3Q. cost_flag values: NORMAL, HIGH_COST, PROMO.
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
    m = re.search(r"```(?:sql)?\s*(.*?)```", text, re.S | re.I)
    sql = (m.group(1) if m else text).strip().rstrip(";").strip()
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


def ask(question, schema=None):
    """Returns dict(answer, sql, rows)."""
    schema = schema or schema_text()
    system = (
        "You translate questions about remittance prices into ONE Oracle SQL SELECT statement.\n"
        f"You may ONLY use these views (always write the owner {OWNER}.):\n{schema}\n{GLOSSARY}\n"
        "Rules: Oracle syntax only (use FETCH FIRST n ROWS ONLY, never LIMIT). No semicolon. "
        "Text values are case-sensitive, use UPPER() when comparing names. "
        "Return only the SQL inside ```sql ``` and nothing else."
    )
    messages = [{"role": "system", "content": system}, {"role": "user", "content": question}]

    sql, rows, last_error = None, None, None
    for _attempt in range(2):           # one retry with the error message
        sql = _extract_sql(_ollama(messages))
        try:
            rows = run_sql(sql)
            break
        except (ValueError, oracledb.DatabaseError) as exc:
            last_error = str(exc).split("\n")[0]
            messages += [{"role": "assistant", "content": f"```sql\n{sql}\n```"},
                         {"role": "user", "content": f"That failed: {last_error}. Write a corrected query."}]
    if rows is None:
        return {"answer": f"I could not build a valid query for this question ({last_error}).",
                "sql": sql, "rows": pd.DataFrame()}

    if rows.empty:
        return {"answer": "The data in this system does not contain an answer to that question.",
                "sql": sql, "rows": rows}

    answer = _ollama([
        {"role": "system", "content":
            "Answer the user's question using ONLY the data rows given. Quote the numbers exactly. "
            "If the rows do not answer the question, say so. Never add facts that are not in the rows. "
            "Costs are percentages of the amount sent. Answer in 2-5 sentences."},
        {"role": "user", "content": f"Question: {question}\n\nData rows (from SQL: {sql}):\n"
                                    f"{rows.to_csv(index=False)}"},
    ])
    return {"answer": answer.strip(), "sql": sql, "rows": rows}
