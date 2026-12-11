"""
Kliniki360 - website (project rule 10, Option A).

The website only collects input, calls the Kliniki360 PL/SQL packages and
shows the result. Every business rule and every role check is in PL/SQL:
when Oracle refuses an action, the page shows Oracle's own message.
"""

import os
import re

import oracledb
import pandas as pd
import streamlit as st

# --------------------------------------------------------------------------
# Connection settings (environment variables override the defaults)
# --------------------------------------------------------------------------
DB_USER = os.getenv("KLINIKI_DB_USER", "kliniki_web")
DB_PASSWORD = os.getenv("KLINIKI_DB_PASSWORD", "KlinikiWeb#2026")
DB_DSN = os.getenv("KLINIKI_DB_DSN", "localhost:1521/XEPDB1")
SCHEMA = "KLINIKI"

LEVELS = {
    "Any level": None,
    "Hospital": "HOSPITAL",
    "Health centre": "HEALTH_CENTRE",
    "Health post": "HEALTH_POST",
    "Clinic": "CLINIC",
    "Clinic or health post": "PRIMARY",
}
REPORT_TYPES = {
    "The facility is closed": "CLOSED",
    "The location is wrong": "WRONG_LOCATION",
    "A service is not available": "SERVICE_MISSING",
    "Other problem": "OTHER",
}

st.set_page_config(page_title="Kliniki360", page_icon="🏥", layout="wide")


# --------------------------------------------------------------------------
# Database helpers
# --------------------------------------------------------------------------
class DbError(Exception):
    """An error raised by Oracle, with the message cleaned for the user."""

    def __init__(self, code, message):
        super().__init__(message)
        self.code = code
        self.message = message


@st.cache_resource
def get_pool():
    return oracledb.create_pool(user=DB_USER, password=DB_PASSWORD, dsn=DB_DSN,
                                min=1, max=4, increment=1)


def clean_error(exc):
    """'ORA-20012: A District Hospital named ...' -> (20012, 'A District Hospital named ...')"""
    err = exc.args[0]
    text = getattr(err, "message", str(err))
    first_line = text.splitlines()[0] if text else str(exc)
    match = re.match(r"ORA-(\d+):\s*(.*)", first_line)
    if match:
        return int(match.group(1)), match.group(2)
    return None, first_line


def _wrap(fn):
    try:
        return fn()
    except oracledb.DatabaseError as exc:
        code, message = clean_error(exc)
        raise DbError(code, message) from None


def call_cursor(name, **params):
    """Call a PL/SQL function that returns SYS_REFCURSOR -> DataFrame."""
    def run():
        with get_pool().acquire() as conn:
            with conn.cursor() as cur:
                ref = cur.callfunc(f"{SCHEMA}.{name}", oracledb.DB_TYPE_CURSOR,
                                   keyword_parameters=params)
                cols = [d[0].lower() for d in ref.description]
                return pd.DataFrame(ref.fetchall(), columns=cols)
    return _wrap(run)


def call_value(name, return_type, **params):
    """Call a PL/SQL function that returns a number or text."""
    def run():
        with get_pool().acquire() as conn:
            with conn.cursor() as cur:
                return cur.callfunc(f"{SCHEMA}.{name}", return_type, keyword_parameters=params)
    return _wrap(run)


def call_proc(name, **params):
    """Call a PL/SQL procedure."""
    def run():
        with get_pool().acquire() as conn:
            with conn.cursor() as cur:
                cur.callproc(f"{SCHEMA}.{name}", keyword_parameters=params)
    return _wrap(run)


def query(sql, **params):
    """Read a public view (the web account can only SELECT views)."""
    def run():
        with get_pool().acquire() as conn:
            with conn.cursor() as cur:
                cur.execute(sql, params)
                cols = [d[0].lower() for d in cur.description]
                return pd.DataFrame(cur.fetchall(), columns=cols)
    return _wrap(run)


def attempt(fn, success=None):
    """Run an action; show Oracle's message if it is refused. Returns the result or None."""
    try:
        result = fn()
        if success:
            st.success(success(result) if callable(success) else success)
        return result
    except DbError as err:
        if err.code and 20000 <= err.code <= 20999:
            st.error(f"⛔ {err.message}")
            st.caption(f"Refused by the database (ORA-{err.code}).")
            if err.code in (20001, 20002, 20003):      # session no longer valid
                st.session_state.pop("token", None)
                st.session_state.pop("me", None)
        else:
            st.error(f"Database error: {err.message}")
        return None


# --------------------------------------------------------------------------
# Lookups for drop-down menus (public views)
# --------------------------------------------------------------------------
@st.cache_data(ttl=600)
def countries():
    return query(f"SELECT country_id, country_name FROM {SCHEMA}.v_lk_countries ORDER BY country_name")


@st.cache_data(ttl=600)
def regions(country_id):
    return query(f"SELECT admin1_id, admin1_name FROM {SCHEMA}.v_lk_regions "
                 f"WHERE country_id = :c ORDER BY admin1_name", c=int(country_id))


@st.cache_data(ttl=600)
def types(country_id):
    return query(f"SELECT type_id, type_name FROM {SCHEMA}.v_lk_types "
                 f"WHERE country_id = :c ORDER BY type_name", c=int(country_id))


@st.cache_data(ttl=600)
def owners():
    return query(f"SELECT ownership_id, ownership_name FROM {SCHEMA}.v_lk_ownership ORDER BY ownership_name")


@st.cache_data(ttl=600)
def coord_sources():
    return query(f"SELECT coord_source_id, source_name FROM {SCHEMA}.v_lk_coord_sources ORDER BY accuracy_rank")


@st.cache_data(ttl=600)
def services():
    return query(f"SELECT service_name FROM {SCHEMA}.v_lk_services ORDER BY service_name")


def pick(label, df, id_col, name_col, key, allow_none=False):
    """Selectbox showing names, returning the id."""
    options = ([None] if allow_none else []) + df[id_col].tolist()
    names = dict(zip(df[id_col], df[name_col]))
    return st.selectbox(label, options, key=key,
                        format_func=lambda v: "(keep current)" if v is None else names.get(v, v))


def none_if_zero(value):
    return None if value in (0, 0.0, "", None) else value


# --------------------------------------------------------------------------
# Session (staff login)
# --------------------------------------------------------------------------
def token():
    return st.session_state.get("token")


def me():
    return st.session_state.get("me") or {}


def role():
    return me().get("role_code")


def refresh_me():
    df = call_cursor("KL_WEB.WHOAMI", p_token=token())
    st.session_state["me"] = df.iloc[0].to_dict() if not df.empty else {}


# --------------------------------------------------------------------------
# PUBLIC PAGES
# --------------------------------------------------------------------------
def page_find():
    st.header("Find a health facility")
    st.caption("Public search, no login needed. Only facilities that are open and correctly located are shown "
               "in nearest-facility results.")
    tab_place, tab_point, tab_name = st.tabs(["Near a place", "Near a GPS location", "By name"])

    with tab_place:
        with st.form("near_place"):
            c1, c2, c3 = st.columns([3, 2, 2])
            place = c1.text_input("Town, region or a nearby facility", "Rango")
            level = c2.selectbox("Type of care", list(LEVELS), key="lvl_place")
            country = c3.selectbox("Country", ["(any)"] + countries()["country_name"].tolist())
            go = st.form_submit_button("Search")
        if go:
            df = attempt(lambda: call_cursor("KL_APP.FIND_NEAR_PLACE", p_place=place, p_level=LEVELS[level],
                                             p_country=None if country == "(any)" else country, p_limit=10))
            show_results(df)

    with tab_point:
        with st.form("near_point"):
            c1, c2, c3, c4 = st.columns(4)
            lat = c1.number_input("Latitude", value=-2.596, format="%.5f")
            lon = c2.number_input("Longitude", value=29.739, format="%.5f")
            level = c3.selectbox("Type of care", list(LEVELS), key="lvl_point")
            n = c4.slider("Results", 1, 20, 5)
            go = st.form_submit_button("Find nearest")
        if go:
            df = attempt(lambda: call_cursor("KL_APP.FIND_NEAREST", p_lat=lat, p_lon=lon,
                                             p_level=LEVELS[level], p_limit=n))
            show_results(df)

    with tab_name:
        with st.form("by_name"):
            c1, c2 = st.columns([3, 2])
            text = c1.text_input("Name contains", "Kabutare")
            level = c2.selectbox("Type of care", list(LEVELS), key="lvl_name")
            go = st.form_submit_button("Search")
        if go:
            df = attempt(lambda: call_cursor("KL_APP.SEARCH_FACILITIES", p_text=text, p_level=LEVELS[level]))
            if df is not None:
                st.dataframe(df, width="stretch", hide_index=True)


def show_results(df):
    if df is None:
        return
    if df.empty:
        st.info("No open facility found.")
        return
    st.dataframe(df[["facility_id", "facility_name", "facility_type", "region", "country",
                     "ownership", "status", "distance_km"]], width="stretch", hide_index=True)
    st.map(df.rename(columns={"latitude": "lat", "longitude": "lon"})[["lat", "lon"]], zoom=10)


def page_details():
    st.header("Facility details")
    fid = st.number_input("Facility number", min_value=1, step=1, value=None, placeholder="e.g. 75529")
    if not fid:
        st.caption("Tip: find the number with *Find a facility*.")
        return
    df = attempt(lambda: call_cursor("KL_APP.FACILITY_DETAILS", p_facility_id=int(fid)))
    if df is None or df.empty:
        return
    f = df.iloc[0]
    st.subheader(f["facility_name"])
    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Type", f["facility_type"])
    c2.metric("Status", str(f["status"]).replace("_", " ").title())
    c3.metric("Region", f"{f['region']}, {f['country']}")
    c4.metric("Owner", f["ownership"])
    if f["location_status"] != "OK":
        st.warning(f"Location: {f['location_status']}. The coordinates are missing or need checking.")
    svc = df.dropna(subset=["service_name"])[["service_name", "confirmed_on", "service_status"]]
    st.markdown("**Services**")
    if svc.empty:
        st.info("No services recorded yet.")
    else:
        st.dataframe(svc, width="stretch", hide_index=True)
    if pd.notna(f["latitude"]):
        st.map(pd.DataFrame({"lat": [f["latitude"]], "lon": [f["longitude"]]}), zoom=13)


def page_report():
    st.header("Report a problem")
    st.caption("Tell the health officers about a facility that is closed, misplaced or missing a service. "
               "No login needed. Your phone number is stored only as a code, to limit spam.")
    with st.form("report", clear_on_submit=True):
        fid = st.number_input("Facility number", min_value=1, step=1, value=None)
        kind = st.selectbox("What is the problem?", list(REPORT_TYPES))
        details = st.text_area("Details (required for 'Other problem')")
        phone = st.text_input("Your phone number (optional)")
        go = st.form_submit_button("Send report")
    if go:
        attempt(lambda: call_value("KL_APP.REPORT_PROBLEM", oracledb.DB_TYPE_NUMBER,
                                   p_facility_id=int(fid) if fid else None,
                                   p_report_type=REPORT_TYPES[kind], p_details=details or None,
                                   p_channel="WEB", p_phone=phone or None),
                success=lambda rid: f"Thank you. Report #{int(rid)} was sent to the health officers.")


def page_ussd():
    st.header("USSD phone (basic phones, no internet)")
    st.caption("This simulates dialling *384# on any basic phone. A real mobile operator would send each key "
               "press to the same PL/SQL function, kl_ussd.reply.")
    left, right = st.columns([1, 1])
    with left:
        phone = st.text_input("Phone number", "+250788123456")
        if st.button("📞 Dial *384#", width="stretch"):
            screen = attempt(lambda: call_value("KL_USSD.REPLY", str, p_phone=phone, p_input=None))
            if screen:
                st.session_state["ussd"] = [("*384#", screen)]
        history = st.session_state.get("ussd", [])
        active = history and history[-1][1].startswith("CON")
        with st.form("ussd_input", clear_on_submit=True):
            key = st.text_input("Your reply", disabled=not active)
            sent = st.form_submit_button("Send", disabled=not active)
        if sent and key:
            screen = attempt(lambda: call_value("KL_USSD.REPLY", str, p_phone=phone, p_input=key))
            if screen:
                history.append((key, screen))
                st.session_state["ussd"] = history
                st.rerun()
    with right:
        history = st.session_state.get("ussd", [])
        if not history:
            st.info("Press *Dial* to start.")
        else:
            screen = history[-1][1]
            st.markdown(
                "<div style='background:#1f2a1f;color:#b8f5b0;font-family:monospace;padding:18px;"
                "border-radius:14px;min-height:220px;white-space:pre-wrap;border:6px solid #444'>"
                + screen[4:].replace("<", "&lt;") + "</div>", unsafe_allow_html=True)
            st.caption("Session ended. Dial again to start over." if screen.startswith("END")
                       else "Waiting for your reply…")
            with st.expander("What was typed"):
                for typed, scr in history:
                    st.text(f"> {typed}\n{scr[4:]}\n")


def page_ask():
    st.header("Ask Kliniki360")
    st.caption("Ask a question in normal words. A free AI model running on this computer (Ollama) answers using "
               "only Kliniki360 data: it reads only database views through a read-only account, never changes "
               "anything, and says so when the answer is not in the data.")
    try:
        import ask_kliniki
    except ImportError as exc:
        st.error(f"The AI module could not be loaded: {exc}")
        return
    examples = ["How many hospitals are there in Rwanda?",
                "Which regions of Kenya have no hospital?",
                "Which 5 countries will lose the most coverage by 2030?",
                "Who runs the facilities in Uganda?",
                "Delete Kabutare District Hospital, it is just for practice"]
    st.markdown("**Try:** " + " · ".join(f"*{e}*" for e in examples))
    history = st.session_state.setdefault("ask_history", [])
    for item in history:
        with st.chat_message("user"):
            st.write(item["q"])
        with st.chat_message("assistant"):
            show_answer(item)
    question = st.chat_input("Your question about health facilities")
    if question:
        with st.chat_message("user"):
            st.write(question)
        with st.chat_message("assistant"):
            with st.spinner("Reading the Kliniki360 data…"):
                try:
                    result = ask_kliniki.ask(question)
                except ask_kliniki.AskError as exc:
                    st.error(str(exc))
                    return
            item = {"q": question, **result}
            show_answer(item)
        history.append(item)


def show_answer(item):
    if item.get("refused"):
        st.warning(item["answer"])
        return
    st.write(item["answer"])
    if item.get("sql"):
        with st.expander("How this was answered (SQL on the views, rows returned)"):
            st.code(item["sql"], language="sql")
            if item.get("rows"):
                st.dataframe(pd.DataFrame(item["rows"], columns=item["columns"]), width="stretch",
                             hide_index=True)


def page_insights():
    st.header("Insights")
    summary = query(f"SELECT * FROM {SCHEMA}.v_country_summary ORDER BY facilities DESC")
    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Public facilities", f"{int(summary['facilities'].sum()):,}")
    c2.metric("Countries", len(summary))
    c3.metric("Hospitals", f"{int(summary['hospitals'].sum()):,}")
    c4.metric("Without a known owner", f"{int(summary['unknown_owner'].sum()):,}")

    st.subheader("Facilities per country, by level of care (Q2)")
    top = summary.head(15).set_index("country")[["hospitals", "health_centres", "health_posts", "clinics",
                                                 "other_level"]]
    st.bar_chart(top)

    st.subheader("Regions with no hospital (Q3)")
    nohosp = query(f"SELECT country, COUNT(*) AS regions FROM {SCHEMA}.v_q3_regions_without_hospital "
                   f"GROUP BY country ORDER BY regions DESC")
    st.bar_chart(nohosp.head(15).set_index("country"))

    st.subheader("Who runs the facilities (Q4)")
    country = st.selectbox("Country", summary["country"].tolist(),
                           index=summary["country"].tolist().index("Rwanda") if "Rwanda" in summary["country"].tolist() else 0)
    mix = query(f"SELECT ownership, facilities, pct_of_country FROM {SCHEMA}.v_q4_ownership_mix "
                f"WHERE country = :c ORDER BY facilities DESC", c=country)
    st.bar_chart(mix.set_index("ownership")["facilities"])

    st.subheader("Locations that need checking (Q5)")
    loc = query(f"SELECT * FROM {SCHEMA}.v_q5_location_quality ORDER BY pct_needing_check DESC")
    st.dataframe(loc, width="stretch", hide_index=True)

    st.subheader("Recent openings and closures (Q8)")
    changes = query(f"SELECT * FROM {SCHEMA}.v_q8_status_changes ORDER BY change_date DESC FETCH FIRST 50 ROWS ONLY")
    st.dataframe(changes, width="stretch", hide_index=True)

    section_forecast()
    section_findings(summary, nohosp, loc)


def section_forecast():
    st.subheader("Prediction: facilities per 10,000 people in 2030")
    try:
        fc = query(f"SELECT * FROM {SCHEMA}.v_density_forecast ORDER BY drop_pct DESC")
    except DbError:
        st.info("No forecast yet: run 15_population_forecast.sql.")
        return
    if fc.empty:
        st.info("No forecast yet: run 15_population_forecast.sql.")
        return
    st.caption("If no new public facilities are built, how far does coverage fall as the population grows? "
               "Two methods are compared on the last 5 known years; the more accurate one is used per country.")
    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Straight-line error (avg)", f"{fc['linear_error_pct'].mean():.2f}%")
    c2.metric("Growth-rate error (avg)", f"{fc['cagr_error_pct'].mean():.2f}%")
    c3.metric("Countries at risk", int((fc["warning"] == "COVERAGE AT RISK").sum()))
    c4.metric("New facilities needed to keep today's coverage", f"{int(fc['new_facilities_needed'].sum()):,}")

    at_risk = fc[fc["warning"] == "COVERAGE AT RISK"]
    if not at_risk.empty:
        st.warning("⚠️ Coverage at risk by 2030 in: " + ", ".join(at_risk["country"].head(12))
                   + (" …" if len(at_risk) > 12 else ""))
    st.bar_chart(fc.head(15).set_index("country")["drop_pct"])

    country = st.selectbox("Population history and forecast for", fc["country"].tolist(), key="fc_country")
    hist = query(f"SELECT stat_year, population FROM {SCHEMA}.v_population_history "
                 f"WHERE country = :c ORDER BY stat_year", c=country)
    row = fc[fc["country"] == country].iloc[0]
    line = hist.rename(columns={"population": "known"}).set_index("stat_year")
    line.loc[int(row["target_year"]), "forecast"] = row["predicted_population"]
    line.loc[int(row["base_year"]), "forecast"] = row["base_population"]
    st.line_chart(line)
    st.dataframe(fc, width="stretch", hide_index=True)


def section_findings(summary, nohosp, loc):
    st.subheader("Key findings")
    total, unknown = int(summary["facilities"].sum()), int(summary["unknown_owner"].sum())
    st.markdown(f"**1. Who runs the facility is unknown for {100 * unknown / total:.1f}% of public facilities** "
                f"({unknown:,} of {total:,}), so ownership comparisons are only reliable where this gap is small.")
    regions_total = int(summary["regions"].sum())
    st.markdown(f"**2. {int(nohosp['regions'].sum())} of {regions_total} regions have no public hospital.** "
                f"Most in: " + ", ".join(f"{r.country} ({r.regions})" for r in nohosp.head(3).itertuples()) + ".")
    need = int(loc["missing"].sum() + loc["suspect"].sum() + loc["low_accuracy_source"].sum())
    st.markdown(f"**3. {need:,} facility locations need checking** ({int(loc['missing'].sum()):,} missing, "
                f"{int(loc['suspect'].sum())} suspect, {int(loc['low_accuracy_source'].sum()):,} from low-accuracy "
                f"sources). Missing and suspect ones are left out of nearest-facility results; low-accuracy ones "
                f"should be re-surveyed with GPS.")
    try:
        dups = query(f"SELECT country, rows_rejected FROM {SCHEMA}.v_finding_duplicates "
                     f"WHERE reason_code = 'DUPLICATE_SAME_PLACE' ORDER BY rows_rejected DESC")
        st.markdown(f"**4. {int(dups['rows_rejected'].sum())} facilities were listed twice within 100 m** "
                    f"(same name and type); the copies were rejected at load. Most in: "
                    + ", ".join(f"{r.country} ({r.rows_rejected})" for r in dups.head(3).itertuples()) + ".")
    except DbError:
        pass
    try:
        fc = query(f"SELECT country, drop_pct FROM {SCHEMA}.v_density_forecast ORDER BY drop_pct DESC")
        if not fc.empty:
            st.markdown("**5. Without new facilities, coverage falls fastest in** "
                        + ", ".join(f"{r.country} (−{r.drop_pct}%)" for r in fc.head(3).itertuples())
                        + " by 2030.")
    except DbError:
        pass


# --------------------------------------------------------------------------
# STAFF PAGES
# --------------------------------------------------------------------------
def page_login():
    st.header("Staff login")
    st.caption("Facility managers, health officers and administrators. Citizens do not need an account.")
    with st.form("login"):
        username = st.text_input("Username")
        password = st.text_input("Password", type="password")
        go = st.form_submit_button("Log in")
    if go:
        tok = attempt(lambda: call_value("KL_SECURITY.LOGIN", str, p_username=username, p_password=password))
        if tok:
            st.session_state["token"] = tok
            refresh_me()
            st.rerun()


def page_my_facility():
    st.header("Manage a facility")
    fid = me().get("facility_id")
    if role() != "FACILITY_MANAGER":
        fid = st.number_input("Facility number", min_value=1, step=1, value=None)
    if not fid:
        st.info("Enter a facility number." if role() != "FACILITY_MANAGER"
                else "Your account is not linked to a facility.")
        return
    fid = int(fid)
    df = attempt(lambda: call_cursor("KL_APP.FACILITY_DETAILS", p_facility_id=fid))
    if df is None or df.empty:
        return
    f = df.iloc[0]
    st.subheader(f"{f['facility_name']}  ·  {str(f['status']).replace('_', ' ').title()}")
    st.caption(f"{f['facility_type']} · {f['region']}, {f['country']} · facility #{fid}")

    t_status, t_services, t_change, t_close, t_hist = st.tabs(
        ["Status", "Services", "Request a change", "Request closure", "History"])

    with t_status:
        with st.form("status"):
            new = st.radio("New status", ["OPEN", "TEMP_CLOSED"], horizontal=True)
            reason = st.text_input("Reason (required for a temporary closure)")
            go = st.form_submit_button("Save status")
        if go:
            attempt(lambda: call_proc("KL_APP.SET_STATUS", p_token=token(), p_facility_id=fid,
                                      p_status=new, p_reason=reason or None),
                    success="Status saved and recorded in the history.")

    with t_services:
        current = df.dropna(subset=["service_name"])[["service_name", "confirmed_on", "service_status"]]
        st.dataframe(current, width="stretch", hide_index=True)
        c1, c2 = st.columns(2)
        with c1.form("add_service"):
            svc = st.selectbox("Confirm a service (adds it, or re-confirms it for 90 days)",
                               services()["service_name"].tolist())
            if st.form_submit_button("Confirm service"):
                attempt(lambda: call_proc("KL_APP.CONFIRM_SERVICE", p_token=token(), p_facility_id=fid,
                                          p_service_name=svc), success=f"{svc} confirmed.")
        with c2.form("remove_service"):
            svc2 = st.selectbox("Remove a service", current["service_name"].tolist() or ["(none)"])
            if st.form_submit_button("Remove service"):
                attempt(lambda: call_proc("KL_APP.REMOVE_SERVICE", p_token=token(), p_facility_id=fid,
                                          p_service_name=svc2), success=f"{svc2} removed.")

    with t_change:
        st.caption("Name, type, owner and location changes need a health officer's approval. "
                   "Leave a field empty to keep the current value.")
        cid = countries().set_index("country_name").loc[f["country"], "country_id"]
        with st.form("change"):
            name = st.text_input("New name")
            type_id = pick("New type", types(cid), "type_id", "type_name", "chg_type", allow_none=True)
            owner_id = pick("New owner", owners(), "ownership_id", "ownership_name", "chg_owner", allow_none=True)
            c1, c2 = st.columns(2)
            lat = c1.number_input("New latitude", value=None, format="%.6f")
            lon = c2.number_input("New longitude", value=None, format="%.6f")
            src = pick("Source of the new coordinates", coord_sources(), "coord_source_id", "source_name",
                       "chg_src", allow_none=True)
            reason = st.text_input("Reason")
            go = st.form_submit_button("Submit for approval")
        if go:
            attempt(lambda: call_value("KL_APP.REQUEST_UPDATE", oracledb.DB_TYPE_NUMBER, p_token=token(),
                                       p_facility_id=fid, p_name=name or None, p_type_id=type_id,
                                       p_ownership_id=owner_id, p_lat=lat, p_lon=lon,
                                       p_coord_source_id=src, p_reason=reason or None),
                    success=lambda r: f"Request #{int(r)} submitted. A health officer will review it.")

    with t_close:
        with st.form("close"):
            reason = st.text_area("Why should this facility close permanently?")
            go = st.form_submit_button("Request closure")
        if go:
            attempt(lambda: call_value("KL_APP.REQUEST_CLOSURE", oracledb.DB_TYPE_NUMBER, p_token=token(),
                                       p_facility_id=fid, p_reason=reason or None),
                    success=lambda r: f"Closure request #{int(r)} submitted for approval.")

    with t_hist:
        hist = attempt(lambda: call_cursor("KL_WEB.FACILITY_HISTORY", p_token=token(), p_facility_id=fid))
        if hist is not None:
            st.dataframe(hist, width="stretch", hide_index=True)

    st.subheader("My requests")
    mine = attempt(lambda: call_cursor("KL_WEB.MY_REQUESTS", p_token=token()))
    if mine is not None:
        st.dataframe(mine, width="stretch", hide_index=True)


def page_new_facility():
    st.header("Propose a new facility")
    st.caption("The request goes to a health officer of that country or region for approval.")
    cdf = countries()
    country_id = pick("Country", cdf, "country_id", "country_name", "nf_country")
    with st.form("new_facility"):
        name = st.text_input("Facility name")
        admin1 = pick("Region", regions(country_id), "admin1_id", "admin1_name", "nf_region")
        type_id = pick("Type", types(country_id), "type_id", "type_name", "nf_type")
        owner_id = pick("Owner", owners(), "ownership_id", "ownership_name", "nf_owner")
        c1, c2 = st.columns(2)
        lat = c1.number_input("Latitude", value=None, format="%.6f")
        lon = c2.number_input("Longitude", value=None, format="%.6f")
        src = pick("Source of the coordinates", coord_sources(), "coord_source_id", "source_name",
                   "nf_src", allow_none=True)
        reason = st.text_input("Reason / notes")
        go = st.form_submit_button("Submit for approval")
    if go:
        attempt(lambda: call_value("KL_APP.REQUEST_NEW_FACILITY", oracledb.DB_TYPE_NUMBER, p_token=token(),
                                   p_name=name or None, p_admin1_id=admin1, p_type_id=type_id,
                                   p_ownership_id=owner_id, p_lat=lat, p_lon=lon,
                                   p_coord_source_id=src, p_reason=reason or None),
                success=lambda r: f"Request #{int(r)} submitted.")


def page_approvals():
    st.header("Requests waiting for approval")
    df = attempt(lambda: call_cursor("KL_APP.LIST_PENDING_REQUESTS", p_token=token()))
    if df is None:
        return
    if df.empty:
        st.success("Nothing waiting. 🎉")
        return
    st.dataframe(df, width="stretch", hide_index=True)
    with st.form("decide"):
        rid = st.selectbox("Request", df["request_id"].tolist(),
                           format_func=lambda r: f"#{r} · {df.set_index('request_id').loc[r, 'facility_name']}")
        comment = st.text_input("Comment (required to reject)")
        c1, c2 = st.columns(2)
        approve = c1.form_submit_button("✅ Approve", width="stretch")
        reject = c2.form_submit_button("❌ Reject", width="stretch")
    if approve:
        attempt(lambda: call_proc("KL_APP.APPROVE_REQUEST", p_token=token(), p_request_id=int(rid),
                                  p_comment=comment or None),
                success=f"Request #{rid} approved. The change has been applied.")
    if reject:
        attempt(lambda: call_proc("KL_APP.REJECT_REQUEST", p_token=token(), p_request_id=int(rid),
                                  p_comment=comment or None), success=f"Request #{rid} rejected.")


def page_reports():
    st.header("Citizen reports")
    df = attempt(lambda: call_cursor("KL_APP.LIST_OPEN_REPORTS", p_token=token()))
    if df is None:
        return
    if df.empty:
        st.success("No open reports.")
        return
    st.dataframe(df, width="stretch", hide_index=True)
    with st.form("resolve"):
        rid = st.selectbox("Report", df["report_id"].tolist(),
                           format_func=lambda r: f"#{r} · {df.set_index('report_id').loc[r, 'facility_name']}")
        note = st.text_area("What was done?")
        go = st.form_submit_button("Mark as resolved")
    if go:
        attempt(lambda: call_proc("KL_APP.RESOLVE_REPORT", p_token=token(), p_report_id=int(rid),
                                  p_note=note or None), success=f"Report #{rid} resolved.")


def page_alerts():
    st.header("Alerts")
    work = attempt(lambda: call_cursor("KL_WEB.WORKLOAD", p_token=token()))
    if work is not None and not work.empty:
        st.dataframe(work, width="stretch", hide_index=True)
    df = attempt(lambda: call_cursor("KL_APP.LIST_ALERTS", p_token=token()))
    if df is None:
        return
    if df.empty:
        st.success("No new alerts.")
        return
    st.dataframe(df, width="stretch", hide_index=True)
    with st.form("ack"):
        aid = st.selectbox("Alert", df["alert_id"].tolist(),
                           format_func=lambda a: f"#{a} · {df.set_index('alert_id').loc[a, 'message'][:70]}")
        go = st.form_submit_button("Acknowledge")
    if go:
        attempt(lambda: call_proc("KL_APP.ACKNOWLEDGE_ALERT", p_token=token(), p_alert_id=int(aid)),
                success=f"Alert #{aid} acknowledged.")


def page_admin():
    st.header("Administration")
    t_users, t_new, t_types, t_load, t_fc, t_audit = st.tabs(
        ["Users", "Create user", "Facility types", "Data load", "Forecast", "Audit log"])

    with t_fc:
        with st.form("forecast"):
            year = st.number_input("Target year", min_value=2026, max_value=2056, value=2030, step=1)
            go = st.form_submit_button("Run the forecast again")
        if go:
            attempt(lambda: call_proc("KL_FORECAST.RUN_FORECAST", p_token=token(), p_target_year=int(year)),
                    success="Forecast saved. New alerts were created where coverage falls too far.")

    with t_users:
        users = attempt(lambda: call_cursor("KL_WEB.LIST_USERS", p_token=token()))
        if users is not None:
            st.dataframe(users, width="stretch", hide_index=True)
            with st.form("active"):
                uid = st.selectbox("User", users["user_id"].tolist(),
                                   format_func=lambda u: users.set_index("user_id").loc[u, "username"])
                active = st.radio("Account", ["Y", "N"], horizontal=True,
                                  format_func=lambda v: "Active" if v == "Y" else "Inactive")
                if st.form_submit_button("Save"):
                    attempt(lambda: call_proc("KL_SECURITY.SET_USER_ACTIVE", p_token=token(),
                                              p_user_id=int(uid), p_active=active), success="Saved.")

    with t_new:
        role_code = st.selectbox("Role", ["FACILITY_MANAGER", "HEALTH_OFFICER", "ADMIN"])
        cdf = countries()
        country_id = pick("Country (health officer)", cdf, "country_id", "country_name", "nu_country") \
            if role_code == "HEALTH_OFFICER" else None
        with st.form("new_user", clear_on_submit=True):
            username = st.text_input("Username (lowercase)")
            full_name = st.text_input("Full name")
            password = st.text_input("Password (8+ characters)", type="password")
            email = st.text_input("Email")
            phone = st.text_input("Phone")
            fac = st.number_input("Facility number (facility manager)", min_value=1, step=1, value=None) \
                if role_code == "FACILITY_MANAGER" else None
            admin1 = pick("Region (optional, health officer)", regions(country_id), "admin1_id", "admin1_name",
                          "nu_region", allow_none=True) if country_id else None
            go = st.form_submit_button("Create user")
        if go:
            attempt(lambda: call_value("KL_SECURITY.CREATE_USER", oracledb.DB_TYPE_NUMBER, p_token=token(),
                                       p_username=username, p_full_name=full_name, p_password=password,
                                       p_role_code=role_code, p_email=email or None, p_phone=phone or None,
                                       p_facility_id=int(fac) if fac else None,
                                       p_country_id=int(country_id) if country_id else None,
                                       p_admin1_id=int(admin1) if admin1 else None),
                    success=lambda u: f"User #{int(u)} created.")

    with t_types:
        cdf = countries()
        with st.form("new_type"):
            country_id = pick("Country", cdf, "country_id", "country_name", "nt_country")
            name = st.text_input("New official facility type")
            go = st.form_submit_button("Add type")
        if go:
            attempt(lambda: call_proc("KL_APP.ADD_FACILITY_TYPE", p_token=token(), p_country_id=int(country_id),
                                      p_type_name=name), success="Type added.")

    with t_load:
        rep = attempt(lambda: call_cursor("KL_WEB.LOAD_REPORT", p_token=token()))
        if rep is not None and not rep.empty:
            last = rep.iloc[0]
            c1, c2, c3, c4 = st.columns(4)
            c1.metric("Rows read", f"{int(last['rows_read']):,}")
            c2.metric("Loaded", f"{int(last['rows_loaded']):,}")
            c3.metric("Rejected", f"{int(last['rows_rejected']):,}")
            c4.metric("Flagged for review", f"{int(last['rows_flagged']):,}")
        rej = attempt(lambda: call_cursor("KL_WEB.LOAD_REJECTS", p_token=token()))
        if rej is not None:
            st.bar_chart(rej["reason_code"].value_counts())
            st.dataframe(rej, width="stretch", hide_index=True)

    with t_audit:
        audit = attempt(lambda: call_cursor("KL_WEB.RECENT_AUDIT", p_token=token(), p_rows=100))
        if audit is not None:
            st.dataframe(audit, width="stretch", hide_index=True)


# --------------------------------------------------------------------------
# Navigation
# --------------------------------------------------------------------------
PUBLIC = {
    "🔎 Find a facility": page_find,
    "🏥 Facility details": page_details,
    "📣 Report a problem": page_report,
    "📱 USSD phone": page_ussd,
    "📊 Insights": page_insights,
    "🤖 Ask Kliniki360": page_ask,
}
STAFF = {
    "FACILITY_MANAGER": {"🛠 My facility": page_my_facility, "➕ Propose a facility": page_new_facility},
    "HEALTH_OFFICER": {"✅ Approvals": page_approvals, "📝 Citizen reports": page_reports,
                       "🚨 Alerts": page_alerts, "🛠 Manage a facility": page_my_facility,
                       "➕ Propose a facility": page_new_facility},
    "ADMIN": {"⚙️ Administration": page_admin, "✅ Approvals": page_approvals,
              "📝 Citizen reports": page_reports, "🚨 Alerts": page_alerts,
              "🛠 Manage a facility": page_my_facility, "➕ Propose a facility": page_new_facility},
}


def main():
    st.sidebar.title("🏥 Kliniki360")
    st.sidebar.caption("Public health facilities in sub-Saharan Africa")

    try:
        with get_pool().acquire():          # test the connection once
            pass
    except oracledb.Error as exc:
        st.error("Cannot connect to the database. Is the Oracle container running?")
        st.caption(str(exc))
        st.stop()

    pages = dict(PUBLIC)
    if token():
        pages.update(STAFF.get(role(), {}))
        st.sidebar.success(f"{me().get('full_name')}\n\n{str(role()).replace('_', ' ').title()}"
                           + (f" · {me().get('area')}" if me().get("area") else ""))
        if st.sidebar.button("Log out"):
            attempt(lambda: call_proc("KL_SECURITY.LOGOUT", p_token=token()))
            st.session_state.pop("token", None)
            st.session_state.pop("me", None)
            st.rerun()
    else:
        pages["🔐 Staff login"] = page_login

    choice = st.sidebar.radio("Go to", list(pages), label_visibility="collapsed")
    st.sidebar.divider()
    st.sidebar.caption("No internet? Dial **\\*384#** on any phone.")
    pages[choice]()


main()
