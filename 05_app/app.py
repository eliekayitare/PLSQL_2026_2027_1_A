import json
import os
import pandas as pd
import plotly.express as px
import streamlit as st
import oracledb

st.set_page_config(page_title="StayGuard Cape Town | Municipal STR Intelligence", page_icon="🏛️", layout="wide")

DB_USER = os.getenv("STAYGUARD_DB_USER", "stayguard")
DB_PASS = os.getenv("STAYGUARD_DB_PASS", "StayGuard2026#")
DB_DSN = os.getenv("STAYGUARD_DB_DSN", "localhost:1521/XEPDB1")

def get_conn():
    return oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN)

def query_df(sql: str) -> pd.DataFrame:
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(sql)
            cols = [d[0].lower() for d in cur.description]
            rows = cur.fetchall()
    return pd.DataFrame(rows, columns=cols)

st.sidebar.title("🏛️ StayGuard Governance")
active_user = st.sidebar.selectbox(
    "Active RBAC Session User",
    options=["admin_kelly", "officer_vanwyk", "analyst_kct", "citizen_guest"],
    index=0,
)
role_labels = {
    "admin_kelly": "ADMIN (Full Policy & Enforcement)",
    "officer_vanwyk": "OFFICER (Field Inspection & Resolution)",
    "analyst_kct": "ANALYST (Read-Only BI & AI Analytics)",
    "citizen_guest": "CITIZEN (Public Transparency Read-Only)",
}
st.sidebar.info(f"**Role:** {role_labels[active_user]}")

page = st.sidebar.radio(
    "Navigation",
    [
        "1. Executive Ward Analytics",
        "2. Commercial Operators & Violations",
        "3. AI / NLP Listing Inspector",
        "4. Natural Language Municipal Q&A",
        "5. RBAC Security & Audit Console",
        "6. Risk Forecasting & Early Warnings",
    ],
)

st.title("StayGuard: Municipal Short-Term Rental Compliance & AI Platform")
st.markdown("Connected live to **Oracle Database 21c XE (`XEPDB1`)** — **24,950 listings**, **12,436 hosts**, **141,113 reviews**.")

if page == "1. Executive Ward Analytics":
    kpi_df = query_df("""
        SELECT
            (SELECT COUNT(*) FROM listings) AS total_listings,
            (SELECT COUNT(*) FROM dim_hosts) AS total_hosts,
            (SELECT COUNT(*) FROM compliance_violations WHERE resolved_flag = 'N') AS open_violations,
            (SELECT COUNT(*) FROM etl_rejected_rows) AS quarantined_rows,
            (SELECT ROUND(MEDIAN(base_nightly_price_zar), 2) FROM listings) AS median_zar
        FROM dual
    """)
    c1, c2, c3, c4, c5 = st.columns(5)
    c1.metric("Clean Active Listings", f"{int(kpi_df['total_listings'][0]):,}")
    c2.metric("Verified Hosts", f"{int(kpi_df['total_hosts'][0]):,}")
    c3.metric("Open Violations", f"{int(kpi_df['open_violations'][0]):,}")
    c4.metric("ETL Quarantined Rows", f"{int(kpi_df['quarantined_rows'][0]):,}")
    c5.metric("City Median Rate", f"R {kpi_df['median_zar'][0]:,.2f}")

    wards_df = query_df("""
        SELECT violation_hotspot_rank, ward_name, total_listings, compliant_listings,
               unlicensed_listings, over_cap_listings, commercial_listings,
               compliance_rate_pct, city_supply_share_pct, median_nightly_zar, avg_rating
        FROM vw_ward_compliance_executive
        ORDER BY violation_hotspot_rank
    """)
    col1, col2 = st.columns(2)
    with col1:
        st.plotly_chart(
            px.bar(wards_df.head(15), x="ward_name", y=["unlicensed_listings", "over_cap_listings"],
                   title="Top 15 Violation Hotspot Wards", barmode="stack"),
            use_container_width=True,
        )
    with col2:
        st.plotly_chart(
            px.scatter(wards_df.head(25), x="total_listings", y="median_nightly_zar",
                       size="over_cap_listings", color="compliance_rate_pct", hover_name="ward_name",
                       title="Ward Density vs. Median Nightly Price (ZAR)"),
            use_container_width=True,
        )
    st.dataframe(wards_df, use_container_width=True, hide_index=True)

elif page == "2. Commercial Operators & Violations":
    ops_df = query_df("""
        SELECT operator_rank, host_id, host_name, portfolio_tier, is_superhost,
               cape_town_listings, avg_nightly_zar, est_annual_gross_zar, open_violations
        FROM vw_commercial_operator_leaderboard
        FETCH FIRST 30 ROWS ONLY
    """)
    st.dataframe(ops_df, use_container_width=True, hide_index=True)
    rev_df = query_df("SELECT year_month, total_reviews, risk_flag_reviews, risk_rate_pct FROM vw_review_sentiment_trends ORDER BY year_month")
    st.plotly_chart(px.line(rev_df, x="year_month", y=["total_reviews", "risk_flag_reviews"], title="Monthly Review Volume vs. Risk Flags"), use_container_width=True)

elif page == "3. AI / NLP Listing Inspector":
    sample_df = query_df("""
        SELECT l.listing_id, l.listing_name, n.neighbourhood_name AS ward, h.host_name, h.total_listings_count AS host_units
        FROM listings l JOIN dim_neighbourhoods n ON l.neighbourhood_id = n.neighbourhood_id JOIN dim_hosts h ON l.host_id = h.host_id
        WHERE l.compliance_status IN ('OVER_CAP', 'UNLICENSED')
        ORDER BY h.total_listings_count DESC FETCH FIRST 25 ROWS ONLY
    """)
    selected_id = st.selectbox(
        "Select Listing ID:",
        options=sample_df["listing_id"].tolist(),
        format_func=lambda lid: f"#{lid} — {sample_df.loc[sample_df['listing_id'] == lid, 'listing_name'].values[0][:50]}",
    )
    if st.button("Run Oracle AI/NLP Analysis", type="primary"):
        with get_conn() as conn:
            with conn.cursor() as cur:
                nlp_lob = cur.callfunc("pkg_stayguard_ai.fn_analyze_listing_nlp_json", oracledb.DB_TYPE_CLOB, [int(selected_id)])
                brief_txt = cur.callfunc("pkg_stayguard_ai.fn_generate_enforcement_brief", str, [int(selected_id)])
                nlp_data = json.loads(nlp_lob.read())
        st.success(brief_txt)
        st.json(nlp_data)

elif page == "4. Natural Language Municipal Q&A":
    sql_map = {
        "Which 5 wards have the highest portfolio-cap violations?": "SELECT ward_name, total_listings, over_cap_listings, unlicensed_listings, compliance_rate_pct, median_nightly_zar FROM vw_ward_compliance_executive ORDER BY over_cap_listings DESC FETCH FIRST 5 ROWS ONLY",
        "Who are the top 5 commercial hosts by estimated annual gross ZAR?": "SELECT operator_rank, host_name, cape_town_listings, avg_nightly_zar, est_annual_gross_zar, open_violations FROM vw_commercial_operator_leaderboard ORDER BY est_annual_gross_zar DESC FETCH FIRST 5 ROWS ONLY",
        "How many rows were quarantined during ETL and why?": "SELECT source_table, REGEXP_SUBSTR(reject_reason, '^[^:]+') AS reject_reason, COUNT(*) AS quarantined_rows FROM etl_rejected_rows GROUP BY source_table, REGEXP_SUBSTR(reject_reason, '^[^:]+') ORDER BY quarantined_rows DESC",
        "What is the breakdown of open violations by rule and severity?": "SELECT rule_code, severity, COUNT(*) AS open_violations FROM compliance_violations WHERE resolved_flag = 'N' GROUP BY rule_code, severity ORDER BY open_violations DESC",
    }
    q = st.selectbox("Select Policy Question:", list(sql_map.keys()))
    st.code(sql_map[q], language="sql")
    st.dataframe(query_df(sql_map[q]), use_container_width=True, hide_index=True)

elif page == "5. RBAC Security & Audit Console":
    col1, col2 = st.columns(2)
    with col1:
        new_cap = st.number_input("New Max Host Listings Cap (ADMIN Only)", min_value=1, max_value=25, value=5)
        if st.button("Execute pr_update_rule_cap"):
            try:
                with get_conn() as conn:
                    with conn.cursor() as cur:
                        cur.callproc("pkg_stayguard_core.set_active_user", [active_user])
                        cur.callproc("pkg_stayguard_core.pr_update_rule_cap", ["R02_PORTFOLIO_CAP", int(new_cap)])
                st.success(f"ALLOWED: {active_user} updated R02_PORTFOLIO_CAP to {new_cap}.")
            except oracledb.Error as exc:
                st.error(f"BLOCKED BY ORACLE TRIGGER/RBAC: {exc}")
    with col2:
        open_v = query_df("SELECT violation_id FROM compliance_violations WHERE resolved_flag = 'N' FETCH FIRST 10 ROWS ONLY")
        if not open_v.empty:
            vid = st.selectbox("Select Open Violation ID (OFFICER/ADMIN)", open_v["violation_id"].tolist())
            if st.button("Execute pr_resolve_violation"):
                try:
                    with get_conn() as conn:
                        with conn.cursor() as cur:
                            cur.callproc("pkg_stayguard_core.set_active_user", [active_user])
                            cur.callproc("pkg_stayguard_core.pr_resolve_violation", [int(vid), "Verified via StayGuard UI"])
                    st.success(f"ALLOWED: {active_user} resolved violation #{vid}.")
                except oracledb.Error as exc:
                    st.error(f"BLOCKED BY ORACLE TRIGGER/RBAC: {exc}")
    st.dataframe(query_df("SELECT audit_id, table_name, operation_type, record_key, changed_by, status FROM audit_log ORDER BY audit_id DESC FETCH FIRST 25 ROWS ONLY"), use_container_width=True, hide_index=True)


# --- PREDICTIVE ANALYTICS & EARLY WARNINGS ---
elif page == "6. Risk Forecasting & Early Warnings":
    st.markdown("---")
    st.subheader("6. Two-Method Risk Forecasting & Municipal Early-Warning System")
    st.caption("Compares 3-Month Simple Moving Average (SMA-3) vs. OLS Linear Trend Regression on monthly guest risk flags and issues ward inspection warnings.")

    try:
        df_pred = query_df("""
            SELECT year_month, total_reviews, risk_flag_reviews, risk_rate_pct
            FROM vw_review_sentiment_trends
            WHERE year_month >= '2023-01'
            ORDER BY year_month
        """)
        if not df_pred.empty and len(df_pred) >= 4:
            import numpy as np
            df_pred.columns = [c.upper() for c in df_pred.columns]
            y_vals = df_pred["RISK_FLAG_REVIEWS"].astype(float).values
            t_vals = np.arange(len(y_vals))
            sma_preds = [np.nan]*3 + [float(np.mean(y_vals[i-3:i])) for i in range(3, len(y_vals))]
            slope, intercept = np.polyfit(t_vals, y_vals, 1)
            ols_preds = intercept + slope * t_vals

            df_pred["SMA_3_FORECAST"] = sma_preds
            df_pred["OLS_TREND_FORECAST"] = ols_preds
            valid_p = df_pred.dropna(subset=["SMA_3_FORECAST"])

            mae_sma = float(np.mean(np.abs(valid_p["RISK_FLAG_REVIEWS"] - valid_p["SMA_3_FORECAST"])))
            rmse_sma = float(np.sqrt(np.mean((valid_p["RISK_FLAG_REVIEWS"] - valid_p["SMA_3_FORECAST"])**2)))
            mae_ols = float(np.mean(np.abs(valid_p["RISK_FLAG_REVIEWS"] - valid_p["OLS_TREND_FORECAST"])))
            rmse_ols = float(np.sqrt(np.mean((valid_p["RISK_FLAG_REVIEWS"] - valid_p["OLS_TREND_FORECAST"])**2)))

            next_sma = round(float(np.mean(y_vals[-3:])), 1)
            next_ols = round(float(intercept + slope * len(y_vals)), 1)

            c1, c2 = st.columns(2)
            c1.metric("Method A: SMA-3 Next-Month Forecast", f"{next_sma} risk flags", f"MAE: {mae_sma:.2f} | RMSE: {rmse_sma:.2f}")
            c2.metric("Method B: OLS Linear Next-Month Forecast", f"{next_ols} risk flags", f"MAE: {mae_ols:.2f} | RMSE: {rmse_ols:.2f}")

            comp_df = pd.DataFrame({
                "Forecasting Method": ["Method A: 3-Month Simple Moving Average (SMA-3)", "Method B: OLS Linear Trend Regression"],
                "MAE (Flags/Mo)": [round(mae_sma, 2), round(mae_ols, 2)],
                "RMSE (Flags/Mo)": [round(rmse_sma, 2), round(rmse_ols, 2)],
                "Next-Month Projection": [next_sma, next_ols]
            })
            st.dataframe(comp_df, use_container_width=True)

            growth_buf = max(max(next_sma, next_ols) / max(float(y_vals[-1]), 1.0), 1.05)
            df_early = query_df("""
                SELECT ward_name, zoning_tier, total_listings,
                       (unlicensed_listings + over_cap_listings) AS active_violations,
                       compliance_rate_pct
                FROM vw_ward_compliance_executive
                ORDER BY (unlicensed_listings + over_cap_listings) DESC
                FETCH FIRST 8 ROWS ONLY
            """)
            df_early.columns = [c.upper() for c in df_early.columns]
            df_early["PROJECTED_NEXT_MONTH_LOAD"] = (df_early["ACTIVE_VIOLATIONS"] * growth_buf).round(0).astype(int)
            df_early["SYSTEM_WARNING_ALERT"] = np.where(
                (df_early["COMPLIANCE_RATE_PCT"] <= 35.0) | (df_early["PROJECTED_NEXT_MONTH_LOAD"] >= 1000),
                "CRITICAL_INSPECTION_WARNING",
                "ELEVATED_WATCH"
            )
            st.warning("Early-Warning Alert Active: Wards below 35% compliance or above 1,000 projected violations are queued for field audit.")
            st.dataframe(df_early, use_container_width=True)
    except Exception as ex:
        st.info(f"Prediction module notice: {ex}")
