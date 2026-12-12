import re
import oracledb
from src.config import ORACLE_DSN, ORACLE_PASSWORD, ORACLE_USER

FORBIDDEN_SQL = re.compile(
    r"\b(INSERT|UPDATE|DELETE|DROP|ALTER|TRUNCATE|GRANT|REVOKE|MERGE|CREATE|EXEC|EXECUTE)\b",
    re.I,
)

BENCHMARK_SUMMARY = (
    "Grounded Reference Benchmarks: 2017 confirmed malaria peak = 5,940,533 cases (711.44/1,000); "
    "2023 = 549,326 cases (53.64/1,000); 2024 = 807,113 cases (77.14/1,000); "
    "2023 Open-Meteo optimal climate = 142/365 days (mean temp 20-30°C & humidity >=60%, max streak 17 consecutive days)."
)

# (sql_query, display_title) for V_Q1..V_Q6 used by 2_Dashboard.py and 3_AI_Dashboard.py
VIEW_MAP = {
    "q1": (
        "SELECT * FROM v_q1_district_provincial_incidence ORDER BY national_incidence_rank, district_name",
        "District & Provincial Malaria Incidence (V_Q1)",
    ),
    "q2": (
        "SELECT * FROM v_q2_climate_seasonality_impact ORDER BY yr DESC NULLS LAST, mo DESC NULLS LAST",
        "Climate & Seasonality Impact (V_Q2)",
    ),
    "q3": (
        "SELECT * FROM v_q3_vector_control_impact ORDER BY district_name",
        "Vector Control Impact — Nets & IRS (V_Q3)",
    ),
    "q4": (
        "SELECT * FROM v_q4_alerts_and_stock_risk ORDER BY days_open DESC NULLS LAST, district_name",
        "Surveillance Alerts & Stock Risk (V_Q4)",
    ),
    "q5": (
        "SELECT * FROM v_q5_breeding_streaks_vs_cases ORDER BY max_breeding_streak_prior_14d DESC NULLS LAST, report_date DESC NULLS LAST",
        "Breeding Streaks vs. Malaria Cases (V_Q5)",
    ),
    "q6": (
        "SELECT * FROM v_q6_four_week_forecast ORDER BY method_b_4wk_cases_adj DESC NULLS LAST, district_name",
        "4-Week Forecast & ACT Stock Outlook (V_Q6)",
    ),
}

# Extended read-only queries for general chatbot questions
EXTRA_QUERIES = {
    "facilities": (
        "SELECT f.facility_id, f.facility_name, f.facility_type, d.district_name, p.province_name, "
        "f.act_stock_on_hand, f.act_min_safety_stock "
        "FROM health_facilities f "
        "JOIN districts d ON d.district_id = f.district_id "
        "JOIN provinces p ON p.province_id = d.province_id "
        "ORDER BY d.district_name, f.facility_name",
        "Health Facilities & ACT Stock (HEALTH_FACILITIES)",
    ),
    "who": (
        "SELECT indicator_code, indicator_name, country_code, start_year, end_year, numeric_value, display_value "
        "FROM who_indicators ORDER BY start_year DESC, indicator_code",
        "WHO Malaria Reference Indicators (WHO_INDICATORS)",
    ),
}

KNOWN_DISTRICTS = [
    "bugesera", "burera", "gakenke", "gasabo", "gatsibo", "gicumbi",
    "gisagara", "huye", "kamonyi", "karongi", "kayonza", "kicukiro",
    "kirehe", "muhanga", "musanze", "ngoma", "ngororero", "nyabihu",
    "nyagatare", "nyamagabe", "nyanza", "nyaruguru", "nyarugenge",
    "rubavu", "ruhango", "rulindo", "rusizi", "rutsiro", "rwamagana",
]

PROVINCE_ALIASES = {
    "kigali": "city of kigali",
    "city of kigali": "city of kigali",
    "southern": "southern province",
    "southern province": "southern province",
    "western": "western province",
    "western province": "western province",
    "northern": "northern province",
    "northern province": "northern province",
    "eastern": "eastern province",
    "eastern province": "eastern province",
}


def _get_connection():
    return oracledb.connect(
        user=ORACLE_USER,
        password=ORACLE_PASSWORD,
        dsn=ORACLE_DSN,
    )


def is_forbidden_query(text: str) -> bool:
    return bool(FORBIDDEN_SQL.search(text or ""))


def query_view(view_key: str, limit: int = 10) -> tuple[str, list[dict]]:
    safe_limit = max(1, min(int(limit), 100))
    sql, title = VIEW_MAP[view_key]
    conn = _get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(sql)
            cols = [d[0].lower() for d in cur.description]
            rows = [dict(zip(cols, r)) for r in cur.fetchall()]
        return title, rows[:safe_limit]
    finally:
        conn.close()


def pick_topic_key(question: str) -> str:
    q = (question or "").lower()
    if any(w in q for w in ("who", "benchmark", "2017", "2023", "2024", "historical", "national trend")):
        if not any(w in q for w in ("district", "kigali", "streak", "forecast")):
            return "who"
    if any(w in q for w in ("facility", "facilities", "hospital", "health center", "clinic", "post")):
        return "facilities"
    if any(w in q for w in ("streak", "breeding", "consecutive", "14d", "14-day", "favorable", "v_q5")):
        return "q5"
    if any(w in q for w in ("forecast", "4-week", "4 week", "next month", "act", "stock", "doses", "v_q6")):
        return "q6"
    if any(w in q for w in ("alert", "warning", "outbreak", "acknowledge", "stockout", "v_q4")):
        return "q4"
    if any(w in q for w in ("vector", "net", "nets", "irs", "spray", "coverage", "v_q3")):
        return "q3"
    if any(w in q for w in ("climate", "temp", "temperature", "humid", "humidity", "rain", "rainfall", "season", "month", "v_q2")):
        return "q2"
    return "q1"


def filter_rows(question: str, rows: list[dict], limit: int = 10) -> tuple[list[dict], str | None]:
    if not rows:
        return rows, None

    q_lower = (question or "").lower()
    matched_districts = [d for d in KNOWN_DISTRICTS if re.search(rf"\b{re.escape(d)}\b", q_lower)]
    matched_provinces = [
        prov_full for alias, prov_full in PROVINCE_ALIASES.items()
        if re.search(rf"\b{re.escape(alias)}\b", q_lower)
    ]

    filtered = rows
    scope_label = None

    if matched_districts:
        filtered = [
            r for r in filtered
            if str(r.get("district_name", "")).lower() in matched_districts
        ]
        scope_label = ", ".join(d.title() for d in matched_districts)
    elif matched_provinces:
        filtered = [
            r for r in filtered
            if str(r.get("province_name", "")).lower() in matched_provinces
        ]
        scope_label = ", ".join(p.title() for p in dict.fromkeys(matched_provinces))

    years_in_q = re.findall(r"\b(201[5-9]|202[0-6])\b", q_lower)
    if years_in_q:
        target_years = {int(y) for y in years_in_q}
        year_matched = [
            r for r in filtered
            if any(
                str(r.get(col, "")).isdigit() and int(r.get(col)) in target_years
                for col in ("epi_year", "yr", "start_year", "end_year")
                if r.get(col) is not None
            )
        ]
        if year_matched:
            filtered = year_matched

    safe_limit = max(1, min(int(limit), 50))
    return filtered[:safe_limit], scope_label


def build_smart_answer(question: str, title: str, rows: list[dict], scope_label: str | None) -> str:
    if not rows:
        target_msg = f" for **{scope_label}**" if scope_label else ""
        return (
            f"**{title}** returned **0** matching rows{target_msg} in `FIACRE`. "
            f"Try broadening the district/province name or check if data is loaded for that view."
        )

    lines = [
        f"**{title}** — found **{len(rows)}** matching row(s)"
        + (f" for **{scope_label}**" if scope_label else "")
        + "."
    ]

    for col, label in [
        ("total_confirmed_cases", "Total Confirmed Cases"),
        ("total_suspected_cases", "Total Suspected Cases"),
        ("incidence_per_1000", "Incidence per 1,000 (Max)"),
        ("method_b_4wk_cases_adj", "4-Week Forecast Cases (Method B)"),
        ("method_b_act_doses_needed", "4-Week ACT Doses Needed (Method B)"),
        ("current_act_stock", "Current ACT Stock"),
        ("max_breeding_streak_prior_14d", "Max 14-Day Breeding Streak (Days)"),
    ]:
        vals = [r[col] for r in rows if isinstance(r.get(col), (int, float))]
        if vals:
            if "max" in label.lower() or "streak" in col:
                lines.append(f"- **{label}:** `{max(vals):,.2f}`")
            else:
                lines.append(f"- **{label}:** `{sum(vals):,.0f}`")

    q_lower = (question or "").lower()
    if any(w in q_lower for w in ("2017", "2023", "2024", "benchmark", "history", "peak")):
        lines.append(f"- {BENCHMARK_SUMMARY}")

    return "\n".join(lines)


def query_project_data(question: str, limit: int = 10) -> tuple[str, str, list[dict]]:
    topic_key = pick_topic_key(question)
    all_queries = {**VIEW_MAP, **EXTRA_QUERIES}
    sql, title = all_queries[topic_key]

    conn = _get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(sql)
            cols = [d[0].lower() for d in cur.description]
            raw_rows = [dict(zip(cols, r)) for r in cur.fetchall()]
        filtered_rows, scope_label = filter_rows(question, raw_rows, limit=limit)
        answer_text = build_smart_answer(question, title, filtered_rows, scope_label)
        return title, answer_text, filtered_rows
    finally:
        conn.close()