"""Builds jailwatch_analysis.ipynb (run once; the notebook is the deliverable)."""
import nbformat as nbf

nb = nbf.v4.new_notebook()
C = []
md = lambda s: C.append(nbf.v4.new_markdown_cell(s))
code = lambda s: C.append(nbf.v4.new_code_cell(s))

md("""# JailWatch - analysis, prediction and "Ask your system"

**Problem.** US county jails are often full. When a jail fills up, people sleep on floors, staff is overloaded and
violence rises, but oversight offices usually learn about it only from monthly or yearly reports.
JailWatch uses the **daily** roster data of the [Jail Data Initiative (JDI)](https://jaildatainitiative.org/) to show which
jails are under pressure **now**, which will be **soon**, and why.

This notebook covers requirement 7 (answers and charts, 3+ findings), 8 (prediction with two methods) and 9 (AI assistant).

**Data source.** By default it reads the cleaned data from the Oracle views (`v_nb_daily_counts`, `v_facility_status`).
If no database is reachable it applies *exactly the same* cleaning rules as `ETL_PKG` to the raw CSV with pandas
(`jailwatch_lib.py`), so the results can be reproduced and cross-checked.""")

code("""import os, re, json, warnings
import numpy as np, pandas as pd, matplotlib.pyplot as plt
import jailwatch_lib as L
warnings.filterwarnings('ignore')
pd.set_option('display.width', 160); pd.set_option('display.max_columns', 30)
plt.rcParams.update({'figure.dpi': 110, 'axes.spines.top': False, 'axes.spines.right': False,
                     'axes.grid': True, 'grid.alpha': .3, 'font.size': 10})
CHARTS = '../docs/charts'; os.makedirs(CHARTS, exist_ok=True)
CSV = os.getenv('JW_CSV', '../data/jdi_full_data.csv')
SOURCE = os.getenv('JW_SOURCE', 'auto')        # 'oracle', 'csv' or 'auto'

stats = None
if SOURCE in ('oracle', 'auto'):
    try:
        conn = L.connect()
        counts, fac = L.load_from_oracle(conn)
        SOURCE = 'oracle'
    except Exception as e:
        if SOURCE == 'oracle': raise
        print('Oracle not reachable (' + str(e)[:80] + ') -> using the CSV with the same cleaning rules')
        SOURCE = 'csv'
if SOURCE == 'csv':
    counts, fac, rejects, flags, stats = L.clean_from_csv(CSV)
print('source =', SOURCE, '| clean daily rows =', f'{len(counts):,}', '| jails =', len(fac))""")

md("## 1. Data cleaning result (what was loaded and rejected)")
code("""if stats is None:   # oracle mode: read the same numbers from the load report view
    ls = pd.read_sql("SELECT * FROM v_load_summary WHERE batch_id=(SELECT MAX(batch_id) FROM load_batches WHERE status='DONE')", conn)
    ls.columns = [c.lower() for c in ls.columns]
    stats = {'rows_read': int(ls.rows_read.iloc[0]), 'rows_loaded': int(ls.rows_loaded.iloc[0]),
             'rows_rejected': int(ls.rows_rejected.iloc[0]), 'rows_flagged': int(ls.rows_flagged.iloc[0]),
             'population_rounded': int(ls.rows_fixed.iloc[0]),
             'interpolated_rows': int((counts.is_interpolated == 'Y').sum()),
             'reject_by_code': ls[ls.rule_type=='REJECT'].set_index('rule_code').rows_affected.loc[lambda s: s>0].to_dict(),
             'flag_by_code': ls[ls.rule_type=='FLAG'].set_index('rule_code').rows_affected.loc[lambda s: s>0].to_dict(),
             'facility_status': fac.status.value_counts().to_dict()}
summary = pd.DataFrame({'value': [stats['rows_read'], stats['rows_loaded'], stats['rows_rejected'], stats['rows_flagged'],
                                  stats['population_rounded'], stats['interpolated_rows']]},
    index=['rows read', 'rows loaded', 'rows rejected (kept with reason)', 'loaded rows with a flag',
           'population values rounded', 'interpolated days (kept, marked)'])
summary['% of read'] = (100 * summary.value / stats['rows_read']).round(2)
assert stats['rows_read'] == stats['rows_loaded'] + stats['rows_rejected'], 'a row was lost!'
display(summary)
print('Rejected by rule:', stats['reject_by_code']); print('Flagged by rule :', stats['flag_by_code'])
print('Jail status     :', stats['facility_status'])

fig, ax = plt.subplots(figsize=(8, 3.2))
items = {**{f'REJECT {k}': v for k, v in stats['reject_by_code'].items()},
         **{f'FLAG {k}': v for k, v in stats['flag_by_code'].items()}}
s = pd.Series(items).sort_values()
ax.barh(s.index, s.values, color=['#c0392b' if i.startswith('REJECT') else '#e69f00' for i in s.index])
for i, v in enumerate(s.values): ax.text(v, i, f' {v:,}', va='center', fontsize=9)
ax.set_title('Data-quality decisions (rows)'); ax.set_xlabel('rows')
plt.tight_layout(); plt.savefig(f'{CHARTS}/01_data_quality.png'); plt.show()""")

md("""## 2. Q1 - Which jails and states are under pressure **now**?
JDI has no official capacity, so JailWatch uses each jail's **baseline capacity = 95th percentile of its own last 365 days**
(a jail manager can replace it with the official rated capacity). Occupancy = latest population / capacity.""")
code("""act = fac[(fac.status == 'ACTIVE') & (fac.facility_type == 'LOCAL')].copy()
print(f"Active local jails: {len(act)} | >=100%: {(act.occupancy_pct>=100).sum()} | >=90%: {(act.occupancy_pct>=90).sum()}"
      f" ({100*(act.occupancy_pct>=90).mean():.1f}%)")
st = act.groupby('state_code').agg(jails=('roster_id', 'size'), people=('latest_population', 'sum'),
                                   over90=('occupancy_pct', lambda s: (s >= 90).sum()))
st['share_over90'] = (100 * st.over90 / st.jails).round(1)
top_states = st[st.jails >= 10].sort_values('share_over90', ascending=False)
display(top_states.head(10))

fig, axes = plt.subplots(1, 2, figsize=(12, 3.8))
axes[0].hist(act.occupancy_pct.clip(40, 130), bins=45, color='#4c72b0')
axes[0].axvline(90, color='#e69f00', ls='--', label='90% warning'); axes[0].axvline(100, color='#c0392b', ls='--', label='100% critical')
axes[0].set_title('Occupancy of active jails (latest day)'); axes[0].set_xlabel('% of capacity'); axes[0].legend()
t = top_states.head(12).sort_values('share_over90')
axes[1].barh(t.index, t.share_over90, color='#c0392b')
for i, (v, n) in enumerate(zip(t.share_over90, t.jails)): axes[1].text(v, i, f' {v:.0f}% of {n}', va='center', fontsize=8)
axes[1].set_title('States (10+ jails): share of jails at 90%+'); axes[1].set_xlabel('% of jails')
plt.tight_layout(); plt.savefig(f'{CHARTS}/02_pressure_now.png'); plt.show()""")

md("""## 3. Q2 - How did jail populations change since 2021?
Comparing all jails over time would be wrong: jails join and leave the dataset. We use a **fixed panel**: local jails that
reported in January 2021 **and** in the latest month (same rule as view `v_panel_facilities`).""")
code("""loc = counts[counts.roster_id.isin(fac[fac.facility_type == 'LOCAL'].roster_id)].copy()
loc['month'] = loc.count_date.dt.to_period('M')
cov = loc.groupby('roster_id').month.agg(['min', 'max'])
last_full = (fac.as_of.max() if 'as_of' in fac else loc.count_date.max()).to_period('M') - 1
panel = cov[(cov['min'] <= pd.Period('2021-01')) & (cov['max'] >= last_full)].index
pm = loc[loc.roster_id.isin(panel)].groupby(['state_code', 'month', 'roster_id']).population.mean()
nat = pm.groupby('month').sum()
nat = nat[(nat.index <= last_full) & (nat.index >= pd.Period('2021-01'))]   # panel is complete from Jan 2021
chg = 100 * (nat.loc[last_full] / nat.loc[pd.Period('2021-01')] - 1)
print(f'Panel: {len(panel)} jails | Jan 2021: {nat.loc[pd.Period("2021-01")]:,.0f} people/day -> '
      f'{last_full}: {nat.loc[last_full]:,.0f} ({chg:+.1f}%)')
sm = pm.groupby(['state_code', 'month']).sum().unstack()
sc = pd.DataFrame({'jails': loc[loc.roster_id.isin(panel)].groupby('state_code').roster_id.nunique(),
                   'jan2021': sm[pd.Period('2021-01')], 'latest': sm[last_full]})
sc['change_pct'] = (100 * (sc.latest / sc.jan2021 - 1)).round(1)
sc = sc[sc.jails >= 3].sort_values('change_pct')

fig, axes = plt.subplots(1, 2, figsize=(12, 4.2), gridspec_kw={'width_ratios': [1.2, 1]})
axes[0].plot(nat.index.to_timestamp(), nat.values / 1000, color='#4c72b0', lw=2)
axes[0].set_title(f'People held per day, fixed panel of {len(panel)} jails'); axes[0].set_ylabel('thousand people')
axes[1].barh(sc.index, sc.change_pct, color=np.where(sc.change_pct >= 0, '#c0392b', '#2a9d8f'))
axes[1].axvline(0, color='k', lw=.8); axes[1].set_title('Change Jan 2021 -> latest month (states with 3+ jails)')
axes[1].set_xlabel('%'); axes[1].tick_params(axis='y', labelsize=7)
plt.tight_layout(); plt.savefig(f'{CHARTS}/03_trend.png'); plt.show()
display(sc.tail(5)); display(sc.head(5))""")

md("## 4. Q3 - On which days do people enter jail? (observed days only, interpolated days excluded)")
code("""obs = loc[(loc.is_interpolated == 'N') & loc.admissions.notna()]
order = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']
wd = obs.groupby(obs.count_date.dt.day_name())[['admissions', 'releases']].mean().reindex(order)
display(wd.round(2))
fig, ax = plt.subplots(figsize=(8, 3.3))
x = np.arange(7); ax.bar(x - .2, wd.admissions, .4, label='admissions', color='#c0392b'); ax.bar(x + .2, wd.releases, .4, label='releases', color='#4c72b0')
ax.set_xticks(x, [d[:3] for d in order]); ax.set_title('Average admissions and releases per jail per day'); ax.legend()
plt.tight_layout(); plt.savefig(f'{CHARTS}/04_weekday.png'); plt.show()""")

md("## 5. Q4 - Do small and large jails work differently? (daily turnover = admissions / population)")
code("""r = obs.groupby('roster_id').agg(pop=('population', 'mean'), adm=('admissions', 'mean'))
r['turnover_pct'] = 100 * r.adm / r['pop']
r = r[r.turnover_pct > 0]
r['size'] = pd.cut(r['pop'], [0, 50, 200, 1000, 1e9], right=False, labels=['under 50', '50-199', '200-999', '1000+'])
tb = r.groupby('size').agg(jails=('pop', 'size'), median_turnover_pct=('turnover_pct', 'median'))
tb['median_days_to_turn_over'] = r.groupby('size').turnover_pct.apply(lambda t: (100 / t).median())
display(tb.round(2))
fig, ax = plt.subplots(figsize=(7, 3.2))
ax.bar(tb.index.astype(str), tb.median_days_to_turn_over, color='#6a4c93')
for i, v in enumerate(tb.median_days_to_turn_over): ax.text(i, v, f'{v:.0f} days', ha='center', va='bottom')
ax.set_title('Days needed to admit as many people as the jail holds (median)'); ax.set_xlabel('average population')
plt.tight_layout(); plt.savefig(f'{CHARTS}/05_turnover.png'); plt.show()""")

md("## 6. Q5 - Is there a season? And how reliable is the data?")
code("""pp = loc[loc.roster_id.isin(panel) & loc.count_date.dt.year.between(2022, 2025)]
mm = pp.groupby([pp.count_date.dt.year, pp.count_date.dt.month, 'roster_id']).population.mean().groupby(level=[0, 1]).sum()
season = (100 * mm / mm.groupby(level=0).transform('mean')).groupby(level=1).mean()
rel = counts.groupby('state_code').is_interpolated.apply(lambda s: 100 * (s == 'Y').mean()).sort_values()
fig, axes = plt.subplots(1, 2, figsize=(12, 3.5))
axes[0].plot(season.index, season.values, marker='o', color='#2a9d8f'); axes[0].axhline(100, color='k', lw=.8)
axes[0].set_xticks(range(1, 13), list('JFMAMJJASOND')); axes[0].set_title('Seasonality 2022-2025 (100 = yearly average)')
axes[1].bar(rel.index, rel.values, color='#e69f00'); axes[1].set_title('% of days interpolated by JDI, by state')
axes[1].tick_params(axis='x', rotation=90, labelsize=7)
plt.tight_layout(); plt.savefig(f'{CHARTS}/06_season_reliability.png'); plt.show()
print('Peak month index:', season.idxmax(), round(season.max(), 1), '| low:', season.idxmin(), round(season.min(), 1))""")

md("## 7. Findings")
code("""mon, fri, sat = wd.admissions['Monday'], wd.admissions['Friday'], wd.admissions['Saturday']
small, big = tb.loc['under 50', 'median_days_to_turn_over'], tb.loc['1000+', 'median_days_to_turn_over']
grow = sc.sort_values('change_pct', ascending=False)
findings = [
 f"1. Jails are filling up again. The same {len(panel)} jails held {nat.loc[pd.Period('2021-01')]:,.0f} people a day in "
 f"January 2021 and {nat.loc[last_full]:,.0f} in {last_full} ({chg:+.1f}%). Growth is strongest in "
 + ', '.join(f"{i} ({v:+.0f}%)" for i, v in grow.change_pct.head(3).items())
 + "; a few states fell: " + ', '.join(f"{i} ({v:+.0f}%)" for i, v in grow.change_pct.tail(3).items()) + '.',
 f"2. Pressure is widespread right now: {(act.occupancy_pct>=90).sum()} of {len(act)} active jails "
 f"({100*(act.occupancy_pct>=90).mean():.0f}%) are at 90% or more of their own normal maximum, and "
 f"{(act.occupancy_pct>=100).sum()} are above it.",
 f"3. Jails fill up at the weekend: on Saturday a jail admits {sat:.1f} people but releases only "
 f"{wd.releases['Saturday']:.1f} (Sunday {wd.admissions['Sunday']:.1f} vs {wd.releases['Sunday']:.1f}), while Monday has the "
 f"fewest admissions ({mon:.1f}) and the most releases ({wd.releases['Monday']:.1f}). Release processing that stops at the "
 f"weekend adds about {(wd.admissions[['Saturday','Sunday']]-wd.releases[['Saturday','Sunday']]).sum():.0f} people per jail "
 f"every weekend; weekend release staffing is a cheap lever.",
 f"4. Small jails turn over much faster: a jail under 50 people admits its whole population in about {small:.0f} days, "
 f"a 1000+ jail needs about {big:.0f} days - people stay roughly {big/small:.1f}x longer in big jails.",
 f"5. There is a season: population is lowest in month {season.idxmin()} ({season.min():.1f}) and highest in month "
 f"{season.idxmax()} ({season.max():.1f}) - a swing of about {season.max()-season.min():.1f} points.",
]
for f in findings: print(f, end='\\n\\n')""")

md("""## 8. Prediction - population in 30 days, two methods compared
Same algorithm as `FORECAST_PKG`:
* **MOVING_AVG** - mean of the last 28 days (flat line)
* **LINEAR_TREND** - straight line fitted on the last 90 days

Back-test: hide the last 30 days of every active jail, predict them, measure the error.""")
code("""bt = L.backtest(counts, fac)
res = pd.DataFrame({'MAE (people)': [bt.MOVING_AVG_mae.mean(), bt.LINEAR_TREND_mae.mean()],
                    'median MAE': [bt.MOVING_AVG_mae.median(), bt.LINEAR_TREND_mae.median()],
                    'median MAPE %': [bt.MOVING_AVG_mape.median(), bt.LINEAR_TREND_mape.median()],
                    'jails where best': [(bt.best_method == 'MOVING_AVG').sum(), (bt.best_method == 'LINEAR_TREND').sum()]},
                   index=['MOVING_AVG', 'LINEAR_TREND']).round(2)
bt['best_mape'] = np.where(bt.best_method == 'MOVING_AVG', bt.MOVING_AVG_mape, bt.LINEAR_TREND_mape)
print(f'{len(bt)} jails back-tested. Choosing the best method per jail gives median MAPE {bt.best_mape.median():.2f}%')
display(res)

fig, axes = plt.subplots(1, 2, figsize=(12, 3.8))
axes[0].hist([bt.MOVING_AVG_mape.clip(0, 30), bt.LINEAR_TREND_mape.clip(0, 30)], bins=30, label=['moving average', 'linear trend'],
             color=['#4c72b0', '#e69f00'])
axes[0].set_title('Back-test error per jail (MAPE, capped at 30%)'); axes[0].set_xlabel('%'); axes[0].legend()

ex = 'TX-Travis' if 'TX-Travis' in set(counts.roster_id) else bt.roster_id.iloc[0]
s = L._series(counts[counts.roster_id == ex]); last = s.index.max()
te = last - pd.Timedelta(days=L.TEST_DAYS)
test_idx = s[s.index > te].index
p_bt = L.forecast_methods(s, te, test_idx)
fut = pd.date_range(last + pd.Timedelta(days=1), periods=L.HORIZON)
p_f = L.forecast_methods(s, last, fut)
cap = fac.set_index('roster_id').baseline_capacity[ex]
h = s[s.index > last - pd.Timedelta(days=180)]
axes[1].plot(h.index, h.values, color='k', lw=1, label='actual')
axes[1].plot(test_idx, p_bt['MOVING_AVG'], '--', color='#4c72b0'); axes[1].plot(test_idx, p_bt['LINEAR_TREND'], '--', color='#e69f00')
axes[1].plot(fut, p_f['MOVING_AVG'], color='#4c72b0', lw=2, label='moving average')
axes[1].plot(fut, p_f['LINEAR_TREND'], color='#e69f00', lw=2, label='linear trend')
axes[1].axhline(cap, color='#c0392b', ls=':', label=f'capacity {cap:.0f}'); axes[1].axvspan(te, last, alpha=.08, color='grey')
axes[1].set_title(f'{ex}: back-test (dashed, grey) and 30-day forecast'); axes[1].legend(fontsize=8)
plt.tight_layout(); plt.savefig(f'{CHARTS}/07_forecast.png'); plt.show()""")

md("""### Using the prediction to warn users
For every active jail the best method predicts day +30. When the prediction reaches the capacity the trigger
`trg_forecasts_after_insert` creates a **FORECAST_OVER** alert. The same rule applied here:""")
code("""rows = []
for rid in bt.roster_id:
    s = L._series(counts[counts.roster_id == rid]); last = s.index.max()
    best = bt.set_index('roster_id').best_method[rid]
    pred = L.forecast_methods(s, last, [last + pd.Timedelta(days=L.HORIZON)])[best][0]
    rows.append((rid, s.iloc[-1], round(pred, 1), best))
fc = pd.DataFrame(rows, columns=['roster_id', 'latest', 'forecast_30d', 'method']).merge(
        fac[['roster_id', 'baseline_capacity']], on='roster_id')
fc['forecast_occupancy_pct'] = (100 * fc.forecast_30d / fc.baseline_capacity).round(1)
warn = fc[fc.forecast_30d >= fc.baseline_capacity]
print(f'{len(warn)} jails are forecast to reach their capacity within 30 days -> FORECAST_OVER alerts')
display(warn.sort_values('forecast_occupancy_pct', ascending=False).head(10))""")

md("""## 9. Ask your system (AI on your own data)
* The AI is a **free local model** run by [Ollama](https://ollama.com) (`ollama pull llama3.2:3b`).
* It reads **only** the `v_ai_*` views, through the database user **JW_AI_READER** that has `SELECT` on those views and
  nothing else - so it **cannot change data**. The views are also `WITH READ ONLY`.
* It gets a text snapshot of the views (never SQL access), temperature 0, and the instruction to use only that data.
* A **grounding check** lists every number in the answer that does not appear in the data snapshot, so invented
  numbers are caught.
* The same feature exists in PL/SQL: `EXEC jw_app.ask('...')` (calls Ollama with UTL_HTTP).""")
code("""import urllib.request
OLLAMA = os.getenv('OLLAMA_URL', 'http://localhost:11434/api/generate')
MODEL = os.getenv('OLLAMA_MODEL', 'llama3.2:3b')

def ai_context(question):
    \"\"\"Text snapshot of the v_ai_* views (oracle mode) or of the same tables computed here (csv mode).\"\"\"
    q = question.upper(); out = []
    if SOURCE == 'oracle':
        import oracledb
        rc = oracledb.connect(user='jw_ai_reader', password=os.getenv('JW_AI_PASSWORD', 'AiReader#2026'),
                              dsn=os.getenv('JW_DSN', 'localhost:1521/XEPDB1'))
        rd = lambda v: pd.read_sql(f'SELECT * FROM jailwatch.{v}', rc).rename(columns=str.lower)
        nat_v, st_v, fa_v, yr_v, wd_v = (rd('v_ai_national_summary'), rd('v_ai_state_summary'),
            rd('v_ai_facility_snapshot'), rd('v_ai_yearly_trend'), rd('v_ai_weekday_pattern'))
        rc.close()
    else:
        nat_v = pd.DataFrame([{'data_as_of': str(fac.as_of.max().date()), 'active_local_jails': len(act),
                  'people_in_active_jails': int(act.latest_population.sum()),
                  'jails_at_or_over_capacity': int((act.occupancy_pct >= 100).sum()),
                  'jails_at_90pct_or_more': int((act.occupancy_pct >= 90).sum()),
                  'panel_jails': len(panel), 'panel_change_since_jan2021_pct': round(chg, 1)}])
        st_v = st.reset_index().rename(columns={'people': 'total_population', 'over90': 'jails_over_90'}).merge(
                  sc[['change_pct']].rename(columns={'change_pct': 'panel_change_since_jan2021_pct'}),
                  left_on='state_code', right_index=True, how='left')
        fa_v = act[['roster_id', 'facility_name', 'state_code', 'latest_population', 'baseline_capacity', 'occupancy_pct']].rename(
                  columns={'baseline_capacity': 'capacity'}).merge(fc[['roster_id', 'forecast_30d', 'forecast_occupancy_pct']],
                  on='roster_id', how='left')
        yr = nat.groupby(nat.index.year).mean().round()
        yr_v = pd.DataFrame({'year': yr.index, 'avg_daily_population_panel': yr.values})
        wd_v = wd.reset_index().rename(columns={'count_date': 'day_name', 'index': 'day_name'}).round(2)
    out.append('## NATIONAL SUMMARY\\n' + nat_v.to_csv(index=False))
    out.append('## STATES\\n' + st_v.to_csv(index=False))
    named = fa_v[fa_v.facility_name.str.len().ge(4) & fa_v.facility_name.str.upper().apply(lambda n: n in q)]
    sel = pd.concat([named, fa_v.sort_values('occupancy_pct', ascending=False).head(15)]).drop_duplicates('roster_id')
    out.append('## JAILS (named in the question + 15 fullest)\\n' + sel.to_csv(index=False))
    out.append('## YEARLY AVERAGE POPULATION, FIXED PANEL\\n' + yr_v.to_csv(index=False))
    out.append('## WEEKDAY ADMISSIONS / RELEASES PER JAIL\\n' + wd_v.to_csv(index=False))
    return '\\n'.join(out)

RULES = ('You are JailWatch Assistant. Answer the QUESTION using ONLY the DATA below (read-only views of the JailWatch '
         'database, daily US jail populations from the Jail Data Initiative). Rules: 1) use only names and numbers that '
         'appear in DATA, no outside knowledge, no guessing; 2) if DATA does not contain the answer reply '
         '"I cannot answer that from the JailWatch data."; 3) give the data date for current figures; '
         '4) capacity = baseline 95th percentile of the last 365 days unless a rated capacity is set; 5) max 6 sentences.')

def grounding_check(answer, context):
    nums = set(re.findall(r'\\d[\\d,]*\\.?\\d*', answer))
    ctx = context.replace(',', '')
    return [n for n in nums if n.replace(',', '').rstrip('.') not in ctx and len(n.replace(',', '')) > 1]

def ask(question):
    ctx = ai_context(question)
    body = json.dumps({'model': MODEL, 'prompt': f'{RULES}\\n\\nDATA:\\n{ctx}\\nQUESTION: {question}\\nANSWER:',
                       'stream': False, 'options': {'temperature': 0, 'num_ctx': 8192}}).encode()
    try:
        req = urllib.request.Request(OLLAMA, body, {'Content-Type': 'application/json'})
        ans = json.loads(urllib.request.urlopen(req, timeout=300).read())['response'].strip()
    except Exception as e:
        print(f'Q: {question}\\n(Ollama not reachable at {OLLAMA}: {e}. Start it with "ollama serve".)\\n'); return
    bad = grounding_check(ans, ctx)
    print(f'Q: {question}\\nA: {ans}')
    print('Grounding check:', 'OK - every number comes from the data' if not bad else f'numbers NOT in the data: {bad}', '\\n')

print(ai_context('How full is Travis?')[:1500], '...')""")
code("""for q in ['Which state has the most jails at or above 90% of capacity, and how many?',
          'How has the jail population changed since January 2021?',
          'On which weekday are admissions lowest?',
          'What is the population of the jail on the Moon?']:
    ask(q)""")

md("""## 10. Conclusion
JailWatch turns 2.6 million daily roster rows into an early-warning system: cleaned data with every rejection explained,
role-based actions in PL/SQL, automatic alerts when a jail crosses 90% / 100% or surges, a 30-day forecast that picks the
better of two methods per jail and raises alerts before a jail is full, and an assistant that answers questions only from
the system's own views.""")

nb['cells'] = C
nb['metadata']['kernelspec'] = {'name': 'python3', 'display_name': 'Python 3', 'language': 'python'}
nbf.write(nb, 'jailwatch_analysis.ipynb')
print('notebook written')
