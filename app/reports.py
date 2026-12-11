"""Report pages of the app: the prediction, the trend explorer and the three findings, each chart read from an Oracle view and labelled with its source."""

import altair as alt
import pandas as pd
import streamlit as st

from db import read
from ui import FAOSTAT, FORECAST, header, source

BLUE, ORANGE, AQUA, YELLOW, MAGENTA = '#257de0', '#f47230', '#00b894', '#f2a600', '#ee7fac'
SERIES = [BLUE, ORANGE, AQUA, YELLOW, MAGENTA]
TEXT, TEXT_2, GRID = '#191919', '#666666', '#ececec'


def styled(chart, height=320):
    return (chart.properties(height=height)
            .configure_axis(gridColor=GRID, domainColor='#c9c9c9', labelColor=TEXT_2, titleColor=TEXT_2,
                            tickColor='#c9c9c9')
            .configure_legend(labelColor=TEXT_2, titleColor=TEXT_2, orient='top')
            .configure_view(strokeWidth=0))


def short(name):
    return name.split(',')[0].split('(')[0].strip()


MEASURE = {'YIELD': 'Yield', 'PRODUCTION': 'Production', 'STOCKS': 'Number of animals'}
MEASURE_SHORT = {'YIELD': 'yield', 'PRODUCTION': 'production', 'STOCKS': 'animals'}
UNIT = {'t/ha': 't/ha', 't': 'tonnes', 'An': 'head', 'No': 'number'}


METHOD = {'LINEAR_REGRESSION': 'Straight-line trend (linear regression)',
          'RANDOM_FOREST': 'Pattern of recent years (random forest)'}


def measure_label(measure, unit):
    return f'{MEASURE.get(measure, measure.title())} ({UNIT.get(unit, unit)})'


def item_label(name, measure):
    return f'{short(name)} ({MEASURE_SHORT.get(measure, measure.lower())})'


def bars(frame, value, label, color, title, fmt='.1f'):
    frame = frame.assign(label=frame[label])
    chart = alt.Chart(frame).mark_bar(color=color, cornerRadiusEnd=4, height={'band': 0.7}).encode(
        x=alt.X(f'{value}:Q', title=title),
        y=alt.Y('label:N', sort=None, title=None),
        tooltip=[alt.Tooltip('label:N', title='Item'), alt.Tooltip(f'{value}:Q', title=title, format=fmt)])
    text = chart.mark_text(align='left', dx=4, color=TEXT, fontSize=11).encode(
        text=alt.Text(f'{value}:Q', format=fmt))
    if (frame[value] < 0).all():
        text = chart.mark_text(align='right', dx=-4, color=TEXT, fontSize=11).encode(
            text=alt.Text(f'{value}:Q', format=fmt))
    return styled(chart + text, height=28 * len(frame) + 20)


def prediction():
    header('Prediction', 'Next year\'s expected output for each item: yield in tonnes per hectare (t/ha) for crops, '
           'number of animals for livestock, and production in tonnes for animal and processed products. '
           'The forecast follows each item\'s past trend, so it is a guide for planning, not an exact figure.')
    q1 = read("""SELECT item_id, item_name, measure, unit, last_year, last_value, forecast_year,
                        predicted_value, model_name, expected_change_pct
                 FROM v_q1_next_year ORDER BY item_name""")
    if q1.empty:
        st.info('No forecast is available yet. Please ask an analyst to run the forecast.')
        return

    names = q1.item_name.tolist()
    name = st.selectbox('Item', names, index=names.index('Maize (corn)') if 'Maize (corn)' in names else 0)
    f = q1[q1.item_name == name].iloc[0]
    unit = measure_label(f.measure, f.unit)

    c1, c2, c3 = st.columns(3)
    c1.metric(f'{int(f.last_year)} (actual)', f'{f.last_value:,.2f}')
    c2.metric(f'{int(f.forecast_year)} (expected)', f'{f.predicted_value:,.2f}',
              f'{f.expected_change_pct:+.1f}%' if pd.notna(f.expected_change_pct) else None)
    c3.metric('Measured as', unit)

    history = read("""SELECT year, value FROM v_item_performance
                      WHERE item_id = :i AND value IS NOT NULL ORDER BY year""", i=int(f.item_id))
    forecast = pd.DataFrame({'year': [f.last_year, f.forecast_year], 'value': [f.last_value, f.predicted_value]})
    x = alt.X('year:Q', title=None, axis=alt.Axis(format='d'))
    y = alt.Y('value:Q', title=unit)
    tip = [alt.Tooltip('year:Q', format='d'), alt.Tooltip('value:Q', format=',.2f', title=unit)]
    actual = alt.Chart(history).mark_line(color=BLUE, strokeWidth=2).encode(x=x, y=y, tooltip=tip)
    points = alt.Chart(history).mark_point(color=BLUE, size=50, opacity=0).encode(x=x, y=y, tooltip=tip)
    ahead = alt.Chart(forecast).mark_line(color=BLUE, strokeWidth=2, strokeDash=[6, 4]).encode(x=x, y=y)
    dot = alt.Chart(forecast.tail(1)).mark_point(color=BLUE, filled=True, size=80, stroke='white',
                                                 strokeWidth=2).encode(x=x, y=y, tooltip=tip)
    st.markdown(f'**What is the expected {MEASURE_SHORT.get(f.measure, "output")} of {short(name)} next year?**')
    st.altair_chart(styled(actual + points + ahead + dot), width='stretch')
    source(f'{FAOSTAT} (solid line) and {FORECAST} (dashed line)', 'v_item_performance and v_q1_next_year')

    evaluation = read("""SELECT method, test_start_year || ' to ' || test_end_year AS test_years,
                                ROUND(mae, 4) AS mae, is_chosen
                         FROM prediction_eval WHERE item_id = :i AND measure = :m ORDER BY mae""",
                      i=int(f.item_id), m=f.measure)
    if not evaluation.empty:
        st.markdown('**How was this forecast checked?**')
        st.write(f'Two methods were tested on years we already know ({evaluation.test_years.iloc[0]}). '
                 'The one whose guesses came closest to the real figures is the one used for next year.')
        table = pd.DataFrame({
            'Method': [METHOD.get(m, m.replace('_', ' ').title()) for m in evaluation.method],
            'Average error': evaluation.mae,
            'Used for the forecast': ['✓ Yes' if c == 'Y' else '' for c in evaluation.is_chosen]})
        st.dataframe(table, hide_index=True)
        source('Almanac\'s check of the forecast on past years', 'prediction_eval')

    st.subheader(f'Expected change from {int(f.last_year)} to {int(f.forecast_year)}')
    change = q1.dropna(subset=['expected_change_pct']).sort_values('expected_change_pct')
    falls = read('SELECT COUNT(*) AS n FROM v_q3_forecast_falls').n[0]
    st.write(f'{falls} of the {len(change)} items with a forecast are expected to produce less next year.')
    change = change.assign(label=[item_label(n, m) for n, m in zip(change.item_name, change.measure)])
    left, right = st.columns(2)
    with left:
        st.markdown('**Which items are likely to produce less next year?**')
        st.altair_chart(bars(change.head(10), 'expected_change_pct', 'label', ORANGE, 'Expected change (%)'),
                        width='stretch')
        source(FORECAST, 'v_q3_forecast_falls')
    with right:
        st.markdown('**Which items are expected to grow the most?**')
        st.altair_chart(bars(change.tail(10).iloc[::-1], 'expected_change_pct', 'label', BLUE,
                             'Expected change (%)'), width='stretch')
        source(FORECAST, 'v_q1_next_year')


def trends():
    header('Trend explorer', 'See how up to five items have changed over the last 5 years, 10 years or since 1961. '
           'Turn on "Compare on one scale" to compare items of different sizes, such as a crop and a type of livestock.')
    items = read("""SELECT DISTINCT item_name FROM v_item_performance
                    WHERE value IS NOT NULL ORDER BY item_name""").item_name.tolist()
    start_with = [i for i in ['Maize (corn)', 'Beans, dry', 'Cassava, fresh'] if i in items]
    picked = st.multiselect('Items (up to 5)', items, default=start_with, max_selections=5)
    c1, c2 = st.columns([2, 1])
    span = c1.radio('Years', ['5 years', '10 years', 'All years'], index=1, horizontal=True)
    indexed = c2.toggle('Compare on one scale')
    if not picked:
        st.info('Pick at least one item.')
        return

    binds = {f'n{i}': n for i, n in enumerate(picked)}
    data = read(f"""SELECT item_name, measure, unit, year, value FROM v_item_performance
                    WHERE value IS NOT NULL AND item_name IN ({', '.join(':' + k for k in binds)})
                    ORDER BY year""", **binds)
    last = int(data.year.max())
    first = {'5 years': last - 5, '10 years': last - 10}.get(span, int(data.year.min()))
    data = data[data.year >= first].copy()
    color = alt.Color('item_name:N', title=None, scale=alt.Scale(domain=picked, range=SERIES[:len(picked)]))
    x = alt.X('year:Q', title=None, axis=alt.Axis(format='d', tickMinStep=1))

    def line(frame, field, title):
        tip = [alt.Tooltip('item_name:N', title='Item'), alt.Tooltip('year:Q', format='d'),
               alt.Tooltip(f'{field}:Q', format=',.2f', title=title)]
        base = alt.Chart(frame).encode(x=x, y=alt.Y(f'{field}:Q', title=title), color=color, tooltip=tip)
        return styled(base.mark_line(strokeWidth=2) + base.mark_point(size=40, filled=True))

    if indexed:
        start = data.sort_values('year').groupby('item_name').value.transform('first')
        data['index_value'] = data.value / start.where(start > 0) * 100
        st.altair_chart(line(data, 'index_value', f'{first} = 100'), width='stretch')
        st.caption(f'Each item starts at 100 in {first}, so 120 means 20% more than in {first}.')
    else:
        for (measure, unit), group in data.groupby(['measure', 'unit']):
            st.markdown(f'**{measure_label(measure, unit)}**')
            st.altair_chart(line(group, 'value', measure_label(measure, unit)), width='stretch')
        if data.groupby(['measure', 'unit']).ngroups > 1:
            st.caption('Items measured in different units are shown in separate charts. '
                       'Turn on "Compare on one scale" to see them together.')
    source(FAOSTAT, 'v_item_performance')


def findings():
    header('Three findings', 'Three things the data shows that matter for planning, each with the chart behind it.')

    sheep = read("""SELECT start_year, start_value, end_year, end_value, change_pct
                    FROM v_five_year_change WHERE item_name = 'Sheep'""")
    st.subheader('1. Sheep numbers are falling fast')
    if not sheep.empty:
        s = sheep.iloc[0]
        st.write(f'Rwanda had {s.start_value:,.0f} sheep in {int(s.start_year)} and {s.end_value:,.0f} in '
                 f'{int(s.end_year)}, a fall of {abs(s.change_pct):.0f}% in five years. Sheep meat, offal, hides and '
                 'fat fell with them, so livestock cooperatives should look into why flocks are shrinking.')
    q2 = read("""SELECT item_name, measure, change_pct FROM v_q2_five_year_declines
                 WHERE decline_rank <= 10 ORDER BY change_pct""")
    q2['label'] = [item_label(n, m) for n, m in zip(q2.item_name, q2.measure)]
    st.markdown('**Which items fell the most over the last five years?**')
    st.altair_chart(bars(q2, 'change_pct', 'label', ORANGE, 'Change over the last 5 years (%)'),
                    width='stretch')
    source(f'{FAOSTAT}, change from 2019 to 2024', 'v_q2_five_year_declines')

    maize = read("""SELECT start_year, start_value, end_year, end_value, change_pct
                    FROM v_five_year_change WHERE item_name = 'Maize (corn)'""")
    st.subheader('2. Maize yield is growing')
    if not maize.empty:
        m = maize.iloc[0]
        st.write(f'Maize yield rose {m.change_pct:.0f}%, from {m.start_value:.2f} t/ha in {int(m.start_year)} to '
                 f'{m.end_value:.2f} t/ha in {int(m.end_year)}. The main cereal is getting more from each hectare, '
                 'so the practices behind it are worth spreading to other crops.')
    q4 = read("""SELECT item_name, measure, yearly_growth_pct FROM v_q4_fastest_growth
                 WHERE growth_rank <= 10 ORDER BY growth_rank""")
    q4['label'] = [item_label(n, m) for n, m in zip(q4.item_name, q4.measure)]
    st.markdown('**Which items grew the fastest?**')
    st.altair_chart(bars(q4, 'yearly_growth_pct', 'label', BLUE, 'Average growth per year, last 5 years (%)'),
                    width='stretch')
    source(f'{FAOSTAT}, change from 2019 to 2024', 'v_q4_fastest_growth')

    dep = read('SELECT year, top3_share_pct, top5_share_pct, top_item, top_item_share_pct FROM v_q5_dependence ORDER BY year')
    st.subheader('3. Rwanda depends less on a few items')
    if not dep.empty:
        a, b = dep.iloc[0], dep.iloc[-1]
        totals = read("""SELECT year, SUM(production) AS total FROM v_production_share
                         WHERE year IN (:a, :b) GROUP BY year ORDER BY year""", a=int(a.year), b=int(b.year))
        growth = totals.total.iloc[-1] / totals.total.iloc[0]
        st.write(f'The top three items made up {a.top3_share_pct:.1f}% of production in {int(a.year)} and '
                 f'{b.top3_share_pct:.1f}% in {int(b.year)}, while total production grew {growth:.1f} times. '
                 f'{short(b.top_item)} is still the largest item at {b.top_item_share_pct:.1f}%. A poor season for one '
                 'crop now hurts less than it used to.')
        shares = dep.melt('year', ['top3_share_pct', 'top5_share_pct'], var_name='group', value_name='share')
        shares['group'] = shares.group.map({'top3_share_pct': 'Top 3 items', 'top5_share_pct': 'Top 5 items'})
        tip = [alt.Tooltip('group:N', title='Group'), alt.Tooltip('year:Q', format='d'),
               alt.Tooltip('share:Q', format='.1f', title='Share (%)')]
        st.markdown('**Is Rwanda relying more on a few crops or products?**')
        chart = alt.Chart(shares).mark_line(strokeWidth=2).encode(
            x=alt.X('year:Q', title=None, axis=alt.Axis(format='d')),
            y=alt.Y('share:Q', title='Share of total production (%)', scale=alt.Scale(domain=[0, 100])),
            color=alt.Color('group:N', title=None, scale=alt.Scale(range=[BLUE, ORANGE])), tooltip=tip)
        st.altair_chart(styled(chart), width='stretch')
        source(f'{FAOSTAT}, production in tonnes', 'v_q5_dependence')

    with st.expander('Which years had low output across many items?'):
        q6 = read('SELECT year, items_down, items_compared, share_down_pct, low_output_rank FROM v_q6_low_output_years ORDER BY year')
        tip = [alt.Tooltip('year:Q', format='d'), alt.Tooltip('items_down:Q', title='Items down'),
               alt.Tooltip('items_compared:Q', title='Items compared'),
               alt.Tooltip('share_down_pct:Q', title='Share down (%)', format='.1f')]
        chart = alt.Chart(q6).mark_bar(cornerRadiusEnd=4).encode(
            x=alt.X('year:O', title=None, axis=alt.Axis(labelAngle=-90, values=list(range(1965, 2030, 5)))),
            y=alt.Y('share_down_pct:Q', title='Items that fell from the year before (%)'),
            color=alt.condition('datum.low_output_rank <= 3', alt.value(ORANGE), alt.value('#c9c9c9')),
            tooltip=tip)
        st.altair_chart(styled(chart, height=260), width='stretch')
        worst = q6.sort_values('low_output_rank').head(3)
        st.write('Worst years: ' + ', '.join(f'{int(r.year)} ({r.share_down_pct:.1f}% of items fell)'
                                            for r in worst.itertuples()) + '.')
        source(FAOSTAT, 'v_q6_low_output_years')
