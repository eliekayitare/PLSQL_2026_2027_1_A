import json
import re
import oracledb
import requests

OLLAMA_URL = "http://localhost:11434/api/generate"
MODEL = "llama3.2:3b"
NO_DATA = "I don't have that data in AgriRain Sentinel."
ABOUT = (
    "AgriRain Sentinel is a rain risk and planting advice system for Rwandan farmers. "
    "It stores daily rainfall from 2016 to 2025 for Kigali, Musanze, Huye, Rubavu, Nyagatare and Rwamagana, "
    "predicts the rain of the coming seasons, tells farmers which crops fit the expected rain in their district, "
    "and raises dry-spell and flood alerts. Farmers, cooperative officers and admins use it. "
    "You can ask about rainfall on a day, month, season or year, crop advice, alerts, predictions, "
    "crop water needs and rainfall trends in the six districts."
)
DISTRICTS = ["Kigali", "Musanze", "Huye", "Rubavu", "Nyagatare", "Rwamagana"]
CROPS = {"maize": "Maize", "beans": "Beans", "bean": "Beans", "irish potato": "Irish potato", "potato": "Irish potato",
         "sorghum": "Sorghum", "rice": "Rice", "soybean": "Soybean", "soya": "Soybean", "groundnut": "Groundnut"}
MONTHS = ["january", "february", "march", "april", "may", "june", "july",
          "august", "september", "october", "november", "december"]

VIEWS = {
    "v_daily_rain": {
        "label": "daily rainfall",
        "about": "Rain (mm) and min/max temperature for one district on one day, 2016-2025.",
        "year": "rain_year", "month": "rain_month", "date": "reading_date", "season": "season_code",
        "crop": None, "district": True, "order": "reading_date desc"},
    "v_monthly_rain": {
        "label": "monthly rainfall",
        "about": "Total rain per district for each month of each year, with missing days.",
        "year": "rain_year", "month": "rain_month", "date": None, "season": None,
        "crop": None, "district": True, "order": "rain_year desc, rain_month"},
    "v_season_rainfall": {
        "label": "season rainfall",
        "about": "Total rain per district for each season (A, B, C) and year, with wettest and driest rank.",
        "year": "season_year", "month": None, "date": None, "season": "season_code",
        "crop": None, "district": True, "order": "season_year desc, season_code, wettest_rank"},
    "v_yearly_rainfall": {
        "label": "yearly rainfall",
        "about": "Total rain per district for each year and the change from the year before.",
        "year": "rain_year", "month": None, "date": None, "season": None,
        "crop": None, "district": True, "order": "rain_year desc"},
    "v_rainfall_trend": {
        "label": "rainfall trend",
        "about": "Whether each district is getting wetter or drier (mm per year) and its average yearly rain.",
        "year": None, "month": None, "date": None, "season": None,
        "crop": None, "district": True, "order": "change_mm_per_year desc"},
    "v_alert_list": {
        "label": "alerts",
        "about": "Each drought, flood and below-prediction alert: district, date, crop and message.",
        "year": "alert_year", "month": "alert_month", "date": "alert_date", "season": None,
        "crop": "crop_name", "district": True, "order": "alert_date desc"},
    "v_alerts_per_year": {
        "label": "alert counts",
        "about": "Number of drought, flood and below-prediction alerts per district per year.",
        "year": "alert_year", "month": None, "date": None, "season": None,
        "crop": None, "district": True, "order": "alert_year desc"},
    "v_dry_spell_risk": {
        "label": "dry-spell risk",
        "about": "Dry-spell (drought) risk for each crop in each district and season, ranked.",
        "year": None, "month": None, "date": None, "season": "season_code",
        "crop": "crop_name", "district": True, "order": "season_code, risk_rank"},
    "v_crop_recommendations": {
        "label": "crop recommendations",
        "about": "Crop advice per district, crop, season and year (2026, 2027): recommended, risky or not suitable, with predicted rain and reason.",
        "year": "season_year", "month": None, "date": None, "season": "season_code",
        "crop": "crop_name", "district": True, "order": "season_year, season_code, crop_name"},
    "v_best_planting_month": {
        "label": "best planting season",
        "about": "Best season and planting month for each crop in each district.",
        "year": "season_year", "month": None, "date": None, "season": None,
        "crop": "crop_name", "district": True, "order": "season_year, crop_name"},
    "v_next_month_forecast": {
        "label": "next month forecast",
        "about": "Expected rain next month for each district and its risk level.",
        "year": None, "month": None, "date": None, "season": None,
        "crop": None, "district": True, "order": "district_name"},
    "v_monthly_predictions": {
        "label": "monthly predictions",
        "about": "Predicted rain (mm) for each district and each month of 2026 and 2027.",
        "year": "pred_year", "month": "pred_month", "date": None, "season": None,
        "crop": None, "district": True, "order": "pred_year, pred_month"},
    "v_prediction_tests": {
        "label": "prediction accuracy test",
        "about": "Accuracy test of the two prediction methods (seasonal average and linear regression) on 2025.",
        "year": "test_year", "month": "test_month", "date": None, "season": None,
        "crop": None, "district": True, "order": "test_month"},
    "v_crop_water_needs": {
        "label": "crop water needs",
        "about": "How much rain each crop needs per season (min and max mm), its dry-days limit and daily flood limit.",
        "year": None, "month": None, "date": None, "season": "season_code",
        "crop": "crop_name", "district": False, "order": "crop_name, season_code"},
    "v_district_info": {
        "label": "district information",
        "about": "Each district's location, elevation and cooperatives.",
        "year": None, "month": None, "date": None, "season": None,
        "crop": None, "district": True, "order": "district_name"},
}

EXAMPLES = """Examples:
Question: Which crops should I plant in Huye in Season B? -> {"views": ["v_crop_recommendations"]}
Question: Were there floods in Rubavu in 2023? -> {"views": ["v_alert_list"]}
Question: How much rain fell in Kigali on 2024-04-10? -> {"views": ["v_daily_rain"]}
Question: How much water does maize need? -> {"views": ["v_crop_water_needs"]}
Question: Is it a good idea to plant maize in Nyagatare and how much rain is expected in March 2026? -> {"views": ["v_crop_recommendations", "v_monthly_predictions"]}
Question: Which district is the driest? -> {"views": ["v_rainfall_trend"]}
Question: What is the price of beans in Kigali? -> {"views": ["none"]}
Question: Hello, what can you do? -> {"views": ["about"]}"""


def connect():
    return oracledb.connect(user="agrirain_ai", password="ai12345", dsn="Gyslain:1521/xepdb1")


def call_ollama(prompt, as_json):
    body = {"model": MODEL, "prompt": prompt, "stream": False,
            "options": {"temperature": 0, "num_ctx": 8192}}
    if as_json:
        body["format"] = "json"
    response = requests.post(OLLAMA_URL, json=body, timeout=300)
    response.raise_for_status()
    return response.json()["response"].strip()


def choose_views(question):
    view_list = "\n".join(name + ": " + VIEWS[name]["about"] for name in VIEWS)
    prompt = (
        "You route questions for AgriRain Sentinel, a rainfall and crop advice system for 6 Rwandan districts: "
        + ", ".join(DISTRICTS) + ".\n"
        "Pick the ONE or TWO views below that best answer the question.\n"
        "Use \"about\" for greetings or questions about AgriRain Sentinel itself.\n"
        "Use \"none\" only if the question is not about rainfall, weather, crops, alerts or predictions "
        "in these districts (for example prices, markets, people, courses or news).\n\n"
        + view_list + "\n\n" + EXAMPLES + "\n\n"
        "Reply with JSON only: {\"views\": [\"view name\"]}\n\n"
        "Question: " + question
    )
    try:
        choice = json.loads(call_ollama(prompt, True))
    except json.JSONDecodeError:
        choice = {}

    picked = choice.get("views", choice.get("view", []))
    if isinstance(picked, str):
        picked = [picked]

    views = []
    for name in picked:
        name = str(name).strip().lower()
        if name in VIEWS and name not in views:
            views.append(name)
        if name == "about":
            return ["about"]
    if not views and "agrirain" in question.lower():
        return ["about"]
    return views[:2]


def read_filters(question):
    text = question.lower()
    filters = {"district": "", "crop": "", "year": 0, "month": 0, "date": "", "season": ""}
    for name in DISTRICTS:
        if name.lower() in text:
            filters["district"] = name
    for word in sorted(CROPS, key=len, reverse=True):
        if re.search(r"\b" + word + r"\b", text):
            filters["crop"] = CROPS[word]
            break
    found = re.search(r"\b(20\d\d)-(\d\d)-(\d\d)\b", text)
    if found:
        filters["date"] = found.group()
    found = re.search(r"\b20\d\d\b", text)
    if found:
        filters["year"] = int(found.group())
    for number, month in enumerate(MONTHS, start=1):
        pattern = r"\b" + month + r"\b"
        if month == "may":
            pattern = r"\b(in|of|for|during|next|last)\s+may\b|\bmay\s+20\d\d\b"
        if re.search(pattern, text):
            filters["month"] = number
    found = re.search(r"\bseason\s+([abc])\b", text)
    if found:
        filters["season"] = found.group(1).upper()
    return filters


def fetch_rows(view, filters):
    info = VIEWS[view]
    conditions = []
    binds = {}
    if info["district"] and filters["district"]:
        conditions.append("district_name = :district")
        binds["district"] = filters["district"]
    if info["crop"] and filters["crop"]:
        conditions.append(info["crop"] + " = :crop")
        binds["crop"] = filters["crop"]
    if info["date"] and filters["date"]:
        conditions.append("trunc(" + info["date"] + ") = to_date(:day, 'yyyy-mm-dd')")
        binds["day"] = filters["date"]
    else:
        if info["year"] and filters["year"]:
            conditions.append(info["year"] + " = :year")
            binds["year"] = filters["year"]
        if info["month"] and filters["month"]:
            conditions.append(info["month"] + " = :month")
            binds["month"] = filters["month"]
    if info["season"] and filters["season"]:
        conditions.append(info["season"] + " = :season")
        binds["season"] = filters["season"]

    sql = "select * from agrirain." + view
    if conditions:
        sql = sql + " where " + " and ".join(conditions)
    sql = sql + " order by " + info["order"] + " fetch first 60 rows only"

    with connect() as conn:
        with conn.cursor() as cur:
            cur.execute(sql, binds)
            columns = [c[0].lower() for c in cur.description]
            rows = cur.fetchall()
    return sql, columns, rows


def format_rows(columns, rows):
    lines = []
    for row in rows:
        parts = []
        for column, value in zip(columns, row):
            if column.endswith("_id") or value is None:
                continue
            if hasattr(value, "strftime"):
                value = value.strftime("%Y-%m-%d")
            parts.append(column + "=" + str(value))
        lines.append("; ".join(parts))
    return "\n".join(lines)


def write_answer(question, blocks):
    prompt = (
        "You are the friendly assistant of AgriRain Sentinel, a rain risk and crop advice system for Rwandan farmers.\n"
        "Answer the question using ONLY the data below. Do not use outside knowledge and do not guess.\n"
        "If the data does not contain the answer, reply exactly: " + NO_DATA + "\n"
        "Answer in simple words for a farmer, in under 100 words, with numbers and units (mm, days).\n"
        "Do not mention views, tables, SQL or databases.\n\n"
        + blocks + "\n\n"
        "Question: " + question
    )
    return call_ollama(prompt, False)


def ask(question):
    result = {"question": question, "answer": NO_DATA, "sources": []}
    views = choose_views(question)
    if not views:
        return result
    if views == ["about"]:
        result["answer"] = ABOUT
        result["sources"].append({"label": "AgriRain description", "view": "built-in text, no AI", "sql": "-", "rows": 0})
        return result

    filters = read_filters(question)
    blocks = []
    for view in views:
        sql, columns, rows = fetch_rows(view, filters)
        result["sources"].append({"label": VIEWS[view]["label"], "view": view, "sql": sql, "rows": len(rows)})
        if rows:
            blocks.append("Data about " + VIEWS[view]["label"] + ":\n" + format_rows(columns, rows))

    if blocks:
        result["answer"] = write_answer(question, "\n\n".join(blocks))
    return result


def main():
    print("AgriRain Sentinel - ask in normal words (type exit to stop)")
    while True:
        question = input("\nYour question: ").strip()
        if question.lower() in ("exit", "quit", ""):
            break
        try:
            result = ask(question)
        except requests.exceptions.ConnectionError:
            print("Ollama is not running. Open the Ollama app and try again.")
            continue
        except oracledb.DatabaseError as e:
            print("Oracle refused:", e.args[0].message.split("\n")[0])
            continue
        print("Answer:", result["answer"])
        if result["sources"]:
            print("Based on:", ", ".join(s["label"] for s in result["sources"]))


if __name__ == "__main__":
    main()
