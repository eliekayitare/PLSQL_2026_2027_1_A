"""
Kliniki360 - website (project rule 10, Option A).

The website only collects input, calls the Kliniki360 PL/SQL packages and
shows the result. Every business rule and every role check is in PL/SQL:
when Oracle refuses an action, the page shows Oracle's own message.
"""

import html
import os
import re
import secrets
import string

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


# Colour palette
NAVY, NAVY_DARK = "#1d3a4d", "#162939"
PLUM, PLUM_DARK = "#6a2153", "#3f122f"
MAUVE, MAUVE_DARK = "#b4a7af", "#9f8f99"
BLUSH, BLUSH_DARK = "#f5e2de", "#dfccc5"
GRAY, GRAY_DARK = "#eaeaea", "#d4d6d5"

# level of care -> (label, background, text)
LEVEL_BADGE = {
    "HOSPITAL": ("Hospital", PLUM, "#ffffff"),
    "HEALTH_CENTRE": ("Health centre", NAVY, "#ffffff"),
    "HEALTH_POST": ("Health post", BLUSH, PLUM_DARK),
    "CLINIC": ("Clinic", MAUVE, NAVY_DARK),
    "OTHER": ("Other", GRAY, NAVY_DARK),
}
# facility status -> (label, border/text colour)
STATUS_BADGE = {
    "OPEN": ("Open", NAVY),
    "TEMP_CLOSED": ("Temporarily closed", PLUM),
    "UNDER_REVIEW": ("Under review", MAUVE_DARK),
    "CLOSED": ("Closed", MAUVE_DARK),
}

st.set_page_config(page_title="Kliniki360", page_icon="🏥", layout="wide", initial_sidebar_state="expanded")

CSS = f"""
<style>
h1, h2, h3 {{ color: {NAVY_DARK}; }}
header[data-testid="stHeader"], [data-testid="stSidebarCollapseButton"],
[data-testid="stSidebarCollapsedControl"], [data-testid="collapsedControl"] {{ display:none; }}
[data-testid="stSidebar"] [data-testid="stVerticalBlock"] {{ gap:0.15rem; }}
[data-testid="stSidebar"] .stButton button {{ justify-content:flex-start; text-align:left; border:none;
  background:transparent; color:#dbe3ea; min-height:38px; padding:6px 14px; border-radius:10px; }}
[data-testid="stSidebar"] .stButton button > div {{ justify-content:flex-start; }}
[data-testid="stSidebar"] .stButton button p {{ font-size:15px; font-weight:500; }}
[data-testid="stSidebar"] .stButton button:hover {{ background:rgba(245,226,222,.12); color:#ffffff; }}
[data-testid="stSidebar"] .stButton button[kind="primary"] {{ background:{PLUM}; color:#ffffff;
  box-shadow: inset 4px 0 0 {BLUSH}; }}
[data-testid="stSidebar"] .stButton button[kind="primary"] p {{ font-weight:700; }}
.k-side-title {{ font-size:11px; font-weight:700; letter-spacing:2px; color:{MAUVE}; text-transform:uppercase;
  margin:18px 0 20px 8px; }}
.k-suser {{ background:{NAVY_DARK}; border-radius:14px; padding:14px; margin:4px 0 6px 0;
  display:flex; gap:12px; align-items:center; }}
.k-suser .av {{ width:42px; height:42px; border-radius:50%; background:{BLUSH}; color:{PLUM_DARK};
  display:flex; align-items:center; justify-content:center; font-weight:800; font-size:18px; }}
.k-suser .n {{ color:#fff; font-weight:700; font-size:15px; line-height:1.2; }}
.k-suser .r {{ color:{MAUVE}; font-size:12.5px; }}
[data-testid="stMainBlockContainer"], .block-container {{ padding-top:0.8rem; }}
.st-key-topbar {{ position:sticky; top:0; z-index:990; background:#ffffff; padding:10px 4px 8px 4px;
  border-bottom:3px solid {BLUSH}; margin-bottom:10px; }}
.k-logo {{ display:flex; align-items:center; gap:10px; }}
.k-logo .mark {{ width:40px; height:40px; border-radius:12px; background:{PLUM};
  display:flex; align-items:center; justify-content:center; color:#fff; font-weight:800; font-size:21px;
  border:2px solid {BLUSH}; }}
.k-logo .name {{ font-size:23px; font-weight:800; color:{NAVY_DARK}; letter-spacing:.3px; line-height:1; }}
.k-logo .name span {{ color:{PLUM}; }}
.k-logo .sub {{ font-size:12px; color:{MAUVE_DARK}; margin-top:3px; white-space:nowrap; overflow:hidden;
  text-overflow:ellipsis; }}
.k-logo > div:last-child {{ min-width:0; }}
.k-hero {{ background: linear-gradient(120deg, {NAVY} 0%, {NAVY_DARK} 45%, {PLUM} 100%);
  border-radius:20px; padding:38px 40px; color:#fff; margin-bottom:18px; }}
.k-hero h1 {{ color:#fff; font-size:40px; margin:0 0 6px 0; padding:0; }}
.k-hero p {{ color:{BLUSH}; font-size:18px; margin:0; max-width:760px; }}
.k-hero .chips {{ margin-top:18px; }}
.k-hero .chip {{ display:inline-block; background:rgba(245,226,222,.15); border:1px solid {BLUSH};
  color:#fff; border-radius:999px; padding:5px 14px; margin:0 8px 8px 0; font-size:14px; }}
.k-stat {{ background:#fff; border:1px solid {GRAY_DARK}; border-left:6px solid {PLUM};
  border-radius:14px; padding:14px 18px; margin-bottom:10px; }}
.k-stat.navy {{ border-left-color:{NAVY}; }}
.k-stat.mauve {{ border-left-color:{MAUVE}; }}
.k-stat .v {{ font-size:30px; font-weight:800; color:{NAVY_DARK}; line-height:1.1; }}
.k-stat .l {{ font-size:14px; color:{MAUVE_DARK}; margin-top:2px; }}
.k-tile-title {{ font-size:19px; font-weight:700; color:{NAVY_DARK}; margin:2px 0 2px 0; }}
.k-tile-text {{ font-size:14px; color:#4b5563; min-height:42px; }}
.k-card-title {{ font-size:18px; font-weight:700; color:{NAVY_DARK}; margin:0 0 6px 0; }}
.k-meta {{ font-size:14px; color:#4b5563; margin-top:6px; }}
.k-badge {{ display:inline-block; border-radius:999px; padding:3px 11px; font-size:12.5px;
  font-weight:600; margin:0 6px 4px 0; }}
.k-pill {{ display:inline-block; border-radius:999px; padding:3px 11px; font-size:12.5px; font-weight:700;
  background:{BLUSH}; color:{PLUM_DARK}; margin:0 6px 4px 0; }}
.k-section {{ border-bottom:3px solid {BLUSH}; padding-bottom:4px; margin:18px 0 10px 0;
  font-size:22px; font-weight:700; color:{NAVY_DARK}; }}
.k-note {{ background:{BLUSH}; border-radius:12px; padding:12px 16px; color:{PLUM_DARK}; font-size:14.5px; }}
.st-key-phone {{ background:{NAVY_DARK}; border-radius:38px; padding:26px 20px 22px 20px;
  max-width:340px; margin:0 auto; box-shadow:0 12px 28px rgba(22,41,57,.35); border:3px solid {MAUVE_DARK}; }}
.st-key-phone label {{ color:{GRAY}; }}
.st-key-phone button {{ border-radius:14px; }}
.st-key-phone button p {{ font-weight:700; font-size:18px; color:inherit; }}
.st-key-phone button[kind="secondary"] {{ background:{NAVY}; color:#ffffff; border:1.5px solid {MAUVE_DARK}; }}
.st-key-phone button[kind="secondary"]:hover {{ background:{PLUM}; color:#ffffff; border-color:{BLUSH}; }}
.k-screen {{ background:#dfe6dc; color:#1b2a1b; font-family: "Courier New", monospace; font-size:15px;
  border-radius:10px; padding:14px; min-height:210px; white-space:pre-wrap; border:4px solid #0d1a24;
  box-shadow: inset 0 0 12px rgba(0,0,0,.25); }}
.k-screen .top {{ display:flex; justify-content:space-between; font-size:11px; color:#4a5a4a;
  margin-bottom:8px; }}
.k-speaker {{ width:70px; height:6px; background:#0d1a24; border-radius:4px; margin:0 auto 14px auto; }}
.k-brand {{ text-align:center; color:{MAUVE}; font-size:12px; letter-spacing:3px; margin-bottom:8px; }}
.st-key-topbar .stButton button {{ border:none; background:transparent; color:{NAVY_DARK};
  min-height:38px; padding:4px 6px; border-radius:999px; white-space:nowrap; }}
.st-key-topbar .stButton button p {{ font-size:15px; font-weight:600; }}
.st-key-topbar .stButton button:hover {{ background:{BLUSH}; color:{PLUM_DARK}; }}
.st-key-topbar .stButton button[kind="primary"] {{ background:{PLUM}; color:#ffffff; }}
.st-key-topbar [data-testid="stPopover"] button {{ border-radius:999px; border:1.5px solid {PLUM};
  color:{PLUM}; font-weight:600; white-space:nowrap; }}
[data-testid="stPopoverBody"] .stButton button {{ justify-content:flex-start; border:none;
  background:transparent; min-height:36px; }}
[data-testid="stPopoverBody"] .stButton button > div {{ justify-content:flex-start; }}
[data-testid="stPopoverBody"] .stButton button:hover {{ background:{BLUSH}; color:{PLUM_DARK}; }}
[data-testid="stPopoverBody"] .stButton button[kind="primary"] {{ background:{PLUM}; color:#fff; }}
[data-testid="stPopoverBody"] [data-testid="stVerticalBlock"] {{ gap:0.3rem; }}
[data-testid="stPopoverBody"]:has(.k-chat-head) {{ width:410px; max-width:92vw; }}
[data-testid="stPopoverBody"]:has(.k-chat-head) [data-testid="stVerticalBlock"] {{ gap:0.6rem; }}
[data-testid="stPopoverBody"]:has(.k-chat-head) .stButton button {{ justify-content:center; }}
[data-testid="stPopoverBody"]:has(.k-chat-head) .stButton button > div {{ justify-content:center; }}
[data-testid="stPopoverBody"]:has(.k-chat-head) .stButton button[kind="secondary"] {{ border:1px solid {GRAY_DARK}; }}
.k-menu-title {{ font-size:11px; font-weight:700; letter-spacing:2px; color:{MAUVE_DARK};
  text-transform:uppercase; margin:10px 0 16px 4px; }}
.k-user {{ display:flex; gap:12px; align-items:center; padding:4px 2px 8px 2px; }}
.k-user .av {{ width:38px; height:38px; border-radius:50%; background:{PLUM}; color:#fff;
  display:flex; align-items:center; justify-content:center; font-weight:800; }}
.k-user .n {{ color:{NAVY_DARK}; font-weight:700; font-size:15px; line-height:1.2; }}
.k-user .r {{ color:{MAUVE_DARK}; font-size:12.5px; }}
.k-footer {{ margin-top:40px; padding:16px 4px; border-top:1px solid {GRAY}; color:{MAUVE_DARK};
  font-size:12.5px; display:flex; justify-content:space-between; flex-wrap:wrap; gap:8px; }}
.k-footer b {{ color:{PLUM}; }}
.st-key-askfab {{ position:fixed; right:28px; bottom:26px; z-index:1000; width:auto; }}
.st-key-askfab [data-testid="stPopover"] > div > button, .st-key-askfab button[data-testid="stPopoverButton"] {{
  width:64px; height:64px; border-radius:20px; border:2px solid {BLUSH};
  background:linear-gradient(135deg, {NAVY} 0%, {PLUM} 100%); color:#fff;
  box-shadow:0 10px 24px rgba(22,41,57,.35); padding:0; }}
.st-key-askfab button p {{ font-size:28px; }}
.st-key-askfab button [data-testid="stIconMaterial"] {{ display:none; }}
.k-chat-head {{ background:linear-gradient(120deg, {NAVY}, {PLUM}); color:#fff; border-radius:12px;
  padding:10px 14px; margin-bottom:8px; }}
.k-chat-head b {{ font-size:16px; }}
.k-chat-head span {{ display:block; font-size:12px; color:{BLUSH}; }}
.k-q {{ background:{BLUSH}; color:{PLUM_DARK}; border-radius:14px 14px 4px 14px; padding:8px 12px;
  margin:6px 0 6px 40px; font-size:14px; }}
.k-a {{ background:{GRAY}; color:{NAVY_DARK}; border-radius:14px 14px 14px 4px; padding:8px 12px;
  margin:6px 40px 6px 0; font-size:14px; }}
.k-a.refused {{ background:#fff; border:1.5px solid {PLUM}; }}
</style>
"""
st.markdown(CSS, unsafe_allow_html=True)


# --------------------------------------------------------------------------
# Small display helpers
# --------------------------------------------------------------------------
def esc(value):
    return html.escape("" if value is None or (isinstance(value, float) and pd.isna(value)) else str(value))


def level_badge(level):
    label, bg, fg = LEVEL_BADGE.get(str(level), LEVEL_BADGE["OTHER"])
    return f"<span class='k-badge' style='background:{bg};color:{fg}'>{label}</span>"


def status_badge(status):
    label, colour = STATUS_BADGE.get(str(status), (str(status).title(), MAUVE_DARK))
    return (f"<span class='k-badge' style='background:#fff;color:{colour};border:1.5px solid {colour}'>"
            f"● {label}</span>")


def stat(value, label, tone=""):
    st.markdown(f"<div class='k-stat {tone}'><div class='v'>{esc(value)}</div>"
                f"<div class='l'>{esc(label)}</div></div>", unsafe_allow_html=True)


def section(title):
    st.markdown(f"<div class='k-section'>{esc(title)}</div>", unsafe_allow_html=True)


def num(value):
    return 0 if value is None or pd.isna(value) else int(value)


def go_to(page, **state):
    """Button callback: open another page, optionally pre-filling its fields."""
    st.session_state.update(state)
    st.session_state["nav"] = page


def directions_url(lat, lon):
    return f"https://www.google.com/maps/dir/?api=1&destination={lat},{lon}"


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
# Page names
# --------------------------------------------------------------------------
P_HOME = "🏠 Home"
P_FIND = "🔎 Find a facility"
P_DETAILS = "🏥 Facility details"
P_REPORT = "📣 Report a problem"
P_USSD = "📱 USSD phone"
P_INSIGHTS = "📊 Insights"
P_ASK = "💬 Ask Kliniki360"
P_LOGIN = "🔐 Staff login"
P_DASH = "📋 Dashboard"
P_MY = "🛠 My facility"
P_MANAGE = "🛠 Manage a facility"
P_NEW = "➕ Propose a facility"
P_APPROVALS = "✅ Approvals"
P_REPORTS = "📝 Citizen reports"
P_ALERTS = "🚨 Alerts"
P_ADMIN = "⚙️ Administration"
P_PROFILE = "👤 My profile"


# --------------------------------------------------------------------------
# PUBLIC PAGES
# --------------------------------------------------------------------------
@st.cache_data(ttl=600)
def home_numbers():
    summary = query(f"SELECT * FROM {SCHEMA}.v_country_summary")
    nohosp = query(f"SELECT COUNT(*) AS n FROM {SCHEMA}.v_q3_regions_without_hospital")
    try:
        risk = query(f"SELECT COUNT(*) AS n FROM {SCHEMA}.v_density_forecast WHERE warning = 'COVERAGE AT RISK'")
        at_risk = num(risk.iloc[0, 0])
    except DbError:
        at_risk = None
    return {"facilities": num(summary["facilities"].sum()), "countries": len(summary),
            "hospitals": num(summary["hospitals"].sum()), "regions": num(summary["regions"].sum()),
            "no_hospital": num(nohosp.iloc[0, 0]), "at_risk": at_risk}


def page_home():
    st.markdown(
        "<div class='k-hero'><h1>Kliniki360</h1>"
        "<p>Find the nearest open public health facility anywhere in sub-Saharan Africa, report what is wrong, "
        "and help keep the list right for everyone.</p>"
        "<div class='chips'><span class='chip'>🌐 This website</span>"
        "<span class='chip'>📱 Dial *384# on any phone</span>"
        "<span class='chip'>💬 Ask in normal words</span></div></div>",
        unsafe_allow_html=True)

    n = home_numbers()
    c1, c2, c3, c4 = st.columns(4)
    with c1:
        stat(f"{n['facilities']:,}", "public health facilities")
    with c2:
        stat(f"{n['countries']}", "countries covered", "navy")
    with c3:
        stat(f"{n['hospitals']:,}", "public hospitals", "mauve")
    with c4:
        if n["at_risk"] is not None:
            stat(f"{n['at_risk']}", "countries where coverage is at risk by 2030")
        else:
            stat(f"{n['no_hospital']} / {n['regions']}", "regions with no public hospital")

    section("What do you want to do?")
    tiles = [
        (P_FIND, "🔎", "Find a facility", "The nearest open hospital, health centre or clinic, by place or GPS."),
        (P_REPORT, "📣", "Report a problem", "A facility is closed, in the wrong place or missing a service."),
        (P_USSD, "📱", "Try the USSD phone", "See how a basic phone with no internet uses *384#."),
        (P_INSIGHTS, "📊", "See the insights", "Coverage gaps, ownership, data quality and the 2030 forecast."),
        (P_ASK, "💬", "Ask Kliniki360", "Ask a question in normal words. Answers come only from our data."),
        (P_LOGIN if not token() else P_DASH, "🔐", "Staff area" if not token() else "My dashboard",
         "For facility managers, health officers and administrators."),
    ]
    for row in range(0, len(tiles), 3):
        cols = st.columns(3)
        for col, (page, icon, title, text) in zip(cols, tiles[row:row + 3]):
            with col.container(border=True):
                st.markdown(f"<div style='font-size:30px'>{icon}</div><div class='k-tile-title'>{title}</div>"
                            f"<div class='k-tile-text'>{text}</div>", unsafe_allow_html=True)
                st.button("Open", key=f"tile_{page}", on_click=go_to, args=(page,), width="stretch",
                          type="primary" if page == P_FIND else "secondary")

    st.markdown("<div class='k-note'>Data: <b>Public health facilities in sub-Saharan Africa</b> "
                "(Maina et al., 2019, KEMRI-Wellcome Trust / WHO Global Malaria Programme, CC BY 4.0) and "
                "World Bank population figures.</div>", unsafe_allow_html=True)


def page_find():
    st.header("Find a health facility")
    st.caption("No login needed. Only facilities that are open and correctly located appear in "
               "nearest-facility results.")
    tab_place, tab_point, tab_name = st.tabs(["📍 Near a place", "🛰 Near a GPS location", "🔤 By name"])

    with tab_place:
        with st.form("near_place"):
            c1, c2, c3 = st.columns([3, 2, 2])
            place = c1.text_input("Town, region or a nearby facility", "Rango")
            level = c2.selectbox("Type of care", list(LEVELS), key="lvl_place")
            country = c3.selectbox("Country", ["(any)"] + countries()["country_name"].tolist())
            go = st.form_submit_button("Search", type="primary")
        if go:
            st.session_state["find_results"] = attempt(lambda: call_cursor(
                "KL_APP.FIND_NEAR_PLACE", p_place=place, p_level=LEVELS[level],
                p_country=None if country == "(any)" else country, p_limit=10))

    with tab_point:
        with st.form("near_point"):
            c1, c2, c3, c4 = st.columns(4)
            lat = c1.number_input("Latitude", value=-2.596, format="%.5f")
            lon = c2.number_input("Longitude", value=29.739, format="%.5f")
            level = c3.selectbox("Type of care", list(LEVELS), key="lvl_point")
            n = c4.slider("Results", 1, 20, 6)
            go = st.form_submit_button("Find nearest", type="primary")
        if go:
            st.session_state["find_results"] = attempt(lambda: call_cursor(
                "KL_APP.FIND_NEAREST", p_lat=lat, p_lon=lon, p_level=LEVELS[level], p_limit=n))

    with tab_name:
        with st.form("by_name"):
            c1, c2 = st.columns([3, 2])
            text = c1.text_input("Name or region contains", "Kabutare")
            level = c2.selectbox("Type of care", list(LEVELS), key="lvl_name")
            go = st.form_submit_button("Search", type="primary")
        if go:
            st.session_state["find_results"] = attempt(lambda: call_cursor(
                "KL_APP.SEARCH_FACILITIES", p_text=text, p_level=LEVELS[level]))

    show_results(st.session_state.get("find_results"))


def facility_card(r, key):
    """One facility as a card with badges and action buttons."""
    with st.container(border=True):
        badges = level_badge(r.get("level_group")) + status_badge(r.get("status"))
        if pd.notna(r.get("distance_km", None)):
            badges += f"<span class='k-pill'>📍 {r['distance_km']:.1f} km</span>"
        if r.get("location_status") not in (None, "OK") and not pd.isna(r.get("location_status")):
            badges += f"<span class='k-pill'>⚠ location {esc(str(r['location_status']).lower())}</span>"
        meta = f"{esc(r.get('facility_type'))} · {esc(r.get('region'))}, {esc(r.get('country'))}"
        if r.get("ownership") is not None and pd.notna(r.get("ownership")):
            meta += f" · {esc(r['ownership'])}"
        st.markdown(f"<div class='k-card-title'>{esc(r['facility_name'])}</div>{badges}"
                    f"<div class='k-meta'>{meta} · #{int(r['facility_id'])}</div>", unsafe_allow_html=True)
        fid = int(r["facility_id"])
        b1, b2, b3 = st.columns(3)
        b1.button("Details", key=f"det_{key}_{fid}", width="stretch", type="primary",
                  on_click=go_to, args=(P_DETAILS,), kwargs={"details_fid": fid})
        b2.button("Report", key=f"rep_{key}_{fid}", width="stretch",
                  on_click=go_to, args=(P_REPORT,), kwargs={"report_fid": fid})
        if pd.notna(r.get("latitude", None)) and pd.notna(r.get("longitude", None)):
            b3.link_button("Directions", directions_url(r["latitude"], r["longitude"]), width="stretch")


def show_results(df):
    if df is None:
        return
    if df.empty:
        st.info("No open facility found. Try another place or type of care.")
        return
    st.markdown(f"**{len(df)} result{'s' if len(df) != 1 else ''}**")
    rows = df.to_dict("records")
    for i in range(0, len(rows), 2):
        cols = st.columns(2)
        for col, r in zip(cols, rows[i:i + 2]):
            with col:
                facility_card(r, "find")
    if {"latitude", "longitude"} <= set(df.columns):
        pts = df.dropna(subset=["latitude", "longitude"]).rename(columns={"latitude": "lat", "longitude": "lon"})
        if not pts.empty:
            st.map(pts[["lat", "lon"]], zoom=10, color=PLUM, size=120)


def page_details():
    st.header("Facility details")
    fid = st.number_input("Facility number", min_value=1, step=1, value=None, placeholder="e.g. 75529",
                          key="details_fid")
    if not fid:
        st.caption("Tip: use *Find a facility* and press **Details** on a result.")
        return
    df = attempt(lambda: call_cursor("KL_APP.FACILITY_DETAILS", p_facility_id=int(fid)))
    if df is None or df.empty:
        return
    f = df.iloc[0]
    with st.container(border=True):
        st.markdown(f"<div class='k-card-title' style='font-size:26px'>{esc(f['facility_name'])}</div>"
                    + level_badge(f["level_group"]) + status_badge(f["status"])
                    + f"<div class='k-meta'>{esc(f['facility_type'])} · {esc(f['region'])}, {esc(f['country'])}"
                    f" · {esc(f['ownership'])} · facility #{int(fid)}</div>", unsafe_allow_html=True)
        b1, b2, _ = st.columns([1, 1, 2])
        b1.button("📣 Report a problem", width="stretch", on_click=go_to, args=(P_REPORT,),
                  kwargs={"report_fid": int(fid)})
        if pd.notna(f["latitude"]):
            b2.link_button("🧭 Directions", directions_url(f["latitude"], f["longitude"]), width="stretch")
    if f["location_status"] != "OK":
        st.warning(f"Location: {f['location_status']}. The coordinates are missing or need checking.")

    left, right = st.columns([1, 1])
    with left:
        section("Services")
        svc = df.dropna(subset=["service_name"])
        if svc.empty:
            st.info("No services recorded yet.")
        for s in svc.itertuples():
            ok = s.service_status == "CONFIRMED"
            colour = NAVY if ok else MAUVE_DARK
            when = f" · confirmed {pd.to_datetime(s.confirmed_on):%d %b %Y}" if pd.notna(s.confirmed_on) else ""
            st.markdown(f"<span class='k-badge' style='background:#fff;color:{colour};border:1.5px solid "
                        f"{colour}'>{'✔' if ok else '?'} {esc(s.service_name)}</span>"
                        f"<span style='font-size:13px;color:{MAUVE_DARK}'>{esc(s.service_status.lower())}"
                        f"{when}</span>", unsafe_allow_html=True)
    with right:
        if pd.notna(f["latitude"]):
            section("Location")
            st.map(pd.DataFrame({"lat": [f["latitude"]], "lon": [f["longitude"]]}), zoom=13,
                   color=PLUM, size=60)


def page_report():
    st.header("Report a problem")
    st.caption("Tell the health officers about a facility that is closed, misplaced or missing a service. "
               "No login needed. Your phone number is stored only as a code, to limit spam.")
    left, right = st.columns([3, 2])
    with left.form("report", clear_on_submit=True):
        fid = st.number_input("Facility number", min_value=1, step=1, value=None, key="report_fid")
        kind = st.radio("What is the problem?", list(REPORT_TYPES))
        details = st.text_area("Details (required for 'Other problem')")
        phone = st.text_input("Your phone number (optional)")
        go = st.form_submit_button("Send report", type="primary")
    with right:
        st.markdown("<div class='k-note'><b>What happens next?</b><br>A health officer for that area sees your "
                    "report. If several people report the same problem, or it is not handled in time, Kliniki360 "
                    "raises an alert automatically.</div>", unsafe_allow_html=True)
    if go:
        attempt(lambda: call_value("KL_APP.REPORT_PROBLEM", oracledb.DB_TYPE_NUMBER,
                                   p_facility_id=int(fid) if fid else None,
                                   p_report_type=REPORT_TYPES[kind], p_details=details or None,
                                   p_channel="WEB", p_phone=phone or None),
                success=lambda rid: f"Thank you. Report #{int(rid)} was sent to the health officers.")


# ---- USSD phone ----------------------------------------------------------
def ussd_active():
    history = st.session_state.get("ussd", [])
    return bool(history) and history[-1][1].startswith("CON")


def ussd_press(key):
    st.session_state["ussd_buf"] = st.session_state.get("ussd_buf", "") + key


def ussd_clear():
    st.session_state["ussd_buf"] = ""


def ussd_hang_up():
    st.session_state["ussd"] = []
    st.session_state["ussd_buf"] = ""
    st.session_state.pop("ussd_err", None)


def ussd_send():
    typed = st.session_state.get("ussd_buf", "").strip()
    phone = st.session_state.get("ussd_phone") or "+250788123456"
    st.session_state.pop("ussd_err", None)
    if ussd_active():
        if not typed:
            return
        user_input = typed
    else:
        if typed not in ("", "*384#"):
            st.session_state["ussd_err"] = "Unknown code. Dial *384#."
            return
        typed, user_input = "*384#", None
    try:
        screen = call_value("KL_USSD.REPLY", str, p_phone=phone, p_input=user_input)
    except DbError as err:
        st.session_state["ussd_err"] = err.message
        return
    history = st.session_state.get("ussd", []) if user_input is not None else []
    st.session_state["ussd"] = history + [(typed, screen)]
    st.session_state["ussd_buf"] = ""


def page_ussd():
    st.header("USSD phone")
    st.caption("For basic phones with no internet. A real mobile operator would send each reply to the same "
               "PL/SQL function, kl_ussd.reply.")
    left, mid, right = st.columns([1.1, 1.2, 1.1])
    with left:
        st.text_input("SIM phone number", "+250788123456", key="ussd_phone")
        st.markdown("<div class='k-note'><b>How to use</b><br>1. Type <b>*384#</b> on the keypad and press "
                    "<b>Call</b>.<br>2. Type the number of a menu option and press "
                    "<b>Send</b>.<br>3. For names of places, type in the box under the screen.</div>",
                    unsafe_allow_html=True)
    history = st.session_state.get("ussd", [])
    active = ussd_active()
    with mid:
        with st.container(key="phone"):
            st.markdown("<div class='k-speaker'></div><div class='k-brand'>KLINIKI360</div>",
                        unsafe_allow_html=True)
            if history:
                text = history[-1][1][4:]
                footer = "" if active else "\n\n— session ended —"
            else:
                text, footer = "Dial *384# to start", ""
            st.markdown(f"<div class='k-screen'><div class='top'><span>▂▄▆ Net</span>"
                        f"<span>{'USSD' if active else ''}</span><span>🔋</span></div>"
                        f"{esc(text)}{esc(footer)}</div>", unsafe_allow_html=True)
            if st.session_state.get("ussd_err"):
                st.markdown(f"<p style='color:{BLUSH};font-size:13px'>⚠ {esc(st.session_state['ussd_err'])}</p>",
                            unsafe_allow_html=True)
            st.text_input("Typed", key="ussd_buf", label_visibility="collapsed",
                          placeholder="type here or use the keypad")
            a, b, c = st.columns(3)
            a.button("Call" if not active else "Send", key="ussd_send", on_click=ussd_send,
                     type="primary", width="stretch")
            b.button("⌫", key="ussd_clear", on_click=ussd_clear, width="stretch")
            c.button("End", key="ussd_end", on_click=ussd_hang_up, width="stretch")
            for keys in (["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["*", "0", "#"]):
                cols = st.columns(3)
                for col, k in zip(cols, keys):
                    col.button(k, key=f"ussd_k{k}", on_click=ussd_press, args=(k,), width="stretch")
    with right:
        st.markdown("**This session**")
        if not history:
            st.caption("Nothing yet.")
        for typed, screen in history:
            st.markdown(f"<span class='k-pill'>you: {esc(typed)}</span>", unsafe_allow_html=True)
            st.text(screen[4:])


# ---- Ask Kliniki360 ------------------------------------------------------
EXAMPLES = ["How many hospitals are there in Rwanda?",
            "Which regions of Kenya have no hospital?",
            "Which 5 countries will lose the most coverage by 2030?",
            "Who runs the facilities in Uganda?"]


def ask_question(question):
    """Send one question to ask_kliniki.py and keep the answer in the chat history."""
    question = (question or "").strip()
    if not question:
        return
    history = st.session_state.setdefault("ask_history", [])
    try:
        import ask_kliniki
        try:
            item = {"q": question, **ask_kliniki.ask(question)}
        except ask_kliniki.AskError as exc:
            item = {"q": question, "answer": str(exc), "error": True}
    except ImportError as exc:
        item = {"q": question, "answer": f"The AI module could not be loaded: {exc}", "error": True}
    history.append(item)


def page_ask():
    st.header("Ask Kliniki360")
    st.caption("Ask a question in normal words. A free AI model running on this computer (Ollama) answers using "
               "only Kliniki360 data: it reads only database views through a read-only account, never changes "
               "anything, and says so when the answer is not in the data.")
    cols = st.columns(len(EXAMPLES))
    for col, e in zip(cols, EXAMPLES):
        col.button(e, key=f"ex_{e}", width="stretch", on_click=st.session_state.update,
                   args=({"ask_pending": e},))
    question = st.chat_input("Your question about health facilities") or st.session_state.pop("ask_pending", None)
    if question:
        with st.spinner("Reading the Kliniki360 data…"):
            ask_question(question)
    for item in st.session_state.get("ask_history", []):
        with st.chat_message("user"):
            st.write(item["q"])
        with st.chat_message("assistant", avatar="🏥"):
            show_answer(item)


def fab_send():
    ask_question(st.session_state.get("fab_q"))
    st.session_state["fab_q"] = ""


def fab_example(question):
    ask_question(question)


def ask_bubble():
    """Floating chat button in the bottom-right corner of every page."""
    with st.container(key="askfab"):
        with st.popover("💬", help="Ask Kliniki360"):
            st.markdown("<div class='k-chat-head'><b>Ask Kliniki360</b>"
                        "<span>Answers come only from Kliniki360 data. Nothing is ever changed.</span></div>",
                        unsafe_allow_html=True)
            history = st.session_state.get("ask_history", [])
            if not history:
                st.caption("Try one of these:")
                for e in EXAMPLES[:3]:
                    st.button(e, key=f"fab_ex_{e}", on_click=fab_example, args=(e,), width="stretch")
            with st.container(height=280 if history else 10, border=False):
                for item in history[-8:]:
                    cls = "k-a refused" if item.get("refused") or item.get("error") else "k-a"
                    st.markdown(f"<div class='k-q'>{esc(item['q'])}</div>"
                                f"<div class='{cls}'>{esc(item['answer'])}</div>", unsafe_allow_html=True)
            st.text_input("Question", key="fab_q", label_visibility="collapsed",
                          placeholder="Ask about health facilities…")
            c1, c2 = st.columns(2)
            c1.button("Send", key="fab_send", type="primary", on_click=fab_send, width="stretch")
            c2.button("Open full page", key="fab_full", on_click=go_to, args=(P_ASK,), width="stretch")


def show_answer(item):
    if item.get("error"):
        st.error(item["answer"])
        return
    if item.get("refused"):
        st.warning(item["answer"])
        return
    st.write(item["answer"])
    if item.get("sql") and token():
        with st.expander("How this was answered (staff only: SQL on the views, rows returned)"):
            st.code(item["sql"], language="sql")
            if item.get("rows"):
                st.dataframe(pd.DataFrame(item["rows"], columns=item["columns"]), width="stretch",
                             hide_index=True)


# ---- Insights ------------------------------------------------------------
def page_insights():
    st.header("Insights")
    summary = query(f"SELECT * FROM {SCHEMA}.v_country_summary ORDER BY facilities DESC")
    c1, c2, c3, c4 = st.columns(4)
    with c1:
        stat(f"{int(summary['facilities'].sum()):,}", "public facilities")
    with c2:
        stat(len(summary), "countries", "navy")
    with c3:
        stat(f"{int(summary['hospitals'].sum()):,}", "hospitals", "mauve")
    with c4:
        stat(f"{int(summary['unknown_owner'].sum()):,}", "without a known owner")

    section("Facilities per country, by level of care (Q2)")
    top = summary.head(15).set_index("country")[["hospitals", "health_centres", "health_posts", "clinics",
                                                 "other_level"]]
    top.columns = ["Hospitals", "Health centres", "Health posts", "Clinics", "Other"]
    st.bar_chart(top, color=[PLUM, NAVY, BLUSH_DARK, MAUVE, GRAY_DARK])

    left, right = st.columns(2)
    with left:
        section("Regions with no hospital (Q3)")
        nohosp = query(f"SELECT country, COUNT(*) AS regions FROM {SCHEMA}.v_q3_regions_without_hospital "
                       f"GROUP BY country ORDER BY regions DESC")
        st.bar_chart(nohosp.head(15).set_index("country"), color=PLUM, horizontal=True)
    with right:
        section("Who runs the facilities (Q4)")
        names = summary["country"].tolist()
        country = st.selectbox("Country", names, index=names.index("Rwanda") if "Rwanda" in names else 0)
        mix = query(f"SELECT ownership, facilities, pct_of_country FROM {SCHEMA}.v_q4_ownership_mix "
                    f"WHERE country = :c ORDER BY facilities DESC", c=country)
        st.bar_chart(mix.set_index("ownership")["facilities"], color=NAVY, horizontal=True)

    section("Locations that need checking (Q5)")
    loc = query(f"SELECT * FROM {SCHEMA}.v_q5_location_quality ORDER BY pct_needing_check DESC")
    st.dataframe(loc, width="stretch", hide_index=True)

    section("Recent openings and closures (Q8)")
    changes = query(f"SELECT * FROM {SCHEMA}.v_q8_status_changes ORDER BY change_date DESC FETCH FIRST 50 ROWS ONLY")
    st.dataframe(changes, width="stretch", hide_index=True)

    section_forecast()
    section_findings(summary, nohosp, loc)


def section_forecast():
    section("Prediction: facilities per 10,000 people in 2030")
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
    with c1:
        stat(f"{fc['linear_error_pct'].mean():.2f}%", "straight-line error (avg)", "navy")
    with c2:
        stat(f"{fc['cagr_error_pct'].mean():.2f}%", "growth-rate error (avg)", "mauve")
    with c3:
        stat(int((fc["warning"] == "COVERAGE AT RISK").sum()), "countries at risk")
    with c4:
        stat(f"{int(fc['new_facilities_needed'].sum()):,}", "new facilities needed to keep today's coverage",
             "navy")

    at_risk = fc[fc["warning"] == "COVERAGE AT RISK"]
    if not at_risk.empty:
        st.warning("⚠️ Coverage at risk by 2030 in: " + ", ".join(at_risk["country"].head(12))
                   + (" …" if len(at_risk) > 12 else ""))
    st.bar_chart(fc.head(15).set_index("country")["drop_pct"], color=PLUM)

    country = st.selectbox("Population history and forecast for", fc["country"].tolist(), key="fc_country")
    hist = query(f"SELECT stat_year, population FROM {SCHEMA}.v_population_history "
                 f"WHERE country = :c ORDER BY stat_year", c=country)
    row = fc[fc["country"] == country].iloc[0]
    line = hist.rename(columns={"population": "Known"}).set_index("stat_year")
    line.loc[int(row["target_year"]), "Forecast"] = row["predicted_population"]
    line.loc[int(row["base_year"]), "Forecast"] = row["base_population"]
    st.line_chart(line, color=[NAVY, PLUM])
    st.dataframe(fc, width="stretch", hide_index=True)


def section_findings(summary, nohosp, loc):
    section("Key findings")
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
    _, mid, _ = st.columns([1, 1.4, 1])
    with mid:
        with st.container(border=True):
            st.caption("Facility managers, health officers and administrators. Citizens do not need an account.")
            with st.form("login"):
                username = st.text_input("Username")
                password = st.text_input("Password", type="password")
                go = st.form_submit_button("Log in", type="primary", width="stretch")
            st.caption("Forgot your password, or is your account locked? Ask your administrator to "
                       "reset it in Administration → Users.")
    if go:
        with mid:
            tok = attempt(lambda: call_value("KL_SECURITY.LOGIN", str, p_username=username, p_password=password))
        if tok:
            st.session_state["token"] = tok
            refresh_me()
            st.session_state["nav_next"] = P_DASH
            st.rerun()


def dash_tile(col, value, label, page, button, tone="", alert=False):
    with col.container(border=True):
        colour = PLUM if alert and value else NAVY_DARK
        st.markdown(f"<div style='font-size:34px;font-weight:800;color:{colour}'>{esc(value)}</div>"
                    f"<div class='k-tile-text' style='min-height:0'>{esc(label)}</div>", unsafe_allow_html=True)
        st.button(button, key=f"dash_{label}", on_click=go_to, args=(page,), width="stretch",
                  type="primary" if alert and value else "secondary")


def page_dashboard():
    who = me()
    first = str(who.get("full_name") or "").split(" ")[0]
    st.header(f"Welcome, {first}")
    st.caption(f"{str(role()).replace('_', ' ').title()}" + (f" · {who.get('area')}" if who.get("area") else ""))
    if role() == "FACILITY_MANAGER":
        dashboard_manager(who)
    else:
        dashboard_officer()


def dashboard_manager(who):
    fid = who.get("facility_id")
    if fid is None or pd.isna(fid):
        st.info("Your account is not linked to a facility.")
        return
    df = attempt(lambda: call_cursor("KL_APP.FACILITY_DETAILS", p_facility_id=int(fid)))
    mine = attempt(lambda: call_cursor("KL_WEB.MY_REQUESTS", p_token=token()))
    if df is None or df.empty:
        return
    f = df.iloc[0]
    with st.container(border=True):
        st.markdown(f"<div class='k-card-title' style='font-size:24px'>{esc(f['facility_name'])}</div>"
                    + level_badge(f["level_group"]) + status_badge(f["status"])
                    + f"<div class='k-meta'>{esc(f['facility_type'])} · {esc(f['region'])}, {esc(f['country'])}"
                    f" · facility #{int(fid)}</div>", unsafe_allow_html=True)
    svc = df.dropna(subset=["service_name"])
    stale = int((svc["service_status"] != "CONFIRMED").sum())
    pending = int((mine["status"] == "PENDING").sum()) if mine is not None and not mine.empty else 0
    c1, c2, c3, c4 = st.columns(4)
    dash_tile(c1, len(svc), "services listed", P_MY, "Manage services")
    dash_tile(c2, stale, "services to re-confirm", P_MY, "Re-confirm", alert=True)
    dash_tile(c3, pending, "requests waiting for approval", P_MY, "See my requests")
    dash_tile(c4, "＋", "a facility that is missing", P_NEW, "Propose a facility")
    if mine is not None and not mine.empty:
        section("My latest requests")
        st.dataframe(mine.head(5), width="stretch", hide_index=True)


def dashboard_officer():
    work = attempt(lambda: call_cursor("KL_WEB.WORKLOAD", p_token=token()))
    if work is None:
        return
    total = {c: int(work[c].sum()) if c in work and not work.empty else 0
             for c in ("pending_requests", "open_reports", "overdue_reports", "new_alerts")}
    c1, c2, c3, c4 = st.columns(4)
    dash_tile(c1, total["pending_requests"], "requests waiting for approval", P_APPROVALS, "Review requests",
              alert=True)
    dash_tile(c2, total["open_reports"], "open citizen reports", P_REPORTS, "Open reports")
    dash_tile(c3, total["overdue_reports"], "reports past their due date", P_REPORTS, "Handle overdue",
              alert=True)
    dash_tile(c4, total["new_alerts"], "new alerts", P_ALERTS, "See alerts", alert=True)
    if role() == "ADMIN":
        st.button("⚙️ Administration: users, data load, forecast, audit log", on_click=go_to, args=(P_ADMIN,))
    if not work.empty:
        section("Work by country")
        busy = work[(work["pending_requests"] + work["open_reports"] + work["new_alerts"]) > 0]
        if busy.empty:
            st.success("Nothing waiting in your area. 🎉")
        else:
            chart = busy.head(12).set_index("country")[["pending_requests", "open_reports", "new_alerts"]]
            chart.columns = ["Requests waiting", "Open reports", "New alerts"]
            st.bar_chart(chart,
                         color=[PLUM, NAVY, MAUVE], horizontal=True)
    alerts = attempt(lambda: call_cursor("KL_APP.LIST_ALERTS", p_token=token()))
    if alerts is not None and not alerts.empty:
        section("Latest alerts")
        for a in alerts.head(5).itertuples():
            colour = PLUM if str(a.severity) == "HIGH" else NAVY if str(a.severity) == "MEDIUM" else MAUVE_DARK
            st.markdown(f"<span class='k-badge' style='background:{colour};color:#fff'>{esc(a.severity)}</span>"
                        f"<b>{esc(str(a.alert_type).replace('_', ' ').title())}</b> · {esc(a.message)}",
                        unsafe_allow_html=True)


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


def generate_password():
    """Button callback: suggest a random password (the database still checks the rules)."""
    pool = string.ascii_letters + string.digits
    st.session_state["adm_new_pw"] = ("K" + "".join(secrets.choice(pool) for _ in range(6)) + "#"
                                      + "".join(secrets.choice(string.digits) for _ in range(4)))


def page_profile():
    df = attempt(lambda: call_cursor("KL_WEB.MY_PROFILE", p_token=token()))
    if df is None or df.empty:
        return
    u = df.iloc[0]

    def when(value):
        return "—" if value is None or pd.isna(value) else f"{pd.to_datetime(value):%d %b %Y, %H:%M} (UTC)"

    st.markdown(
        f"<div class='k-hero' style='padding:26px 32px'><div style='display:flex;gap:20px;align-items:center'>"
        f"<div style='width:74px;height:74px;border-radius:50%;background:{BLUSH};color:{PLUM_DARK};"
        f"display:flex;align-items:center;justify-content:center;font-size:32px;font-weight:800'>"
        f"{esc(str(u['full_name'])[:1].upper())}</div><div><h1 style='font-size:30px'>{esc(u['full_name'])}</h1>"
        f"<p>@{esc(u['username'])} · {esc(u['role_name'])}</p></div></div></div>", unsafe_allow_html=True)

    c1, c2, c3 = st.columns(3)
    with c1:
        stat(int(u["logins_30_days"]), "logins in the last 30 days")
    with c2:
        stat(int(u["changes_made"]), "changes recorded in the audit log", "navy")
    with c3:
        stat("Active" if u["is_active"] == "Y" else "Inactive", "account status", "mauve")

    left, right = st.columns([1.2, 1])
    with left:
        section("My information")
        rows = [("Full name", u["full_name"]), ("Username", u["username"]), ("Role", u["role_name"]),
                ("Email", u["email"]), ("Phone", u["phone_number"]),
                ("Facility", u["facility_name"]), ("Area", u["area"]),
                ("Member since", when(u["created_at"])), ("Previous login", when(u["previous_login"])),
                ("This session ends", when(u["session_expires"]))]
        st.markdown("".join(
            f"<div style='display:flex;padding:9px 4px;border-bottom:1px solid {GRAY}'>"
            f"<div style='width:170px;color:{MAUVE_DARK};font-size:14px'>{label}</div>"
            f"<div style='color:{NAVY_DARK};font-weight:600'>{esc(value) if value is not None and not (isinstance(value, float) and pd.isna(value)) else '—'}</div></div>"
            for label, value in rows if not (label == "Facility" and pd.isna(u["facility_name"]))
            and not (label == "Area" and pd.isna(u["area"]))), unsafe_allow_html=True)
        st.caption("To change your name, email, phone or area, ask your administrator.")
    with right:
        section("Change my password")
        with st.form("change_pw", clear_on_submit=True):
            old = st.text_input("Current password", type="password")
            new = st.text_input("New password (8+ characters)", type="password")
            again = st.text_input("New password again", type="password")
            go = st.form_submit_button("Change password", type="primary", width="stretch")
        if go:
            if new != again:
                st.error("The two new passwords are not the same.")
            else:
                attempt(lambda: call_proc("KL_SECURITY.CHANGE_PASSWORD", p_token=token(),
                                          p_old_password=old, p_new_password=new),
                        success="Your password was changed.")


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
            now = pd.Timestamp.now(tz="UTC").tz_localize(None)
            locked = pd.to_datetime(users["locked_until"]).fillna(pd.Timestamp.min) > now
            users["account"] = ["Locked" if lk else ("Active" if a == "Y" else "Inactive")
                                for lk, a in zip(locked, users["is_active"])]
            st.dataframe(users[["user_id", "username", "full_name", "role_code", "account", "facility_name",
                                "area", "locked_until", "created_at"]], width="stretch", hide_index=True)
            names = users.set_index("user_id")
            uid = st.selectbox("Choose a user", users["user_id"].tolist(), key="adm_uid",
                               format_func=lambda u: f"{names.loc[u, 'username']} · {names.loc[u, 'full_name']}"
                                                     f" · {names.loc[u, 'account']}")
            c1, c2, c3 = st.columns(3)
            with c1.container(border=True):
                st.markdown("**🔑 Reset password**")
                st.caption("Sets a new password, unlocks the account and logs the user out everywhere.")
                st.button("Generate a password", key="adm_gen", on_click=generate_password, width="stretch")
                new_pw = st.text_input("New password (8+ characters)", key="adm_new_pw")
                if st.button("Reset password", key="adm_reset", type="primary", width="stretch"):
                    attempt(lambda: call_proc("KL_SECURITY.RESET_PASSWORD", p_token=token(),
                                              p_user_id=int(uid), p_new_password=new_pw),
                            success=f"Password reset for {names.loc[uid, 'username']}. Give them the new "
                                    f"password: {new_pw}")
            with c2.container(border=True):
                st.markdown("**🔓 Unlock**")
                st.caption("For a user locked after too many wrong passwords who still knows the password.")
                if st.button("Unlock account", key="adm_unlock", width="stretch"):
                    attempt(lambda: call_proc("KL_SECURITY.UNLOCK_USER", p_token=token(), p_user_id=int(uid)),
                            success=f"{names.loc[uid, 'username']} can log in again.")
            with c3.container(border=True):
                st.markdown("**👤 Active / inactive**")
                st.caption("An inactive account cannot log in or do anything.")
                active = st.radio("Account", ["Y", "N"], horizontal=True, key="adm_active",
                                  index=0 if names.loc[uid, "is_active"] == "Y" else 1,
                                  format_func=lambda v: "Active" if v == "Y" else "Inactive")
                if st.button("Save", key="adm_save_active", width="stretch"):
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
    P_HOME: page_home,
    P_FIND: page_find,
    P_DETAILS: page_details,
    P_REPORT: page_report,
    P_USSD: page_ussd,
    P_INSIGHTS: page_insights,
    P_ASK: page_ask,
}
STAFF = {
    "FACILITY_MANAGER": {P_DASH: page_dashboard, P_MY: page_my_facility, P_NEW: page_new_facility,
                         P_PROFILE: page_profile},
    "HEALTH_OFFICER": {P_DASH: page_dashboard, P_APPROVALS: page_approvals, P_REPORTS: page_reports,
                       P_ALERTS: page_alerts, P_MANAGE: page_my_facility, P_NEW: page_new_facility,
                       P_PROFILE: page_profile},
    "ADMIN": {P_DASH: page_dashboard, P_ADMIN: page_admin, P_APPROVALS: page_approvals,
              P_REPORTS: page_reports, P_ALERTS: page_alerts, P_MANAGE: page_my_facility,
              P_NEW: page_new_facility, P_PROFILE: page_profile},
}


def log_out():
    try:
        call_proc("KL_SECURITY.LOGOUT", p_token=token())
    except DbError:
        pass
    for k in ("token", "me"):
        st.session_state.pop(k, None)
    st.session_state["nav"] = P_HOME


def top_bar(pages, current):
    with st.container(key="topbar"):
        links = [(P_HOME, "Home"), (P_FIND, "Find"), (P_REPORT, "Report"), (P_USSD, "USSD"),
                 (P_INSIGHTS, "Insights")]
        cols = st.columns([3] + [1.15] * len(links) + [1.5], vertical_alignment="center")
        cols[0].markdown("<div class='k-logo'><div class='mark'>K</div><div><div class='name'>Kliniki"
                         "<span>360</span></div><div class='sub'>Public health facilities in sub-Saharan "
                         "Africa</div></div></div>", unsafe_allow_html=True)
        for col, (page, label) in zip(cols[1:], links):
            col.button(label, key=f"nav_{page}", on_click=go_to, args=(page,), width="stretch",
                       type="primary" if current == page else "secondary")
        with cols[-1]:
            if token():
                first = str(me().get("full_name") or "Profile").split(" ")[0]
                st.button(f"👤 {first}", key="profile_top", on_click=go_to, args=(P_PROFILE,), width="stretch",
                          type="primary" if current == P_PROFILE else "secondary")
            else:
                st.button("🔐 Staff login", key=f"nav_{P_LOGIN}", on_click=go_to, args=(P_LOGIN,),
                          width="stretch", type="primary" if current == P_LOGIN else "secondary")


def staff_sidebar(pages, current):
    """Sidebar shown only to logged-in staff: profile, their pages and account actions."""
    who = me()
    initial = esc(str(who.get("full_name") or "?")[:1].upper())
    sb = st.sidebar
    sb.markdown(f"<div class='k-suser'><div class='av'>{initial}</div><div><div class='n'>"
                f"{esc(who.get('full_name'))}</div><div class='r'>{str(role()).replace('_', ' ').title()}"
                + (f" · {esc(who.get('area'))}" if who.get("area") else "") + "</div></div></div>",
                unsafe_allow_html=True)

    def group(title, items):
        sb.markdown(f"<div class='k-side-title'>{title}</div>", unsafe_allow_html=True)
        for page in items:
            sb.button(page, key=f"nav_{page}", on_click=go_to, args=(page,), width="stretch",
                      type="primary" if current == page else "secondary")

    group("My work", [p for p in pages if p not in PUBLIC and p != P_PROFILE])
    group("More", [P_DETAILS, P_ASK])
    group("Account", [P_PROFILE])
    sb.button("↩ Log out", key="logout", on_click=log_out, width="stretch")


def main():
    try:
        with get_pool().acquire():          # test the connection once
            pass
    except oracledb.Error as exc:
        st.error("Cannot connect to the database. Is the Oracle container running?")
        st.caption(str(exc))
        st.stop()

    if token():
        staff = STAFF.get(role(), {})
        pages = {**{k: v for k, v in staff.items() if k == P_DASH}, **PUBLIC,
                 **{k: v for k, v in staff.items() if k != P_DASH}}
    else:
        pages = {**PUBLIC, P_LOGIN: page_login}

    # P_MY is shown as P_MANAGE for officers and admins
    if st.session_state.get("nav") == P_MY and P_MY not in pages and P_MANAGE in pages:
        st.session_state["nav"] = P_MANAGE
    if "nav_next" in st.session_state:
        st.session_state["nav"] = st.session_state.pop("nav_next")
    if st.session_state.get("nav") not in pages:
        st.session_state["nav"] = P_DASH if token() else P_HOME
    current = st.session_state["nav"]

    if token():
        staff_sidebar(pages, current)
    else:
        st.markdown("<style>[data-testid='stSidebar'] {display:none;}</style>", unsafe_allow_html=True)
    top_bar(pages, current)
    pages[current]()
    if current != P_ASK:
        ask_bubble()
    st.markdown("<div class='k-footer'><span>📱 No internet? Dial <b>*384#</b> on any phone.</span>"
                "<span>Data: KEMRI-Wellcome Trust / WHO (2019), World Bank</span></div>",
                unsafe_allow_html=True)


main()
