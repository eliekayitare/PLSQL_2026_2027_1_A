"""Ask the data: a question in normal words -> local Ollama model writes ONE SELECT on the v_ai_* views ->
we validate it -> run it as AI_READER (SELECT on v_ai_* only) -> the model explains the rows.
It must never invent: if the views cannot answer, it says so.

  python python/ask_ai.py "Which blood type is critically low?"
Needs Ollama running (https://ollama.com):  ollama pull llama3.2
"""
import os
import re
import sys
import requests
from db import get_conn

OLLAMA = os.getenv("OLLAMA_URL", "http://localhost:11434/api/chat")
MODEL = os.getenv("OLLAMA_MODEL", "llama3.2")
DEFAULT_TIMEOUT = 120

# I dumped the AI view columns from USER_TAB_COLUMNS and pasted them here.
# If you add a view, update this or the model will hallucinate table names.
SCHEMA = """You write Oracle SQL. You may ONLY query these views (columns in brackets):
v_ai_stock(blood_type, units_available, critical_level, stock_status['OUT_OF_STOCK','CRITICAL','OK'])
v_ai_eligible_donors(blood_type, eligible_donors)   -- donors who can donate this month
v_ai_demand(blood_type, requests, units_requested)  -- hospital requests per blood type
v_ai_expired_last_quarter(blood_type, units_expired)
v_ai_fulfillment_time(urgency['ROUTINE','URGENT','EMERGENCY'], fulfilled_requests, avg_hours)
v_ai_monthly_donations(month_start DATE, abo_group['A','B','AB','O','ALL'], avg_daily_donations, total_donations)  -- real national data
v_ai_yearly_donations(year, abo_group, total_donations, avg_daily_donations)                                  -- real national data
v_ai_weekday_donations(weekday_no[1=Mon..7=Sun], weekday, avg_daily_donations)                                -- real national data
v_ai_group_share(abo_group, total_donations, share_pct)                                                       -- real national data
v_ai_alerts(alert_type, blood_type, message, created_at)
v_ai_forecast(abo_group, forecast_month, predicted_avg_daily, historical_avg_daily, method)
Rules: reply with ONE Oracle SELECT statement and nothing else (no markdown, no semicolon).
Use FETCH FIRST n ROWS ONLY for limits. If the views cannot answer the question, reply exactly: NO_DATA"""

ALLOWED = {"v_ai_stock", "v_ai_eligible_donors", "v_ai_demand", "v_ai_expired_last_quarter",
           "v_ai_fulfillment_time", "v_ai_monthly_donations", "v_ai_yearly_donations",
           "v_ai_weekday_donations", "v_ai_group_share", "v_ai_alerts", "v_ai_forecast"}

# these regexes are ugly but they hold up - don't simplify them unless you re-test every prompt
FORBIDDEN = re.compile(
    r"\b(insert|update|delete|merge|drop|alter|create|grant|truncate|execute|call|begin|declare)\b",
    re.I,
)


def chat(system, user):
    r = requests.post(
        OLLAMA,
        json={
            "model": MODEL,
            "stream": False,
            "options": {"temperature": 0},   # we want determinism, not creativity
            "messages": [
                {"role": "system", "content": system},
                {"role": "user", "content": user},
            ],
        },
        timeout=DEFAULT_TIMEOUT,
    )
    r.raise_for_status()
    return r.json()["message"]["content"].strip()


def safe_select(sql):
    sql = re.sub(r"^```(?:sql)?|```$", "", sql.strip(), flags=re.M).strip().rstrip(";")
    if not re.match(r"^select\b", sql, re.I):
        return None
    if FORBIDDEN.search(sql) or ";" in sql or "--" in sql:
        return None
    tables = set(t.lower() for t in re.findall(r"\b(?:from|join)\s+([a-z_][\w$]*)", sql, re.I))
    return sql if tables and tables <= ALLOWED else None


def _format_rows(cols, rows):
    """Make a pipe-separated text table for the model to read."""
    lines = [" | ".join(cols)]
    for r in rows:
        lines.append(" | ".join(str(v) for v in r))
    return "\n".join(lines)


def ask(question):
    sql = chat(SCHEMA, question)
    if sql.strip().upper().startswith("NO_DATA"):
        return "I don't have that data. I can only answer from the blood bank views in this system.", None
    sql = safe_select(sql)
    if not sql:
        return "I could not turn that into a safe query on my data views, so I won't guess.", None
    conn = get_conn("ai")
    cur = conn.cursor()
    cur.execute(sql)
    cols = [d[0] for d in cur.description]
    rows = cur.fetchmany(50)
    conn.close()
    if not rows:
        return "The data has no rows for that question.", sql
    table = _format_rows(cols, rows)
    answer = chat(
        "Answer the question in 1-3 plain sentences using ONLY the rows given. Do not add facts. "
        "If the rows do not answer it, say you don't have that data.",
        f"Question: {question}\nRows:\n{table}",
    )
    return answer, sql


if __name__ == "__main__":
    a, q = ask(" ".join(sys.argv[1:]) or "Which blood type is critically low?")
    print(a)
    if q:
        print("\n[query]", q)