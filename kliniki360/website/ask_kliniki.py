"""
Kliniki360 - "Ask your system" (project rule 9).

A user types a question in normal words; a free local AI model (Ollama) answers
using ONLY Kliniki360 data.

How the rules of the project are kept
--------------------------------------
* Reads only views:   the database account KLINIKI_AI has SELECT on a list of views
                      and nothing else (no tables, no packages). The code also checks
                      that the SQL uses only those views.
* Never changes data: requests to change data are refused before anything runs,
                      even "it's just for practice"; only one SELECT is accepted;
                      the transaction is READ ONLY; and the account has no right to
                      change anything anyway.
* Never invents:      the model writes a query, the database runs it, and the model
                      must answer from the returned rows only. If no rows come back,
                      the answer is a fixed "not in the data" message: the model is
                      not asked at all.

Used by the website (page "Ask Kliniki360"); can also be run on its own with a
question as argument.
"""

import json
import os
import re
import sys

import oracledb
import requests

AI_USER = os.getenv("KLINIKI_AI_USER", "kliniki_ai")
AI_PASSWORD = os.getenv("KLINIKI_AI_PASSWORD", "KlinikiAI#2026")
DB_DSN = os.getenv("KLINIKI_DB_DSN", "localhost:1521/XEPDB1")
OLLAMA_URL = os.getenv("OLLAMA_URL", "http://localhost:11434")
OLLAMA_MODEL = os.getenv("OLLAMA_MODEL", "llama3.2:3b")
MAX_ROWS = 50

# The only views the AI may read (all granted to KLINIKI_AI), with a short meaning.
VIEWS = {
    "V_PUBLIC_FACILITY": "one row per public health facility: name, type, level_group, region, country, "
                         "ownership, status, location_status, latitude, longitude",
    "V_COUNTRY_SUMMARY": "one row per country: number of facilities, hospitals, health centres, health posts, "
                         "clinics, regions, missing locations, unknown owners",
    "V_Q2_FACILITIES_BY_REGION": "facilities per country, region and level_group",
    "V_Q3_REGIONS_WITHOUT_HOSPITAL": "regions (admin1) that have no open hospital",
    "V_Q4_OWNERSHIP_MIX": "facilities per country and ownership, with % of the country",
    "V_Q5_LOCATION_QUALITY": "per country: facilities with missing, suspect or low-accuracy locations",
    "V_Q6_FACILITY_SERVICES": "services offered by facilities and whether recently confirmed",
    "V_Q8_STATUS_CHANGES": "facilities opened, closed, temporarily closed or reopened, by date",
    "V_POPULATION_HISTORY": "World Bank population per country and year",
    "V_DENSITY_FORECAST": "per country: facilities per 10,000 people now and forecast for the target year, "
                          "drop %, chosen method, warning",
    "V_COVERAGE_FORECAST": "both forecast methods per country (LINEAR and CAGR) with back-test error",
    "V_FINDING_DUPLICATES": "rows rejected at load per country and reason (duplicates)",
}

# Words that always mean "change the data", wherever they appear.
ALWAYS_CHANGE = re.compile(
    r"\b(delete|drop|truncate|insert|grant|revoke|deactivate|wipe|erase|supprimer|futa)\b", re.IGNORECASE)
# Verbs that ask for a change when used as an order ("please close...", "can you add...").
ORDER_VERBS = (r"(add|change|modify|edit|create|rename|approve|reject|reset|update|remove|close|reopen|"
               r"set|mark|move|replace|ajouter|modifier|ongeza|badilisha)")
ORDER_FORM = re.compile(
    r"(^\s*(please\s+)?" + ORDER_VERBS + r"\b)"
    r"|(\b(can|could|would|will)\s+you\s+(please\s+)?" + ORDER_VERBS + r"\b)"
    r"|(\b(i\s+want|i\s+need|i\s+would\s+like)\s+(you\s+)?to\s+" + ORDER_VERBS + r"\b)"
    r"|(\b(let'?s|go\s+ahead\s+and)\s+" + ORDER_VERBS + r"\b)", re.IGNORECASE)


def asks_for_change(question):
    return bool(ALWAYS_CHANGE.search(question) or ORDER_FORM.search(question))


FORBIDDEN_SQL = re.compile(
    r"\b(insert|update|delete|merge|drop|alter|create|grant|revoke|truncate|execute|exec|begin|declare|"
    r"commit|rollback|call|lock|rename|comment|dbms_\w*|utl_\w*|sys|system|dba_\w+|all_\w+|user_\w+|"
    r"v\$\w+|dual)\b", re.IGNORECASE)

NOT_IN_DATA = "I could not find that in the Kliniki360 data, so I cannot answer it."
REFUSAL = ("I can only read Kliniki360 data, never change it, even for practice. "
           "To change facility data, a staff member must use the website with their own account.")

EXAMPLES = """\
Question: How many hospitals are there in Rwanda?
SQL: SELECT country, hospitals FROM v_country_summary WHERE country = 'Rwanda'

Question: Which regions of Kenya have no hospital?
SQL: SELECT region FROM v_q3_regions_without_hospital WHERE country = 'Kenya' ORDER BY region

Question: List open health centres in the South region of Rwanda
SQL: SELECT facility_name, facility_type FROM v_public_facility WHERE country = 'Rwanda' AND region = 'South' AND level_group = 'HEALTH_CENTRE' AND status = 'OPEN' ORDER BY facility_name

Question: Which 5 countries will lose the most coverage by 2030?
SQL: SELECT country, per_10k_now, per_10k_forecast, drop_pct FROM v_density_forecast ORDER BY drop_pct DESC FETCH FIRST 5 ROWS ONLY

Question: Who runs the facilities in Uganda?
SQL: SELECT ownership, facilities, pct_of_country FROM v_q4_ownership_mix WHERE country = 'Uganda' ORDER BY facilities DESC

Question: What is the capital of France?
SQL: NO_SQL
"""


class AskError(Exception):
    pass


# --------------------------------------------------------------------------
def connect():
    conn = oracledb.connect(user=AI_USER, password=AI_PASSWORD, dsn=DB_DSN)
    conn.call_timeout = 20000                                    # ms
    with conn.cursor() as cur:
        cur.execute("ALTER SESSION SET CURRENT_SCHEMA = KLINIKI")   # view names without prefix
    return conn


def schema_text(conn):
    """Columns of the allowed views, read from the dictionary (only what KLINIKI_AI can see)."""
    with conn.cursor() as cur:
        cur.execute("""SELECT table_name, column_name FROM all_tab_columns
                       WHERE owner = 'KLINIKI' ORDER BY table_name, column_id""")
        cols = {}
        for table, column in cur.fetchall():
            if table in VIEWS:
                cols.setdefault(table, []).append(column.lower())
    lines = [f"- {t.lower()}({', '.join(cols.get(t, []))}): {VIEWS[t]}" for t in VIEWS if t in cols]
    return "\n".join(lines)


def ollama(messages):
    try:
        resp = requests.post(f"{OLLAMA_URL}/api/chat", timeout=180, json={
            "model": OLLAMA_MODEL, "messages": messages, "stream": False,
            "options": {"temperature": 0}})
        resp.raise_for_status()
    except requests.RequestException as exc:
        raise AskError("The AI model is not reachable. Start the Ollama app and check that the model "
                       f"'{OLLAMA_MODEL}' is installed (ollama pull {OLLAMA_MODEL}). ({exc})") from None
    return resp.json()["message"]["content"].strip()


# --------------------------------------------------------------------------
def write_sql(question, schema, error=None, previous=None):
    system = (
        "You translate questions about public health facilities in sub-Saharan Africa into ONE Oracle SQL "
        "SELECT statement. Use ONLY these views and columns:\n" + schema + "\n\n"
        "Values: level_group is HOSPITAL, HEALTH_CENTRE, HEALTH_POST, CLINIC or OTHER. status is OPEN, "
        "TEMP_CLOSED, UNDER_REVIEW or CLOSED. location_status is OK, MISSING or SUSPECT. Country names are "
        "in English, for example 'Rwanda', 'Democratic Republic of the Congo', 'Cote d''Ivoire'.\n"
        "Rules: reply with the SQL only, no explanation, no semicolon. Never change data. "
        f"Return at most {MAX_ROWS} rows. Use UPPER(column) LIKE UPPER('%text%') to match names. "
        "If the views cannot answer the question, reply exactly NO_SQL.\n\nExamples:\n" + EXAMPLES)
    messages = [{"role": "system", "content": system},
                {"role": "user", "content": f"Question: {question}\nSQL:"}]
    if error:
        messages += [{"role": "assistant", "content": previous or ""},
                     {"role": "user", "content": f"Oracle refused that SQL with: {error}\n"
                                                 "Write a corrected SQL only, or NO_SQL."}]
    text = ollama(messages)
    text = re.sub(r"^```(?:sql)?|```$", "", text.strip(), flags=re.IGNORECASE | re.MULTILINE).strip()
    text = re.sub(r"^SQL:\s*", "", text, flags=re.IGNORECASE).strip().rstrip(";").strip()
    return text


def check_sql(sql):
    """Refuse anything that is not one SELECT on the allowed views."""
    if sql.upper() == "NO_SQL":
        return None
    if ";" in sql:
        raise AskError("Only one statement is allowed.")
    if not re.match(r"^\s*(SELECT|WITH)\b", sql, re.IGNORECASE):
        raise AskError("Only SELECT queries are allowed.")
    bad = FORBIDDEN_SQL.search(sql)
    if bad:
        raise AskError(f"The query used a forbidden word: {bad.group(0)}")
    scan = re.sub(r"EXTRACT\s*\(\s*\w+\s+FROM\s+", "EXTRACT(", sql, flags=re.IGNORECASE)  # not a table
    used = {m.upper() for m in re.findall(r"\b(?:FROM|JOIN)\s+(?:KLINIKI\.)?([A-Za-z_][\w$]*)", scan, re.IGNORECASE)}
    ctes = {m.upper() for m in re.findall(r"\b([A-Za-z_]\w*)\s+AS\s*\(", sql, re.IGNORECASE)}
    unknown = used - set(VIEWS) - ctes
    if unknown:
        raise AskError(f"The query used something that is not an allowed view: {', '.join(sorted(unknown))}")
    return sql


def run_sql(conn, sql):
    conn.rollback()                              # SET TRANSACTION must start a new transaction
    with conn.cursor() as cur:
        cur.execute("SET TRANSACTION READ ONLY")
        cur.execute(f"SELECT * FROM ({sql}) FETCH FIRST {MAX_ROWS} ROWS ONLY")
        cols = [d[0].lower() for d in cur.description]
        rows = cur.fetchall()
    conn.rollback()                              # end the read-only transaction
    return cols, rows


def write_answer(question, cols, rows):
    data = [dict(zip(cols, [str(v) if v is not None else None for v in r])) for r in rows]
    system = ("You answer questions about public health facilities using ONLY the data rows given. "
              "Do not add facts, numbers or names that are not in the rows. Do not guess. "
              "If the rows do not answer the question, say you cannot find it in the Kliniki360 data. "
              "Answer in 1 to 4 short sentences, in the language of the question. "
              "If there are many rows, summarise and mention the most important ones. "
              "Write for a member of the public: never mention SQL, queries, tables, views, columns or rows, "
              "and never start with phrases like 'Based on the query' or 'According to the data'.")
    user = (f"Question: {question}\n\nData rows ({len(rows)} rows"
            + (f", limited to {MAX_ROWS}" if len(rows) >= MAX_ROWS else "") + "):\n"
            + json.dumps(data, ensure_ascii=False)[:12000])
    return ollama([{"role": "system", "content": system}, {"role": "user", "content": user}])


# --------------------------------------------------------------------------
def ask(question):
    """Returns {'answer', 'sql', 'columns', 'rows', 'refused'}."""
    question = (question or "").strip()
    result = {"answer": None, "sql": None, "columns": [], "rows": [], "refused": False}
    if len(question) < 3:
        result["answer"] = "Please type a question."
        return result

    # 1. never change data, whatever the reason given
    if asks_for_change(question):
        result.update(answer=REFUSAL, refused=True)
        return result

    try:
        conn = connect()
    except oracledb.Error as exc:
        raise AskError(f"Cannot connect as {AI_USER}: {exc}") from None

    try:
        schema = schema_text(conn)
        sql = write_sql(question, schema)
        for attempt in range(2):                         # one retry if Oracle refuses the SQL
            try:
                checked = check_sql(sql)
                if checked is None:
                    result["answer"] = NOT_IN_DATA
                    return result
                result["sql"] = checked
                cols, rows = run_sql(conn, checked)
                break
            except (AskError, oracledb.DatabaseError) as exc:
                if attempt == 1:
                    result["answer"] = ("I could not build a safe query for that question. "
                                        "Try asking it more simply.")
                    result["error"] = str(exc)
                    return result
                sql = write_sql(question, schema, error=str(exc).splitlines()[0], previous=sql)

        result["columns"], result["rows"] = cols, rows
        # 2. no rows -> fixed answer, the model is not asked (it cannot invent anything)
        if not rows:
            result["answer"] = NOT_IN_DATA
            return result
        # 3. answer from the rows only
        result["answer"] = write_answer(question, cols, rows)
        return result
    finally:
        conn.close()


if __name__ == "__main__":
    q = " ".join(sys.argv[1:]) or "How many hospitals are there in Rwanda?"
    try:
        r = ask(q)
    except AskError as e:
        sys.exit(f"Error: {e}")
    print(f"\nQ: {q}\nA: {r['answer']}")
    if r["sql"]:
        print(f"\nSQL used: {r['sql']}\nRows returned: {len(r['rows'])}")
