"""ChartBot: answers questions about the data and returns a chart.

How it works
1. Understand the question. Ollama turns the message into a small "plan":
   which report to run (one of the INTENTS below) and which crop, district or
   season it is about. If Ollama is not configured or does not answer, simple
   keyword rules make the plan instead, so ChartBot always works.
2. Run the report through the normal AGRI packages, acting as the logged-in
   user. The model never writes SQL and never sees personal data: it only
   chooses from a fixed list, and the database still checks the user's role.
3. Turn the rows into a chart, a table and a short answer. When Ollama is on,
   it writes the answer from the aggregated numbers; otherwise a template does.
"""
import difflib
import json
import re
import time
from typing import Optional

import requests

from .config import settings

# ----------------------------------------------------------------- what ChartBot can do
INTENTS = {
    "production_by_district": "Estimated production per district (optionally for one crop and season).",
    "yield_by_district": "Districts ranked by yield (kg/ha) for one crop and season.",
    "production_trend": "Production per season, for one crop or for the biggest crops.",
    "production_change": "Change in production between two seasons, per crop.",
    "average_yield": "Average, median and spread of the yield of one crop.",
    "practice_effect": "Yield with and without fertilizer and irrigation for one crop.",
    "district_vs_national": "Yield of one crop in a district compared with its province and the country.",
    "top_crops": "Crops ranked by estimated production in a season.",
    "predict_yield": "Expected yield of one crop in one district and season, from the prediction model "
                     "(questions like 'what yield can I expect', 'predict', 'estimate').",
    "help": "The question is not about the data, or it cannot be answered with the reports above.",
}
NEEDS_CROP = {"yield_by_district", "average_yield", "practice_effect", "district_vs_national", "predict_yield"}

PLAN_SCHEMA = {
    "type": "object",
    "properties": {
        "intent": {"type": "string", "enum": list(INTENTS)},
        "crop": {"type": ["string", "null"]},
        "district": {"type": ["string", "null"]},
        "season": {"type": ["string", "null"]},
        "season_from": {"type": ["string", "null"]},
        "season_to": {"type": ["string", "null"]},
    },
    "required": ["intent", "crop", "district", "season", "season_from", "season_to"],
}

_ref_cache = {"at": 0.0, "data": None}
_ollama_down = {"until": 0.0, "noted": False}


# ----------------------------------------------------------------- reference lists
def load_refs(db, username: str) -> dict:
    """Crops, districts and seasons, cached for 5 minutes."""
    if _ref_cache["data"] and time.time() - _ref_cache["at"] < 300:
        return _ref_cache["data"]
    crops = db.query(username, "SELECT CROP_ID, CROP_NAME FROM CROP WHERE IS_ACTIVE = 'Y' ORDER BY CROP_NAME")
    districts = db.query(username, "SELECT d.DISTRICT_ID, d.DISTRICT_NAME, p.PROVINCE_NAME FROM DISTRICT d "
                                   "JOIN PROVINCE p ON p.PROVINCE_ID = d.PROVINCE_ID ORDER BY d.DISTRICT_ID")
    seasons = db.query(username, "SELECT SEASON_ID, SEASON_CODE, SEASON_NAME, START_DATE, END_DATE "
                                 "FROM AGRI_SEASON ORDER BY START_DATE")
    data = {"crops": crops, "districts": districts, "seasons": seasons}
    _ref_cache.update(at=time.time(), data=data)
    return data


def _match(name: Optional[str], items: list, key: str) -> Optional[dict]:
    """Find an item by name: exact, then 'starts with', then close spelling."""
    if not name:
        return None
    wanted = str(name).strip().lower()
    wanted = SYNONYMS.get(wanted, wanted)
    names = {str(i[key]).lower(): i for i in items}
    if wanted in names:
        return names[wanted]
    for n, item in names.items():
        if n.startswith(wanted) or wanted.startswith(n):
            return item
    close = difflib.get_close_matches(wanted, list(names), n=1, cutoff=0.75)
    return names[close[0]] if close else None


def _season(code: Optional[str], seasons: list) -> Optional[str]:
    """'2024A', '2024 a', 'season A', 'A' -> the matching season code, or None."""
    if not code:
        return None
    c = re.sub(r"[^0-9A-Z]", "", str(code).upper()).replace("SEASON", "")
    m = re.fullmatch(r"(20\d\d)?([ABC])", c)
    if m:
        year, letter = m.group(1), m.group(2)
    else:
        m = re.fullmatch(r"([ABC])(20\d\d)?", c)
        if not m:
            return None
        letter, year = m.group(1), m.group(2)
    for s in reversed(seasons):
        sc = s["season_code"].upper()
        if sc.endswith(letter) and (year is None or sc.startswith(year)):
            return s["season_code"]
    return None


# ----------------------------------------------------------------- step 1a: plan with Ollama
def ollama_available() -> bool:
    return settings.chatbot_enabled and bool(settings.ollama_host) and bool(settings.ollama_model)


def _ollama_chat(messages: list, fmt=None, temperature: float = 0.0) -> str:
    headers = {"Content-Type": "application/json"}
    if settings.ollama_api_key:
        headers["Authorization"] = f"Bearer {settings.ollama_api_key}"
    body = {"model": settings.ollama_model, "messages": messages, "stream": False,
            "options": {"temperature": temperature}}
    if fmt is not None:
        body["format"] = fmt
    r = requests.post(f"{settings.ollama_host}/api/chat", json=body, headers=headers,
                      timeout=settings.ollama_timeout)
    r.raise_for_status()
    return r.json()["message"]["content"]


def ollama_status() -> dict:
    """Is the Ollama server reachable and does it have the model?"""
    if not ollama_available():
        return {"enabled": False, "reachable": False, "model": settings.ollama_model}
    headers = {"Authorization": f"Bearer {settings.ollama_api_key}"} if settings.ollama_api_key else {}
    try:
        r = requests.get(f"{settings.ollama_host}/api/tags", headers=headers, timeout=5)
        r.raise_for_status()
        models = [m.get("name", "") for m in r.json().get("models", [])]
        has = any(m == settings.ollama_model or m.split(":")[0] == settings.ollama_model for m in models)
        return {"enabled": True, "reachable": True, "model": settings.ollama_model, "model_found": has}
    except requests.exceptions.ConnectionError:
        return {"enabled": True, "reachable": False, "model": settings.ollama_model,
                "error": f"Cannot connect to {settings.ollama_host}. Is Ollama running?"}
    except requests.exceptions.HTTPError as e:
        code = e.response.status_code if e.response is not None else "?"
        hint = " Check OLLAMA_API_KEY." if code in (401, 403) else ""
        return {"enabled": True, "reachable": False, "model": settings.ollama_model,
                "error": f"Ollama answered HTTP {code}.{hint}"}
    except Exception as e:  # noqa: BLE001
        return {"enabled": True, "reachable": False, "model": settings.ollama_model, "error": str(e)[:160]}


def plan_with_ollama(message: str, history: list, refs: dict) -> dict:
    crops = ", ".join(c["crop_name"] for c in refs["crops"])
    districts = ", ".join(d["district_name"] for d in refs["districts"])
    seasons = ", ".join(s["season_code"] for s in refs["seasons"])
    intents = "\n".join(f"- {k}: {v}" for k, v in INTENTS.items())
    system = (
        "You route questions about Rwanda's Agricultural Household Survey 2024 to a report.\n"
        f"Reports:\n{intents}\n"
        f"Known crops: {crops}\nKnown districts: {districts}\nKnown seasons: {seasons}\n"
        "Reply with JSON only. Use names exactly as listed, or null when the question does not say. "
        "Seasons look like 2024A. 'Season A' means the A season. "
        "Use earlier messages to fill in details the user leaves out, such as the crop."
    )
    msgs = [{"role": "system", "content": system}]
    for h in history[-6:]:
        if h.get("role") in ("user", "assistant") and h.get("content"):
            msgs.append({"role": h["role"], "content": str(h["content"])[:500]})
    msgs.append({"role": "user", "content": message})
    raw = _ollama_chat(msgs, fmt=PLAN_SCHEMA)
    plan = json.loads(raw)
    if plan.get("intent") not in INTENTS:
        raise ValueError("unknown intent")
    return plan


# ----------------------------------------------------------------- step 1b: plan with rules
# everyday words for crops whose survey names are more precise
SYNONYMS = {"beans": "bush bean", "bean": "bush bean", "potato": "irish potato", "potatoes": "irish potato",
            "rice": "paddy rice", "banana": "cooking banana", "bananas": "cooking banana",
            "sweet potatoes": "sweet potato", "soya": "soybean", "soybeans": "soybean", "groundnuts": "groundnut",
            "peanuts": "groundnut", "peas": "pea"}


def _find_name(text: str, items: list, key: str) -> Optional[str]:
    low = text.lower()
    for word, target in sorted(SYNONYMS.items(), key=lambda kv: -len(kv[0])):
        if re.search(r"\b" + re.escape(word) + r"\b", low) and not re.search(r"\b" + re.escape(target) + r"\b", low):
            if any(str(i[key]).lower() == target for i in items):
                low = re.sub(r"\b" + re.escape(word) + r"\b", target, low)
    for item in sorted(items, key=lambda i: -len(str(i[key]))):
        name = str(item[key])
        if re.search(r"\b" + re.escape(name.lower()) + r"\b", low):
            return name
    return None


def plan_with_rules(message: str, history: list, refs: dict) -> dict:
    t = message.lower()
    crop = _find_name(message, refs["crops"], "crop_name")
    district = _find_name(message, refs["districts"], "district_name")
    codes = re.findall(r"20\d\d\s?[abc]\b|season\s+[abc]\b", t)
    seasons = [_season(c, refs["seasons"]) for c in codes]
    seasons = [s for s in seasons if s]

    if not crop:  # follow-up such as "and in Huye?" keeps the crop of the last question
        for h in reversed(history[-6:]):
            if h.get("role") == "user":
                crop = _find_name(str(h.get("content", "")), refs["crops"], "crop_name")
                if crop:
                    break

    if any(w in t for w in ("expect", "predict", "forecast", "will i get", "can i get", "how much will", "estimate for")):
        intent = "predict_yield"
    elif any(w in t for w in ("fertili", "irrigat", "practice")):
        intent = "practice_effect"
    elif any(w in t for w in ("change", "compare", "difference", "increase", "decrease", "grew", "fell")) \
            and len(seasons) >= 2:
        intent = "production_change"
    elif any(w in t for w in ("trend", "over time", "per season", "by season", "each season")):
        intent = "production_trend"
    elif district and any(w in t for w in ("national", "province", "compared", "compare", "context")):
        intent = "district_vs_national"
    elif "yield" in t and any(w in t for w in ("average", "mean", "median", "typical")):
        intent = "average_yield"
    elif "yield" in t:
        intent = "yield_by_district"
    elif any(w in t for w in ("top crop", "main crop", "which crop", "biggest crop", "crops")) and not crop:
        intent = "top_crops"
    elif any(w in t for w in ("production", "produce", "harvest", "district", "map", "where")):
        intent = "production_by_district"
    elif crop:
        intent = "production_by_district"
    else:
        intent = "help"
    return {"intent": intent, "crop": crop, "district": district,
            "season": seasons[0] if seasons else None,
            "season_from": seasons[0] if len(seasons) >= 2 else None,
            "season_to": seasons[1] if len(seasons) >= 2 else None}


# ----------------------------------------------------------------- step 2 and 3: run and present
def _t(kg) -> Optional[float]:
    return None if kg is None else round(float(kg) / 1000.0, 1)


def _fmt(n, unit="") -> str:
    if n is None:
        return "no data"
    n = float(n)
    s = f"{n:,.0f}" if abs(n) >= 100 else f"{n:,.1f}"
    return f"{s} {unit}".strip()


def _latest_season(refs: dict) -> Optional[str]:
    return refs["seasons"][-1]["season_code"] if refs["seasons"] else None


def run_plan(db, username: str, plan: dict, refs: dict) -> dict:
    """Run the report for a plan. Returns reply, chart, table and suggestions."""
    intent = plan["intent"]
    crop = _match(plan.get("crop"), refs["crops"], "crop_name")
    district = _match(plan.get("district"), refs["districts"], "district_name")
    season = _season(plan.get("season"), refs["seasons"])
    crop_names = [c["crop_name"] for c in refs["crops"]]

    if intent == "help":
        return {"reply": "I can chart production, yields and farming practices from the AHS 2024 data. "
                         "Try one of these questions.",
                "suggestions": ["Show maize production by district", "Top crops in 2024A",
                                "Beans yield by district", "Does fertilizer improve maize yield?"]}

    if intent in NEEDS_CROP and not crop:
        examples = ", ".join(crop_names[:4])
        return {"reply": f"Which crop do you mean? For example {examples}.",
                "suggestions": [f"{INTENT_LABEL[intent]} for {n}" for n in crop_names[:3]]}

    crop_id = crop["crop_id"] if crop else None
    crop_label = crop["crop_name"] if crop else "all crops"

    if intent == "production_by_district":
        rows = db.report(username, "AGRI_DASH_PKG.DISTRICT_MAP", [season, crop_id])
        rows = [r for r in rows if r.get("est_production_kg")]
        s = season or (rows[0]["season_code"] if rows else "")
        top = rows[:10]
        chart = {"type": "bar", "title": f"{crop_label.capitalize()} production by district, {s}",
                 "labels": [r["district_name"] for r in top], "unit": "t",
                 "datasets": [{"label": "Estimated production (t)", "data": [_t(r["est_production_kg"]) for r in top]}]}
        reply = (f"{top[0]['district_name']} produced the most {crop_label} in {s} "
                 f"({_fmt(_t(top[0]['est_production_kg']), 't')}, {top[0]['share_pct']}% of the total)."
                 if top else f"No production data for {crop_label} in {s}.")
        table_cols = ["district_name", "province_name", "est_production_kg", "share_pct", "area_weighted_yield_kg_ha"]
        codes = [x["season_code"] for x in refs["seasons"]]
        nxt = [f"{crop_label} yield by district"] if crop else ["Top crops in " + (s or "the latest season")]
        if len(codes) >= 2:
            nxt.insert(0, f"Compare {crop_label if crop else 'crop'} production {codes[-2]} and {codes[-1]}")
        return _out(reply, chart, rows, table_cols, nxt)

    if intent == "yield_by_district":
        s = season or _latest_season(refs)
        rows = db.report(username, "AGRI_REPORT_PKG.TOP_DISTRICTS_BY_YIELD", [crop_id, s, 10])
        chart = {"type": "bar", "title": f"{crop_label} yield by district, {s}", "unit": "kg/ha",
                 "labels": [r["district_name"] for r in rows],
                 "datasets": [{"label": "Yield (kg/ha)", "data": [r["area_weighted_yield_kg_ha"] for r in rows]}]}
        reply = (f"{rows[0]['district_name']} had the highest {crop_label} yield in {s}, "
                 f"about {_fmt(rows[0]['area_weighted_yield_kg_ha'], 'kg/ha')}."
                 if rows else f"Not enough {crop_label} records in {s} to rank districts (at least 5 needed).")
        return _out(reply, chart, rows, ["yield_rank", "district_name", "province_name",
                                         "area_weighted_yield_kg_ha", "records_with_yield"],
                    [f"Average {crop_label} yield", f"Does fertilizer improve {crop_label} yield?"])

    if intent == "production_trend":
        if crop:
            rows = db.report(username, "AGRI_REPORT_PKG.PRODUCTION_TREND", [crop_id])
            chart = {"type": "line", "title": f"{crop_label} production by season", "unit": "t",
                     "labels": [r["season_code"] for r in rows],
                     "datasets": [{"label": crop_label, "data": [_t(r["est_production_kg"]) for r in rows]}]}
            cols = ["season_code", "est_production_kg", "area_weighted_yield_kg_ha", "production_records"]
        else:
            rows = db.report(username, "AGRI_DASH_PKG.CROP_TREND", [3])
            labels = list(dict.fromkeys(r["season_code"] for r in rows))
            series = {}
            for r in rows:
                series.setdefault(r["crop_name"], {})[r["season_code"]] = _t(r["est_production_kg"])
            chart = {"type": "line", "title": "Production of the main crops by season", "unit": "t",
                     "labels": labels,
                     "datasets": [{"label": k, "data": [v.get(s) for s in labels]} for k, v in series.items()]}
            cols = ["season_code", "crop_name", "est_production_kg"]
        reply = "Here is production season by season." if rows else "No production data found."
        if crop and len(rows) >= 2 and rows[0].get("est_production_kg"):
            a, b = rows[0]["est_production_kg"], rows[-1]["est_production_kg"] or 0
            pct = 100.0 * (b - a) / a
            reply = (f"{crop_label} production went from {_fmt(_t(a), 't')} in {rows[0]['season_code']} "
                     f"to {_fmt(_t(b), 't')} in {rows[-1]['season_code']} ({pct:+.1f}%).")
        return _out(reply, chart, rows, cols, ["Top crops in the latest season", "Show maize production by district"])

    if intent == "production_change":
        codes = [x["season_code"] for x in refs["seasons"]]
        s_from = _season(plan.get("season_from"), refs["seasons"]) or (codes[-2] if len(codes) > 1 else None)
        s_to = _season(plan.get("season_to"), refs["seasons"]) or (codes[-1] if codes else None)
        rows = db.report(username, "AGRI_REPORT_PKG.PRODUCTION_CHANGE", [s_from, s_to, crop_id])
        top = rows[:8]
        chart = {"type": "bar", "title": f"Production {s_from} vs {s_to}", "unit": "t",
                 "labels": [r["crop_name"] for r in top],
                 "datasets": [{"label": s_from, "data": [_t(r["est_production_kg_from"]) for r in top]},
                              {"label": s_to, "data": [_t(r["est_production_kg_to"]) for r in top]}]}
        reply = f"Production per crop in {s_from} and {s_to}."
        if crop and rows and rows[0].get("est_change_pct") is not None:
            reply = f"{crop_label} production changed by {rows[0]['est_change_pct']:+.1f}% from {s_from} to {s_to}."
        return _out(reply, chart, rows, ["crop_name", "est_production_kg_from", "est_production_kg_to",
                                         "est_change_pct"], ["Production trend of the main crops"])

    if intent == "average_yield":
        rows = db.report(username, "AGRI_REPORT_PKG.AVERAGE_YIELD", [crop_id, season])
        r = rows[0] if rows else {}
        chart = {"type": "bar", "title": f"{crop_label} yield, {r.get('season', season or 'all seasons')}",
                 "unit": "kg/ha", "labels": ["25th percentile", "Median", "Mean", "Area weighted", "75th percentile"],
                 "datasets": [{"label": "Yield (kg/ha)", "data": [r.get("p25_yield_kg_ha"), r.get("median_yield_kg_ha"),
                                                                  r.get("mean_yield_kg_ha"),
                                                                  r.get("area_weighted_yield_kg_ha"),
                                                                  r.get("p75_yield_kg_ha")]}]}
        reply = (f"The typical (median) {crop_label} yield is {_fmt(r.get('median_yield_kg_ha'), 'kg/ha')}, "
                 f"from {r.get('records_with_yield', 0):,} plots." if r else f"No yield data for {crop_label}.")
        return _out(reply, chart, rows, list(r.keys()) if r else [],
                    [f"{crop_label} yield by district", f"Does fertilizer improve {crop_label} yield?"])

    if intent == "practice_effect":
        rows = db.report(username, "AGRI_REPORT_PKG.PRACTICE_EFFECT", [crop_id, season])
        yn = {"Y": "with", "N": "without", "?": "unknown"}
        labels = [f"Fertilizer {yn.get(r['inorganic_fertilizer'], '?')}, irrigation {yn.get(r['irrigated'], '?')}"
                  .replace("Fertilizer with", "With fertilizer").replace("Fertilizer without", "No fertilizer")
                  for r in rows]
        chart = {"type": "bar", "title": f"{crop_label} yield by practice", "unit": "kg/ha", "labels": labels,
                 "datasets": [{"label": "Median yield (kg/ha)", "data": [r["median_yield_kg_ha"] for r in rows]}]}
        with_f = [r for r in rows if r["inorganic_fertilizer"] == "Y" and r["irrigated"] == "N"]
        without = [r for r in rows if r["inorganic_fertilizer"] == "N" and r["irrigated"] == "N"]
        reply = f"Median {crop_label} yield for each combination of fertilizer and irrigation."
        if with_f and without and without[0]["median_yield_kg_ha"]:
            a, b = without[0]["median_yield_kg_ha"], with_f[0]["median_yield_kg_ha"]
            reply = (f"On plots without irrigation, the median {crop_label} yield is {_fmt(b, 'kg/ha')} with "
                     f"inorganic fertilizer and {_fmt(a, 'kg/ha')} without ({100.0 * (b - a) / a:+.0f}%). "
                     "This is an association, not proof that fertilizer caused it.")
        return _out(reply, chart, rows, ["inorganic_fertilizer", "irrigated", "records_with_yield",
                                         "median_yield_kg_ha", "mean_yield_kg_ha"], [f"{crop_label} yield by district"])

    if intent == "district_vs_national":
        if not district:
            return {"reply": "Which district? For example Musanze, Huye or Nyagatare.",
                    "suggestions": [f"{crop_label} yield in {d} compared with the country"
                                    for d in ("Musanze", "Huye", "Nyagatare")]}
        rows = db.report(username, "AGRI_REPORT_PKG.YIELD_CONTEXT", [crop_id, district["district_id"]])
        names = {"DISTRICT": district["district_name"], "PROVINCE": district["province_name"], "NATIONAL": "Rwanda"}
        chart = {"type": "bar", "title": f"{crop_label} yield: {district['district_name']} in context", "unit": "kg/ha",
                 "labels": [names.get(r["level_name"], r["level_name"]) for r in rows],
                 "datasets": [{"label": "Median yield (kg/ha)", "data": [r["median_yield_kg_ha"] for r in rows]}]}
        d = next((r for r in rows if r["level_name"] == "DISTRICT"), None)
        n = next((r for r in rows if r["level_name"] == "NATIONAL"), None)
        reply = "Median yield in the district, its province and the whole country."
        if d and n and d.get("median_yield_kg_ha") and n.get("median_yield_kg_ha"):
            diff = 100.0 * (d["median_yield_kg_ha"] - n["median_yield_kg_ha"]) / n["median_yield_kg_ha"]
            word = "above" if diff >= 0 else "below"
            reply = (f"In {district['district_name']}, the median {crop_label} yield is "
                     f"{_fmt(d['median_yield_kg_ha'], 'kg/ha')}, {abs(diff):.0f}% {word} the national median.")
        return _out(reply, chart, rows, ["level_name", "records_with_yield", "median_yield_kg_ha",
                                         "pct_with_fertilizer", "pct_irrigated"], [])

    if intent == "predict_yield":
        return _predict_answer(plan, crop, district, season, refs)

    if intent == "top_crops":
        rows = db.report(username, "AGRI_DASH_PKG.TOP_CROPS", [season, 10])
        s = season or (rows[0]["season_code"] if rows else "")
        chart = {"type": "bar", "title": f"Top crops by production, {s}", "unit": "t",
                 "labels": [r["crop_name"] for r in rows],
                 "datasets": [{"label": "Estimated production (t)", "data": [_t(r["est_production_kg"]) for r in rows]}]}
        reply = (f"{rows[0]['crop_name']} is the biggest crop by weight in {s} ({rows[0]['share_pct']}% of production)."
                 if rows else "No production data found.")
        return _out(reply, chart, rows, ["crop_name", "est_production_kg", "share_pct", "median_yield_kg_ha"],
                    ["Production trend of the main crops"])

    return {"reply": "Sorry, I could not work that out.", "suggestions": []}


def _predict_answer(plan, crop, district, season, refs):
    from .predictor import ModelNotReady, get_predictor  # noqa: PLC0415
    if not district:
        return {"reply": f"In which district? For example: expected {crop['crop_name'].lower()} yield in Musanze.",
                "suggestions": [f"Expected {crop['crop_name'].lower()} yield in {d}" for d in ("Musanze", "Huye", "Nyagatare")]}
    letter = (season or "A")[-1]
    form = {"crop_id": crop["crop_id"], "district_id": district["district_id"], "season_letter": letter,
            "area_ha": 0.1, "seed_type_code": None, "organic_fertilizer": False, "pesticide": False, "irrigated": False}
    try:
        with_f = get_predictor().predict({**form, "inorganic_fertilizer": True})
        no_f = get_predictor().predict({**form, "inorganic_fertilizer": False})
    except ModelNotReady as e:
        return {"reply": f"The prediction model is not ready yet: {e}", "suggestions": []}
    except ValueError as e:
        return {"reply": str(e), "suggestions": []}
    name = crop["crop_name"]
    chart = {"type": "bar", "unit": "kg/ha", "title": f"Expected {name.lower()} yield, {district['district_name']}, season {letter}",
             "labels": ["Without fertilizer", "With fertilizer"],
             "datasets": [{"label": "Low (likely)", "data": [no_f["low_kg_ha"], with_f["low_kg_ha"]]},
                          {"label": "Estimate", "data": [no_f["predicted_yield_kg_ha"], with_f["predicted_yield_kg_ha"]]},
                          {"label": "High (likely)", "data": [no_f["high_kg_ha"], with_f["high_kg_ha"]]}]}
    reply = (f"For {name.lower()} in {district['district_name']}, season {letter}, the model expects about "
             f"{_fmt(no_f['predicted_yield_kg_ha'], 'kg/ha')} without inorganic fertilizer "
             f"(likely {_fmt(no_f['low_kg_ha'])} to {_fmt(no_f['high_kg_ha'])}) and about "
             f"{_fmt(with_f['predicted_yield_kg_ha'], 'kg/ha')} with it. It is an estimate: 8 in 10 real yields fall in the range. "
             "Use the Yield Prediction page to set all the details and save it.")
    rows = [{"case": "No inorganic fertilizer", "estimate_kg_ha": no_f["predicted_yield_kg_ha"], "low_kg_ha": no_f["low_kg_ha"],
             "high_kg_ha": no_f["high_kg_ha"]},
            {"case": "With inorganic fertilizer", "estimate_kg_ha": with_f["predicted_yield_kg_ha"], "low_kg_ha": with_f["low_kg_ha"],
             "high_kg_ha": with_f["high_kg_ha"]}]
    return _out(reply, chart, rows, ["case", "estimate_kg_ha", "low_kg_ha", "high_kg_ha"],
                [f"{name} yield in {district['district_name']} compared with the country"])


INTENT_LABEL = {"yield_by_district": "Yield by district", "average_yield": "Average yield",
                "practice_effect": "Practice effect", "district_vs_national": "District compared with the country",
                "predict_yield": "Expected yield"}


def _out(reply, chart, rows, cols, suggestions):
    cols = [c for c in cols if not rows or c in rows[0]]
    return {"reply": reply, "chart": chart,
            "table": {"columns": cols, "rows": [[r.get(c) for c in cols] for r in rows[:50]]},
            "suggestions": suggestions}


def summarise_with_ollama(question: str, result: dict) -> Optional[str]:
    """Let the model rewrite the answer from the numbers (aggregates only)."""
    chart = result.get("chart") or {}
    facts = {"title": chart.get("title"), "unit": chart.get("unit"), "labels": chart.get("labels", [])[:12],
             "series": [{"label": d["label"], "data": d["data"][:12]} for d in chart.get("datasets", [])],
             "draft_answer": result.get("reply")}
    msgs = [{"role": "system", "content":
             "You explain agricultural statistics from Rwanda's AHS 2024 survey to policy makers. "
             "Answer in at most 3 short sentences using only the numbers given. Do not invent numbers. "
             "Production is in tonnes (t) and yield in kg/ha. Plain text, no lists, no markdown."},
            {"role": "user", "content": f"Question: {question}\nData: {json.dumps(facts)}"}]
    text = _ollama_chat(msgs, temperature=0.2).strip()
    return text or None


# ----------------------------------------------------------------- entry point
def answer(db, username: str, message: str, history: Optional[list] = None) -> dict:
    history = history or []
    refs = load_refs(db, username)
    source, note = "rules", None
    plan = None
    if ollama_available() and time.time() >= _ollama_down["until"]:
        try:
            plan = plan_with_ollama(message, history, refs)
            source = "ollama"
            _ollama_down["noted"] = False
        except Exception as e:  # noqa: BLE001  (unreachable server, bad JSON, wrong key ...)
            # do not wait for a missing server on every question: try again in 2 minutes
            if isinstance(e, requests.exceptions.ConnectionError):
                _ollama_down["until"] = time.time() + 120
            if not _ollama_down["noted"]:
                note = f"Ollama did not answer ({type(e).__name__}), so simple rules are used for now."
                _ollama_down["noted"] = True
    if plan is None:
        plan = plan_with_rules(message, history, refs)

    result = run_plan(db, username, plan, refs)

    if source == "ollama" and result.get("chart"):
        try:
            better = summarise_with_ollama(message, result)
            if better:
                result["reply"] = better
        except Exception:  # noqa: BLE001  keep the template answer
            pass
    result.update(source=source, plan=plan)
    if note:
        result["note"] = note
    return result
