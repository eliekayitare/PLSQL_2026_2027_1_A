import re, json, getpass
import requests, oracledb
from flask import Flask, request, jsonify

# connection: the password is typed in the terminal, never stored in the file
ai_conn = oracledb.connect(user="ai_reader", password=getpass.getpass("ai_reader password: "),
                           dsn="localhost:1521/XEPDB1")
ai_conn.call_timeout = 15000

OLLAMA_URL = "http://localhost:11434/api/chat"
MODEL = "qwen2.5-coder:3b"

def llm(system, user):
    r = requests.post(OLLAMA_URL, timeout=300, json={
        "model": MODEL, "stream": False, "options": {"temperature": 0},
        "messages": [{"role": "system", "content": system},
                     {"role": "user", "content": user}]})
    r.raise_for_status()
    return r.json()["message"]["content"]

meaning = {
    "V_LOAN_DETAIL": "one row per loan. source is IMPORTED (history) or SYSTEM (made in the app). "
                     "loan_weekday is an English day name, loan_dow_no 0=Monday, in_exam_period is 1 or 0.",
    "V_DEMAND_BY_WEEKDAY": "loans per weekday with percent share.",
    "V_DEMAND_BY_HOUR": "loans per hour of the day with percent share.",
    "V_EXAM_VS_NORMAL": "loans per borrowing day in 'Exam period' versus 'Normal period'.",
    "V_TOP_BOOKS": "books ranked by number of loans (rank_no 1 is the most borrowed).",
    "V_OVERDUE_LOANS": "loans overdue right now, with days_overdue and fine_so_far.",
    "V_MONTHLY_LOANS": "loans per month.",
    "V_FORECAST": "saved forecasts of next month's loans.",
}
cur = ai_conn.cursor()
cur.execute("""select table_name, column_name, data_type from all_tab_columns
               where owner = 'CAMPUS_LIB' order by table_name, column_id""")
cols_of = {}
for t, c, d in cur.fetchall():
    cols_of.setdefault(t, []).append(f"{c.lower()} ({d.lower()})")
ALLOWED = set(cols_of)

schema_text = "\n".join(
    f"campus_lib.{t.lower()}: {meaning.get(t, '')}\n  columns: {', '.join(cs)}"
    for t, cs in cols_of.items())

SQL_SYSTEM = f"""You write Oracle SQL for a campus library database.
Reply with ONE SELECT statement only: no explanation, no markdown.
Use only these views, always written with the campus_lib. prefix:
{schema_text}
Use FETCH FIRST n ROWS ONLY to limit rows (never LIMIT). Do not invent columns.
If the question cannot be answered from these views, reply exactly: CANNOT_ANSWER
Extra rules:
- v_exam_vs_normal has one row per period type. To compare exam and normal periods, use SELECT * FROM campus_lib.v_exam_vs_normal. Never add its rows together.
- v_top_books: use ORDER BY rank_no.
Example:
Question: How much busier are exam periods than normal periods?
SQL: SELECT * FROM campus_lib.v_exam_vs_normal
"""

ANSWER_SYSTEM = """You answer a question using ONLY the data rows you are given.
Never use outside knowledge and never invent numbers or names.
Read every row separately and quote each row's own numbers exactly. Do not merge or average rows.
If you compare two rows, calculate the difference from the two numbers shown.
If there are no rows, say that no matching data was found.
Answer in one to three short sentences."""

FORBIDDEN = (r"\b(insert|update|delete|merge|drop|alter|create|truncate|grant|revoke|"
             r"execute|exec|call|begin|declare|commit|rollback|lock|dual)\b|dbms_|utl_")

def check_sql(sql):
    sql = sql.strip().rstrip(";").strip()
    if ";" in sql:
        raise ValueError("only one statement is allowed")
    if not re.match(r"(?is)\s*(select|with)\b", sql):
        raise ValueError("only SELECT queries are allowed")
    if re.search(FORBIDDEN, sql, re.I):
        raise ValueError("it contains a forbidden keyword")
    for v in ALLOWED:
        sql = re.sub(rf"(?i)(?<![\w.]){v}\b", f"campus_lib.{v.lower()}", sql)
    scan = re.sub(r"(?is)\b(?:extract|trim)\s*\((?:[^()]|\([^()]*\))*\)", " ", sql)
    for name in re.findall(r'(?i)\b(?:from|join)\s+([\w.$"]+)', scan):
        owner, _, view = name.replace('"', "").upper().rpartition(".")
        if owner != "CAMPUS_LIB" or view not in ALLOWED:
            raise ValueError(f"'{name}' is not an approved view")
    return sql

def ask(question):
    raw = llm(SQL_SYSTEM, question)
    sql = re.sub(r"^```[a-z]*\s*|\s*```$", "", raw.strip(), flags=re.I)
    if sql.upper().startswith("CANNOT_ANSWER"):
        return {"status": "refused", "answer": "I can't answer that from the data in my views."}
    try:
        sql = check_sql(sql)
    except ValueError as e:
        return {"status": "blocked", "answer": f"Blocked: {e}.", "sql": sql}
    try:
        c = ai_conn.cursor()
        c.execute(sql)
        names = [d[0].lower() for d in c.description]
        rows = c.fetchmany(50)
    except oracledb.DatabaseError as e:
        return {"status": "error", "answer": f"The query failed: {e}", "sql": sql}
    payload = f"Question: {question}\nColumns: {names}\nRows: {json.dumps(rows, default=str)}"
    return {"status": "ok", "sql": sql, "columns": names,
            "rows": [[str(v) for v in r] for r in rows],
            "answer": llm(ANSWER_SYSTEM, payload).strip()}

PAGE = """<!doctype html><html><head><meta charset="utf-8"><title>Ask the library</title>
<style>
 body{font-family:Arial,sans-serif;max-width:820px;margin:30px auto;padding:0 16px;color:#222}
 h1{font-size:22px} input{width:72%;padding:9px;font-size:15px} button{padding:9px 16px;font-size:15px}
 .box{border:1px solid #ccd;border-radius:6px;padding:12px;margin-top:14px;background:#f7f9fc}
 .answer{font-size:17px} .refused,.blocked,.error{border-color:#c66;background:#fdf2f2}
 pre{background:#eef1f6;padding:8px;overflow:auto} table{border-collapse:collapse;margin-top:8px}
 td,th{border:1px solid #bbb;padding:4px 9px;font-size:14px} th{background:#e3e8f0}
 small{color:#666}
</style></head><body>
<h1>Ask the library system</h1>
<p><small>Read-only: this assistant can only read 8 views and can never change data.</small></p>
<input id="q" placeholder="e.g. Which weekday has the most loans?" onkeydown="if(event.key==='Enter')go()">
<button onclick="go()">Ask</button>
<div id="out"></div>
<script>
function el(tag, cls, text){var e=document.createElement(tag); if(cls)e.className=cls; if(text!==undefined)e.textContent=text; return e;}
async function go(){
  var q=document.getElementById('q').value.trim(); if(!q) return;
  var out=document.getElementById('out'); out.replaceChildren(el('div','box','Thinking... the first question can take a minute.'));
  var r=await fetch('/ask',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({question:q})});
  var d=await r.json(); out.replaceChildren();
  var a=el('div','box answer '+d.status); a.appendChild(el('b',null,'Answer: ')); a.appendChild(document.createTextNode(d.answer)); out.appendChild(a);
  if(d.sql){var s=el('div','box'); s.appendChild(el('b',null,'SQL')); s.appendChild(el('pre',null,d.sql)); out.appendChild(s);}
  if(d.columns){var b=el('div','box'); b.appendChild(el('b',null,'Rows returned: '+d.rows.length));
    var t=el('table'); var h=el('tr'); d.columns.forEach(function(c){h.appendChild(el('th',null,c));}); t.appendChild(h);
    d.rows.forEach(function(row){var tr=el('tr'); row.forEach(function(v){tr.appendChild(el('td',null,v));}); t.appendChild(tr);});
    b.appendChild(t); out.appendChild(b);}
}
</script></body></html>"""

app = Flask(__name__)

@app.get("/")
def home():
    return PAGE

@app.post("/ask")
def ask_route():
    q = (request.get_json() or {}).get("question", "").strip()[:300]
    return jsonify(ask(q) if q else {"status": "error", "answer": "Type a question first."})

if __name__ == "__main__":
    print("Open http://localhost:5000 in your browser")
    app.run(host="127.0.0.1", port=5000)