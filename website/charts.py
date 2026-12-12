from pathlib import Path
import pandas as pd
import plotly.express as px
import plotly.graph_objects as go
from src.database.oracle import query_view

OUT_DIR = Path(__file__).resolve().parent / "chart_exports"
OUT_DIR.mkdir(exist_ok=True)

CRIMSON_BG = "#1c0508"
CARD_BG = "#2a070c"
PLOT_BG = "#450a0a"
BORDER_COLOR = "#be123c"
TEXT_COLOR = "#fff1f2"
PALETTE = ["#dc143c", "#f43f5e", "#fb7185", "#9f1239", "#fda4af", "#be123c"]


def load_df(view_key: str, limit: int = 100) -> pd.DataFrame:
    _, rows = query_view(view_key, limit=limit)
    df = pd.DataFrame(rows)
    if not df.empty:
        df.columns = [c.lower() for c in df.columns]
    return df


def apply_theme(fig, title: str, height: int = 400):
    fig.update_layout(
        title=dict(text=title, font=dict(size=16, color=TEXT_COLOR)),
        paper_bgcolor=CARD_BG,
        plot_bgcolor=PLOT_BG,
        font=dict(color=TEXT_COLOR, size=12),
        height=height,
        margin=dict(t=50, b=40, l=50, r=25),
    )
    return fig


def fig_to_html_div(fig, include_js: bool) -> str:
    return fig.to_html(
        full_html=False,
        include_plotlyjs="cdn" if include_js else False,
        config={"responsive": True, "displayModeBar": False},
    )


def main():
    q1 = load_df("q1", limit=100)
    q6 = load_df("q6", limit=100)

    conf_col = next((c for c in ["total_confirmed_cases", "confirmed_cases"] if c in q1.columns), None)
    susp_col = next((c for c in ["total_suspected_cases", "suspected_cases"] if c in q1.columns), None)

    chart_divs = []

    # 1. Provincial Confirmed Cases Donut Chart
    if not q1.empty and conf_col and "province_name" in q1.columns:
        prov = q1.groupby("province_name", as_index=False)[conf_col].sum()
        fig_donut = px.pie(
            prov,
            names="province_name",
            values=conf_col,
            hole=0.55,
            color_discrete_sequence=PALETTE,
        )
        apply_theme(fig_donut, "Confirmed Cases by Province (V_Q1)", height=390)
        chart_divs.append(fig_to_html_div(fig_donut, include_js=True))

    # 2. Top Districts Horizontal Bar Chart
    if not q1.empty and conf_col and "district_name" in q1.columns:
        top_d = q1.sort_values(conf_col, ascending=True).tail(10)
        fig_bar = px.bar(
            top_d,
            x=conf_col,
            y="district_name",
            orientation="h",
            color_discrete_sequence=["#dc143c"],
        )
        apply_theme(fig_bar, "Top 10 Districts by Confirmed Cases (V_Q1)", height=390)
        chart_divs.append(fig_to_html_div(fig_bar, include_js=False))

    # 3. Suspected vs Confirmed Grouped Bar Chart
    if not q1.empty and conf_col and "district_name" in q1.columns:
        top_cmp = q1.sort_values(conf_col, ascending=False).head(8)
        y_cols = [c for c in [susp_col, conf_col] if c]
        fig_grp = px.bar(
            top_cmp,
            x="district_name",
            y=y_cols,
            barmode="group",
            color_discrete_sequence=["#fb7185", "#dc143c"],
        )
        apply_theme(fig_grp, "Suspected vs. Confirmed Cases (V_Q1)", height=390)
        chart_divs.append(fig_to_html_div(fig_grp, include_js=False))

    # 4. 4-Week Forecast Trend Chart (V_Q6)
    if not q6.empty and "district_name" in q6.columns:
        num_cols = [c for c in q6.select_dtypes(include="number").columns if "id" not in c][:2]
        if num_cols:
            fig_line = go.Figure()
            colors = ["#dc143c", "#fb7185"]
            for i, col in enumerate(num_cols):
                fig_line.add_trace(
                    go.Scatter(
                        x=q6["district_name"].head(12),
                        y=q6[col].head(12),
                        mode="lines+markers",
                        name=col,
                        line=dict(color=colors[i % len(colors)], width=3),
                    )
                )
            apply_theme(fig_line, "4-Week Forecast Comparison (V_Q6)", height=390)
            chart_divs.append(fig_to_html_div(fig_line, include_js=False))

    cards_html = "\n".join(
        f'<div class="chart-card">{div}</div>' for div in chart_divs
    )

    combined_html = f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Health Pulse Rwanda — Combined Crimson Charts</title>
  <style>
    * {{ box-sizing: border-box; }}
    body {{
      margin: 0;
      padding: 20px;
      background-color: {CRIMSON_BG};
      color: {TEXT_COLOR};
      font-family: Segoe UI, Arial, sans-serif;
    }}
    .header {{
      margin-bottom: 18px;
      padding: 14px 18px;
      border-radius: 10px;
      background-color: {CARD_BG};
      border: 1px solid {BORDER_COLOR};
    }}
    .header h1 {{
      margin: 0 0 4px 0;
      font-size: 22px;
      color: #ffffff;
    }}
    .header p {{
      margin: 0;
      font-size: 13px;
      color: #fecdd3;
    }}
    .grid {{
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      gap: 16px;
    }}
    .chart-card {{
      background-color: {CARD_BG};
      border: 1px solid {BORDER_COLOR};
      border-radius: 10px;
      padding: 8px;
      overflow: hidden;
    }}
    @media (max-width: 960px) {{
      .grid {{ grid-template-columns: 1fr; }}
    }}
  </style>
</head>
<body>
  <div class="header">
    <h1>Health Pulse Rwanda — All Analytics Charts (Single Page View)</h1>
    <p>Read-only Oracle schema FIACRE (V_Q1–V_Q6) • Crimson Executive Theme</p>
  </div>
  <div class="grid">
    {cards_html}
  </div>
</body>
</html>
"""

    combined_path = OUT_DIR / "all_charts_one_page.html"
    combined_path.write_text(combined_html, encoding="utf-8")
    print("Saved combined single-page HTML:", combined_path)


if __name__ == "__main__":
    main()