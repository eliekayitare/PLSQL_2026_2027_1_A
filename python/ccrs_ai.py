"""CCRS "Ask your system" - the AI logic used by ask_app.py.

A question in normal words is answered by a free Google Gemini model using ONLY
the CCRS.V_AI_* views:

1. Gemini gets the list of V_AI_* views and writes ONE SELECT.
2. The SELECT is checked (one SELECT/WITH, no ; no DML/DDL/PL-SQL words, every
   FROM/JOIN must be a V_AI_ view) and run with at most 50 rows.
3. Gemini answers ONLY from the returned rows. No rows -> "no answer".

It cannot change data: it connects as CCRS_AI, an account that owns nothing and
was granted only SELECT on the V_AI_* views (DELETE gives ORA-01031).
"""
import json
import os
import re
import time
import urllib.error
import urllib.request
from pathlib import Path

import oracledb

ROOT = Path(__file__).resolve().parent.parent
MODEL = os.getenv("GEMINI_MODEL", "gemini-2.5-flash")
MAX_ROWS = 50
REFUSAL = ("That is outside what I can answer: I only use the complaint data in this system "
           "(products, issues, companies, states, months and years, late answers, open and overdue "
           "cases, officer workload and the forecast). Type **help** to see example topics.")
HELP_TEXT = (
    "I answer questions about the complaints in this system, using only its data:\n"
    "- **Products and issues**: which products or issues get the most complaints\n"
    "- **Companies**: who gets the most complaints, who answers late most often\n"
    "- **States**: where complaints come from\n"
    "- **Time**: complaints per month or year, and how they changed\n"
    "- **Forecast**: how many complaints are expected next month, and whether officers can cope\n"
    "- **Open cases**: overdue or unassigned complaints, and officer workload\n\n"
    "Data: a sample of 19,797 US CFPB complaints (Dec 2011 - 2017) plus complaints filed in the "
    "system. I cannot change any data and I do not answer questions outside it.")
# greetings and thanks get a short friendly reply
GREETING = re.compile(r"^\s*(hi|hey|hello|hallo|good (morning|afternoon|evening)|muraho|bite|"
                      r"thanks?|thank you|ok|okay)\b[\s!.?,]*(there|again)?[\s!.?]*$", re.I)
GREETING_TEXT = ("Hi! 👋 Ask me anything about the complaints in this system, for example: "
                 "*Which companies answer late most often?*, *Which state has the most complaints?* "
                 "or *How many complaints are expected next month?* Type **help** to see all topics.")
# questions about the assistant itself ("help", "what does this AI cover?")
HELP_WORDS = re.compile(
    r"^\s*(help\b|\?+\s*$|what can (you|it) (do|answer)|what do you (do|know|cover)|"
    r"what (does|can) (this|the) (ai|assistant|system|app|tool|bot) (do|cover|answer|know)|"
    r"what (questions|topics|data) (can|do|does)|how (do|can) i use)", re.I)


def _load_env():
    env = ROOT / ".env"
    if env.exists():
        for line in env.read_text(encoding="utf-8").splitlines():
            if "=" in line and not line.strip().startswith("#"):
                k, v = line.split("=", 1)
                os.environ.setdefault(k.strip(), v.strip())


_load_env()


def connect():
    """Read-only connection: the AI account can only SELECT from CCRS.V_AI_* views."""
    return oracledb.connect(user=os.getenv("CCRS_AI_USER", "ccrs_ai"),
                            password=os.getenv("CCRS_AI_PWD", "CcrsAi2026"),
                            dsn=os.getenv("CCRS_DSN", "localhost:1521/XEPDB1"))


def catalog(con):
    cur = con.cursor()
    cur.execute("""select table_name, listagg(column_name || ' ' || data_type, ', ')
                          within group (order by column_id)
                     from all_tab_columns
                    where owner = 'CCRS' and table_name like 'V\\_AI\\_%' escape '\\'
                    group by table_name order by table_name""")
    return "\n".join(f"CCRS.{t}({cols})" for t, cols in cur)


def gemini(prompt):
    key = os.getenv("GEMINI_API_KEY")
    if not key:
        raise RuntimeError("GEMINI_API_KEY is not set (put it in the .env file).")
    body = json.dumps({"contents": [{"parts": [{"text": prompt}]}],
                       "generationConfig": {"temperature": 0}}).encode()
    req = urllib.request.Request(
        f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent",
        data=body, headers={"Content-Type": "application/json", "x-goog-api-key": key})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                data = json.load(r)
            break
        except urllib.error.HTTPError as e:
            if e.code in (429, 503) and attempt < 2:      # free tier: a few calls per minute
                time.sleep(20 * (attempt + 1))
                continue
            if e.code == 429:
                raise RuntimeError("The free AI quota is used up for this minute. "
                                   "Wait a minute and ask again.") from e
            raise RuntimeError(f"The AI service returned HTTP {e.code}: {e.read()[:200]!r}") from e
        except urllib.error.URLError as e:
            raise RuntimeError(f"Could not reach the AI service (internet?): {e.reason}") from e
    try:
        return data["candidates"][0]["content"]["parts"][0]["text"].strip()
    except (KeyError, IndexError):
        raise RuntimeError("The AI service gave an empty answer.")


def clean_sql(text):
    s = re.sub(r"```(sql)?", "", text, flags=re.I).strip()
    s = re.sub(r"^\s*SQL:\s*", "", s, flags=re.I)
    s = re.sub(r";\s*$", "", s.strip())
    # bare V_AI_ names -> CCRS.V_AI_
    s = re.sub(r'(^|[^.A-Za-z0-9_"])(V_AI_)', r"\1CCRS.\2", s, flags=re.I)
    return s.strip()


FORBIDDEN = re.compile(r"(^|[^A-Z0-9_])(INSERT|UPDATE|DELETE|MERGE|DROP|ALTER|CREATE|GRANT|REVOKE|"
                       r"TRUNCATE|EXECUTE|BEGIN|DECLARE|CALL|COMMIT|ROLLBACK|LOCK|DBMS_[A-Z_]*|"
                       r"UTL_[A-Z_]*|SYS\.)([^A-Z0-9_]|$)")


def is_safe_sql(sql):
    """Returns (ok, reason). Same checks as the PL/SQL version in CCRS_AI.CCRS_ASK."""
    u = sql.upper()
    if not re.match(r"^\s*(SELECT|WITH)\s", u):
        return False, "only SELECT queries are allowed"
    if ";" in u:
        return False, "more than one statement"
    if FORBIDDEN.search(u):
        return False, "the query contains a forbidden word"
    ctes = set(re.findall(r"(?:WITH|,)\s*([A-Z][A-Z0-9_]*)\s+AS\s*\(", u))
    for obj in re.findall(r"(?:FROM|JOIN)\s+([A-Z0-9_$#.\"(]+)", u):
        if obj.startswith("(") or obj in ctes:
            continue
        if not re.fullmatch(r"CCRS\.V_AI_[A-Z0-9_]+", obj.replace('"', "")):
            return False, f"it reads {obj}, which is not one of the allowed V_AI_ views"
    return True, ""


def run_query(con, sql):
    cur = con.cursor()
    cur.execute(f"select * from ({sql}) where rownum <= {MAX_ROWS}")
    cols = [d[0] for d in cur.description]
    return cols, cur.fetchall()


def rows_as_text(cols, rows):
    lines = [" | ".join(cols)]
    lines += [" | ".join("" if v is None else str(v) for v in r) for r in rows]
    return "\n".join(lines)


# --------------------------------------------------------------------------
# Advice questions ("how can we reduce complaints?"): answered from a FIXED set
# of read-only facts, and every suggestion must quote one of those numbers.
# --------------------------------------------------------------------------
ADVICE_WORDS = re.compile(
    r"\b(how (can|could|do|should|would) (we|i|they|banks?|companies|the regulator)|reduce|prevent|"
    r"stop|avoid|lower|improve|fix|solve|recommend|recommendation|advice|advise|suggest|"
    r"what should|why (do|are|is|does))\b", re.I)

ADVICE_FACTS = [
    ("Products with the most complaints",
     "SELECT product, complaints, pct_of_all FROM CCRS.V_AI_PRODUCT_COUNTS "
     "ORDER BY complaints DESC FETCH FIRST 5 ROWS ONLY"),
    ("Issues with the most complaints",
     "SELECT product, issue, complaints FROM CCRS.V_AI_PRODUCT_ISSUE_COUNTS "
     "ORDER BY complaints DESC FETCH FIRST 6 ROWS ONLY"),
    ("Companies with the most complaints",
     "SELECT company, complaints, late_responses, late_pct, disputed_pct FROM CCRS.V_AI_COMPANY_STATS "
     "ORDER BY complaints DESC FETCH FIRST 5 ROWS ONLY"),
    ("Large companies (100+ complaints) answering late most often",
     "SELECT company, complaints, late_responses, late_pct FROM CCRS.V_AI_COMPANY_STATS "
     "WHERE complaints >= 100 ORDER BY late_pct DESC FETCH FIRST 5 ROWS ONLY"),
    ("How companies answered",
     "SELECT company_response, complaints FROM CCRS.V_AI_RESPONSE_TYPES ORDER BY complaints DESC"),
    ("Complaints per year",
     "SELECT year, SUM(complaints) complaints FROM CCRS.V_AI_YEARLY_PRODUCT_COUNTS "
     "WHERE year BETWEEN 2012 AND 2016 GROUP BY year ORDER BY year"),
    ("Forecast for next month",
     "SELECT target_month, method, predicted, capacity, over_capacity FROM CCRS.V_AI_FORECAST "
     "WHERE is_chosen = 'Y'"),
]


def advise(question, con):
    facts, used_sql, table = [], [], []
    for title, sql in ADVICE_FACTS:
        cols, rows = run_query(con, sql)
        facts.append(f"## {title}\n{rows_as_text(cols, rows)}")
        used_sql.append(f"-- {title}\n{sql}")
        for r in rows:
            table.append((title, ", ".join(f"{c.lower()}: {v}" for c, v in zip(cols, r))))
    answer = gemini(
        "You advise a consumer-complaints office. Answer the question with 3 to 5 practical "
        "suggestions.\n"
        "STRICT RULES:\n"
        "- Base every suggestion ONLY on the facts below, and quote the number from the facts that "
        "supports it inside a normal sentence, written with digits (for example 'Mortgage is "
        "29.2% of complaints' or '2,854 complaints'). Never spell numbers out in words, and never "
        "paste raw data rows or the | separators.\n"
        "- Do NOT use outside statistics, laws, studies or numbers that are not in the facts.\n"
        "- If the facts cannot support an answer, say so.\n"
        "- Start with one sentence saying these are suggestions based on the complaint data.\n"
        "- Use a short bulleted list. Plain English.\n"
        "The facts come from a sample of US CFPB consumer complaints (Dec 2011 - 2017).\n"
        f"Question: {question}\n\nFACTS:\n" + "\n\n".join(facts) + "\n\nAnswer:")
    return {"answer": answer, "sql": "\n\n".join(used_sql), "columns": ["Fact", "Values"],
            "rows": table, "refused": False, "advice": True}


def ask(question, con=None):
    """Returns dict(answer, sql, columns, rows, refused)."""
    question = (question or "").strip()
    if not question:
        return {"answer": "Please type a question.", "sql": None, "columns": [], "rows": [], "refused": True}
    if GREETING.match(question):
        if re.match(r"^\s*(thanks?|thank you)", question, re.I):
            return {"answer": "You're welcome! Ask another question any time.", "sql": None,
                    "columns": [], "rows": [], "refused": False, "help": True}
        return {"answer": GREETING_TEXT, "sql": None, "columns": [], "rows": [], "refused": False, "help": True}
    if HELP_WORDS.search(question):
        return {"answer": HELP_TEXT, "sql": None, "columns": [], "rows": [], "refused": False, "help": True}
    own = con is None
    con = con or connect()
    try:
        if ADVICE_WORDS.search(question):
            return advise(question, con)
        views = catalog(con)
        sql, error = None, None
        for _ in range(2):                                   # one retry with the error message
            prompt = (
                "You write ONE Oracle SQL SELECT statement that answers the question.\n"
                "Rules:\n"
                f"- Use ONLY these views (always write the CCRS. prefix):\n{views}\n"
                "- Only SELECT. No semicolon. No explanation, no markdown: output the SQL only.\n"
                "- For 'top' or 'most' questions use ORDER BY ... DESC FETCH FIRST 10 ROWS ONLY.\n"
                "- Compare text with UPPER(column) LIKE UPPER('%word%').\n"
                "- What ONE ROW means in each view (pick the view whose row matches the question; "
                "for a coarser total use SUM(complaints) ... GROUP BY):\n"
                "  V_AI_PRODUCT_COUNTS = one product (total complaints per product)\n"
                "  V_AI_PRODUCT_ISSUE_COUNTS = one product + issue pair (NOT product totals)\n"
                "  V_AI_COMPANY_STATS = one company;  V_AI_STATE_COUNTS = one state\n"
                "  V_AI_MONTHLY_VOLUME = one month;  V_AI_YEARLY_PRODUCT_COUNTS = one year + product\n"
                "  V_AI_RESPONSE_TYPES = one kind of company response;  V_AI_FORECAST = one forecast method\n"
                "  V_AI_OPEN_CASES = one open live complaint;  V_AI_OFFICER_WORKLOAD = one officer\n"
                "- Always SELECT the name columns AND the number columns (complaints, late_responses, "
                "late_pct, predicted, capacity...) so the answer can quote the numbers.\n"
                "- The CFPB data runs from Dec 2011 to 2017. Never filter on SYSDATE or the current date.\n"
                "- Forecast questions ('next month', 'expected', 'predicted', 'capacity'): use "
                "CCRS.V_AI_FORECAST, which already holds the month after the data ends; "
                "is_chosen = 'Y' marks the method the system uses.\n"
                "- month_start is a DATE (first day of the month).\n"
                "- If the question asks for advice, causes or how to reduce, prevent or improve "
                "complaints, output exactly: ADVICE\n"
                "- If the question asks what you can do or what data you have, output exactly: HELP\n"
                "- If the views cannot answer the question, output exactly: NO_SQL\n"
                + (f"Your previous SQL was: {sql}\nIt failed with: {error}\nWrite a corrected SQL.\n" if error else "")
                + f"Question: {question}\nSQL:")
            sql = clean_sql(gemini(prompt))
            if sql.strip().upper() == "ADVICE":
                return advise(question, con)
            if sql.strip().upper() == "HELP":
                return {"answer": HELP_TEXT, "sql": None, "columns": [], "rows": [], "refused": False, "help": True}
            if "NO_SQL" in sql.upper():
                return {"answer": REFUSAL, "sql": None, "columns": [], "rows": [], "refused": True}
            ok, reason = is_safe_sql(sql)
            if not ok:
                error = f"Refused: {reason}"
                continue
            try:
                cols, rows = run_query(con, sql)
                error = None
                break
            except oracledb.Error as e:
                error = str(e).splitlines()[0]
        if error:
            return {"answer": f"Sorry, I could not build a safe query for that ({error}). "
                              "Try asking it in a simpler way.",
                    "sql": sql, "columns": [], "rows": [], "refused": True}
        if not rows:
            return {"answer": "The data has no rows that match this question, so I have no answer to give.",
                    "sql": sql, "columns": cols, "rows": [], "refused": False}

        answer = gemini(
            "Answer the question using ONLY the data rows below. Do not use any other knowledge.\n"
            "The rows are the result of a database query written for this exact question (for "
            "example the top rows, already sorted), so treat them as the answer and quote their numbers.\n"
            "Do not invent numbers or names that are not in the rows. If the rows do not answer "
            "the question, say so.\n"
            "The data is a sample of US CFPB consumer complaints (Dec 2011 - 2017) plus complaints "
            "filed in this system.\n"
            "Answer in at most 4 short sentences, plain English.\n"
            f"Question: {question}\nData rows (first line = column names):\n{rows_as_text(cols, rows)}\nAnswer:")
        return {"answer": answer, "sql": sql, "columns": cols, "rows": rows, "refused": False}
    finally:
        if own:
            con.close()


if __name__ == "__main__":
    import sys
    r = ask(" ".join(sys.argv[1:]) or "Which 3 companies get the most complaints?")
    print("ANSWER:", r["answer"]); print("SQL   :", r["sql"]); print("ROWS  :", len(r["rows"]))
