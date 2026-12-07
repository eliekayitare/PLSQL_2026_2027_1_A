"""
Rwanda Cross-Border Remittance & FX Corridor Decision System
Streamlit website (Option A).

Run:   streamlit run app.py

Every button calls a PL/SQL procedure through db.py. All rules and
role checks happen in the database; the page only shows the result or
the PL/SQL error message.
"""
import pandas as pd
import streamlit as st

import db

st.set_page_config(page_title="Rwanda Remittance Corridors", page_icon="💱", layout="wide")


# ---------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------
def run(fn, *args, success=None, rerun=False, **kwargs):
    """Run a database call; show the PL/SQL error message if a rule
    or permission stops it. Returns the result or None.
    rerun=True refreshes the page after success (message is kept)."""
    try:
        result = fn(*args, **kwargs)
    except db.RuleError as e:
        st.error(f"ORA-{e.code}: {e.message}" if e.code else e.message)
        return None
    except Exception as e:  # connection problems etc.
        st.error(f"Database problem: {e}")
        return None

    if success:
        msg = success if isinstance(success, str) else success(result)
        if rerun:
            st.session_state["flash"] = msg      # shown again after the refresh
        else:
            st.success(msg)
    if rerun:
        st.rerun()
    if isinstance(result, list) and not result:
        return True                              # procedure without OUT values
    return result


def table(df, height=None):
    if df is None:
        return
    if df.empty:
        st.info("Nothing to show.")
    else:
        # newer Streamlit versions refuse height=None, so only pass it when set
        extra = {"height": height} if height else {}
        st.dataframe(df, use_container_width=True, hide_index=True, **extra)


def uid():
    return st.session_state.user["user_id"]


@st.cache_data(ttl=600, show_spinner=False)
def corridor_list(user_id, rwanda_only):
    return db.query_cursor("sender_pkg.list_corridors", [user_id, "Y" if rwanda_only else "N"])


def corridor_picker(label, key, rwanda_only=True):
    df = run(corridor_list, uid(), rwanda_only)
    if df is None or df.empty:
        return None
    options = df["corridor_code"].tolist()
    names = {r.corridor_code: f"{r.corridor_code} - {r.from_country} → {r.to_country}"
             f"{'' if r.status == 'ACTIVE' else ' (SUSPENDED)'}" for r in df.itertuples()}
    default = options.index("RWAKEN") if "RWAKEN" in options else 0
    return st.selectbox(label, options, index=default, format_func=lambda c: names[c], key=key)


# ---------------------------------------------------------------------
# login
# ---------------------------------------------------------------------
def login_page():
    st.title("💱 Rwanda Remittance & FX Corridor Decision System")
    st.caption("Data: The World Bank, Remittance Prices Worldwide, available at http://remittanceprices.worldbank.org")
    with st.form("login"):
        u = st.text_input("Username")
        p = st.text_input("Password", type="password")
        if st.form_submit_button("Log in"):
            user = run(db.login, u, p)
            if user:
                st.session_state.user = user
                st.rerun()
    st.markdown("Demo accounts (password **Pass@2026**): `eric`, `grace` (senders), "
                "`officer.jean`, `officer.aline` (officers), `admin`, `paul` (suspended), `diane` (inactive).")


# ---------------------------------------------------------------------
# SENDER pages (officers can use them too)
# ---------------------------------------------------------------------
def page_compare():
    st.header("Compare providers")
    c1, c2 = st.columns([2, 1])
    with c1:
        only_rw = st.toggle("Only Rwanda corridors", value=True)
        corr = corridor_picker("Corridor", "cmp_corr", only_rw)
    with c2:
        amount = st.number_input("Amount to send (in the sending currency)", min_value=0.0,
                                 value=300000.0 if (corr or "").startswith("RWA") else 300.0, step=1000.0)
    if not corr:
        return
    df = run(db.query_cursor, "sender_pkg.compare_providers", [uid(), corr, amount])
    if df is None or df.empty:
        table(df)
        return
    st.caption(f"Prices from {df['price_period'].iloc[0]}. Cost = provider fee + FX margin above the interbank rate.")
    show = df.drop(columns=["price_period"])
    st.dataframe(
        # see-through colours so the text stays readable in light AND dark mode
        show.style.apply(lambda r: ["background-color: rgba(248, 81, 73, 0.30)" if r.cost_flag == "HIGH_COST"
                                    else "background-color: rgba(46, 160, 67, 0.35)"
                                    if r.recommendation == "PRIMARY CHOICE"
                                    else "" for _ in r], axis=1),
        use_container_width=True, hide_index=True)
    st.bar_chart(df.set_index("provider_name")["est_total_cost_pct"].groupby(level=0).min().sort_values())

    if st.session_state.user["role"] in ("SENDER", "OFFICER"):
        st.subheader("Create a transfer request")
        labels = {r.quote_id: f"{r.provider_name} · {r.channel} · {r.est_total_cost_pct}% ({r.recommendation})"
                  for r in df.itertuples()}
        q = st.selectbox("Provider", list(labels), format_func=lambda k: labels[k])
        if st.button("Submit request", type="primary"):
            res = run(db.call, "sender_pkg.create_request", [uid(), corr, int(q), amount], outs=(int, str, str))
            if res:
                (st.warning if res[1] == "PENDING_APPROVAL" else st.success)(res[2])


def page_my_requests():
    st.header("My requests")
    df = run(db.query_cursor, "sender_pkg.my_requests", [uid()])
    table(df)
    if df is not None and not df.empty:
        open_ids = df.loc[df.status.isin(["SUBMITTED", "PENDING_APPROVAL"]), "request_id"].tolist()
        if open_ids:
            rid = st.selectbox("Cancel a request", open_ids)
            if st.button("Cancel request"):
                run(db.call, "sender_pkg.cancel_request", [uid(), int(rid)],
                    success=f"Request {rid} cancelled.", rerun=True)


def page_alerts():
    st.header("Target-rate alerts")
    st.write("Get a notification when a provider's total cost on a corridor drops to your target.")
    corr = corridor_picker("Corridor", "al_corr", rwanda_only=False)
    target = st.number_input("Target total cost (%)", min_value=0.1, max_value=99.0, value=3.0, step=0.1)
    if st.button("Save alert") and corr:
        res = run(db.call, "sender_pkg.set_rate_alert", [uid(), corr, target], outs=(int, str))
        if res:
            st.success(res[1])
    table(run(db.query_cursor, "sender_pkg.my_alerts", [uid()]))


def page_trends():
    st.header("Cost history and forecast")
    corr = corridor_picker("Corridor", "tr_corr", rwanda_only=False)
    if not corr:
        return
    df = run(db.query_cursor, "sender_pkg.corridor_trend", [uid(), corr])
    if df is None or df.empty:
        table(df)
        return
    chart = df.pivot_table(index="period_code", columns="kind", values="avg_total_cost_pct", aggfunc="first")
    st.line_chart(chart)
    st.caption("ACTUAL = average total cost of all providers that quarter. FORECAST_* = the two prediction methods.")
    table(df)


def page_notifications():
    st.header("Notifications")
    df = run(db.query_cursor, "sender_pkg.my_notifications", [uid()])
    table(df)
    if st.button("Mark all as read"):
        run(db.call, "sender_pkg.mark_notifications_read", [uid()], rerun=True)


# ---------------------------------------------------------------------
# OFFICER pages
# ---------------------------------------------------------------------
def page_pending():
    st.header("Requests waiting for approval (Rule 2)")
    df = run(db.query_cursor, "officer_pkg.pending_requests", [uid()])
    table(df)
    if df is not None and not df.empty:
        rid = st.selectbox("Request", df["request_id"].tolist())
        decision = st.radio("Decision", ["APPROVED", "REJECTED"], horizontal=True)
        comment = st.text_input("Reason (kept in the history)")
        if st.button("Save decision", type="primary"):
            run(db.call, "officer_pkg.review_request", [uid(), int(rid), decision, comment],
                success=f"Request {rid} {decision}.", rerun=True)


def page_anomalies():
    st.header("Providers above the FX-spread threshold (Rule 3)")
    table(run(db.query_cursor, "officer_pkg.spread_anomalies", [uid()]), height=500)


def page_corridors():
    st.header("Corridor status")
    corr = corridor_picker("Corridor", "cs_corr", rwanda_only=False)
    status = st.radio("New status", ["ACTIVE", "SUSPENDED"], horizontal=True)
    if st.button("Apply") and corr:
        run(db.call, "officer_pkg.set_corridor_status", [uid(), corr, status],
            success=f"{corr} is now {status}.")
        corridor_list.clear()


def page_fee_override():
    st.header("Corridor rate override")
    st.write("Correct a provider's fee or FX margin. The total cost and HIGH_COST flag are recalculated "
             "by a trigger and the change is written to the history.")
    qid = st.number_input("Quote id", min_value=0, step=1)
    fee = st.number_input("New fee (leave 0 and untick to keep)", min_value=0.0)
    use_fee = st.checkbox("Change the fee", value=False)
    margin = st.number_input("New FX margin %", value=0.0)
    use_margin = st.checkbox("Change the margin", value=True)
    if st.button("Save override"):
        run(db.call, "officer_pkg.override_fee",
            [uid(), int(qid), fee if use_fee else None, margin if use_margin else None],
            success="Quote updated.")


def page_data_quality():
    st.header("Data load report")
    res = run(db.call, "etl_pkg.get_report", [uid()], outs=("cursor", "cursor", "cursor"))
    if res:
        summary, reasons, fixes = res
        if not summary.empty:
            s = summary.iloc[0]
            c1, c2, c3 = st.columns(3)
            c1.metric("Rows read", f"{s.rows_read:,}")
            c2.metric("Rows loaded", f"{s.rows_loaded:,}")
            c3.metric("Rows rejected", f"{s.rows_rejected:,}")
        st.subheader("Rejected (kept with the reason)")
        table(reasons)
        st.subheader("Fixed (row kept)")
        table(fixes)
    st.subheader("Rejected rows")
    reason = st.text_input("Filter by reason code (e.g. DUPLICATE)")
    table(run(db.query_cursor, "officer_pkg.rejected_rows", [uid(), reason or None]), height=300)


def page_audit():
    st.header("History (who changed what, when)")
    tbl = st.selectbox("Table", ["", "PRICE_QUOTES", "REMITTANCE_REQUESTS", "COMPLIANCE_REVIEWS", "CORRIDORS",
                                 "RULE_SETTINGS", "FX_REFERENCE_RATES", "APP_USERS", "PROVIDERS"])
    table(run(db.query_cursor, "officer_pkg.audit_trail", [uid(), tbl or None]), height=500)


# ---------------------------------------------------------------------
# ADMIN pages
# ---------------------------------------------------------------------
def page_users():
    st.header("Users")
    table(run(db.query_cursor, "admin_pkg.list_users", [uid()]))
    c1, c2 = st.columns(2)
    with c1:
        st.subheader("Create user")
        with st.form("new_user"):
            un = st.text_input("Username")
            fn = st.text_input("Full name")
            em = st.text_input("Email")
            ro = st.selectbox("Role", ["SENDER", "OFFICER", "ADMIN"])
            pw = st.text_input("Password", type="password")
            if st.form_submit_button("Create"):
                run(db.call, "admin_pkg.create_user", [uid(), un, fn, em, ro, pw], outs=(int,),
                    success=f"User {un} created.", rerun=True)
    with c2:
        st.subheader("Activate / deactivate")
        un2 = st.text_input("Username ", key="st_user")
        stt = st.radio("Status", ["ACTIVE", "INACTIVE", "SUSPENDED"])
        if st.button("Change status"):
            run(db.call, "admin_pkg.set_user_status", [uid(), un2, stt],
                success=f"{un2} is now {stt}.", rerun=True)


def page_rules():
    st.header("Regulatory ceilings and thresholds")
    df = run(db.query_cursor, "admin_pkg.list_rules", [uid()])
    table(df)
    if st.session_state.user["role"] == "ADMIN" and df is not None and not df.empty:
        key = st.selectbox("Setting", df["setting_key"].tolist())
        cur = float(df.loc[df.setting_key == key, "num_value"].iloc[0])
        val = st.number_input("New value", value=cur)
        if st.button("Save"):
            run(db.call, "admin_pkg.set_rule", [uid(), key, val], success=f"{key} = {val}", rerun=True)


def page_providers_fx():
    st.header("Providers and reference FX rates")
    c1, c2 = st.columns(2)
    with c1:
        st.subheader("Provider status")
        name = st.text_input("Provider name (e.g. Western Union)")
        stt = st.radio("Status", ["ACTIVE", "INACTIVE"], horizontal=True)
        if st.button("Apply provider status"):
            run(db.call, "admin_pkg.set_provider_status", [uid(), name, stt], success=f"{name}: {stt}")
    with c2:
        st.subheader("Reference rate (RWF per unit)")
        cur = st.selectbox("Currency", ["GBP", "CAD", "KES", "TZS", "RWF"])
        per = st.text_input("Quarter", "2025_3Q")
        rate = st.number_input("RWF per 1 unit", min_value=0.0, value=1.0, format="%.6f")
        if st.button("Update rate"):
            run(db.call, "admin_pkg.update_fx_rate", [uid(), cur, per, rate], success="Rate updated.")


def page_admin_jobs():
    st.header("Data load and forecasts")
    st.write("The data load is normally run once from SQL Developer (10_run_load.sql). "
             "Forecasts can be recalculated here after data or fee changes.")
    if st.button("Recalculate forecasts"):
        run(db.call, "admin_pkg.run_forecast", [uid()], success="Forecasts recalculated.")
    df = run(db.query_cursor, "forecast_pkg.summary", [uid()])
    table(df)


def page_ask():
    st.header("Ask the data (AI)")
    st.write("Ask a question in normal words. A local AI model (Ollama) writes a read-only query on the "
             "question views and answers using only the rows it gets back.")
    q = st.text_input("Question", "Which provider is cheapest from the United Kingdom to Rwanda right now?")
    if st.button("Ask") and q:
        try:
            import ai_helper
            with st.spinner("Thinking..."):
                res = ai_helper.ask(q)
            st.markdown(f"**Answer:** {res['answer']}")
            if not res.get("checked", True):
                st.caption("The model's sentence contained a number that is not in the data, "
                           "so the data rows are shown instead.")
            with st.expander("SQL used and data rows"):
                st.code(res["sql"] or "", language="sql")
                table(res["rows"])
        except Exception as e:
            st.error(str(e))


# ---------------------------------------------------------------------
# navigation
# ---------------------------------------------------------------------
PAGES = {
    "SENDER": {"Compare providers": page_compare, "My requests": page_my_requests,
               "Rate alerts": page_alerts, "Trends & forecast": page_trends,
               "Notifications": page_notifications, "Rules": page_rules, "Ask the data (AI)": page_ask},
    "OFFICER": {"Pending approvals": page_pending, "Spread anomalies": page_anomalies,
                "Compare providers": page_compare, "Trends & forecast": page_trends,
                "Corridor status": page_corridors, "Rate override": page_fee_override,
                "Data quality": page_data_quality, "History": page_audit, "My requests": page_my_requests,
                "Rate alerts": page_alerts, "Notifications": page_notifications, "Ask the data (AI)": page_ask},
    "ADMIN": {"Users": page_users, "Rules": page_rules, "Providers & FX": page_providers_fx,
              "Data load & forecasts": page_admin_jobs, "Data quality": page_data_quality,
              "History": page_audit, "Compare providers": page_compare, "Trends & forecast": page_trends,
              "Spread anomalies": page_anomalies, "Corridor status": page_corridors,
              "Notifications": page_notifications, "Ask the data (AI)": page_ask},
}


def main():
    if "user" not in st.session_state:
        login_page()
        return
    user = st.session_state.user
    with st.sidebar:
        st.markdown(f"**{user['full_name']}**  \n`{user['username']}` · {user['role']}")
        page = st.radio("Menu", list(PAGES[user["role"]]))
        if st.button("Log out"):
            del st.session_state["user"]
            st.rerun()
        st.caption("Source: The World Bank, Remittance Prices Worldwide, "
                   "available at http://remittanceprices.worldbank.org")
    if "flash" in st.session_state:
        st.success(st.session_state.pop("flash"))
    PAGES[user["role"]][page]()


main()
