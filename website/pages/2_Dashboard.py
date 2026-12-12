import pandas as pd
import streamlit as st
from src.database.oracle import VIEW_MAP, query_view

st.set_page_config(page_title="FIACRE Surveillance Dashboard", layout="wide")
st.title("FIACRE Surveillance Views")
st.caption("Live read-only analytics from Oracle schema FIACRE (localhost/XEPDB1) across V_Q1–V_Q6")

selected_key = st.selectbox(
    "Select View",
    options=list(VIEW_MAP.keys()),
    format_func=lambda k: f"{k.upper()} — {VIEW_MAP[k][1]}",
)

col_a, col_b, col_c = st.columns([1, 1, 2])
with col_a:
    limit = st.slider("Rows to display", min_value=1, max_value=50, value=15)
with col_b:
    chart_type = st.selectbox("Chart type", ["Bar Chart", "Line Chart", "Area Chart"])

try:
    title, rows = query_view(selected_key, limit=limit)
    df = pd.DataFrame(rows)
    st.subheader(title)

    if df.empty:
        st.info("No rows returned from this view for the selected limit.")
    else:
        st.dataframe(df, use_container_width=True)

        numeric_cols = df.select_dtypes(include="number").columns.tolist()
        label_cols = [c for c in df.columns if c not in numeric_cols]

        if numeric_cols:
            st.divider()
            st.markdown("### Visual Breakdown")

            metric_col1, metric_col2 = st.columns(2)
            primary_num = numeric_cols[0]
            metric_col1.metric(f"Total ({primary_num})", f"{df[primary_num].sum():,.2f}")
            metric_col2.metric(f"Average ({primary_num})", f"{df[primary_num].mean():,.2f}")

            chosen_metrics = st.multiselect(
                "Metrics to plot",
                options=numeric_cols,
                default=numeric_cols[:2],
            )

            if chosen_metrics:
                if label_cols:
                    label_col = st.selectbox("Category / X-Axis column", options=label_cols)
                    plot_df = df.set_index(label_col)[chosen_metrics]
                else:
                    plot_df = df[chosen_metrics]

                if chart_type == "Bar Chart":
                    st.bar_chart(plot_df, use_container_width=True)
                elif chart_type == "Line Chart":
                    st.line_chart(plot_df, use_container_width=True)
                else:
                    st.area_chart(plot_df, use_container_width=True)
        else:
            st.info("This view returned text/non-numeric columns only, so no numeric chart was plotted.")
except Exception as exc:
    st.error(f"Could not load `{selected_key.upper()}`: {exc}")