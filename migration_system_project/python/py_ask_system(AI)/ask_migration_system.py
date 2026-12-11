# ask_migration_system.py: same program as the notebook, to run in a command window.


# ============================================================
# Ask the Migration System in normal words
# ============================================================

# ============================================================
# Step 0: one-time setup on your computer
# ============================================================

# ============================================================
# Step 1: settings
# ============================================================
DB_USER     = "analyst1"            # read-only user: can only read views
DB_PASSWORD = "2026"        # change this to the password you chose
DB_DSN      = "localhost:1521/FREEPDB1"
DB_OWNER    = "PROJECT"             # owner of the views

OLLAMA_URL  = "http://localhost:11434/api/generate"
MODEL       = "llama3.2"            # or "qwen2.5-coder:7b"
MAX_ROWS    = 50                    # never send more than 50 rows to the AI

# ============================================================
# Step 2: connect to Oracle as the read-only user
# ============================================================
import oracledb

connection = oracledb.connect(user=DB_USER, password=DB_PASSWORD, dsn=DB_DSN)
cursor = connection.cursor()
# lets us write view names without "PROJECT." in front (this changes name lookup only, not any right)
cursor.execute(f"ALTER SESSION SET CURRENT_SCHEMA = {DB_OWNER}")

cursor.execute("SELECT USER FROM dual")
print("Connected as:", cursor.fetchone()[0])

# ============================================================
# Step 3: check that Ollama is running
# ============================================================
import requests

reply = requests.get("http://localhost:11434/api/tags", timeout=10)
models = [m["name"] for m in reply.json().get("models", [])]
print("Models installed:", models)

# ============================================================
# Step 4: tell the AI which views exist
# ============================================================
VIEWS = {
    "v_destination_totals": ("country_name, year_value, total_migrants", "migrants living IN a country (all origins, both sexes)"),
    "v_origin_totals":      ("country_name, year_value, total_migrants_abroad", "migrants who left a country (they live in other countries)"),
    "v_migration_routes":   ("origin, destination, year_value, migrants", "migrants from one country living in another (both sexes)"),
    "v_sex_comparison":     ("country_name, year_value, male_migrants, female_migrants, all_migrants, female_pct", "migrants living IN a country, by sex"),
    "v_reject_summary":     ("reject_code, reject_reason, total_rows", "rows that failed data cleaning, and why"),
    "v_arrival_alerts":     ("destination, origin, year_from, year_to, old_value, new_value, increase_pct, status", "big jumps in arrivals"),
}

VIEW_TEXT = "\n".join(f"- {name}({cols})   -- {note}" for name, (cols, note) in VIEWS.items())
print(VIEW_TEXT)

# ============================================================
# Step 5: the safety check and the helper functions
# ============================================================
import re

FORBIDDEN = re.compile(
    r"\b(insert|update|delete|merge|drop|alter|create|truncate|grant|revoke|execute|call|begin|declare|commit|rollback)\b",
    re.IGNORECASE)

def ask_model(prompt):
    # Sends a prompt to the local Ollama model and returns its text. temperature 0 = same question, same answer.
    body = {"model": MODEL, "prompt": prompt, "stream": False, "options": {"temperature": 0}}
    reply = requests.post(OLLAMA_URL, json=body, timeout=300)
    reply.raise_for_status()
    return reply.json()["response"].strip()

def extract_sql(text):
    # The model may wrap the query in ```sql ... ```; remove that.
    text = re.sub(r"```(?:sql)?", "", text, flags=re.IGNORECASE).strip()
    return text.rstrip(";").strip()

def check_sql(sql):
    # SAFETY RULES: one SELECT only, no change words, only our views.
    if ";" in sql:
        raise ValueError("More than one statement is not allowed.")
    if not re.match(r"^select\b", sql, re.IGNORECASE):
        raise ValueError("Only SELECT queries are allowed.")
    if FORBIDDEN.search(sql):
        raise ValueError("The query contains a word that could change data.")
    used = re.findall(r"\b(?:from|join)\s+([A-Za-z_][\w\.]*)", sql, flags=re.IGNORECASE)
    if not used:
        raise ValueError("The query does not read from a view.")
    for name in used:
        short = name.lower().replace(DB_OWNER.lower() + ".", "")
        if short not in VIEWS:
            raise ValueError(f"'{name}' is not one of our views.")
    return sql

def run_sql(sql):
    cursor.execute(sql)
    columns = [c[0] for c in cursor.description]
    rows = cursor.fetchmany(MAX_ROWS)
    return columns, rows

def rows_to_text(columns, rows):
    lines = [" | ".join(columns)]
    for row in rows:
        lines.append(" | ".join(str(v) for v in row))
    return "\n".join(lines)

# ============================================================
# Step 6: the question function
# ============================================================
SQL_PROMPT = '''You write Oracle SQL. Reply with ONE SELECT statement and nothing else.
Rules:
- Use ONLY these views and their columns:
{views}
- Choose the view by the question: "live in / receive / destination / immigrants" -> v_destination_totals;
  "come from / leave / origin / emigrants" -> v_origin_totals; "from X to Y / routes" -> v_migration_routes;
  "male / female / women / men" -> v_sex_comparison; "rejected / cleaning" -> v_reject_summary; "alerts / jumps" -> v_arrival_alerts.
- Always select the name column AND the number column, so the answer can show both.
- Oracle syntax: no LIMIT; use FETCH FIRST n ROWS ONLY. No semicolon at the end. Do not use WITH.
- For a country name write: UPPER(column) LIKE UPPER('%name%')
- The data has only these years: 1990, 1995, 2000, 2005, 2010, 2015, 2020, 2024. If the question says "now" or gives no year, use 2024.
- For "top" or "most" questions use ORDER BY the number DESC and FETCH FIRST 10 ROWS ONLY (or the number asked).
- Never write INSERT, UPDATE, DELETE or any other change.
- If the question cannot be answered from these views, reply exactly: NO_QUERY

Examples:
Question: Which country has the most migrants in 2024?
SQL: SELECT country_name, total_migrants FROM v_destination_totals WHERE year_value = 2024 ORDER BY total_migrants DESC FETCH FIRST 1 ROWS ONLY

Question: Which countries do the most migrants come from?
SQL: SELECT country_name, total_migrants_abroad FROM v_origin_totals WHERE year_value = 2024 ORDER BY total_migrants_abroad DESC FETCH FIRST 10 ROWS ONLY

Question: How many migrants live in Kenya in each year?
SQL: SELECT year_value, total_migrants FROM v_destination_totals WHERE UPPER(country_name) LIKE UPPER('%Kenya%') ORDER BY year_value

Question: What percent of the migrants in Canada are female in 2024?
SQL: SELECT country_name, year_value, female_pct FROM v_sex_comparison WHERE UPPER(country_name) LIKE UPPER('%Canada%') AND year_value = 2024

Question: Show the biggest migration routes in 2024.
SQL: SELECT origin, destination, migrants FROM v_migration_routes WHERE year_value = 2024 ORDER BY migrants DESC FETCH FIRST 10 ROWS ONLY

Question: Why were rows rejected?
SQL: SELECT reject_code, reject_reason, total_rows FROM v_reject_summary ORDER BY total_rows DESC

Question: Which arrival jumps were flagged?
SQL: SELECT destination, origin, year_from, year_to, old_value, new_value, increase_pct FROM v_arrival_alerts WHERE status = 'NEW' ORDER BY increase_pct DESC

{note}Question: {question}
SQL:'''

ANSWER_PROMPT = '''You answer questions about international migration.
Use ONLY the DATA below. Do not add facts from your own memory. Copy numbers exactly as they appear, with no rounding.
If the DATA has rows, use them to answer the question directly.
Reply exactly "I cannot answer this from the project data." only when the DATA is "(no rows)" or has nothing to do with the question.
Answer in at most 3 short sentences.

Question: {question}
Query used: {sql}

DATA:
{data}

Answer:'''

SIMPLE_PROMPT = '''Write ONE short sentence that answers the question, using only the DATA below. Copy the numbers exactly.

Question: {question}

DATA:
{data}

Sentence:'''

def ask(question):
    print("QUESTION:", question)
    note = ""
    sql = ""
    try:
        for attempt in (1, 2):
            # 1. the AI writes a query
            raw = ask_model(SQL_PROMPT.format(views=VIEW_TEXT, question=question, note=note))
            if raw.strip().upper().startswith("NO_QUERY"):
                print("ANSWER : I cannot answer this from the project data.")
                break
            sql = check_sql(extract_sql(raw))          # 2. our safety check
            print("QUERY  :", sql)
            try:
                columns, rows = run_sql(sql)           # 3. run it as the read-only user
            except oracledb.DatabaseError as error:
                message = str(error).splitlines()[0]
                print("DATABASE ERROR:", message)
                if attempt == 2:
                    print("ANSWER : I cannot answer this from the project data.")
                    break
                note = f"Your previous query was: {sql}\nIt failed with: {message}\nWrite a corrected query.\n\n"
                continue                               # try once more with the error message

            data = rows_to_text(columns, rows) if rows else "(no rows)"
            print("DATA   :")
            print(data)
            # 4. the AI explains the rows, nothing else
            answer = ask_model(ANSWER_PROMPT.format(question=question, sql=sql, data=data))
            if rows and "cannot answer" in answer.lower():
                # the small model refused although there are rows: ask again with a simpler instruction
                answer = ask_model(SIMPLE_PROMPT.format(question=question, data=data))
                if "cannot answer" in answer.lower():
                    answer = "(The AI could not phrase it. The result is the data shown above.)"
            print("ANSWER :", answer)
            break
    except ValueError as error:
        print("REFUSED:", error)
    print("-" * 70)

# ============================================================
# Step 7: try some questions
# ============================================================
import sys
if '--examples' in sys.argv:
    ask("Which country has the most migrants in 2024?")
    ask("Which countries do the most migrants come from?")
    ask("How many migrants live in Rwanda in each year?")
    ask("What percent of the migrants in Rwanda are female in 2024?")
    ask("Show the biggest migration routes in 2024.")
    ask("Why were rows rejected?")


# ============================================================
# Step 8: type your own questions (empty line to stop)
# ============================================================
while True:
    question = input("Ask a question (empty to stop): ").strip()
    if not question:
        break
    ask(question)

# ============================================================
# Step 9: proof that the AI can never change data
# ============================================================
# Wall 1: our check
for bad in ["DELETE FROM migrant_stock", "SELECT * FROM migrant_stock", "SELECT 1 FROM dual; DROP TABLE country"]:
    try:
        check_sql(bad)
        print("NOT BLOCKED (this is a problem):", bad)
    except ValueError as error:
        print("Blocked by our check:", bad, "->", error)

# Wall 2: Oracle itself (we skip our check on purpose)
try:
    cursor.execute("DELETE FROM migrant_stock")
    print("PROBLEM: Oracle allowed the delete")
except oracledb.DatabaseError as error:
    print("Blocked by Oracle:", str(error).splitlines()[0])
cursor.close()
connection.close()
print("Connection closed.")
