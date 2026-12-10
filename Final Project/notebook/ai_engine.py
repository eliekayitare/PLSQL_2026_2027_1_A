"""'Ask the data': a question in normal words -> an answer from the database.

HOW IT STAYS SAFE (explain this in the demo)
 1. It connects as AI_READER, which has SELECT on the v_ai_* views only: it cannot
    change data and cannot see any table.
 2. The AI model never writes SQL. It only returns a small JSON plan (view, columns,
    filters). This code checks every name against a whitelist and builds a SELECT with
    bind variables, so a harmful statement cannot even be formed.
 3. The answer is written ONLY from the rows returned. If there are no rows, or the
    question does not fit any view, the system says it has no data (no model call).
"""
import datetime as dt
import json
import os
import re
import time
import urllib.error
import urllib.request

CATALOG = {
    "v_ai_prices": {
        "about": "Average retail price per month, market and food (RWF per KG or L), from valid WFP records.",
        "columns": {"month_start": "date", "region_name": "text", "district_name": "text",
                    "market_name": "text", "commodity_name": "text", "unit_code": "text",
                    "avg_price_rwf": "num", "n_prices": "num"}},
    "v_ai_affordability": {
        "about": "Monthly basket cost per adult (RWF), % of median consumption and level "
                 "(AFFORDABLE/STRAINED/UNAFFORDABLE) per market, from 2024.",
        "columns": {"month_start": "date", "region_name": "text", "district_name": "text",
                    "market_name": "text", "basket_cost": "num", "items_priced": "num",
                    "change_pct": "num", "afford_pct": "num", "level_code": "text"}},
    "v_ai_alerts": {
        "about": "Alerts raised by the system (COST_JUMP, FORECAST_RISK, OUTLIER).",
        "columns": {"created_at": "date", "month_start": "date", "market_name": "text",
                    "alert_type": "text", "status": "text", "message": "text"}},
    "v_ai_forecast": {
        "about": "Forecast basket cost for next month per market; is_selected = 'Y' is the better method.",
        "columns": {"target_month": "date", "region_name": "text", "market_name": "text",
                    "method_name": "text", "predicted_cost": "num", "test_error_mae": "num",
                    "is_selected": "text"}},
    "v_ai_forecast_eval": {
        "about": "Comparison of the two forecast methods (average error MAE in RWF).",
        "columns": {"method_name": "text", "test_points": "num", "mae_rwf": "num", "is_selected": "text"}},
    "v_ai_basket": {
        "about": "The food basket: quantity per adult per month (kg, litres for Oil).",
        "columns": {"basket_name": "text", "commodity_name": "text", "qty_per_month": "num"}},
}
OPS = {"=": "=", ">": ">", "<": "<", ">=": ">=", "<=": "<=", "like": "LIKE"}
AGGS = {"avg", "min", "max", "sum", "count"}
NO_DATA = ("I don't have that data. I can only answer from the prices, affordability, alerts, "
           "forecasts and basket stored in this system.")


class AIUnavailable(Exception):
    pass


# ---------- talking to the model (local Ollama by default, or any OpenAI-style API) ----------
def _post(url, body, headers):
    req = urllib.request.Request(url, data=json.dumps(body).encode("utf-8"),
                                 headers={"Content-Type": "application/json", **headers})
    # A busy server (503, 429, 500, 502, 504) is usually back within seconds: retry a few times.

    last = None
    for attempt in range(5):
        try:
            with urllib.request.urlopen(req, timeout=180) as r:
                return json.loads(r.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            last = e
            if e.code not in (429, 500, 502, 503, 504):
                break
        except Exception as e:
            last = e
        time.sleep(2 * (attempt + 1))          # wait 2, 4, 6, 8 seconds
    raise AIUnavailable(f"The AI model could not be reached: {last}")


def chat(messages, want_json=False):
    if os.environ.get("LLM_PROVIDER", "ollama").lower() == "ollama":
        body = {"model": os.environ.get("OLLAMA_MODEL", "llama3.2"), "messages": messages,
                "stream": False, "options": {"temperature": 0}}
        if want_json:
            body["format"] = "json"
        data = _post(os.environ.get("OLLAMA_URL", "http://localhost:11434") + "/api/chat", body, {})
        return data["message"]["content"]
    base = os.environ["LLM_BASE_URL"].rstrip("/")
    # LLM_MODEL may list several models separated by commas: the next one is tried when one is busy.
    last = None
    for model in [m.strip() for m in os.environ["LLM_MODEL"].split(",") if m.strip()]:
        body = {"model": model, "messages": messages, "temperature": 0}
        try:
            data = _post(base + "/chat/completions", body, {"Authorization": "Bearer " + os.environ["LLM_API_KEY"]})
            return data["choices"][0]["message"]["content"]
        except AIUnavailable as e:
            last = e
    raise last


def plan_prompt():
    lines = []
    for v, m in CATALOG.items():
        cols = ", ".join(f"{c} ({t})" for c, t in m["columns"].items())
        lines.append(f"- {v}: {m['about']} Columns: {cols}")
    return (
        "You turn a question about Rwandan food prices into a JSON query plan. Reply with JSON only.\n"
        "Views you may use:\n" + "\n".join(lines) + "\n\n"
        'Format: {"view": "<view or null>", "columns": ["..."], '
        '"filters": [{"column": "...", "op": "=|>|<|>=|<=|like", "value": "..."}], '
        '"aggregate": {"func": "avg|min|max|sum|count", "column": "..."} or null, '
        '"order_by": {"column": "...", "direction": "asc|desc"} or null, "limit": 10}\n'
        "Rules: use only the columns above. Dates are YYYY-MM-DD. For one month use two filters: "
        "month_start >= first day of the month AND month_start < first day of the next month. "
        "Region names look like 'Western Province'; market names like 'Karongi'; foods like "
        "'Beans (dry)', 'Maize flour', 'Rice (local)'. "
        'If no view can answer the question, reply {"view": null}. Never invent columns.')


# ---------- validation: the model's plan is only a suggestion ----------
def build_query(plan):
    """Returns (sql, binds) or None. Every identifier comes from CATALOG; values are bound."""
    view = plan.get("view")
    if view not in CATALOG:
        return None
    cols = CATALOG[view]["columns"]
    agg = plan.get("aggregate")
    if agg:
        func = str(agg.get("func", "")).lower()
        col = agg.get("column")
        if func not in AGGS or (col not in cols and not (func == "count" and col in (None, "*"))):
            return None
        if func != "count" and cols[col] != "num":
            return None
        expr = "COUNT(*)" if func == "count" else f"ROUND({func.upper()}({col}), 2)"
        select = f"{expr} AS result, COUNT(*) AS n_rows"
    else:
        chosen = [c for c in (plan.get("columns") or []) if c in cols] or list(cols)
        select = ", ".join(chosen)
    where, binds = [], {}
    for i, f in enumerate(plan.get("filters") or []):
        col, op, val = f.get("column"), str(f.get("op", "=")).lower(), f.get("value")
        if col not in cols or op not in OPS or val is None:
            return None
        kind, name = cols[col], f"b{i}"
        if kind == "num":
            try:
                binds[name] = float(val)
            except ValueError:
                return None
            where.append(f"{col} {OPS[op]} :{name}")
        elif kind == "date":
            try:
                binds[name] = dt.datetime.strptime(str(val)[:10], "%Y-%m-%d").date()
            except ValueError:
                return None
            where.append(f"{col} {OPS[op]} :{name}")
        else:
            v = str(val)
            if op == "like" and "%" not in v:
                v = f"%{v}%"
            binds[name] = v
            where.append(f"UPPER({col}) {OPS[op]} UPPER(:{name})")
    sql = f"SELECT {select} FROM food_afford.{view}"
    if where:
        sql += " WHERE " + " AND ".join(where)
    if not agg:
        ob = plan.get("order_by")
        if ob and ob.get("column") in cols:
            sql += f" ORDER BY {ob['column']} " + ("DESC" if str(ob.get("direction", "")).lower() == "desc" else "ASC")
        try:
            limit = max(1, min(int(plan.get("limit") or 20), 50))
        except (TypeError, ValueError):
            limit = 20
        sql += f" FETCH FIRST {limit} ROWS ONLY"
    assert sql.lstrip().upper().startswith("SELECT")
    return sql, binds


def run_readonly(sql, binds):
    import db
    with db.ai_conn() as c:
        cur = c.cursor()
        cur.execute("SELECT USER FROM dual")
        who = cur.fetchone()[0]
        cur.execute(sql, binds)
        names = [d[0].lower() for d in cur.description]
        rows = []
        for r in cur.fetchall():
            rows.append({n: (v.strftime("%Y-%m-%d") if hasattr(v, "strftime") else
                             (float(v) if hasattr(v, "as_tuple") else v)) for n, v in zip(names, r)})
    return who, rows


def ask(question):
    out = {"answer": NO_DATA, "view": None, "sql": None, "rows": [], "db_user": None}
    raw = chat([{"role": "system", "content": plan_prompt()},
                {"role": "user", "content": question}], want_json=True)
    m = re.search(r"\{.*\}", raw, re.DOTALL)
    try:
        plan = json.loads(m.group(0)) if m else {}
    except json.JSONDecodeError:
        plan = {}
    built = build_query(plan)
    if not built:
        return out
    sql, binds = built
    out["view"], out["sql"] = plan["view"], sql
    out["db_user"], out["rows"] = run_readonly(sql, binds)
    if not out["rows"] or (len(out["rows"]) == 1 and out["rows"][0].get("n_rows") == 0):
        out["answer"] = NO_DATA
        return out
    out["answer"] = chat([
        {"role": "system", "content":
            "You write the answer for a food affordability system. Use ONLY the JSON rows given. "
            "Never add numbers, names or facts that are not in the rows. Answer in at most 3 short "
            "sentences and mention the view name as the source. Money is in RWF."},
        {"role": "user", "content": f"Question: {question}\nSource view: {plan['view']}\n"
                                    f"Rows: {json.dumps(out['rows'][:30], default=str)}"}])
    return out
