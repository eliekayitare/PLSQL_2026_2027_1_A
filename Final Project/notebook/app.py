"""Rwanda Food Affordability Monitor: website (Option A).
The website only CALLS the PL/SQL packages and shows their error messages.
It contains no business rule: roles, active-account checks and all rules run in Oracle."""
import datetime as dt

import oracledb
import pandas as pd
import streamlit as st

import ai_engine
from db import call, callfunc, clean_error, q

st.set_page_config(page_title="Rwanda Food Affordability Monitor", layout="wide")


def show_error(e):
    st.error(clean_error(e))          # the PL/SQL message, e.g. "Role CITIZEN is not allowed ... (ORA-20203)"


def do(proc, args, outs=()):
    """Run a PL/SQL call; show the Oracle message if a rule stops it."""
    try:
        return call(proc, args, outs)
    except oracledb.DatabaseError as e:
        show_error(e)
        return None


# ------------------------------------------------------------------ login
if "user" not in st.session_state:
    st.session_state.user = None
    st.session_state.role = None

if not st.session_state.user:
    st.title("Rwanda Food Affordability Monitor")
    st.caption("Is a basic food basket affordable in each market, and is it getting better or worse?")
    with st.form("login"):
        u = st.text_input("Username")
        p = st.text_input("Password", type="password")
        go = st.form_submit_button("Log in")
    if go:
        try:
            role = callfunc("pkg_security.authenticate", str, [u, p])
            st.session_state.user, st.session_state.role = u.strip().lower(), role
            st.rerun()
        except oracledb.DatabaseError as e:
            show_error(e)
    with st.expander("Demo accounts"):
        st.write("admin / Admin#2026, analyst1 / Analyst#2026, officer1 / Officer#2026, "
                 "citizen1 / Citizen#2026, closed1 / Closed#2026 (inactive account)")
    st.stop()

USER, ROLE = st.session_state.user, st.session_state.role


# ------------------------------------------------------------------ pages
def page_affordability():
    st.header("Affordability by market")
    df = q("SELECT * FROM v_affordability")
    if df.empty:
        st.info("No basket costs yet.")
        return
    df["month_start"] = pd.to_datetime(df["month_start"])
    c1, c2 = st.columns(2)
    region = c1.selectbox("Region", ["All"] + sorted(df.region_name.unique()))
    months = sorted(df.month_start.dt.strftime("%Y-%m").unique(), reverse=True)
    month = c2.selectbox("Month", months)
    view = df[df.month_start.dt.strftime("%Y-%m") == month]
    if region != "All":
        view = view[view.region_name == region]
    m1, m2, m3 = st.columns(3)
    m1.metric("Markets", len(view))
    m2.metric("Average basket cost (RWF)", f"{view.basket_cost.mean():,.0f}" if len(view) else "-")
    m3.metric("Average % of consumption", f"{view.afford_pct.mean():.1f}%" if len(view) else "-")
    st.dataframe(view.sort_values("afford_pct", ascending=False)[
        ["region_name", "market_name", "basket_cost", "afford_pct", "level_code", "change_pct"]],
        use_container_width=True, hide_index=True)
    trend = df.groupby([df.month_start.dt.strftime("%Y-%m"), "region_name"]).afford_pct.mean().unstack()
    st.subheader("Trend: basket cost as % of median consumption")
    st.line_chart(trend)


def page_alerts():
    st.header("Alerts")
    df = q("SELECT a.alert_id, a.created_at, m.market_name, a.alert_type, a.status, a.message "
           "FROM app_alert a JOIN market m ON m.market_id = a.market_id "
           "ORDER BY a.alert_id DESC FETCH FIRST 100 ROWS ONLY")
    st.dataframe(df, use_container_width=True, hide_index=True)
    st.subheader("Close an alert")
    st.caption("Only an Analyst or Admin can close alerts. Oracle checks this.")
    with st.form("close_alert"):
        aid = st.number_input("Alert id", min_value=1, step=1)
        note = st.text_input("Note (required)")
        if st.form_submit_button("Close alert"):
            if do("pkg_alert.close_alert", [USER, int(aid), note]) is not None:
                st.success("Alert closed.")


def page_forecast():
    st.header("Forecast of next month's basket cost")
    ev = q("SELECT method_name, test_points, mae_rwf, is_selected FROM v_ai_forecast_eval")
    st.subheader("Two methods compared on the same test points")
    st.dataframe(ev, use_container_width=True, hide_index=True)
    fc = q("SELECT target_month, region_name, market_name, predicted_cost FROM v_ai_forecast "
           "WHERE is_selected = 'Y' ORDER BY predicted_cost DESC")
    if fc.empty:
        st.info("No forecast yet.")
        return
    st.subheader(f"Forecast for {pd.to_datetime(fc.target_month.iloc[0]).strftime('%Y-%m')} (selected method)")
    st.bar_chart(fc.set_index("market_name").predicted_cost)
    st.dataframe(fc, use_container_width=True, hide_index=True)


def page_submit_price():
    st.header("Submit a market price")
    st.caption("Rules (positive price, no future date, no duplicate, assigned market, outlier check) run in Oracle.")
    markets = q("SELECT m.market_id, m.market_name FROM officer_market o "
                "JOIN market m ON m.market_id = o.market_id "
                "JOIN app_user u ON u.user_id = o.user_id WHERE u.username = :u ORDER BY 2", {"u": USER})
    if markets.empty:
        markets = q("SELECT market_id, market_name FROM market ORDER BY 2")
    com = q("SELECT commodity_id, commodity_name FROM commodity ORDER BY 2")
    with st.form("price"):
        m = st.selectbox("Market", markets.market_name)
        c = st.selectbox("Commodity", com.commodity_name, index=int(com.index[com.commodity_name == "Beans (dry)"][0])
                         if "Beans (dry)" in set(com.commodity_name) else 0)
        unit = st.selectbox("Unit", ["KG", "L", "Unit", "Sack"])
        d = st.date_input("Price date", dt.date.today())
        price = st.number_input("Price (RWF)", value=0.0, step=10.0)
        ptype = st.radio("Price type", ["Retail", "Wholesale"], horizontal=True)
        if st.form_submit_button("Save price"):
            res = do("pkg_price.enter_price",
                     [USER, int(markets.market_id[markets.market_name == m].iloc[0]),
                      int(com.commodity_id[com.commodity_name == c].iloc[0]), unit, d, price, ptype],
                     outs=(int, str))
            if res:
                (st.warning if res[1] == "PENDING_REVIEW" else st.success)(
                    f"Price saved (id {int(res[0])}). Status: {res[1]}.")


def page_lookup():
    st.header("Price lookup")
    st.caption("Look up recorded prices by market and product. Newest first (max 200 rows).")
    markets = q("SELECT market_name FROM market ORDER BY 1")
    com = q("SELECT commodity_name FROM commodity ORDER BY 1")
    c1, c2, c3 = st.columns(3)
    m = c1.selectbox("Market", ["(all)"] + list(markets.market_name))
    c = c2.selectbox("Product", ["(all)"] + list(com.commodity_name),
                     index=1 + list(com.commodity_name).index("Beans (dry)") if "Beans (dry)" in set(com.commodity_name) else 0)
    s = c3.selectbox("Status", ["(all)", "VALID", "PENDING_REVIEW", "REJECTED"])
    df = q("SELECT p.price_id, m.market_name, c.commodity_name, p.price_date, p.price_rwf, "
           "u.unit_code, p.price_type, p.review_status "
           "FROM price_record p JOIN market m ON m.market_id = p.market_id "
           "JOIN unit_of_measure u ON u.unit_id = p.unit_id "
           "JOIN commodity c ON c.commodity_id = p.commodity_id "
           "WHERE (:m = '(all)' OR m.market_name = :m) AND (:c = '(all)' OR c.commodity_name = :c) "
           "AND (:s = '(all)' OR p.review_status = :s) "
           "ORDER BY p.price_date DESC, p.price_id DESC FETCH FIRST 200 ROWS ONLY",
           {"m": m, "c": c, "s": s})
    st.dataframe(df, use_container_width=True, hide_index=True)


def page_corrections():
    st.header("Request a price correction")
    mine = q("SELECT p.price_id, m.market_name, c.commodity_name, p.price_date, p.price_rwf, p.review_status "
             "FROM price_record p JOIN market m ON m.market_id = p.market_id "
             "JOIN commodity c ON c.commodity_id = p.commodity_id "
             "JOIN app_user u ON u.user_id = p.entered_by WHERE u.username = :u "
             "ORDER BY p.created_at DESC FETCH FIRST 20 ROWS ONLY", {"u": USER})
    st.subheader("Your latest prices")
    st.dataframe(mine, use_container_width=True, hide_index=True)
    with st.form("corr"):
        pid = st.number_input("Price id", min_value=1, step=1)
        new = st.number_input("New price (RWF)", value=0.0, step=10.0)
        why = st.text_input("Reason (required)")
        if st.form_submit_button("Request correction"):
            res = do("pkg_price.request_correction", [USER, int(pid), new, why], outs=(int,))
            if res:
                st.success(f"Correction {int(res[0])} requested. An Analyst or Admin must decide it.")


def page_review():
    st.header("Review prices and corrections")
    st.subheader("Prices flagged as outliers")
    flagged = q("SELECT p.price_id, m.market_name, c.commodity_name, p.price_date, p.price_rwf "
                "FROM price_record p JOIN market m ON m.market_id = p.market_id "
                "JOIN commodity c ON c.commodity_id = p.commodity_id "
                "WHERE p.review_status = 'PENDING_REVIEW' ORDER BY p.price_date DESC "
                "FETCH FIRST 50 ROWS ONLY")
    st.dataframe(flagged, use_container_width=True, hide_index=True)
    with st.form("review"):
        pid = st.number_input("Price id", min_value=1, step=1)
        dec = st.radio("Decision", ["APPROVE", "REJECT"], horizontal=True)
        note = st.text_input("Note (required)")
        if st.form_submit_button("Save decision"):
            if do("pkg_price.review_flagged_price", [USER, int(pid), dec, note]) is not None:
                st.success("Decision saved.")
    st.subheader("Pending corrections")
    pend = q("SELECT c.correction_id, c.price_id, c.old_price_rwf, c.new_price_rwf, c.reason, "
             "u.username AS requested_by FROM price_correction c "
             "JOIN app_user u ON u.user_id = c.requested_by WHERE c.decision = 'PENDING'")
    st.dataframe(pend, use_container_width=True, hide_index=True)
    with st.form("decide"):
        cid = st.number_input("Correction id", min_value=1, step=1)
        dec2 = st.radio("Decision ", ["APPROVED", "REJECTED"], horizontal=True)
        if st.form_submit_button("Decide correction"):
            if do("pkg_price.decide_correction", [USER, int(cid), dec2]) is not None:
                st.success("Correction decided.")


def page_run():
    st.header("Run calculations")
    if st.button("Calculate basket costs (from 2024)"):
        if do("pkg_basket.calc_costs", [USER]) is not None:
            n = q("SELECT COUNT(*) AS n FROM basket_cost_monthly").n[0]
            st.success(f"Basket costs recalculated: {int(n)} market-months.")
    if st.button("Run the forecast"):
        if do("pkg_forecast.run_forecast", [USER]) is not None:
            st.success("Forecast done. See the Forecast page.")


def page_admin():
    st.header("Administration")
    t1, t2, t3 = st.tabs(["Users", "Settings", "Affordability bands"])
    with t1:
        st.dataframe(q("SELECT u.username, u.full_name, r.role_name, u.status FROM app_user u "
                       "JOIN app_role r ON r.role_id = u.role_id ORDER BY u.user_id"),
                     use_container_width=True, hide_index=True)
        with st.form("newuser"):
            a, b = st.columns(2)
            nu, nn = a.text_input("New username"), b.text_input("Full name")
            npw = a.text_input("Password (8+ characters)", type="password")
            nr = b.selectbox("Role", ["CITIZEN", "MARKET_OFFICER", "ANALYST", "ADMIN"])
            if st.form_submit_button("Create user"):
                if do("pkg_admin.create_user", [USER, nu, nn, npw, nr]) is not None:
                    st.success("User created.")
        with st.form("status"):
            su = st.text_input("Username")
            ss = st.radio("Status", ["ACTIVE", "INACTIVE"], horizontal=True)
            if st.form_submit_button("Change status"):
                if do("pkg_admin.set_user_status", [USER, su, ss]) is not None:
                    st.success("Status changed.")
        with st.form("assign"):
            au = st.text_input("Officer username")
            am = st.number_input("Market id", min_value=1, step=1)
            if st.form_submit_button("Assign market"):
                if do("pkg_admin.assign_market", [USER, au, int(am)]) is not None:
                    st.success("Market assigned.")
    with t2:
        st.dataframe(q("SELECT setting_key, setting_value, description FROM system_setting"),
                     use_container_width=True, hide_index=True)
        with st.form("setting"):
            k = st.text_input("Setting key (e.g. ALERT_JUMP_PCT)")
            v = st.number_input("New value", value=15.0)
            if st.form_submit_button("Change setting"):
                if do("pkg_admin.set_setting", [USER, k, v]) is not None:
                    st.success("Setting changed.")
    with t3:
        st.dataframe(q("SELECT level_code, min_pct, max_pct FROM affordability_level ORDER BY min_pct"),
                     use_container_width=True, hide_index=True)
        with st.form("bands"):
            s1 = st.number_input("STRAINED from (%)", value=18.0)
            s2 = st.number_input("UNAFFORDABLE from (%)", value=22.0)
            if st.form_submit_button("Set bands"):
                if do("pkg_basket.set_thresholds", [USER, s1, s2]) is not None:
                    st.success("Bands set. Run 'Calculate basket costs' to apply them.")


def page_history():
    st.header("History (who, what, when)")
    st.dataframe(q("SELECT audit_id, done_at, done_by, action_type, table_name, record_key, new_value "
                   "FROM audit_log ORDER BY audit_id DESC FETCH FIRST 100 ROWS ONLY"),
                 use_container_width=True, hide_index=True)


def page_ask():
    st.header("Ask the data")
    st.caption("The AI reads only the v_ai_* views, connected as AI_READER (read-only). "
               "It answers only from the rows it gets, and says so when it has no data.")
    question = st.text_input("Your question", placeholder="Which market had the highest basket cost?")
    if st.button("Ask") and question.strip():
        with st.spinner("Thinking..."):
            try:
                r = ai_engine.ask(question.strip())
            except ai_engine.AIUnavailable as e:
                st.error(str(e))
                return
            except oracledb.DatabaseError as e:
                show_error(e)
                return
        st.write(r["answer"])
        if r["view"]:
            st.caption(f"Source view: {r['view']} | connected as {r['db_user']}")
            with st.expander("SQL used and rows returned"):
                st.code(r["sql"], language="sql")
                st.dataframe(pd.DataFrame(r["rows"]), hide_index=True)


# ------------------------------------------------------------------ menu by role
COMMON = {"Affordability": page_affordability, "Price lookup": page_lookup, "Alerts": page_alerts,
          "Forecast": page_forecast, "Ask the data": page_ask}
EXTRA = {"MARKET_OFFICER": {"Submit price": page_submit_price, "Corrections": page_corrections},
         "ANALYST": {"Review": page_review, "Run calculations": page_run, "History": page_history},
         "ADMIN": {"Administration": page_admin, "Review": page_review,
                   "Run calculations": page_run, "History": page_history}}
ALL = {"Submit price": page_submit_price, "Corrections": page_corrections, "Review": page_review,
       "Run calculations": page_run, "Administration": page_admin, "History": page_history}

st.sidebar.markdown(f"**Logged in:** {USER}  \n**Role:** {ROLE}")
demo = st.sidebar.checkbox("Demo mode: show every page (Oracle still enforces the roles)")
pages = {**EXTRA.get(ROLE, {}), **COMMON}
if demo:
    pages = {**ALL, **COMMON}
choice = st.sidebar.radio("Menu", list(pages))
if st.sidebar.button("Log out"):
    st.session_state.user = st.session_state.role = None
    st.rerun()
pages[choice]()
