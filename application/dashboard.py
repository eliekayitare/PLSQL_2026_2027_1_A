"""Role dashboards: KPI cards + charts drawn server-side from the role-gated database views (matplotlib -> PNG -> base64).
Every query goes through the authenticated DB session, so a role only ever sees what the database allows."""
import base64, io
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt

PAL = ["#11706f", "#2f9e6b", "#e3a22f", "#e0674b", "#7a6aa8", "#3a8fb7", "#8ab17d"]
def _png(fig):
    """Turn the drawn figure into Chart.js data."""
    fig.canvas.draw(); ax = fig.axes[0]; spec = {"type": "bar", "axis": "x", "stacked": False}
    if ax.lines:
        xs = sorted({float(x) for l in ax.lines for x in l.get_xdata()})
        sets = []
        for l in ax.lines:
            d = dict(zip(map(float, l.get_xdata()), map(float, l.get_ydata())))
            sets.append({"label": l.get_label(), "data": [d.get(x) for x in xs], "borderColor": l.get_color(), "backgroundColor": l.get_color()})
        spec.update(type="line", data={"labels": [int(x) for x in xs], "datasets": sets})
    elif ax.containers:
        horiz = ax.containers[0].orientation == "horizontal"
        ticks = ax.get_yticklabels() if horiz else ax.get_xticklabels()
        sets = [{"label": c.get_label() if not c.get_label().startswith("_") else "Value",
                 "data": [float(p.get_width() if horiz else p.get_height()) for p in c],
                 "backgroundColor": matplotlib.colors.to_hex(c[0].get_facecolor())} for c in ax.containers]
        spec.update(axis="y" if horiz else "x", stacked=len(sets) > 1,
                    data={"labels": [t.get_text().replace("\n", " ") for t in ticks], "datasets": sets})
    else:
        w = ax.patches
        spec.update(type="pie", data={"labels": [p.get_label() for p in w], "datasets": [
            {"data": [round((p.theta2 - p.theta1) / 3.6, 1) for p in w], "backgroundColor": [matplotlib.colors.to_hex(p.get_facecolor()) for p in w]}]})
    plt.close(fig); return spec
def _q(d, sql):
    try: return d.query(sql)
    except Exception: return None
def _n(v): return f"{int(round(float(v))):,}" if v is not None else "-"

def population_block(d, kpis, charts, big=True):
    r = _q(d, "SELECT data_year, asylum_country, total_displaced, is_great_lakes FROM v_an_population_by_country")
    if not r or not r[1]: return
    cols, rows = r; years = sorted({x[0] for x in rows})
    counts = {y: sum(1 for x in rows if x[0] == y) for y in years}; ymax = max(counts.values())
    year = max(y for y in years if counts[y] >= 0.7 * ymax)
    cur = [x for x in rows if x[0] == year]; total = sum(float(x[2]) for x in cur); top = sorted(cur, key=lambda x: -float(x[2]))
    kpis += [(f"Displaced worldwide ({int(year)})", _n(total)), ("Largest host country", f"{top[0][1]}"), ("Countries reporting", str(len(cur)))]
    fig, ax = plt.subplots(figsize=(6.2, 4)); t10 = top[:10][::-1]
    ax.barh([x[1][:26] for x in t10], [float(x[2]) / 1e6 for x in t10], color=PAL[0]); ax.set_xlabel("millions of people"); ax.set_title(f"Top 10 host countries, {int(year)} (UNHCR)")
    charts.append(("Q1 - Who hosts the most displaced people?", _png(fig)))
    gl = {}
    for x in rows:
        if x[3] == "Y": gl.setdefault(x[1], {})[x[0]] = float(x[2])
    if gl:
        fig, ax = plt.subplots(figsize=(6.2, 4))
        for i, (c, ser) in enumerate(sorted(gl.items())):
            ys = sorted(ser); ax.plot(ys, [ser[y] / 1e6 for y in ys], label=c[:22], color=PAL[i % len(PAL)], lw=1.8)
        ax.set_ylabel("millions"); ax.set_title("Q2 - Trend, Great Lakes countries of asylum"); ax.legend(fontsize=7); charts.append(("Q2 - How do figures change over time?", _png(fig)))
    t = _q(d, f"SELECT population_type, SUM(total_population) FROM v_an_population_by_type WHERE data_year = {int(year)} AND is_great_lakes = 'Y' AND population_type IN ('REF','ASY','IDP','OIP') GROUP BY population_type")
    if t and t[1]:
        lab = {"REF": "Refugees", "ASY": "Asylum-seekers", "IDP": "IDPs", "OIP": "Other in need"}
        fig, ax = plt.subplots(figsize=(6.2, 4)); ax.pie([float(x[1]) for x in t[1]], labels=[lab[x[0]] for x in t[1]], autopct="%1.0f%%", colors=PAL, textprops={"fontsize": 8})
        ax.set_title(f"Displacement categories, Great Lakes, {int(year)}"); charts.append(("Q2 - By population category", _png(fig)))

def requests_block(d, kpis, charts):
    r = _q(d, "SELECT category_name, status, SUM(request_count) FROM v_an_requests_summary GROUP BY category_name, status")
    if not r or not r[1]: return
    cats = sorted({x[0] for x in r[1]}); tot = {"ADDRESSED": 0, "PENDING": 0, "IN_PROGRESS": 0, "REJECTED": 0}
    by = {c: dict.fromkeys(tot, 0) for c in cats}
    for c, s, n in r[1]: by[c][s] += float(n); tot[s] += float(n)
    open_ = tot["PENDING"] + tot["IN_PROGRESS"]; done = tot["ADDRESSED"]
    kpis += [("Requests addressed", _n(done)), ("Requests pending", _n(open_)), ("Completion rate", f"{100*done/max(done+open_,1):.0f}%")]
    fig, ax = plt.subplots(figsize=(6.2, 4)); left = [0] * len(cats)
    for st, col, lab in (("ADDRESSED", PAL[1], "Completed"), ("PENDING", PAL[3], "Pending"), ("IN_PROGRESS", PAL[2], "In progress")):
        vals = [by[c][st] for c in cats]; ax.barh(cats, vals, left=left, color=col, label=lab); left = [a + b for a, b in zip(left, vals)]
    ax.legend(fontsize=7); ax.set_title("Q5 - Completed vs pending, by category (synthetic data)"); charts.append(("Q5 - Share of requests addressed", _png(fig)))

def unmet_block(d, kpis, charts):
    r = _q(d, "SELECT country_iso3, region_name, unmet_requests, total_requests FROM v_an_unmet_by_region ORDER BY unmet_requests")
    if not r or not r[1]: return
    fig, ax = plt.subplots(figsize=(6.2, 4)); ax.barh([f"{x[0]} {x[1]}"[:28] for x in r[1]], [float(x[2]) for x in r[1]], color=PAL[3])
    ax.set_title("Regional unmet-needs comparison (synthetic data)"); ax.set_xlabel("unmet requests"); charts.append(("Q3 - Where are unmet needs highest?", _png(fig)))
    kpis.append(("Unmet requests (visible regions)", _n(sum(float(x[2]) for x in r[1]))))

def activities_block(d, kpis, charts):
    r = _q(d, "SELECT org_name, SUM(activity_count), SUM(participants) FROM v_an_activities_summary GROUP BY org_name ORDER BY 2")
    if not r or not r[1]: return
    fig, ax = plt.subplots(figsize=(6.2, 3.6)); ax.barh([x[0][:30] for x in r[1]], [float(x[1]) for x in r[1]], color=PAL[5]); ax.set_title("Q4 - Activities by organisation (synthetic data)")
    charts.append(("Q4 - Who does how many activities?", _png(fig))); kpis += [("Activities recorded", _n(sum(float(x[1]) for x in r[1]))), ("Participants reached", _n(sum(float(x[2]) for x in r[1])))]

def lakes(d):
    r = _q(d, "SELECT data_year, asylum_iso3, population_type, total_population FROM v_an_population_by_type "
              "WHERE is_great_lakes = 'Y' AND population_type IN ('REF','ASY','IDP','OIP') AND data_year >= 2000")
    return [[int(a), b, c, float(v)] for a, b, c, v in r[1]] if r else []

def build(role, d):
    kpis, charts, extra = [], [], []
    if role == "DATA_ANALYST":
        requests_block(d, kpis, charts); unmet_block(d, kpis, charts); activities_block(d, kpis, charts)
    elif role == "REGIONAL_COORD":
        unmet_block(d, kpis, charts); requests_block(d, kpis, charts)
        a = _q(d, "SELECT region_name, message, created_on FROM v_regional_alerts WHERE is_read = 'N' ORDER BY created_on DESC FETCH FIRST 5 ROWS ONLY")
        if a: kpis.append(("Unread alerts", str(len(a[1])))); extra.append(("Unmet-needs alerts", a[0], a[1]))
        pass
    elif role == "MEDICAL_OFFICER":
        n = _q(d, "SELECT severity, COUNT(*) FROM v_med_health_needs GROUP BY severity")
        rf = _q(d, "SELECT status, COUNT(*) FROM v_med_referrals GROUP BY status")
        if n and n[1]:
            kpis.append(("Health needs recorded", _n(sum(x[1] for x in n[1]))))
            fig, ax = plt.subplots(figsize=(6.2, 3.6)); order = ["LOW", "MEDIUM", "HIGH", "CRITICAL"]; dd = dict(n[1])
            ax.bar(order, [dd.get(o, 0) for o in order], color=[PAL[1], PAL[2], PAL[3], "#9b2226"]); ax.set_title("Health needs by severity (synthetic data)"); charts.append(("Health needs by severity", _png(fig)))
        if rf and rf[1]:
            dd = dict(rf[1]); kpis += [("Open referrals", _n(dd.get("OPEN", 0))), ("Closed referrals", _n(dd.get("CLOSED", 0)))]
            fig, ax = plt.subplots(figsize=(6.2, 3.6)); ax.pie(list(dd.values()), labels=list(dd.keys()), autopct="%1.0f%%", colors=PAL); ax.set_title("Referral status"); charts.append(("Referral outcomes", _png(fig)))
    elif role == "SOCIAL_WORKER":
        r = _q(d, "SELECT category_name, status, COUNT(*) FROM v_social_requests GROUP BY category_name, status")
        if r and r[1]:
            tot = {}; 
            for c, s, n in r[1]: tot[s] = tot.get(s, 0) + n
            kpis += [("My-region requests", _n(sum(tot.values()))), ("Pending", _n(tot.get("PENDING", 0) + tot.get("IN_PROGRESS", 0))), ("Addressed", _n(tot.get("ADDRESSED", 0)))]
            cats = sorted({x[0] for x in r[1]}); fig, ax = plt.subplots(figsize=(6.2, 4)); left = [0] * len(cats)
            for st, col in (("ADDRESSED", PAL[1]), ("PENDING", PAL[3]), ("IN_PROGRESS", PAL[2])):
                vals = [sum(n for c, s, n in r[1] if c == cat and s == st) for cat in cats]; ax.barh(cats, vals, left=left, color=col, label=st.title()); left = [a + b for a, b in zip(left, vals)]
            ax.legend(fontsize=7); ax.set_title("Social requests by category and status"); charts.append(("Social requests", _png(fig)))
    elif role == "ORG_OFFICER":
        activities_block(d, kpis, charts)
    elif role == "SYS_ADMIN":
        u = _q(d, "SELECT role_code, COUNT(*) FROM v_admin_users GROUP BY role_code")
        au = _q(d, "SELECT table_name, COUNT(*) FROM v_audit_history GROUP BY table_name ORDER BY 2")
        if u and u[1]:
            kpis.append(("User accounts", _n(sum(x[1] for x in u[1])))); fig, ax = plt.subplots(figsize=(6.2, 3.6)); ax.bar([x[0].replace("_", "\n") for x in u[1]], [x[1] for x in u[1]], color=PAL[0]); ax.set_title("Users per role"); charts.append(("Accounts by role", _png(fig)))
        if au and au[1]:
            kpis.append(("Audit events", _n(sum(x[1] for x in au[1])))); fig, ax = plt.subplots(figsize=(6.2, 3.6)); ax.barh([x[0] for x in au[1]], [x[1] for x in au[1]], color=PAL[4]); ax.set_title("Audit history by table (Trigger 1)"); charts.append(("Audit trail activity", _png(fig)))
    return kpis, charts, extra
