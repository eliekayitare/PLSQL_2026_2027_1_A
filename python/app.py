"""Rwanda Blood Bank: Streamlit website (Option A). It contains NO business rules: every button calls a PL/SQL package,
and if a rule is broken the PL/SQL error message (ORA-200xx) is shown on the page.
Run:  streamlit run python/app.py
"""
import oracledb
import pandas as pd
import streamlit as st
from db import get_conn, call_proc, friendly_error

st.set_page_config(page_title="Rwanda Blood Bank", page_icon="🩸", layout="wide")


@st.cache_resource
def get_db():
    # one connection for the whole session; Streamlit reruns the script a lot
    return get_conn()


def fetch(sql, **binds):
    cur = get_db().cursor()
    cur.execute(sql, binds)
    cols = [d[0].lower() for d in cur.description]
    return pd.DataFrame(cur.fetchall(), columns=cols)


def act(proc, *args):
    """Call a PL/SQL procedure; show its printed message, or its own error message."""
    try:
        outs, lines = call_proc(get_db(), proc, list(args))
        st.success(" ".join(lines) if lines else "Done.")
        return outs
    except oracledb.DatabaseError as e:
        st.error(friendly_error(e))
    return None


# small dict so the same proc name isn't retyped in three places
PROCS = {
    "create_request":  "pkg_hospital.create_request",
    "cancel_request":  "pkg_hospital.cancel_request",
    "transfusion":     "pkg_hospital.record_transfusion",
    "record_donation": "pkg_donor.record_donation",
    "verify":          "pkg_donor.verify_donation",
    "reject_donation": "pkg_donor.reject_donation",
    "approve":         "pkg_officer.approve_request",
    "reject_request":  "pkg_officer.reject_request",
    "expire":          "pkg_officer.expire_old_units",
    "forecast_alert":  "pkg_forecast.raise_forecast_alerts",
    "user_status":     "pkg_admin.set_user_status",
    "delete_donor":    "pkg_admin.delete_donor",
    "run_load":        "pkg_load.run_load",
}


# ---------- demo login (no passwords: a real system needs authentication) ----------
users = fetch("""SELECT u.user_id, u.username, r.role_name, u.status, u.hospital_id
                   FROM app_users u JOIN roles r ON r.role_id = u.role_id
                  ORDER BY r.role_name, u.username""")

st.sidebar.title("🩸 Rwanda Blood Bank")
who = st.sidebar.selectbox("Log in as (demo)", users["username"])
me = users[users["username"] == who].iloc[0]
uid, role = int(me["user_id"]), me["role_name"]
st.sidebar.caption(f"Role: **{role}** · Status: **{me['status']}**")
st.sidebar.divider()

# TODO: real authentication. This picker exists so passwords aren't in the repo.
pages = {"DONOR": ["My donations", "Dashboard"],
         "HOSPITAL_STAFF": ["Request blood", "My requests", "Dashboard"],
         "BLOOD_OFFICER": ["Donations", "Requests", "Stock & alerts", "Dashboard", "Ask the data"],
         "ADMIN": ["Users", "Data load report", "History (audit)", "Dashboard", "Ask the data"]}[role]
page = st.sidebar.radio("Page", pages)
st.title(page)


# ---------------------------------------------------------------- dashboard
def show_dashboard():
    c1, c2 = st.columns(2)
    with c1:
        st.subheader("Q1. Stock by blood type")
        s = fetch("SELECT blood_type, units_available, stock_status FROM v_stock_by_type ORDER BY blood_type")
        st.bar_chart(s.set_index("blood_type")["units_available"])
        crit = s[s["stock_status"] != "OK"]
        if len(crit):
            st.warning("Critical / out of stock: " + ", ".join(crit["blood_type"]))
    with c2:
        st.subheader("Q3. Requests by blood type")
        d = fetch("SELECT blood_type, requests FROM v_request_demand ORDER BY requests DESC")
        if len(d):
            st.bar_chart(d.set_index("blood_type")["requests"])
        else:
            st.info("No requests yet.")

    st.header("Real national data (Malaysia MOH, daily donations)")
    m = fetch("SELECT month_start, avg_daily_donations FROM v_monthly_donations WHERE abo_group = 'ALL' ORDER BY 1")
    if m.empty:
        st.info("Load the data first: python python/load_staging.py --run")
    else:
        st.subheader("Average donations per day, by month")
        st.line_chart(m.set_index("month_start")["avg_daily_donations"])
        c3, c4, c5 = st.columns(3)
        c3.subheader("Q6. By year")
        yy = fetch("SELECT year, avg_daily_donations FROM v_yearly_donations WHERE abo_group = 'ALL' ORDER BY year")
        c3.bar_chart(yy.set_index("year")["avg_daily_donations"])
        c4.subheader("Q7. By weekday")
        wd = fetch("SELECT weekday_no, weekday, avg_daily_donations FROM v_weekday_donations ORDER BY weekday_no")
        c4.bar_chart(wd.set_index("weekday")["avg_daily_donations"])
        c5.subheader("Q8. By ABO group (%)")
        gs = fetch("SELECT abo_group, share_pct FROM v_group_share ORDER BY share_pct DESC")
        c5.bar_chart(gs.set_index("abo_group")["share_pct"])

    st.subheader("Prediction: average donations per day, next months")
    f = fetch("""SELECT abo_group, forecast_month, predicted_avg_daily, historical_avg_daily, method
                   FROM v_forecast_latest ORDER BY 1,2""")
    if len(f):
        st.dataframe(f, use_container_width=True)
    else:
        st.info("Run python/predict.py")

    c6, c7 = st.columns(2)
    c6.subheader("Q4. Units expired last quarter")
    c6.dataframe(fetch("SELECT * FROM v_expired_last_quarter"), use_container_width=True)
    c7.subheader("Q5. Average fulfilment time (hours)")
    c7.dataframe(fetch("SELECT * FROM v_fulfillment_time"), use_container_width=True)


# ---------------------------------------------------------------- donor
def show_my_donations():
    dn = fetch("""SELECT d.donor_id, d.full_name, bt.code blood_type, d.last_donation_date,
                         pkg_donor.fn_next_eligible(d.donor_id) next_eligible
                    FROM donors d JOIN blood_types bt ON bt.blood_type_id = d.blood_type_id
                   WHERE d.user_id = :u""", u=uid)
    if dn.empty:
        st.info("Your account is not linked to a donor record yet. Ask an officer to register you.")
        return
    r = dn.iloc[0]
    st.metric("Blood type", r["blood_type"])
    st.write(f"Next eligible date: **{pd.to_datetime(r['next_eligible']).date()}**")
    st.dataframe(fetch("""SELECT donation_date, hospital_name, volume_ml, status
                            FROM v_donor_history WHERE donor_id = :d
                           ORDER BY 1 DESC""", d=int(r["donor_id"])), use_container_width=True)

    st.subheader("Alerts for your blood type")
    abo = r["blood_type"].rstrip("+-")
    st.dataframe(fetch("""SELECT alert_type, message, created_at FROM v_alerts_feed
                           WHERE (alert_type <> 'FORECAST_LOW' AND blood_type = :b)
                              OR (alert_type = 'FORECAST_LOW' AND abo_group = :a)
                           ORDER BY alert_id DESC FETCH FIRST 10 ROWS ONLY""",
                       b=r["blood_type"], a=abo), use_container_width=True)


# ---------------------------------------------------------------- hospital staff
def show_request_blood():
    with st.form("req"):
        bt = st.selectbox("Blood type", ["A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"])
        units = st.number_input("Units", 1, 100, 2)
        urg = st.selectbox("Urgency", ["ROUTINE", "URGENT", "EMERGENCY"])
        if st.form_submit_button("Send request"):
            act(PROCS["create_request"], uid, bt, int(units), urg, "OUT")


def show_my_requests():
    reqs = fetch("""SELECT r.request_id, bt.code blood_type, r.units_requested, r.urgency, r.status,
                           r.requested_at, r.fulfilled_at
                      FROM blood_requests r JOIN blood_types bt ON bt.blood_type_id = r.blood_type_id
                     WHERE r.hospital_id = (SELECT hospital_id FROM app_users WHERE user_id = :u)
                     ORDER BY r.request_id DESC""", u=uid)
    st.dataframe(reqs, use_container_width=True)
    if reqs.empty:
        return
    c1, c2, c3 = st.columns(3)
    rid = c1.selectbox("Request", reqs["request_id"])
    if c1.button("Cancel request"):
        act(PROCS["cancel_request"], uid, int(rid))
    pat = c2.text_input("Patient code (no names)")
    n = c3.number_input("Units given", 1, 50, 1)
    if c2.button("Record transfusion"):
        act(PROCS["transfusion"], uid, int(rid), pat, int(n))


# ---------------------------------------------------------------- officer
def show_donations():
    st.subheader("Record a donation")
    with st.form("don"):
        ref = st.text_input("Donor reference (national_ref)")
        vol = st.number_input("Volume (ml)", 100, 1000, 450)
        if st.form_submit_button("Record"):
            d = fetch("SELECT donor_id FROM donors WHERE national_ref = :r", r=ref.strip().upper())
            if d.empty:
                st.error("No donor with that reference.")
            else:
                bank = int(fetch("SELECT hospital_id FROM hospitals WHERE hospital_type='BLOOD_BANK' FETCH FIRST 1 ROWS ONLY").iloc[0, 0])
                act(PROCS["record_donation"], uid, int(d.iloc[0, 0]), bank, int(vol), None, "OUT")

    st.subheader("Waiting for verification")
    p = fetch("""SELECT dn.donation_id, d.national_ref, bt.code blood_type, dn.donation_date, dn.volume_ml
                   FROM donations dn
                   JOIN donors d  ON d.donor_id = dn.donor_id
                   JOIN blood_types bt ON bt.blood_type_id = d.blood_type_id
                  WHERE dn.status = 'PENDING' ORDER BY dn.donation_id""")
    st.dataframe(p, use_container_width=True)
    if p.empty:
        return
    did = st.selectbox("Donation", p["donation_id"])
    a, b = st.columns(2)
    if a.button("Verify"):
        act(PROCS["verify"], uid, int(did))
    if b.button("Reject"):
        act(PROCS["reject_donation"], uid, int(did))


def show_officer_requests():
    p = fetch("""SELECT r.request_id, h.hospital_name, bt.code blood_type, r.units_requested,
                        r.urgency, r.requested_at
                   FROM blood_requests r
                   JOIN hospitals h ON h.hospital_id = r.hospital_id
                   JOIN blood_types bt ON bt.blood_type_id = r.blood_type_id
                  WHERE r.status = 'PENDING' ORDER BY r.request_id""")
    st.dataframe(p, use_container_width=True)
    if p.empty:
        return
    rid = st.selectbox("Request", p["request_id"])
    note = st.text_input("Reason (if rejecting)")
    a, b = st.columns(2)
    if a.button("Approve and issue units"):
        act(PROCS["approve"], uid, int(rid))
    if b.button("Reject"):
        act(PROCS["reject_request"], uid, int(rid), note)


def show_stock_alerts():
    st.dataframe(fetch("SELECT * FROM v_stock_by_facility ORDER BY 1, 2"), use_container_width=True)
    a, b = st.columns(2)
    if a.button("Mark expired units"):
        act(PROCS["expire"], uid)
    if b.button("Create forecast alerts"):
        act(PROCS["forecast_alert"], uid)
    st.subheader("Latest alerts")
    st.dataframe(fetch("""SELECT alert_type, blood_type, message, created_at FROM v_alerts_feed
                           ORDER BY alert_id DESC FETCH FIRST 20 ROWS ONLY"""), use_container_width=True)


# ---------------------------------------------------------------- admin
def show_users():
    st.dataframe(users[["user_id", "username", "role_name", "status"]], use_container_width=True)
    a, b = st.columns(2)
    with a:
        st.subheader("Change account status")
        tgt = st.selectbox("User", users["user_id"],
                           format_func=lambda i: users.set_index("user_id").loc[i, "username"])
        stt = st.radio("Status", ["ACTIVE", "INACTIVE"], horizontal=True)
        if st.button("Apply"):
            act(PROCS["user_status"], uid, int(tgt), stt)
    with b:
        st.subheader("Delete a donor (Admin only)")
        did = st.number_input("Donor id", 1, step=1)
        if st.button("Delete donor"):
            act(PROCS["delete_donor"], uid, int(did))


def show_load_report():
    st.dataframe(fetch("SELECT * FROM v_load_report ORDER BY load_run_id DESC"), use_container_width=True)
    st.subheader("Rejected rows (kept with the reason)")
    st.dataframe(fetch("""SELECT reason, raw_date, raw_blood_type, raw_donations
                            FROM load_rejects ORDER BY reject_id DESC FETCH FIRST 200 ROWS ONLY"""),
                 use_container_width=True)
    if st.button("Run the PL/SQL load again (from STG_DAILY_RAW)"):
        act(PROCS["run_load"], uid)


def show_audit():
    st.dataframe(fetch("""SELECT changed_at, changed_by, db_user, action, table_name, record_id, new_value
                            FROM audit_log ORDER BY audit_id DESC FETCH FIRST 200 ROWS ONLY"""),
                 use_container_width=True)


def show_ask_ai():
    st.caption("A local Ollama model reads ONLY the v_ai_* views through the read-only AI_READER user.")
    question = st.text_input("Your question", "Which blood type is critically low?")
    if st.button("Ask") and question:
        from ask_ai import ask
        try:
            ans, sql = ask(question)
            st.write(ans)
            if sql:
                st.code(sql, language="sql")
        except Exception as e:
            st.error(f"AI not available: {e}. Is Ollama running?")


# ---------------------------------------------------------------- dispatch
# kept as a plain if/elif: adding a page is one line in the dict above + one branch here
if page == "Dashboard":
    show_dashboard()
elif page == "My donations":
    show_my_donations()
elif page == "Request blood":
    show_request_blood()
elif page == "My requests":
    show_my_requests()
elif page == "Donations":
    show_donations()
elif page == "Requests":
    show_officer_requests()
elif page == "Stock & alerts":
    show_stock_alerts()
elif page == "Users":
    show_users()
elif page == "Data load report":
    show_load_report()
elif page == "History (audit)":
    show_audit()
elif page == "Ask the data":
    show_ask_ai()