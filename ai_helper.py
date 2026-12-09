import streamlit as st
import pandas as pd
import oracledb

def show_ai_assistant():
    st.divider()
    st.subheader("🤖 Ask the Water System AI (Read-Only: c##ai_reader)")
    q_raw = st.text_input(
        "Ask about faults, risk predictions, or deleted / updated / recorded data:",
        placeholder="e.g., tell me risk predictions | which data are deleted | which data are updated | which data are recorded"
    )

    if st.button("Ask AI", type="primary"):
        if not q_raw.strip():
            st.warning("Please type a question first.")
            return

        q = q_raw.lower()
        conn = oracledb.connect(user="c##ai_reader", password="AiReadOnly2026", dsn="localhost:1521/xe")
        df_faults = pd.read_sql("SELECT * FROM system.v_ai_fault_summary ORDER BY total_faults DESC", conn)

        matched_district = next((d for d in df_faults["DISTRICT"].dropna().unique() if d.lower() in q), None)

        if any(w in q for w in ["predict", "prediction", "predictions", "risk", "maintenance", "soon", "urgent"]):
            df_p = pd.read_sql("SELECT * FROM system.v_ai_predictions ORDER BY risk_score DESC FETCH FIRST 5 ROWS ONLY", conn)
            top = df_p.iloc[0]
            st.success(f"Highest Risk: Facility {top['WPDX_CODE']} ({top['TYPE_NAME']}) in {top['DISTRICT']} — Score {top['RISK_SCORE']} ({top['PREDICTED_WINDOW']}).")
            st.dataframe(df_p, use_container_width=True, hide_index=True)

        elif any(w in q for w in ["delete", "deleted", "remove", "removed"]):
            df_d = pd.read_sql("SELECT * FROM system.v_ai_audit_summary WHERE action = 'DELETE' FETCH FIRST 8 ROWS ONLY", conn)
            if df_d.empty:
                st.info("No records have been deleted in the system yet.")
            else:
                st.success("Deleted Data:")
                st.dataframe(df_d, use_container_width=True, hide_index=True)

        elif any(w in q for w in ["update", "updated", "modify", "modified", "change", "changed"]):
            df_u = pd.read_sql("SELECT * FROM system.v_ai_audit_summary WHERE action IN ('UPDATE', 'ASSIGN', 'COMPLETE') FETCH FIRST 8 ROWS ONLY", conn)
            if df_u.empty:
                st.info("No records have been updated in the system yet.")
            else:
                st.success("Updated Data:")
                st.dataframe(df_u, use_container_width=True, hide_index=True)

        elif any(w in q for w in ["record", "recorded", "add", "added", "insert", "inserted", "new", "created", "register"]):
            df_a = pd.read_sql("SELECT * FROM system.v_ai_audit_summary WHERE action IN ('INSERT', 'REGISTER') FETCH FIRST 8 ROWS ONLY", conn)
            if df_a.empty:
                st.info("No new records have been added recently.")
            else:
                st.success("Recorded / Added Data:")
                st.dataframe(df_a, use_container_width=True, hide_index=True)

        elif matched_district:
            sub = df_faults[df_faults["DISTRICT"] == matched_district]
            total = int(sub["TOTAL_FAULTS"].sum())
            details = ", ".join([f"{int(r['TOTAL_FAULTS'])} on {r['FACILITY_TYPE']} (avg priority {r['AVG_PRIORITY']})" for _, r in sub.iterrows()])
            st.success(f"{matched_district} has {total} reported fault(s) — {details}.")

        elif any(w in q for w in ["which", "most", "highest", "top", "worst", "many", "more", "than", "one"]):
            top = df_faults.iloc[0]
            st.success(f"{top['DISTRICT']} has the most faults ({int(top['TOTAL_FAULTS'])} faults on {top['FACILITY_TYPE']}, avg priority {top['AVG_PRIORITY']}).")
        elif any(w in q for w in ["few", "fewest", "least", "lowest", "minimum", "min", "smallest", "less"]):
            low = df_faults.iloc[-1]
            st.success(f"{low['DISTRICT']} has the fewest faults ({int(low['TOTAL_FAULTS'])} fault(s) on {low['FACILITY_TYPE']}, avg priority {low['AVG_PRIORITY']}).")

        elif any(w in q for w in ["which", "most", "highest", "top", "worst", "many", "more", "than", "one"]):
            top = df_faults.iloc[0]
            st.success(f"{top['DISTRICT']} has the most faults ({int(top['TOTAL_FAULTS'])} faults on {top['FACILITY_TYPE']}, avg priority {top['AVG_PRIORITY']}).")

        elif any(w in q for w in ["fault", "faults", "foult", "foults", "district", "districts", "priority", "tapstand", "borehole"]):
            st.info("Districts with reported faults:")
            st.dataframe(df_faults, use_container_width=True, hide_index=True)

        else:
            st.error("Data not found. That information is not in our water infrastructure system.")

        conn.close()
