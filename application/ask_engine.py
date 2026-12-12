"""Free questions -> read-only SELECT built from what the question mentions. No pre-written answers.
A question containing a word the database does not cover is refused."""
import re, unicodedata
from ask_system import assert_read_only
SUGGESTIONS = []
SORRY = "Sorry, I don't have that information in my database."

def norm(s): return unicodedata.normalize("NFKD", s.lower()).encode("ascii", "ignore").decode()
def words(s): return set(s.split())
TYPES = {"REF": words("refugee refugees refugie refugies"), "ASY": words("asylum seeker seekers asile demandeurs"),
         "IDP": words("idp idps internally deplaces internes"), "STA": words("stateless apatrides")}
DISPLACED = words("displaced displacement deplace deplacement population people personnes host hosts hosting heberge accueille")
ORIGIN = words("origin origine from fleeing flee come comes viennent vient fuient")
REQ = words("request requests assistance demandes demande pending addressed completed attente traitees")
UNMET = words("unmet satisfaits satisfaites")
ACT = words("activity activities activites organisation organisations organization organizations ngo ong participants")
NEED = words("need needs besoin besoins health sante severity")
TREND = words("trend evolution change changed time years annees temps history evolue")
STOP = words("""world worldwide global monde mondial great lakes grands lacs a an the is are was were be been of in on at to by for and or with what which who whom how many much number total
show me give list tell top most highest largest biggest more latest current recorded do does did has have had there their its
it this that over country countries region regions location locations category categories year level data figures when where
per each all please can you i s quel quelle quels quelles combien de des du le la les l d un une en au aux dans par pour et ou
est sont il y a qui que plus grand grande nombre montre moi donne liste pays chaque annee actuellement qu
rate taux completion greatest lowest least fewest smallest non pas""")
ALIAS = {"drc": "dem. rep. of the congo", "rdc": "dem. rep. of the congo", "congo": "dem. rep. of the congo", "tanzania": "tanzania",
         "tanzanie": "tanzania", "tchad": "chad", "ouganda": "uganda", "soudan du sud": "south sudan", "soudan": "sudan",
         "allemagne": "germany", "usa": "united states", "syria": "syrian", "syrie": "syrian", "ethiopie": "ethiopia", "somalie": "somalia"}

def find_countries(q, names):
    found, table = [], {norm(n): n for n in names}
    for alias, target in ALIAS.items():
        hit = next((n for k, n in table.items() if k == target), None) or next((n for k, n in table.items() if target in k), None)
        if hit: table.setdefault(alias, hit)
    for key in sorted(table, key=len, reverse=True):
        pat = r"\b" + re.escape(key) + r"(?!\w)"
        m = re.search(pat, q)
        if m:
            found.append((table[key], bool(re.search(r"\b(from|of origin|originaires? d[eu'])\s*(the )?$", q[:m.start()]))))
            q = q[:m.start()] + " " + q[m.end():]
    return found, q

def answer(conn, question):
    cur = conn.cursor()
    def run(sql, b=None):
        sql = assert_read_only(sql); cur.execute(sql, b or {})
        return sql, [c[0].lower() for c in cur.description], cur.fetchall()
    q = norm(question)
    _, _, names = run("SELECT DISTINCT asylum_country FROM v_an_population_by_country")
    if not names: return {"answer": "No data is visible for your role."}
    _, _, origins = run("SELECT DISTINCT origin_country FROM v_an_origin_by_asylum")
    countries, rest = find_countries(q, {r[0] for r in names} | {r[0] for r in origins})
    years = [int(y) for y in re.findall(r"\b(?:19|20)\d\d\b", rest)]
    top = re.search(r"\btop (\d{1,2})\b", rest); n = int(top.group(1)) if top else 10
    w = set(re.findall(r"[a-z]+", re.sub(r"\btop \d+\b|\b\d{4}\b", " ", rest)))
    known = STOP | DISPLACED | ORIGIN | REQ | UNMET | ACT | NEED | TREND | set().union(*TYPES.values())
    unknown = sorted(w - known)
    if unknown or re.search(r"\d", re.sub(r"\btop \d+\b|\b(?:19|20)\d\d\b", "", rest)):
        return {"answer": SORRY + (f" (not covered: {', '.join(unknown)})" if unknown else "")}
    b, where, low = {}, [], w & words("lowest least fewest smallest")
    order = "ASC" if low else "DESC"
    ops = w & (UNMET | ACT | REQ | NEED)
    if ops:
        if countries or years: return {"answer": SORRY + " Operational records cannot be filtered by country or year here."}
        if w & UNMET: sel, view, group, val = "country_iso3, region_name", "v_an_unmet_by_region", "country_iso3, region_name", "unmet_requests"
        elif w & ACT: sel, view, group, val = "org_name", "v_an_activities_summary", "org_name", "participants" if "participants" in w else "activity_count"
        elif w & REQ:
            view, val = "v_an_requests_summary", "request_count"
            sel = group = "region_name" if w & words("region regions") else "category_name" if w & words("category categories rate taux") else "status"
            if w & words("pending attente"): where.append("status IN ('PENDING','IN_PROGRESS')")
            if w & words("addressed completed traitees"): where.append("status = 'ADDRESSED'")
            if w & words("rate taux completion"): return {"answer": SORRY + " I can count requests, but not compute that rate."}
        else: sel, view, group, val = "location_name, country_iso3", "v_an_location_needs", "location_name, country_iso3", "recorded_needs"
        label = val.replace("_", " ") + " (synthetic data)"
    elif countries or w & (DISPLACED | ORIGIN | TREND | set().union(*TYPES.values())):
        types = [t for t, k in TYPES.items() if w & k]
        by_origin = bool(w & ORIGIN) or any(o for _, o in countries)
        view = "v_an_origin_by_asylum" if by_origin else "v_an_population_by_type"
        val = "total_population"
        if by_origin and types: return {"answer": SORRY + " Figures by country of origin are not split by category."}
        if not by_origin: where.append("population_type IN (%s)" % ",".join(f"'{t}'" for t in types or ["REF", "ASY", "IDP", "OIP"]))
        if not countries and not w & words("world worldwide global monde mondial"):
            where.append("asylum_iso3 IN ('BDI','COD','KEN','RWA','SSD','TZA','UGA')")
        for i, (name, is_origin) in enumerate(countries):
            where.append(f"{'origin_country' if is_origin else 'asylum_country'} = :c{i}"); b[f"c{i}"] = name
        if w & TREND or len(years) > 1:
            sel = group = "data_year"; order, n = "DESC", 40
            if len(years) > 1: where.append(f"data_year BETWEEN {min(years)} AND {max(years)}")
        else:
            where.append(f"data_year = {years[0]}" if years else f"data_year = (SELECT MAX(data_year) FROM {view})")
            key = "origin_country" if by_origin and not any(o for _, o in countries) else "asylum_country"
            sel = group = f"data_year, {key}"
        region = "" if countries or w & words("world worldwide global monde mondial") else " in the Great Lakes"
        label = ("people, all categories" if by_origin else " + ".join({"REF": "refugees", "ASY": "asylum-seekers", "IDP": "internally displaced people", "STA": "stateless people"}[t] for t in types) if types else "displaced people") + region
    else:
        return {"answer": SORRY}
    sql, head, rows = run(f"SELECT {sel}, SUM({val}) AS {val} FROM {view}" + (" WHERE " + " AND ".join(where) if where else "")
                          + f" GROUP BY {group} ORDER BY {'data_year' if group == 'data_year' else val} {order} FETCH FIRST {n} ROWS ONLY", b)
    if not rows: return {"answer": SORRY + " (no matching records)", "sql": sql}
    first = rows[0]
    name = " / ".join(str(x) for x in (first[1:-1] if group.startswith("data_year,") else first[:-1])) + (f" in {first[0]}" if group.startswith("data_year,") else "")
    scope = ", ".join(c for c, _ in countries)
    text = f"{label.capitalize()}{' for ' + scope if scope else ''}. " + \
           (f"Latest year {first[0]}: {int(first[-1]):,}." if group == "data_year" else f"{'Lowest' if order == 'ASC' else 'Highest'}: {name}, {int(first[-1]):,}.")
    return {"answer": text, "table": (head, [tuple(r) for r in rows]), "sql": sql, "rows": len(rows)}
