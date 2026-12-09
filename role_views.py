import streamlit as st
import pandas as pd
import oracledb

def show_citizen_view(get_conn, user_row):
    uid = int(user_row["USER_ID"])
    st.subheader(f"👋 Welcome, {user_row['FULL_NAME']} — Report Water Fault & Track Acceptance")
    st.info("📌 **Acceptance Progress:** Watch **STATUS** move from `PENDING_VERIFICATION` → `CONFIRMED` → `IN_PROGRESS` → `RESOLVED`.")
    c1, c2 = st.columns([1.1, 1.3])
    with c1:
        fac_id = st.number_input("Water Facility ID", min_value=1, max_value=3000, value=1)
        ftype = st.selectbox("Fault Type", ["1 - Broken Pump Handle", "2 - Burst Main Pipe", "3 - Leaking Storage Tank", "4 - Dry Borehole"])
        sev = st.number_input("Severity (1 to 5)", min_value=1, max_value=10, value=5)
        desc = st.text_input("Describe the Problem", value="Pump handle broken, water not flowing")
        if st.button("Submit Fault Report", type="primary"):
            try:
                conn = get_conn()
                cur = conn.cursor()
                cur.callproc("pkg_water_ops.submit_fault", [uid, fac_id, int(ftype.split(" - ")[0]), sev, desc])
                conn.close()
                st.session_state["toast_msg"] = "Fault report recorded successfully! Status: PENDING_VERIFICATION."
                st.rerun()
            except oracledb.DatabaseError as e:
                st.error(e.args[0].message.splitlines()[0])
    with c2:
        st.markdown(f"**My Reports (`{user_row['USERNAME']}`)**")
        conn = get_conn()
        df = pd.read_sql(f"SELECT r.report_id, w.wpdx_code, ft.fault_name, r.severity, r.priority_score, r.status FROM fault_reports r JOIN water_facilities w ON r.facility_id=w.facility_id JOIN fault_types ft ON r.fault_type_id=ft.fault_type_id WHERE r.reported_by={uid} ORDER BY r.report_id DESC", conn)
        conn.close()
        st.dataframe(df, use_container_width=True, hide_index=True)

def show_tech_view(get_conn, user_row):
    uid = int(user_row["USER_ID"])
    st.subheader(f"🔧 Technician Portal — {user_row['FULL_NAME']}")
    t1, t2 = st.tabs(["1. Inspect & Verify Faults", "2. Record Completed Repairs"])
    with t1:
        c1, c2 = st.columns([1, 1.4])
        with c1:
            rid = st.number_input("Report ID to Verify", min_value=1, value=1)
            dec = st.selectbox("Decision", ["CONFIRMED", "REJECTED"])
            if st.button("Submit Verification", type="primary"):
                try:
                    conn = get_conn()
                    cur = conn.cursor()
                    cur.callproc("pkg_admin_ops.verify_fault", [uid, rid, dec])
                    conn.close()
                    st.session_state["toast_msg"] = f"Verification submitted! Report #{rid} marked {dec}."
                    st.rerun()
                except oracledb.DatabaseError as e:
                    st.error(e.args[0].message.splitlines()[0])
        with c2:
            conn = get_conn()
            df = pd.read_sql("SELECT report_id, facility_id, severity, priority_score, status, description FROM fault_reports ORDER BY report_id DESC FETCH FIRST 8 ROWS ONLY", conn)
            conn.close()
            st.dataframe(df, use_container_width=True, hide_index=True)
    with t2:
        c1, c2 = st.columns([1, 1.4])
        with c1:
            tid = st.number_input("Active Task ID", min_value=1, value=1)
            cost = st.number_input("Repair Cost (RWF)", min_value=0, value=25000, step=5000)
            notes = st.text_input("Work Notes", value="Replaced worn pump seals")
            if st.button("Complete Repair", type="primary"):
                try:
                    conn = get_conn()
                    cur = conn.cursor()
                    cur.callproc("pkg_water_ops.complete_repair", [uid, tid, cost, notes])
                    conn.close()
                    st.session_state["toast_msg"] = f"Repair recorded! Task #{tid} completed & facility restored."
                    st.rerun()
                except oracledb.DatabaseError as e:
                    st.error(e.args[0].message.splitlines()[0])
        with c2:
            conn = get_conn()
            df = pd.read_sql("SELECT task_id, report_id, tech_id, task_status, assigned_at FROM maintenance_tasks ORDER BY task_id DESC FETCH FIRST 8 ROWS ONLY", conn)
            conn.close()
            st.dataframe(df, use_container_width=True, hide_index=True)
