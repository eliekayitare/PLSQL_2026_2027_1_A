import pandas as pd
import plotly.express as px
import plotly.graph_objects as go
import streamlit as st
from src.database.oracle import VIEW_MAP, query_view

st.set_page_config(page_title="Health Pulse AI Dashboard", layout="wide")

CRIMSON_PRIMARY = "#dc143c"
CRIMSON_DARK = "#7f1d1d"
CRIMSON_DEEP = "#450a0a"
CRIMSON_SOFT = "#ffe4e6"
CRIMSON_CARD_BG = "#2a070c"
CRIMSON_ACCENT_LINE = "#fb7185"

st.markdown(
    f"""
    <style>
        .stApp {{
            background-color: #1c0508;
            color: #fff1f2;
        }}
        [data-testid="stSidebar"] {{
            background-color: #2a070c;
        }}
        [data-testid="stHeader"] {{
            background-color: rgba(28, 5, 8, 0.85);
        }}
        .kpi-card {{
            border-radius: 8px;
            overflow: hidden;
            border: 1px solid #be123c;
            background-color: {CRIMSON_CARD_BG};
        }}
        .kpi-header {{
            background-color: {CRIMSON_PRIMARY};
            color: #ffffff;
            padding: 8px 12px;
            font-weight: 700;
            text-align: center;
        }}
        .kpi-value {{
            background-color: {CRIMSON_DEEP};
            color: {CRIMSON_SOFT};
            padding: 14px;
            font-size: 24px;
            font-weight: 800;
            text-align: center;
        }}
    </style>
    """,
    unsafe_allow_html=True,
)

st.title("Health Pulse Rwanda — AI Executive Dashboard")
st.caption("Read-only live analytics powered by Oracle schema FIACRE (V_Q1–V_Q6)")


def load_view_df(key: str, limit: int = 100) -> pd.DataFrame:
    _, rows = query_view(key, limit=limit)
    df = pd.DataFrame(rows)
    if not df.empty:
        df.columns = [c.lower() for c in df.columns]
    return df


def style_crimson_fig(fig, height: int = 270, margin: dict | None = None):
    fig.update_layout(
        paper_bgcolor=CRIMSON_CARD_BG,
        plot_bgcolor=CRIMSON_DEEP,
        font=dict(color="#fff1f2"),
        height=height,
        margin=margin or dict(t=15, b=15, l=15, r=15),
    )
    return fig


def build_ai_brief(q1_df: pd.DataFrame, q6_df: pd.DataFrame) -> list[str]:
    notes = []
    if not q1_df.empty:
        confirmed_col = next((c for c in ["total_confirmed_cases", "confirmed_cases"] if c in q1_df.columns), None)
        suspected_col = next((c for c in ["total_suspected_cases", "suspected_cases"] if c in q1_df.columns), None)
        dist_col = "district_name" if "district_name" in q1_df.columns else None

        if confirmed_col and dist_col:
            top_row = q1_df.sort_values(confirmed_col, ascending=False).iloc[0]
            notes.append(
                f"Highest confirmed burden in current Q1 view: **{top_row[dist_col]}** "
                f"with **{int(top_row[confirmed_col]):,}** confirmed cases."
            )
        if confirmed_col and suspected_col:
            tot_c = q1_df[confirmed_col].sum()
            tot_s = q1_df[suspected_col].sum()
            tpr = (tot_c / tot_s * 100) if tot_s > 0 else 0.0
            notes.append(
                f"Aggregate view totals: **{int(tot_s):,}** suspected and **{int(tot_c):,}** confirmed "
                f"(implied confirmation ratio: **{tpr:.1f}%**)."
            )

    if not q6_df.empty:
        status_col = next((c for c in q6_df.columns if "stock_status" in c), None)
        if status_col:
            risk_count = int((q6_df[status_col].astype(str).str.contains("RISK|LOW", case=False, na=False)).sum())
            notes.append(
                f"4-week forecast scan (V_Q6): **{risk_count}** district(s) flagged for stock/supply watch."
            )

    if not notes:
        notes.append("Connects read-only to Oracle views V_Q1–V_Q6; populate surveillance rows to expand AI highlights.")
    return notes


try:
    q1_df = load_view_df("q1", limit=100)
    q6_df = load_view_df("q6", limit=100)
except Exception as exc:
    st.error(f"Failed to query Oracle FIACRE views: {exc}")
    st.stop()

suspected_col = next((c for c in ["total_suspected_cases", "suspected_cases"] if not q1_df.empty and c in q1_df.columns), None)
confirmed_col = next((c for c in ["total_confirmed_cases", "confirmed_cases"] if not q1_df.empty and c in q1_df.columns), None)
inc_col = next((c for c in ["incidence_per_1000", "incidence_rate"] if not q1_df.empty and c in q1_df.columns), None)

total_suspected = int(q1_df[suspected_col].sum()) if suspected_col else 0
total_confirmed = int(q1_df[confirmed_col].sum()) if confirmed_col else 0
max_incidence = float(q1_df[inc_col].max()) if inc_col else 0.0

k1, k2, k3 = st.columns(3)
k1.markdown(
    f'<div class="kpi-card"><div class="kpi-header">Total Suspected Cases</div><div class="kpi-value">{total_suspected:,}</div></div>',
    unsafe_allow_html=True,
)
k2.markdown(
    f'<div class="kpi-card"><div class="kpi-header" style="background:#be123c;">Total Confirmed Cases</div><div class="kpi-value">{total_confirmed:,}</div></div>',
    unsafe_allow_html=True,
)
k3.markdown(
    f'<div class="kpi-card"><div class="kpi-header" style="background:{CRIMSON_DARK};">Peak Incidence (/1,000)</div><div class="kpi-value">{max_incidence:,.2f}</div></div>',
    unsafe_allow_html=True,
)

st.markdown("")

with st.container(border=True):
    st.subheader("AI Surveillance Briefing")
    for bullet in build_ai_brief(q1_df, q6_df):
        st.markdown(f"- {bullet}")

crimson_palette = ["#dc143c", "#f43f5e", "#fb7185", "#9f1239", "#fda4af", "#881337"]

r1_c1, r1_c2, r1_c3, r1_c4 = st.columns([1.15, 1.15, 1.25, 1.25])

with r1_c1:
    st.markdown("**Case & Provincial Mix**")
    if not q1_df.empty and confirmed_col and "province_name" in q1_df.columns:
        prov_df = q1_df.groupby("province_name", as_index=False)[confirmed_col].sum()
        fig_donut = px.pie(
            prov_df,
            names="province_name",
            values=confirmed_col,
            hole=0.58,
            color_discrete_sequence=crimson_palette,
        )
        style_crimson_fig(fig_donut, height=270, margin=dict(t=10, b=10, l=10, r=10))
        st.plotly_chart(fig_donut, use_container_width=True)
    else:
        st.info("Confirmed cases by province unavailable.")

with r1_c2:
    st.markdown("**Confirmed Cases by District**")
    if not q1_df.empty and confirmed_col and "district_name" in q1_df.columns:
        top_h = q1_df.sort_values(confirmed_col, ascending=True).tail(10)
        fig_hbar = px.bar(
            top_h,
            x=confirmed_col,
            y="district_name",
            orientation="h",
            color_discrete_sequence=[CRIMSON_PRIMARY],
        )
        style_crimson_fig(fig_hbar, height=270, margin=dict(t=10, b=10, l=10, r=10))
        st.plotly_chart(fig_hbar, use_container_width=True)
    else:
        st.info("District confirmed case bars unavailable.")

with r1_c3:
    st.markdown("**Top Districts Comparison**")
    if not q1_df.empty and confirmed_col and "district_name" in q1_df.columns:
        top_v = q1_df.sort_values(confirmed_col, ascending=False).head(8)
        y_cols = [c for c in [suspected_col, confirmed_col] if c]
        fig_vbar = px.bar(
            top_v,
            x="district_name",
            y=y_cols,
            barmode="group",
            color_discrete_sequence=[CRIMSON_ACCENT_LINE, CRIMSON_PRIMARY],
        )
        style_crimson_fig(fig_vbar, height=270, margin=dict(t=10, b=10, l=10, r=10))
        st.plotly_chart(fig_vbar, use_container_width=True)
    else:
        st.info("District comparison chart unavailable.")

with r1_c4:
    st.markdown("**District Hotspots Map**")
    if not q1_df.empty and {"latitude", "longitude"}.issubset(q1_df.columns) and confirmed_col:
        map_df = q1_df.dropna(subset=["latitude", "longitude"])
        fig_map = px.scatter_geo(
            map_df,
            lat="latitude",
            lon="longitude",
            size=confirmed_col,
            color="province_name" if "province_name" in map_df.columns else None,
            hover_name="district_name" if "district_name" in map_df.columns else None,
            scope="africa",
            color_discrete_sequence=crimson_palette,
        )
        fig_map.update_geos(
            center={"lat": -1.94, "lon": 29.87},
            projection_scale=18,
            bgcolor=CRIMSON_DEEP,
            landcolor="#3b0a12",
        )
        style_crimson_fig(fig_map, height=270, margin=dict(t=10, b=10, l=10, r=10))
        st.plotly_chart(fig_map, use_container_width=True)
    else:
        st.info("Add `latitude` & `longitude` to `V_Q1` for map pins—showing district table below.")
        if not q1_df.empty:
            cols_show = [c for c in ["district_name", "province_name", confirmed_col] if c]
            st.dataframe(q1_df[cols_show].head(6), use_container_width=True, hide_index=True)

st.divider()
pick_view = st.selectbox(
    "Explore Underlying View for Trend & Table",
    options=list(VIEW_MAP.keys()),
    index=0,
    format_func=lambda k: f"{k.upper()} — {VIEW_MAP[k][1]}",
)
exp_df = load_view_df(pick_view, limit=50)
num_cols = exp_df.select_dtypes(include="number").columns.tolist()
lbl_cols = [c for c in exp_df.columns if c not in num_cols]

b1, b2 = st.columns([1.3, 1])
with b1:
    if not exp_df.empty and num_cols:
        x_axis = lbl_cols[0] if lbl_cols else exp_df.index
        y_axis = num_cols[:2]
        fig_line = go.Figure()
        line_colors = [CRIMSON_PRIMARY, CRIMSON_ACCENT_LINE]
        for idx, col_name in enumerate(y_axis):
            fig_line.add_trace(
                go.Scatter(
                    x=exp_df[x_axis] if lbl_cols else exp_df.index,
                    y=exp_df[col_name],
                    mode="lines+markers",
                    name=col_name,
                    line=dict(color=line_colors[idx % len(line_colors)], width=2.5),
                )
            )
        fig_line.update_layout(title=f"Trend ({pick_view.upper()})")
        style_crimson_fig(fig_line, height=280, margin=dict(t=35, b=20, l=10, r=10))
        st.plotly_chart(fig_line, use_container_width=True)
    else:
        st.info("No numeric trend columns available for this view.")

with b2:
    st.markdown(f"**Live Rows ({pick_view.upper()})**")
    st.dataframe(exp_df, use_container_width=True, height=280)