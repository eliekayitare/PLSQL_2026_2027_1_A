"""Phase 7 Part C: the ColdChain AI assistant (reads the database, never writes).

Flow for every question:
  1. Ask the LLM to turn the question into ONE Oracle SELECT on the v_ai_* views
     (or to say it cannot be answered from those views).
  2. Check the SQL ourselves (SELECT only, v_ai_ views only), then run it as the
     read-only database user AI_READER.
  3. Give the returned rows to the LLM and ask it to explain them in plain English,
     using ONLY those rows.
If the data is not in the views the answer is always: "I don't have that data."

Run:  python python/chatbot.py          (type questions, empty line to quit)
      python python/chatbot.py --selftest   (proves AI_READER is read-only)
"""
import os, re, sys, json, time, urllib.request, urllib.error
import oracledb
from dotenv import load_dotenv

load_dotenv()
NO_DATA = "I don't have that data."
MAX_ROWS = 50

# ---------------------------------------------------------------- database ---
def connect():
    # NOTE: this is the READ-ONLY user, not the owner 'coldchain'.
    return oracledb.connect(
        user=os.getenv("AI_DB_USER", "ai_reader"),
        password=os.getenv("AI_DB_PASSWORD", "AiReader#2026"),
        dsn=os.getenv("DB_DSN", "localhost:1521/XEPDB1"),
    )

def schema_text(conn):
    """Describes the views to the LLM. Read from the database, not typed by hand."""
    cur = conn.cursor()
    cur.execute("""SELECT table_name, column_name, data_type
                   FROM all_tab_columns
                   WHERE owner = 'COLDCHAIN' AND table_name LIKE 'V\\_AI\\_%' ESCAPE '\\'
                   ORDER BY table_name, column_id""")
    views = {}
    for t, c, d in cur:
        views.setdefault(t.lower(), []).append(f"{c.lower()} ({d.lower()})")
    return "\n".join(f"coldchain.{v}({', '.join(cols)})" for v, cols in views.items())

GLOSSARY = """Meaning of the data:
- Produce: MILK (max 4 C), FISH (max 2 C), TOMATOES (max 13 C). A reading above the limit is a breach (is_breach = 'Y').
- Batch status: AT_FARM -> IN_TRANSIT -> AT_MARKET -> CLOSED or SPOILED. is_spoiled = 'Y' means the batch was flagged as spoiled.
- stage in readings: FARM, TRANSIT, MARKET. Handlers are farmers, transporters and market agents (usernames).
- compliance score_pct below 70 means the handler is flagged (needs_review = 'Y').
- The weather views (q3, q5) cover districts Kigali, Musanze, Rubavu, Nyagatare for 2024-2025; q5 is the predicted temperature for the next day.
- v_ai_q5_prediction holds ONE row per district: the predicted temperature for 'the next day' after the last day of weather data (column target_date). For any question about tomorrow, the next day or the forecast, read that view and do NOT filter on target_date or SYSDATE. Columns: best_method, predicted_temp_c, risk_level, advice.
- Quantities: the column quantity_kg is in liters for MILK and in kilograms for FISH and TOMATOES. Always say liters for milk.
- All temperatures are in degrees Celsius."""

# --------------------------------------------------------------------- LLM ---
def llm(prompt, want_json=False):
    key = os.getenv("LLM_API_KEY", "").strip()
    model = os.getenv("LLM_MODEL", "gemini-3.5-flash-lite").strip()
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
    body = {"contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {"temperature": 0, "maxOutputTokens": 2048}}
    if want_json:
        body["generationConfig"]["responseMimeType"] = "application/json"
    req = urllib.request.Request(url, data=json.dumps(body).encode(), headers={
        "Content-Type": "application/json", "x-goog-api-key": key})
    for attempt in range(3):                       # retry when Google is busy
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                data = json.load(r)
            cand = data["candidates"][0]
            text = cand["content"]["parts"][0]["text"].strip()
            if cand.get("finishReason", "STOP") != "STOP" and attempt < 2:
                time.sleep(2); continue          # reply was cut off: ask again
            return text
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 503) and attempt < 2:
                time.sleep(3 * (attempt + 1)); continue
            raise RuntimeError(f"LLM error {e.code}: {e.read().decode()[:300]}")

# ------------------------------------------------------------ SQL checking ---
FORBIDDEN = re.compile(r"\b(insert|update|delete|merge|drop|alter|create|grant|revoke|truncate|"
                       r"execute|call|begin|declare|commit|rollback|dbms_\w+|utl_\w+)\b", re.I)

def check_sql(sql):
    """Our own safety check (the database privileges are the second, stronger lock)."""
    s = sql.strip().rstrip(";").strip()
    if ";" in s:
        raise ValueError("only one statement is allowed")
    if not re.match(r"(select|with)\b", s, re.I):
        raise ValueError("only SELECT statements are allowed")
    if FORBIDDEN.search(s):
        raise ValueError("the statement contains a forbidden word")
    if "v_ai_" not in s.lower():
        raise ValueError("the statement must read the v_ai_ views")
    # always use the owner prefix
    return re.sub(r"(?<!coldchain\.)\bv_ai_", "coldchain.v_ai_", s, flags=re.I)

# ------------------------------------------------------------------ the bot --
def ask(question, conn=None, schema=None):
    """Returns a dict: answer (text), sql (or None), rows (list), columns (list)."""
    own = conn is None
    conn = conn or connect()
    schema = schema or schema_text(conn)
    try:
        plan = llm(f"""You turn questions about a cold-chain produce database into one Oracle SQL SELECT.
You may ONLY use these views:
{schema}

{GLOSSARY}

Rules:
- Oracle SQL syntax. Do not end with a semicolon. Use FETCH FIRST n ROWS ONLY, never LIMIT.
- Only SELECT. Always write the view names with the prefix coldchain.
- Always select the name AND the number you ranked, counted or compared (for example produce_name and breach_pct), never just a name.
- For prediction questions also select risk_level and advice.
- For "how many" questions use COUNT(*) with a clear column alias.
- If the question cannot be answered from these views (for example prices, weather forecasts beyond the data, people's private details, opinions, other topics), set can_answer to false.
Return JSON only: {{"can_answer": true or false, "sql": "..."}}

Question: {question}""", want_json=True)
        try:
            plan = json.loads(plan)
        except json.JSONDecodeError:
            return {"answer": NO_DATA, "sql": None, "rows": [], "columns": []}
        if not plan.get("can_answer") or not plan.get("sql"):
            return {"answer": NO_DATA, "sql": None, "rows": [], "columns": []}

        try:
            sql = check_sql(plan["sql"])
            cur = conn.cursor()
            cur.execute(f"SELECT * FROM ({sql}) FETCH FIRST {MAX_ROWS} ROWS ONLY")
            cols = [d[0].lower() for d in cur.description]
            rows = cur.fetchall()
        except (ValueError, oracledb.Error) as e:
            return {"answer": NO_DATA, "sql": plan.get("sql"), "rows": [], "columns": [],
                    "error": str(e)}
        if not rows:
            return {"answer": "The database has no matching records for that question.",
                    "sql": sql, "rows": [], "columns": cols}

        table = "\n".join([" | ".join(cols)] + [" | ".join(str(v) for v in r) for r in rows])
        answer = llm(f"""The rows below are the database's answer to the question.
Write a clear, short English answer from them. Quote the numbers exactly as given.
Do not add facts that are not in the rows. Do not mention SQL or views.

Question: {question}

Rows:
{table}""")
        return {"answer": answer, "sql": sql, "rows": rows, "columns": cols}
    finally:
        if own:
            conn.close()

# ---------------------------------------------------------------- self test --
def selftest():
    conn = connect()
    cur = conn.cursor()
    tests = [
        ("read a v_ai view",        "SELECT COUNT(*) FROM coldchain.v_ai_batches", True),
        ("read the real table",      "SELECT COUNT(*) FROM coldchain.batches", False),
        ("read the audit log",       "SELECT COUNT(*) FROM coldchain.audit_log", False),
        ("delete through a view",    "DELETE FROM coldchain.v_ai_alerts", False),
    ]
    ok_all = True
    for name, sql, should_work in tests:
        try:
            cur.execute(sql)
            worked = True
        except oracledb.Error as e:
            worked, msg = False, str(e).splitlines()[0]
        good = (worked == should_work)
        ok_all &= good
        print(("PASS" if good else "FAIL"), "-", name, "" if worked else f"({msg})")
    conn.rollback(); conn.close()
    print("\nAI_READER is read-only." if ok_all else "\nPROBLEM: check the grants.")

if __name__ == "__main__":
    if "--selftest" in sys.argv:
        selftest(); sys.exit()
    conn = connect(); schema = schema_text(conn)
    print("ColdChain assistant (reads the database only). Empty line to quit.\n")
    while True:
        q = input("You: ").strip()
        if not q:
            break
        r = ask(q, conn, schema)
        print("\nAssistant:", r["answer"])
        if r.get("sql"):
            print("   [SQL used]", r["sql"])
        if r.get("error"):
            print("   [note]", r["error"])
        print()
    conn.close()
