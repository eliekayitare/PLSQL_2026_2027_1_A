"""Ask Your System - read-only natural-language Q&A.

Safety architecture (defence in depth)
 1. DB account HCA_ASK_RO has SELECT on 8 approved de-identified views and EXECUTE on pkg_session only (no table, no DML).
 2. The user is authenticated in the session first; views return nothing for unauthorised roles / out-of-scope geography.
 3. Only pre-written SELECT templates over approved views are executable; the question never becomes SQL text.
    Free text only selects an intent (keyword scoring, or an optional LOCAL Ollama model that may only return an intent name)
    and an optional country entity that is bound as a parameter.
 4. assert_read_only() re-validates every statement (single SELECT, whitelisted views, no DML/DDL keywords, no comments).
 5. Answers are composed by code from the returned rows - the model never writes numbers. Empty result -> "unavailable".
"""
import json, os, re, urllib.request

APPROVED_VIEWS = {"v_an_population_by_country", "v_an_population_by_type", "v_an_origin_by_asylum", "v_an_requests_summary",
                  "v_an_activities_summary", "v_an_unmet_by_region", "v_an_health_needs_summary", "v_an_location_needs"}
FORBIDDEN = re.compile(r"\b(insert|update|delete|merge|drop|alter|create|truncate|grant|revoke|execute|exec|call|begin|declare|commit|rollback|into|dbms_\w+|utl_\w+)\b", re.I)

LATEST = "(SELECT MAX(data_year) FROM v_an_population_by_country)"
INTENTS = {
 "top_host_country": {"keywords": ["largest", "most", "biggest", "highest", "displaced", "population", "country", "host"], "must": ["displaced", "population", "host"],
   "sql": f"SELECT asylum_country, total_displaced, data_year FROM v_an_population_by_country WHERE data_year = {LATEST} ORDER BY total_displaced DESC FETCH FIRST 5 ROWS ONLY",
   "fmt": lambda r: "Largest recorded displaced populations by country of asylum in %d: " % r[0][2] + "; ".join(f"{x[0]} ({int(x[1]):,})" for x in r) + "."},
 "pending_requests": {"keywords": ["pending", "how many", "assistance", "requests", "waiting", "open"], "must": ["pending"],
   "sql": "SELECT NVL(SUM(request_count),0) FROM v_an_requests_summary WHERE status = 'PENDING'",
   "fmt": lambda r: f"There are {int(r[0][0]):,} pending assistance requests in the records you are authorised to see."},
 "highest_unmet_region": {"keywords": ["region", "highest", "unmet", "needs", "most"], "must": ["unmet"],
   "sql": "SELECT country_iso3, region_name, unmet_requests, unmet_pct FROM v_an_unmet_by_region ORDER BY unmet_requests DESC FETCH FIRST 3 ROWS ONLY",
   "fmt": lambda r: "Regions with most unmet requests: " + "; ".join(f"{x[1]} ({x[0]}): {int(x[2]):,} unmet ({x[3]}%)" for x in r) + "."},
 "completion_by_category": {"keywords": ["category", "completion", "rate", "highest", "addressed", "completed"], "must": ["completion", "completed", "addressed", "category"],
   "sql": "SELECT category_name, ROUND(100*SUM(CASE WHEN status='ADDRESSED' THEN request_count END)/NULLIF(SUM(CASE WHEN status IN ('ADDRESSED','PENDING','IN_PROGRESS') THEN request_count END),0),1) AS pct "
          "FROM v_an_requests_summary GROUP BY category_name ORDER BY pct DESC NULLS LAST",
   "fmt": lambda r: "Completion rate by category (addressed / not rejected): " + "; ".join(f"{x[0]} {x[1]}%" for x in r if x[1] is not None) + f". Highest: {r[0][0]}."},
 "displacement_trend": {"keywords": ["change", "changed", "over", "time", "trend", "years", "displacement", "figures"], "must": ["time", "trend", "changed", "change", "years"],
   "sql": "SELECT data_year, SUM(total_displaced) FROM v_an_population_by_country GROUP BY data_year ORDER BY data_year DESC FETCH FIRST 10 ROWS ONLY",
   "fmt": lambda r: "Recorded displaced population (all countries) for the latest years: " + "; ".join(f"{x[0]}: {int(x[1]):,}" for x in r[::-1]) + "."},
 "top_origin": {"keywords": ["origin", "origins", "come", "fleeing", "from"], "must": ["origin", "origins", "fleeing", "come"],
   "sql": "SELECT origin_country, SUM(total_population) FROM v_an_origin_by_asylum WHERE data_year = (SELECT MAX(data_year) FROM v_an_origin_by_asylum) GROUP BY origin_country ORDER BY 2 DESC FETCH FIRST 5 ROWS ONLY",
   "fmt": lambda r: "Main countries of origin of displaced people (latest year): " + "; ".join(f"{x[0]} ({int(x[1]):,})" for x in r) + "."},
 "great_lakes_total": {"keywords": ["great", "lakes", "region", "total"], "must": ["lakes"],
   "sql": "SELECT data_year, SUM(total_displaced) FROM v_an_population_by_country WHERE is_great_lakes = 'Y' GROUP BY data_year ORDER BY data_year DESC FETCH FIRST 10 ROWS ONLY",
   "fmt": lambda r: "Displaced population hosted by the Great Lakes focus countries: " + "; ".join(f"{x[0]}: {int(x[1]):,}" for x in r[::-1]) + "."},
 "activities_by_org": {"keywords": ["activities", "organisation", "organization", "ngo", "how many"], "must": ["activities", "organisation", "organization"],
   "sql": "SELECT org_name, SUM(activity_count) FROM v_an_activities_summary GROUP BY org_name ORDER BY 2 DESC",
   "fmt": lambda r: "Recorded activities by organisation: " + "; ".join(f"{x[0]} ({int(x[1]):,})" for x in r) + "."},
 "needs_by_location": {"keywords": ["location", "needs", "greatest", "health", "social", "support"], "must": ["location", "needs"],
   "sql": "SELECT location_name, country_iso3, SUM(recorded_needs) FROM v_an_location_needs GROUP BY location_name, country_iso3 ORDER BY 3 DESC FETCH FIRST 5 ROWS ONLY",
   "fmt": lambda r: "Locations with the most recorded health and social needs: " + "; ".join(f"{x[0]} ({x[1]}): {int(x[2]):,}" for x in r) + "."},
}
SUGGESTIONS = ["Which country has the largest recorded displaced population?", "How have displacement figures changed over time?",
               "What is the displaced population in Uganda?", "How many assistance requests are pending?", "Which region has the highest number of unmet needs?",
               "Which assistance category has the highest completion rate?", "Where do displaced people come from?", "How many activities were recorded by each organisation?"]
STOP = {"dem.", "rep.", "united", "south", "of", "the", "republic", "north", "central"}
def find_country(question, countries):
    q = question.lower(); full = [c for c in sorted(countries, key=len, reverse=True) if c.lower() in q]
    if full: return full[0]
    words = set(re.findall(r"[a-z]{4,}", q)); hit = [c for c in countries if any(t in words for t in re.findall(r"[a-z]{4,}", c.lower()) if t not in STOP)]
    return hit[0] if len(hit) == 1 else None
COUNTRY_TREND_SQL = ("SELECT data_year, total_displaced FROM v_an_population_by_country WHERE UPPER(asylum_country) = UPPER(:c) "
                     "ORDER BY data_year DESC FETCH FIRST 10 ROWS ONLY")

def assert_read_only(sql):
    s = sql.strip().rstrip(";")
    if ";" in s or "--" in s or "/*" in s: raise PermissionError("Multiple statements or comments are not allowed.")
    if not re.match(r"^\s*select\b", s, re.I): raise PermissionError("Only SELECT statements are allowed.")
    if FORBIDDEN.search(re.sub(r"'[^']*'", "''", s)): raise PermissionError("Statement contains a forbidden keyword.")
    used = set(re.findall(r"\b(v_[a-z_]+)\b", s, re.I))
    if not used or not {u.lower() for u in used} <= APPROVED_VIEWS: raise PermissionError("Statement uses an unapproved object.")
    if re.search(r"\bfrom\s+(?!v_)\w+", s, re.I) and not re.search(r"\bfrom\s+\(", s, re.I): raise PermissionError("Only approved views may be queried.")
    return s

def classify_keywords(question):
    q = question.lower(); words = set(re.findall(r"[a-z]+", q)); best, score = None, 0
    for name, d in INTENTS.items():
        if not any(m in words for m in d["must"]): continue
        sc = sum(1 for k in d["keywords"] if k in q) + 3
        if sc > score: best, score = name, sc
    return best

def classify_llm(question):
    """Optional: local Ollama. The model may ONLY return an intent name; anything else is ignored."""
    url = os.getenv("OLLAMA_URL")
    if not url: return None
    prompt = ("Classify the question into exactly one of: " + ", ".join(INTENTS) + ", none. Reply with the label only.\nQuestion: " + question)
    try:
        req = urllib.request.Request(url.rstrip("/") + "/api/generate", data=json.dumps({"model": os.getenv("OLLAMA_MODEL", "llama3.2"), "prompt": prompt, "stream": False}).encode(),
                                     headers={"Content-Type": "application/json"})
        out = json.loads(urllib.request.urlopen(req, timeout=20).read())["response"].strip().lower()
        return out if out in INTENTS else None
    except Exception:
        return None

def route(question, known_countries=()):
    """Return (intent, bind) without touching the database."""
    q = question.lower()
    if re.search(r"\b(change|changed|trend|time|displaced|refugees|population|displacement|hosts?|hosting)\b", q) and "pending" not in q:
        c = find_country(question, known_countries)
        if c: return "country_trend", {"c": c}
    return (classify_llm(question) or classify_keywords(question)), {}

def answer(conn, question):
    """conn: authenticated read-only connection. Returns dict(answer, intent, sql, rows)."""
    cur = conn.cursor()
    cur.execute("SELECT DISTINCT asylum_country FROM v_an_population_by_country")
    countries = [r[0] for r in cur.fetchall()]
    intent, bind = route(question, countries)
    if intent is None:
        return {"answer": "I can't answer that from the approved views. I can answer questions about displaced populations by country and over time, "
                          "pending requests, unmet needs by region, completion rate by category, activities by organisation and needs by location.", "intent": None}
    sql = COUNTRY_TREND_SQL if intent == "country_trend" else INTENTS[intent]["sql"]
    safe = assert_read_only(sql)
    cur.execute(safe, bind); rows = cur.fetchall(); head = [d[0].lower() for d in (cur.description or [])]
    if not rows or all(v is None for v in rows[0]):
        return {"answer": "That information is unavailable in the records you are authorised to see (no matching data).", "intent": intent, "sql": safe}
    if intent == "country_trend":
        text = f"Recorded displaced population in {bind['c']}: " + "; ".join(f"{r[0]}: {int(r[1]):,}" for r in rows[::-1]) + "."
    else:
        text = INTENTS[intent]["fmt"](rows)
    table = (head, [tuple(r) for r in rows[:15]]) if head and len(head) == len(rows[0]) else None
    return {"answer": text, "intent": intent, "sql": safe, "rows": len(rows), "table": table}
