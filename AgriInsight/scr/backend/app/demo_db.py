"""Demo database: made-up numbers so the website can be viewed without Oracle.

Turn it on with AGRI_DEMO=1 in .env. Every page then shows a "Demo data" badge.
The numbers are random but stable (same every run) and have the same columns as
the real AGRI packages, so the website code is identical in both modes.
Demo login: admin / Admin#2026 (administrator), officer / Officer#2026, viewer / Viewer#2026.
"""
import json
import random
from datetime import datetime, timedelta, timezone

from .db import AppDbError, Database
from .security import hash_password

LEVEL = {"GENERAL_USER": 1, "DATA_OFFICER": 2, "ADMINISTRATOR": 3}
NEED = {
    "AGRI_REPORT_PKG.AUDIT_TRAIL": "DATA_OFFICER", "AGRI_SEC_PKG.CREATE_USER": "ADMINISTRATOR",
    "AGRI_SEC_PKG.CHANGE_ROLE": "ADMINISTRATOR", "AGRI_SEC_PKG.SET_ACTIVE": "ADMINISTRATOR",
    "AGRI_DATA_PKG.REGISTER_FARMER": "DATA_OFFICER", "AGRI_DASH_PKG.DQ_SUMMARY": "DATA_OFFICER",
    "AGRI_DASH_PKG.LOAD_HISTORY": "DATA_OFFICER", "AGRI_DASH_PKG.LIST_USERS": "ADMINISTRATOR",
    "AGRI_ML_PKG.ACTIVATE_MODEL": "ADMINISTRATOR",
}

PROVINCES = {1: "Kigali City", 2: "Southern", 3: "Western", 4: "Northern", 5: "Eastern"}
DISTRICTS = {11: "Nyarugenge", 12: "Gasabo", 13: "Kicukiro", 21: "Nyanza", 22: "Gisagara", 23: "Nyaruguru",
             24: "Huye", 25: "Nyamagabe", 26: "Ruhango", 27: "Muhanga", 28: "Kamonyi", 31: "Karongi",
             32: "Rutsiro", 33: "Rubavu", 34: "Nyabihu", 35: "Ngororero", 36: "Rusizi", 37: "Nyamasheke",
             41: "Rulindo", 42: "Gakenke", 43: "Musanze", 44: "Burera", 45: "Gicumbi", 51: "Rwamagana",
             52: "Nyagatare", 53: "Gatsibo", 54: "Kayonza", 55: "Kirehe", 56: "Ngoma", 57: "Bugesera"}
# crop id, name, typical yield kg/ha, national area index
CROPS = [(101, "Maize", 1900, 9), (106, "Bush bean", 900, 10), (107, "Climbing bean", 1300, 4),
         (305, "Cassava", 9000, 6), (110, "Irish potato", 9500, 3), (111, "Sweet potato", 7000, 4),
         (301, "Cooking banana", 8000, 5), (103, "Sorghum", 1200, 3), (102, "Paddy rice", 4800, 1),
         (122, "Soybean", 800, 2), (104, "Wheat", 1500, 1), (123, "Groundnut", 750, 1)]
SEASONS = [("2024A", "Season A 2024", "2023-09-01", "2024-02-29"),
           ("2024B", "Season B 2024", "2024-03-01", "2024-06-30"),
           ("2024C", "Season C 2024", "2024-07-01", "2024-08-31")]
SEASON_FACTOR = {"2024A": 1.0, "2024B": 0.9, "2024C": 0.12}


def _province(district_id):
    return PROVINCES[district_id // 10]


class DemoDatabase(Database):
    demo = True

    def __init__(self):
        super().__init__()
        rnd = random.Random(2024)
        self.cube = {}   # (season, crop_id, district_id) -> dict(prod_kg, area_ha, records, yield)
        dist_factor = {d: rnd.uniform(0.4, 1.6) * (0.25 if d < 20 else 1.0) for d in DISTRICTS}
        for code, *_ in SEASONS:
            for cid, _name, y, idx in CROPS:
                for d in DISTRICTS:
                    area = idx * 900 * dist_factor[d] * SEASON_FACTOR[code] * rnd.uniform(0.5, 1.5)
                    yld = y * rnd.uniform(0.7, 1.3)
                    self.cube[(code, cid, d)] = dict(area=area, yld=yld, prod=area * yld,
                                                     rec=max(0, int(area / 120)))
        now = datetime.now(timezone.utc)
        self.users = {}
        for i, (u, name, role, pw) in enumerate([
                ("admin", "System Administrator", "ADMINISTRATOR", "Admin#2026"),
                ("officer", "Data Officer Demo", "DATA_OFFICER", "Officer#2026"),
                ("viewer", "General User Demo", "GENERAL_USER", "Viewer#2026")], start=1):
            self.users[u] = dict(user_id=i, username=u, full_name=name, email=f"{u}@agriinsight.rw",
                                 password_hash=hash_password(pw), role_code=role, is_active="Y",
                                 failed_logins=0, last_login_at=None, created_at=(now - timedelta(days=30)).isoformat())
        self.farmers = 0
        self.models = [dict(model_id=1, version_label="demo-formula", algorithm="demo formula", trained_at=None,
                            training_rows=0, mae=1916.0, rmse=3968.0, r2=0.424,
                            artifact_path="notebooks/models/demo.joblib", is_active="Y",
                            notes="Demo mode: no real model.", created_by="AGRI", feature_count=12)]
        self.predictions = []

    # ----------------------------------------------------------- plumbing
    def open(self):
        pass

    def close(self):
        pass

    def _actor(self, username, name):
        if username is None:
            return None
        u = self.users.get(username)
        if not u or u["is_active"] != "Y":
            raise AppDbError(20100, f"Unknown or inactive user: {username}")
        need = NEED.get(name, "GENERAL_USER")
        if LEVEL[u["role_code"]] < LEVEL[need]:
            raise AppDbError(20101, f"Access denied: this needs the role {need}")
        return u

    def _season(self, code):
        return (code or SEASONS[0][0]).upper()

    def _cells(self, season=None, crop_id=None, district_id=None):
        for (s, c, d), v in self.cube.items():
            if (season is None or s == season) and (crop_id is None or c == crop_id) \
                    and (district_id is None or d == district_id):
                yield s, c, d, v

    # ----------------------------------------------------------- SQL used by the API
    def query(self, username, sql, params=None):
        u = self._actor(username, "SQL")
        if "CURRENT_ACTOR" in sql:
            return [{"username": u["username"], "role": u["role_code"]}]
        if "FROM dual" in sql:
            return [{"ok": 1}]
        if "FROM CROP" in sql:
            return [{"crop_id": c, "crop_name": n} for c, n, *_ in sorted(CROPS, key=lambda x: x[1])]
        if "FROM DISTRICT" in sql:
            return [{"district_id": d, "district_name": n, "province_name": _province(d)} for d, n in DISTRICTS.items()]
        if "FROM AGRI_SEASON" in sql:
            return [{"season_id": i, "season_code": c, "season_name": n, "start_date": s, "end_date": e}
                    for i, (c, n, s, e) in enumerate(SEASONS, start=1)]
        if "FROM APP_ROLE" in sql:
            return [{"role_code": "GENERAL_USER", "role_name": "General User", "role_level": 1},
                    {"role_code": "DATA_OFFICER", "role_name": "Data Officer", "role_level": 2},
                    {"role_code": "ADMINISTRATOR", "role_name": "Administrator", "role_level": 3}]
        return []

    # ----------------------------------------------------------- package functions
    def report(self, username, function, args):
        self._actor(username, function)
        f = function.split(".")[-1]
        crop_name = {c: n for c, n, *_ in CROPS}

        if f == "GET_LOGIN_INFO":
            u = self.users.get(args[0].lower())
            return [dict(u)] if u else []

        if f == "KPIS":
            s = self._season(args[0])
            codes = [x[0] for x in SEASONS]
            prev = codes[codes.index(s) - 1] if codes.index(s) > 0 else None

            def agg(code):
                if not code:
                    return None, None, None
                cells = list(self._cells(code))
                return (sum(v["prod"] for *_, v in cells), sum(v["area"] for *_, v in cells) * 0.55,
                        1_350_000 * SEASON_FACTOR[code] ** 0.3)
            p, a, h = agg(s)
            pp, pa, ph = agg(prev)
            return [{"season_code": s, "prev_season_code": prev, "est_production_kg": round(p),
                     "prev_est_production_kg": round(pp) if pp else None, "est_area_ha": round(a),
                     "prev_est_area_ha": round(pa) if pa else None, "est_households": round(h),
                     "prev_est_households": round(ph) if ph else None, "sample_households": 8400,
                     "production_records": sum(v["rec"] for *_, v in self._cells(s)),
                     "districts_covered": 30, "districts_total": 30}]

        if f == "INDICATORS":
            s = self._season(args[0])
            k = {"2024A": 0, "2024B": -3, "2024C": 6}[s]
            return [{"indicator_code": c, "indicator_name": n, "pct": v + k, "base_records": 21000}
                    for c, n, v in [("IMPROVED_SEEDS", "Improved seeds", 31.4),
                                    ("INORGANIC_FERTILIZER", "Inorganic fertilizer", 38.2),
                                    ("ORGANIC_FERTILIZER", "Organic fertilizer", 71.5),
                                    ("IRRIGATED", "Irrigated plots", 4.6),
                                    ("ANTI_EROSION", "Anti-erosion measures", 62.0)]]

        if f == "TOP_CROPS":
            s = self._season(args[0])
            tot = {}
            for _s, c, _d, v in self._cells(s):
                tot[c] = tot.get(c, 0) + v["prod"]
            allk = sum(tot.values())
            out = [{"crop_id": c, "crop_name": crop_name[c], "season_code": s, "est_production_kg": round(t),
                    "share_pct": round(100 * t / allk, 1), "production_records": 900,
                    "median_yield_kg_ha": round(t / sum(v["area"] for *_, v in self._cells(s, c)), 1)}
                   for c, t in tot.items()]
            return sorted(out, key=lambda r: -r["est_production_kg"])[: int(args[1] or 10)]

        if f == "CROP_TREND":
            big = [r["crop_id"] for r in self.report(None, "X.TOP_CROPS", [None, args[0] or 3])]
            out = []
            for code, _n, start, _e in SEASONS:
                for c in big:
                    out.append({"season_code": code, "season_start": start, "crop_id": c, "crop_name": crop_name[c],
                                "est_production_kg": round(sum(v["prod"] for *_, v in self._cells(code, c))),
                                "median_yield_kg_ha": None})
            return out

        if f in ("DISTRICT_MAP", "AREA_VS_HARVEST"):
            if f == "DISTRICT_MAP":
                s, crop = self._season(args[0]), args[1]
            else:
                crop, s = args[0], self._season(args[1])
            per = {}
            for _s, _c, d, v in self._cells(s, crop):
                a = per.setdefault(d, dict(prod=0, area=0, rec=0))
                a["prod"] += v["prod"]
                a["area"] += v["area"]
                a["rec"] += v["rec"]
            allk = sum(a["prod"] for a in per.values()) or 1
            out = [{"district_id": d, "district_name": DISTRICTS[d], "province_name": _province(d), "season_code": s,
                    "est_production_kg": round(a["prod"]), "share_pct": round(100 * a["prod"] / allk, 1),
                    "area_weighted_yield_kg_ha": round(a["prod"] / a["area"], 1) if a["area"] else None,
                    "production_records": a["rec"], "est_area_ha": round(a["area"]),
                    "sample_area_ha": round(a["area"] / 400, 3), "sample_harvest_kg": round(a["prod"] / 400)}
                   for d, a in per.items()]
            return sorted(out, key=lambda r: -r["est_production_kg"])

        if f == "TOP_DISTRICTS_BY_YIELD":
            crop, s, n = args[0], self._season(args[1]), int(args[2] or 10)
            rows = sorted(((v["yld"], d, v) for _s, _c, d, v in self._cells(s, crop) if v["rec"] >= 5), reverse=True)
            return [{"yield_rank": i, "district_id": d, "district_name": DISTRICTS[d], "province_name": _province(d),
                     "crop_name": crop_name.get(crop), "season_code": s, "records_with_yield": v["rec"],
                     "area_weighted_yield_kg_ha": round(y, 1), "median_yield_kg_ha": round(y * 0.92, 1),
                     "mean_yield_kg_ha": round(y * 1.08, 1)} for i, (y, d, v) in enumerate(rows[:n], start=1)]

        if f == "PRODUCTION_TREND":
            crop = args[0]
            return [{"season_code": code, "season_start": start,
                     "production_records": sum(v["rec"] for *_, v in self._cells(code, crop)),
                     "sample_area_ha": None, "sample_harvest_kg": None,
                     "est_production_kg": round(sum(v["prod"] for *_, v in self._cells(code, crop))),
                     "area_weighted_yield_kg_ha": round(sum(v["prod"] for *_, v in self._cells(code, crop))
                                                        / sum(v["area"] for *_, v in self._cells(code, crop)), 1)}
                    for code, _n, start, _e in SEASONS]

        if f == "PRODUCTION_CHANGE":
            a, b, crop = self._season(args[0]), self._season(args[1]), args[2]
            out = []
            for c, n, *_ in CROPS:
                if crop and c != crop:
                    continue
                pa = sum(v["prod"] for *_, v in self._cells(a, c))
                pb = sum(v["prod"] for *_, v in self._cells(b, c))
                out.append({"crop_id": c, "crop_name": n, "harvest_kg_from": round(pa / 400), "harvest_kg_to": round(pb / 400),
                            "change_kg": round((pb - pa) / 400), "change_pct": round(100 * (pb - pa) / pa, 1),
                            "est_production_kg_from": round(pa), "est_production_kg_to": round(pb),
                            "est_change_pct": round(100 * (pb - pa) / pa, 1)})
            return sorted(out, key=lambda r: -(r["est_production_kg_from"] + r["est_production_kg_to"]))

        if f == "AVERAGE_YIELD":
            crop, s = args[0], (args[1] or "").upper() or None
            base = next(y for c, _n, y, _i in CROPS if c == crop)
            return [{"crop_id": crop, "crop_name": crop_name[crop], "season": s or "ALL", "records_with_yield": 2400,
                     "mean_yield_kg_ha": round(base * 1.12, 1), "median_yield_kg_ha": round(base, 1),
                     "area_weighted_yield_kg_ha": round(base * 0.95, 1), "p25_yield_kg_ha": round(base * 0.55, 1),
                     "p75_yield_kg_ha": round(base * 1.5, 1)}]

        if f == "PRACTICE_EFFECT":
            base = next(y for c, _n, y, _i in CROPS if c == args[0])
            return [{"inorganic_fertilizer": fz, "irrigated": ir, "records_with_yield": n,
                     "median_yield_kg_ha": round(base * m, 1), "mean_yield_kg_ha": round(base * m * 1.1, 1),
                     "area_weighted_yield_kg_ha": round(base * m * 0.97, 1)}
                    for fz, ir, m, n in [("N", "N", 0.85, 1400), ("N", "Y", 1.05, 60),
                                         ("Y", "N", 1.25, 900), ("Y", "Y", 1.45, 45)]]

        if f == "YIELD_CONTEXT":
            crop, d = args[0], args[1]
            base = next(y for c, _n, y, _i in CROPS if c == crop)
            dv = self.cube[("2024A", crop, d)]["yld"]
            return [{"level_name": "DISTRICT", "records_with_yield": 80, "median_yield_kg_ha": round(dv, 1),
                     "area_weighted_yield_kg_ha": round(dv * 0.97, 1), "pct_with_fertilizer": 41.0, "pct_irrigated": 3.2},
                    {"level_name": "PROVINCE", "records_with_yield": 520, "median_yield_kg_ha": round(base * 1.03, 1),
                     "area_weighted_yield_kg_ha": round(base, 1), "pct_with_fertilizer": 37.5, "pct_irrigated": 4.1},
                    {"level_name": "NATIONAL", "records_with_yield": 2400, "median_yield_kg_ha": round(base, 1),
                     "area_weighted_yield_kg_ha": round(base * 0.96, 1), "pct_with_fertilizer": 38.2, "pct_irrigated": 4.6}]

        if f == "SEARCH_PRODUCTION":
            district, crop, s, limit = args
            rnd = random.Random(f"{district}{crop}{s}")
            out = []
            for i in range(min(int(limit or 100), 60)):
                d = district or rnd.choice(list(DISTRICTS))
                c = crop or rnd.choice(CROPS)[0]
                area = round(rnd.uniform(0.02, 0.6), 3)
                yld = next(y for cc, _n, y, _i in CROPS if cc == c) * rnd.uniform(0.5, 1.5)
                out.append({"production_id": 100000 + i, "season_code": (s or "2024A").upper(),
                            "province_name": _province(d), "district_name": DISTRICTS[d],
                            "farmer_code": f"FRM-{rnd.randint(100000, 999999)}", "plot_code": f"PLT-{rnd.randint(1000, 9999)}",
                            "crop_name": crop_name[c], "plot_area_ha": area, "area_share_pct": 100,
                            "cultivated_area_ha": area, "total_harvest_kg": round(area * yld, 1),
                            "harvest_status": "HARVESTED", "yield_kg_ha": round(yld, 1),
                            "inorganic_fertilizer_used": rnd.choice("YN"), "irrigated": rnd.choice("NNNNY"),
                            "is_yield_outlier": "N"})
            return out

        if f == "DQ_SUMMARY":
            return [{"rule_code": "YIELD_OUTLIER", "severity": "WARNING", "table_name": "PRODUCTION_RECORD",
                     "open_issues": 412, "last_detected": "2026-12-01T10:00:00"},
                    {"rule_code": "HARVEST_MISSING", "severity": "INFO", "table_name": "PRODUCTION_RECORD",
                     "open_issues": 1290, "last_detected": "2026-12-01T10:00:00"},
                    {"rule_code": "NEGATIVE_QUANTITY", "severity": "ERROR", "table_name": "PRACTICE_INPUT",
                     "open_issues": 5, "last_detected": "2026-12-01T10:00:00"}]

        if f == "LOAD_HISTORY":
            return [{"run_id": 2, "source_load_id": 2, "status": "SUCCESS", "started_at": "2026-12-01T09:58:00",
                     "finished_at": "2026-12-01T10:02:10", "started_by": "admin", "rows_merged": 196421, "message": None},
                    {"run_id": 1, "source_load_id": 1, "status": "FAILED", "started_at": "2026-11-28T15:20:00",
                     "finished_at": "2026-11-28T15:20:30", "started_by": "admin", "rows_merged": 0,
                     "message": "Batch was not VERIFIED"}]

        if f == "LIST_USERS":
            names = {"GENERAL_USER": "General User", "DATA_OFFICER": "Data Officer", "ADMINISTRATOR": "Administrator"}
            return [{k: u.get(k) for k in ("user_id", "username", "full_name", "email", "role_code", "is_active",
                                            "failed_logins", "last_login_at", "created_at")}
                    | {"role_name": names[u["role_code"]]} for u in sorted(self.users.values(), key=lambda x: x["username"])]

        if f in ("MY_PREDICTIONS", "PREDICTION_HISTORY"):
            me = self.users[username]["user_id"]
            return [p for p in reversed(self.predictions) if p["requested_by"] == me][: int(args[0] or 50) if args else 50]
        if f == "MODEL_VERSIONS":
            return [dict(m, predictions=sum(p["model_id"] == m["model_id"] for p in self.predictions)) for m in self.models]
        if f == "AUDIT_TRAIL":
            return []
        return []

    def proc_with_out(self, username, procedure, args, out_types):
        self._actor(username, procedure)
        if procedure in ("AGRI_SEC_PKG.REGISTER_USER", "AGRI_SEC_PKG.CREATE_USER"):
            name = args[0].lower()
            if name in self.users or (args[2] and any(u.get("email") == args[2] for u in self.users.values())):
                raise AppDbError(20103, "Username or e-mail is already registered")
            role = args[4] if procedure.endswith("CREATE_USER") else "GENERAL_USER"
            if role not in LEVEL:
                raise AppDbError(20102, f"Unknown role: {role}")
            uid = max(u["user_id"] for u in self.users.values()) + 1
            self.users[name] = dict(user_id=uid, username=name, full_name=args[1], email=args[2],
                                    password_hash=args[3], role_code=role, is_active="Y", failed_logins=0,
                                    last_login_at=None, created_at=datetime.now(timezone.utc).isoformat())
            return [uid]
        if procedure == "AGRI_ML_PKG.RECORD_PREDICTION":
            (crop, district, season, area, seed, inorg, org, pest, irr, yld, input_json, model_id) = args
            if not any(m["model_id"] == model_id and m["is_active"] == "Y" for m in self.models):
                raise AppDbError(20405, "No active model version: an administrator must activate one (rule 18)")
            if input_json and ("YIELD" in input_json.upper() or "HARVEST" in input_json.upper()):
                raise AppDbError(20408, "Prediction inputs must not include harvest or yield values (rule 17)")
            rng = json.loads(input_json).get("range_kg_ha", {}) if input_json else {}
            pid = len(self.predictions) + 1
            names = {c: n for c, n, *_ in CROPS}
            self.predictions.append(dict(
                prediction_id=pid, prediction_date=datetime.now(timezone.utc).isoformat(), crop_name=names.get(crop),
                district_name=DISTRICTS.get(district), season_letter=season, area_ha=area, seed_type_code=seed,
                inorganic_fertilizer=inorg, organic_fertilizer=org, pesticide=pest, irrigated=irr,
                predicted_yield_kg_ha=yld, predicted_production_kg=round(yld * area, 2),
                low_kg_ha=rng.get("low"), high_kg_ha=rng.get("high"), model_version="demo-formula",
                model_id=model_id, requested_by=self.users[username]["user_id"]))
            return [pid]
        if procedure == "AGRI_DATA_PKG.REGISTER_FARMER":
            self.farmers += 1
            return [900000 + self.farmers, f"FRM-W{self.farmers:06d}"]
        return [None for _ in out_types]

    def scalar(self, username, function, args, return_type=None):
        self._actor(username, function)
        if function.endswith("ACTIVE_MODEL_ID"):
            return next((m["model_id"] for m in self.models if m["is_active"] == "Y"), None)
        return None

    def proc(self, username, procedure, args):
        self._actor(username, procedure)
        f = procedure.split(".")[-1]
        if f == "RECORD_LOGIN":
            u = self.users.get(args[0].lower())
            if u and args[1] == "Y":
                u["last_login_at"] = datetime.now(timezone.utc).isoformat()
                u["failed_logins"] = 0
            elif u:
                u["failed_logins"] += 1
        elif f == "SET_PASSWORD_HASH":
            self._user(args[0])["password_hash"] = args[1]
        elif f == "CHANGE_ROLE":
            if args[1] not in LEVEL:
                raise AppDbError(20102, f"Unknown role: {args[1]}")
            self._user(args[0])["role_code"] = args[1]
        elif f == "ACTIVATE_MODEL":
            if not any(m["model_id"] == args[0] for m in self.models):
                raise AppDbError(20403, f"Model not found: {args[0]}")
            for m in self.models:
                m["is_active"] = "Y" if m["model_id"] == args[0] else "N"
        elif f == "SET_ACTIVE":
            self._user(args[0])["is_active"] = args[1]

    def _user(self, name):
        u = self.users.get(name.lower())
        if not u:
            raise AppDbError(20105, f"User not found: {name}")
        return u
