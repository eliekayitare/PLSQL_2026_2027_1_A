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
            st.session_state["toast_msg"] = success_text
            st.rerun()
        except oracledb.DatabaseError as e:
            st.error(e.args[0].message)
    if c_no.button("❌ Cancel", use_container_width=True):
        st.rerun()


def show_officer_view(get_conn, user_row):
    uid = int(user_row["USER_ID"])
    st.subheader(f"🛠️ Maintenance Officer Desk — {user_row['FULL_NAME']}")
    st.info("📌 **Strict Workflow Rule:** You can only dispatch a Technician to reports whose status is **`CONFIRMED`** by a Technician.")

    c1, c2 = st.columns([1, 1.4])
    with c1:
        rid = st.number_input("Confirmed Fault Report ID", min_value=1, value=1)
        tid = st.number_input("Technician ID (e.g., 42 = Jean)", min_value=1, value=42)
        if st.button("Approve & Assign Technician", type="primary"):
            try:
                conn = get_conn()
                cur = conn.cursor()
                cur.callproc("pkg_water_ops.assign_technician", [uid, rid, tid])
                conn.close()
                st.session_state["toast_msg"] = f"Technician #{tid} assigned to Confirmed Report #{rid}!"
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
                f"Report #{prid} priority updated to {pscore}!",
                get_conn
            )
    with c2:
        conn = get_conn()
        df = pd.read_sql("SELECT report_id, facility_id, severity, priority_score, status, description FROM fault_reports ORDER BY CASE WHEN status='CONFIRMED' THEN 1 ELSE 2 END, priority_score DESC FETCH FIRST 10 ROWS ONLY", conn)
        conn.close()
        st.dataframe(df, use_container_width=True, hide_index=True)


def show_admin_view(get_conn, user_row, df_users):
    uid = int(user_row["USER_ID"])
    st.subheader("⚙️ System Administrator — Full CRUD & Audit Control")

    conn = get_conn()
    df_types = pd.read_sql("SELECT type_id, type_name FROM facility_types ORDER BY type_id", conn)
    df_locs = pd.read_sql("SELECT location_id, district FROM locations ORDER BY location_id", conn)
    conn.close()

    type_map = {f"{r['TYPE_ID']} - {r['TYPE_NAME']}": int(r['TYPE_ID']) for _, r in df_types.iterrows()}
    loc_map = {f"{r['LOCATION_ID']} - {r['DISTRICT']}": int(r['LOCATION_ID']) for _, r in df_locs.iterrows()}

    tu, tf, tr, ta = st.tabs(["Users Management (Soft-Delete)", "Facilities CRUD", "All System Reports", "System Audit Log"])

    with tu:
        c1, c2 = st.columns([1.1, 1.4])
        with c1:
            op = st.selectbox("User Action", ["Create User", "Update Full User Info", "Deactivate User (Soft Delete)"])
            if op == "Create User":
                rl = st.selectbox("Role", ["1 - System Administrator", "2 - Community Member", "3 - Maintenance Officer", "4 - Technician"])
                un = st.text_input("Username")
                fn = st.text_input("Full Name")
                pw = st.text_input("Initial Password", type="password", value="Water@2026")
                if st.button("Create User", type="primary"):
                    try:
                        conn = get_conn()
                        cur = conn.cursor()
                        cur.callproc("pkg_admin_ops.admin_create_user", [uid, int(rl.split(" - ")[0]), un, fn, pw])
                        conn.close()
                        st.session_state["toast_msg"] = f"User '{un}' created with SHA-256 password!"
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
                        f"User #{tuid} updated successfully!",
                        get_conn
                    )

            elif op == "Deactivate User (Soft Delete)":
                st.caption("Sets status to INACTIVE instead of deleting rows, preserving all fault reports and audit history.")
                duid = st.number_input("User ID to Deactivate", min_value=1, value=48)
                if st.button("Deactivate User", type="primary"):
                    confirm_popup(
                        f"Are you sure you want to set User #{duid} to INACTIVE (preserving their historical reports)?",
                        "pkg_admin_ops.admin_deactivate_user",
                        [uid, duid],
                        f"User #{duid} set to INACTIVE — historical records preserved!",
                        get_conn
                    )
        with c2:
            st.dataframe(df_users, use_container_width=True, hide_index=True)

    with tf:
        c1, c2 = st.columns([1.1, 1.4])
        with c1:
            fop = st.selectbox("Facility Action", ["Create Facility", "Update Full Facility Info", "Delete Unused Facility"])
            if fop == "Create Facility":
                fc = st.text_input("WPdx Code", value="WPDX-RW-NEW01")
                ft_label = st.selectbox("Facility Type (from FACILITY_TYPES)", list(type_map.keys()))
                fl_label = st.selectbox("Location (from LOCATIONS)", list(loc_map.keys()))
                fp = st.number_input("Population Served", min_value=0, value=500, step=50)
                if st.button("Create Facility", type="primary"):
                    try:
                        conn = get_conn()
                        cur = conn.cursor()
                        cur.callproc("pkg_admin_ops.admin_create_facility", [uid, fc, type_map[ft_label], loc_map[fl_label], fp])
                        conn.close()
                        st.session_state["toast_msg"] = f"Facility '{fc}' created successfully!"
                        st.rerun()
                    except oracledb.DatabaseError as e:
                        st.error(e.args[0].message.splitlines()[0])

            elif fop == "Update Full Facility Info":
                ufid = st.number_input("Facility ID to Update", min_value=1, value=1)
                uf_code = st.text_input("New WPdx Code", value="WPDX-RW-001")
                uf_t_lbl = st.selectbox("New Facility Type", list(type_map.keys()))
                uf_l_lbl = st.selectbox("New Location", list(loc_map.keys()))
                uf_st = st.selectbox("New Status", ["FUNCTIONAL", "PARTIAL", "NON_FUNCTIONAL"])
                uf_pp = st.number_input("New Population Served", min_value=0, value=3500, step=100)

                if st.button("Update Facility", type="primary"):
                    confirm_popup(
                        f"Are you sure you want to update Facility #{ufid} ({uf_code})?",
                        "pkg_admin_ops.admin_update_facility",
                        [uid, ufid, uf_code, type_map[uf_t_lbl], loc_map[uf_l_lbl], uf_st, uf_pp],
                        f"Facility #{ufid} updated successfully!",
                        get_conn
                    )

            elif fop == "Delete Unused Facility":
                dfid = st.number_input("Unused Facility ID to Delete", min_value=1, value=2759)
                if st.button("Delete Facility", type="primary"):
                    confirm_popup(
                        f"Are you sure you want to delete Facility #{dfid}?",
                        "pkg_admin_ops.admin_delete_facility",
                        [uid, dfid],
                        f"Facility #{dfid} deleted!",
                        get_conn
                    )
        with c2:
            conn = get_conn()
            dff = pd.read_sql("SELECT w.facility_id, w.wpdx_code, ft.type_name, l.district, w.status, w.population_served FROM water_facilities w JOIN facility_types ft ON w.type_id = ft.type_id JOIN locations l ON w.location_id = l.location_id ORDER BY w.facility_id DESC FETCH FIRST 10 ROWS ONLY", conn)
            conn.close()
            st.dataframe(dff, use_container_width=True, hide_index=True)

    with tr:
        st.markdown("**All Submitted Fault Reports & Current Status (`FAULT_REPORTS`)**")

        c_del1, c_del2 = st.columns([1, 2.5])

        with c_del1:
            del_rep_id = st.number_input(
                "Report ID to Delete",
                min_value=1,
                value=1
            )

            if st.button("🗑️ Delete Report", type="primary"):
                confirm_popup(
                    f"Are you sure you want to permanently DELETE Fault Report #{del_rep_id}?",
                    "pkg_admin_ops.admin_delete_report",
                    [uid, del_rep_id],
                    f"Fault Report #{del_rep_id} deleted successfully!",
                    get_conn
                )

        with c_del2:
            conn = get_conn()
            df_rep = pd.read_sql(
                """
                SELECT r.report_id,
                       NVL(u.username, 'User #' || r.reported_by) AS reported_by,
                       NVL(w.wpdx_code, 'Facility #' || r.facility_id) AS wpdx_code,
                       NVL(l.district, 'Unknown') AS district,
                       NVL(ft.fault_name, 'Type #' || r.fault_type_id) AS fault_name,
                       r.severity,
                       r.priority_score,
                       r.status,
                       r.reported_at
                FROM fault_reports r
                LEFT JOIN app_users u ON r.reported_by = u.user_id
                LEFT JOIN water_facilities w ON r.facility_id = w.facility_id
                LEFT JOIN locations l ON w.location_id = l.location_id
                LEFT JOIN fault_types ft ON r.fault_type_id = ft.fault_type_id
                ORDER BY r.report_id DESC
                """,
                conn
            )
            conn.close()
            st.dataframe(df_rep, use_container_width=True, hide_index=True)

    with ta:
        st.markdown("Recent Database & User Audit Trail (`AUDIT_LOG`)")

        conn = get_conn()
        dfa = pd.read_sql(
            """
            SELECT audit_id,
                   changed_at,
                   changed_by,
                   action,
                   table_name,
                   record_id,
                   new_value
            FROM audit_log
            ORDER BY audit_id DESC
            FETCH FIRST 15 ROWS ONLY
            """,
            conn
        )
        conn.close()
        st.dataframe(dfa, use_container_width=True, hide_index=True)