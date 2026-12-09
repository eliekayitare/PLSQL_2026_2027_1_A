import streamlit as st
import pandas as pd
import oracledb

@st.dialog("⚠️ Confirm Action")
def confirm_popup(message, proc_name, params, success_text, get_conn):
    st.warning(message)
    c_yes, c_no = st.columns(2)
    if c_yes.button("✅ Yes, I am sure", type="primary", use_container_width=True):
        try:
            conn = get_conn()
            cur = conn.cursor()
            cur.callproc(proc_name, params)
            conn.close()
            st.session_state["flash_msg"] = success_text
            st.rerun()
        except oracledb.DatabaseError as e:
            st.error(e.args[0].message.splitlines()[0])
    if c_no.button("❌ Cancel", use_container_width=True):
        st.rerun()

def show_officer_view(get_conn, user_row):
    uid = int(user_row["USER_ID"])
    st.subheader(f"🛠️ Maintenance Officer Desk — {user_row['FULL_NAME']}")
    if "flash_msg" in st.session_state:
        st.success(st.session_state.pop("flash_msg"))

    c1, c2 = st.columns([1, 1.4])
    with c1:
        rid = st.number_input("Fault Report ID", min_value=1, value=1)
        tid = st.number_input("Technician ID (1 = Paul)", min_value=1, value=1)
        if st.button("Approve & Assign Technician", type="primary"):
            try:
                conn = get_conn()
                cur = conn.cursor()
                cur.callproc("pkg_water_ops.assign_technician", [uid, rid, tid])
                conn.close()
                st.success(f"✅ Dispatched Tech #{tid} to Report #{rid}!")
                st.rerun()
            except oracledb.DatabaseError as e:
                st.error(e.args[0].message.splitlines()[0])

        st.divider()
        prid = st.number_input("Report ID to Re-Prioritize", min_value=1, value=1)
        pscore = st.number_input("New Priority Score", min_value=10, max_value=200, value=120, step=10)
        if st.button("Update Priority"):
            confirm_popup(
                f"Are you sure you want to change priority of Report #{prid} to {pscore}?",
                "pkg_admin_ops.update_priority",
                [uid, prid, pscore],
                f"✅ Report #{prid} priority updated to {pscore}!",
                get_conn
            )
    with c2:
        conn = get_conn()
        df = pd.read_sql("SELECT report_id, facility_id, severity, priority_score, status, description FROM fault_reports ORDER BY priority_score DESC FETCH FIRST 8 ROWS ONLY", conn)
        conn.close()
        st.dataframe(df, use_container_width=True, hide_index=True)

def show_admin_view(get_conn, user_row, df_users):
    uid = int(user_row["USER_ID"])
    st.subheader("⚙️ System Administrator — Full CRUD & Audit Control")
    if "flash_msg" in st.session_state:
        st.success(st.session_state.pop("flash_msg"))

    tu, tf, tr, ta = st.tabs(["Users CRUD", "Facilities CRUD", "All System Reports", "System Audit Log"])

    with tu:
        c1, c2 = st.columns([1.1, 1.4])
        with c1:
            op = st.selectbox("User Action", ["Create User", "Update Full User Info", "Delete User"])
            if op == "Create User":
                rl = st.selectbox("Role", ["1 - System Administrator", "2 - Community Member", "3 - Maintenance Officer", "4 - Technician"])
                un = st.text_input("Username")
                fn = st.text_input("Full Name")
                if st.button("Create User", type="primary"):
                    try:
                        conn = get_conn()
                        cur = conn.cursor()
                        cur.callproc("pkg_admin_ops.admin_create_user", [uid, int(rl.split(" - ")[0]), un, fn])
                        conn.close()
                        st.success(f"✅ User '{un}' created!")
                        st.rerun()
                    except oracledb.DatabaseError as e:
                        st.error(e.args[0].message.splitlines()[0])

            elif op == "Update Full User Info":
                tuid = st.number_input("User ID to Update", min_value=1, value=2)
                matched = df_users[df_users["USER_ID"] == tuid]
                def_un = matched.iloc[0]["USERNAME"] if not matched.empty else ""
                def_fn = matched.iloc[0]["FULL_NAME"] if not matched.empty else ""

                new_rl = st.selectbox("New Role", ["1 - System Administrator", "2 - Community Member", "3 - Maintenance Officer", "4 - Technician"], index=1)
                new_un = st.text_input("New Username", value=def_un)
                new_fn = st.text_input("New Full Name", value=def_fn)
                new_st = st.selectbox("New Status", ["ACTIVE", "INACTIVE"])

                if st.button("Update User", type="primary"):
                    confirm_popup(
                        f"Are you sure you want to update User #{tuid} ({new_un} / {new_fn})?",
                        "pkg_admin_ops.admin_update_user",
                        [uid, tuid, int(new_rl.split(" - ")[0]), new_un, new_fn, new_st],
                        f"✅ User #{tuid} updated successfully!",
                        get_conn
                    )

            elif op == "Delete User":
                duid = st.number_input("User ID to Delete", min_value=1, value=30)
                if st.button("Delete User", type="primary"):
                    confirm_popup(
                        f"Are you sure you want to permanently DELETE User #{duid} and all linked records?",
                        "pkg_admin_ops.admin_delete_user",
                        [uid, duid],
                        f"✅ User #{duid} deleted and logged!",
                        get_conn
                    )
        with c2:
            st.dataframe(df_users, use_container_width=True, hide_index=True)

    with tf:
        c1, c2 = st.columns([1.1, 1.4])
        with c1:
            fop = st.selectbox("Facility Action", ["Create Facility", "Update Full Facility Info", "Delete Facility"])
            if fop == "Create Facility":
                fc = st.text_input("WPdx Code", value="WPDX-RW-NEW01")
                ft = st.number_input("Type ID (1-4)", min_value=1, max_value=4, value=1)
                fl = st.number_input("Location ID (1-4)", min_value=1, max_value=4, value=1)
                fp = st.number_input("Population Served", min_value=0, value=500, step=50)
                if st.button("Create Facility", type="primary"):
                    try:
                        conn = get_conn()
                        cur = conn.cursor()
                        cur.callproc("pkg_admin_ops.admin_create_facility", [uid, fc, ft, fl, fp])
                        conn.close()
                        st.success(f"✅ Facility {fc} created!")
                        st.rerun()
                    except oracledb.DatabaseError as e:
                        st.error(e.args[0].message.splitlines()[0])

            elif fop == "Update Full Facility Info":
                ufid = st.number_input("Facility ID to Update", min_value=1, value=1)
                uf_code = st.text_input("New WPdx Code", value="WPDX-RW-001")
                uf_type = st.number_input("New Type ID (1-4)", min_value=1, max_value=4, value=1)
                uf_loc  = st.number_input("New Location ID (1-4)", min_value=1, max_value=4, value=1)
                uf_st   = st.selectbox("New Status", ["FUNCTIONAL", "PARTIAL", "NON_FUNCTIONAL"])
                uf_pp   = st.number_input("New Population Served", min_value=0, value=3500, step=100)

                if st.button("Update Facility", type="primary"):
                    confirm_popup(
                        f"Are you sure you want to update Facility #{ufid} ({uf_code})?",
                        "pkg_admin_ops.admin_update_facility",
                        [uid, ufid, uf_code, uf_type, uf_loc, uf_st, uf_pp],
                        f"✅ Facility #{ufid} updated successfully!",
                        get_conn
                    )

            elif fop == "Delete Facility":
                dfid = st.number_input("Facility ID to Delete", min_value=1, value=2759)
                if st.button("Delete Facility", type="primary"):
                    confirm_popup(
                        f"Are you sure you want to permanently DELETE Facility #{dfid}?",
                        "pkg_admin_ops.admin_delete_facility",
                        [uid, dfid],
                        f"✅ Facility #{dfid} deleted and logged!",
                        get_conn
                    )
        with c2:
            conn = get_conn()
            dff = pd.read_sql("SELECT facility_id, wpdx_code, type_id, location_id, status, population_served FROM water_facilities ORDER BY facility_id DESC FETCH FIRST 10 ROWS ONLY", conn)
            conn.close()
            st.dataframe(dff, use_container_width=True, hide_index=True)

    with tr:
        st.markdown("**All Submitted Fault Reports & Current Status (`FAULT_REPORTS`)**")
        conn = get_conn()
        df_rep = pd.read_sql("""
            SELECT r.report_id, u.username AS reported_by, w.wpdx_code, l.district,
                   ft.fault_name, r.severity, r.priority_score, r.status, r.reported_at
            FROM fault_reports r
            JOIN app_users u ON r.reported_by = u.user_id
            JOIN water_facilities w ON r.facility_id = w.facility_id
            JOIN locations l ON w.location_id = l.location_id
            JOIN fault_types ft ON r.fault_type_id = ft.fault_type_id
            ORDER BY r.report_id DESC
        """, conn)
        conn.close()
        st.dataframe(df_rep, use_container_width=True, hide_index=True)

    with ta:
        conn = get_conn()
        dfa = pd.read_sql("SELECT changed_at, changed_by, action, table_name, record_id, new_value FROM audit_log ORDER BY audit_id DESC FETCH FIRST 12 ROWS ONLY", conn)
        conn.close()
        st.dataframe(dfa, use_container_width=True, hide_index=True)
