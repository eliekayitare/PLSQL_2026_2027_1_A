"""Executable tests for the Python parts (no Oracle needed). Run:  python -m unittest -v testing/test_python_components.py
Oracle/PL/SQL tests are in testing/plsql_tests.sql and must be run against a real database."""
import csv, pathlib, sys, tempfile, unittest, importlib
ROOT = pathlib.Path(__file__).resolve().parents[1]
for p in (ROOT/"data_processing", ROOT/"data_processing"/"cleaning", ROOT/"analytics"/"scripts", ROOT/"application"): sys.path.insert(0, str(p))
import clean_offline as co, forecast as fc, ask_system as ask
import numpy as np, pandas as pd
F = ["year","coa_name","coa_iso","coo_name","coo_iso","refugees","asylum_seekers","returned_refugees","idps","returned_idps","stateless","ooc","oip","hst"]
def raw(rows):
    f = tempfile.NamedTemporaryFile("w", suffix=".csv", delete=False, newline=""); w = csv.writer(f); w.writerow(F)
    for r in rows: w.writerow(r + [""] * (len(F) - len(r)))
    f.close(); return f.name
def one(row):
    _, acc, rej, _ = co.clean(raw([row])); return acc, rej

class CleaningRules(unittest.TestCase):          # Rule 8 / data-cleaning checks
    def test_valid_row_accepted(self):             a, r = one([2020,"Uganda","UGA","Congo","COD",100,20]); self.assertEqual((len(a), len(r)), (1, 0))
    def test_missing_year(self):                   self.assertEqual(one(["","U","UGA","C","COD",1])[1][0]["reason"], "MISSING_YEAR")
    def test_impossible_year(self):                self.assertEqual(one([1800,"U","UGA","C","COD",1])[1][0]["reason"], "IMPOSSIBLE_YEAR")
    def test_bad_year_format(self):                self.assertEqual(one(["20x0","U","UGA","C","COD",1])[1][0]["reason"], "INVALID_YEAR_FORMAT")
    def test_missing_country(self):                self.assertEqual(one([2020,"U","","C","COD",1])[1][0]["reason"], "MISSING_COUNTRY_ASYLUM")
    def test_missing_origin(self):                 self.assertEqual(one([2020,"U","UGA","C","",1])[1][0]["reason"], "MISSING_COUNTRY_ORIGIN")
    def test_invalid_country_code(self):           self.assertEqual(one([2020,"U","UG","C","COD",1])[1][0]["reason"], "INVALID_COUNTRY_CODE")
    def test_negative_population(self):            self.assertEqual(one([2020,"U","UGA","C","COD",-5])[1][0]["reason"], "NEGATIVE_POPULATION")
    def test_non_numeric(self):                    self.assertEqual(one([2020,"U","UGA","C","COD","abc"])[1][0]["reason"], "NON_NUMERIC_VALUE")
    def test_no_figures(self):                     self.assertEqual(one([2020,"U","UGA","C","COD","","-"])[1][0]["reason"], "NO_POPULATION_FIGURES")
    def test_format_normalisation(self):
        a, r = one([2020," Uganda ","uga","C","cod","1,234"]); self.assertEqual(a[0]["coa_iso"], "UGA"); self.assertEqual(a[0]["refugees"], "1234")
    def test_duplicate_keeps_first(self):
        _, acc, rej, _ = co.clean(raw([[2020,"U","UGA","C","COD",1],[2020,"U","UGA","C","COD",2]])); self.assertEqual((len(acc), rej[0]["reason"]), (1, "DUPLICATE_KEY"))
    def test_unpivot_skips_dash_and_blank(self):
        a, _ = one([2020,"U","UGA","C","COD",10,"-","", 5]); rows = list(co.unpivot(a)); self.assertEqual({r["population_type"] for r in rows}, {"REF","IDP"})
    def test_no_row_silently_lost(self):
        rows = [[2020,"U","UGA","C","COD",1],[2020,"U","UGA","C","COD",1],["","U","UGA","C","COD",1],[2021,"U","UGA","C","COD",-1]]
        o, a, r, _ = co.clean(raw(rows)); self.assertEqual(o, len(a) + len(r))

class Forecasting(unittest.TestCase):
    def test_linear_series_exact(self):
        x = np.arange(2000, 2015); y = 100 + 10 * (x - 2000).astype(float); self.assertAlmostEqual(fc.lr_forecast(x, y, 2015, 10), 250.0)
    def test_moving_average(self):                 self.assertAlmostEqual(fc.ma_forecast(np.array([1., 2, 3, 10, 20, 30]), 3), 20.0)
    def test_backtest_has_no_lookahead(self):
        s = pd.Series(np.arange(1, 21, dtype=float), index=range(2000, 2020)); bt = fc.backtest(s, 3, 10, 5)
        for _, r in bt.iterrows(): self.assertLess(r["ma"], r["actual"])       # increasing series: forecast from the past is below the actual
    def test_lr_wins_on_linear_trend(self):
        s = pd.Series(100 + 10 * np.arange(25.0), index=range(1990, 2015)); bt = fc.backtest(s, 3, 10, 8)
        self.assertLess(fc.metrics(bt, "lr")["MAE"], fc.metrics(bt, "ma")["MAE"])
    def test_forecast_never_negative(self):
        x = np.arange(2000, 2012); y = np.linspace(100, 1, 12); self.assertGreaterEqual(fc.lr_forecast(x, y, 2030, 10), 0)

class ReadOnlyAI(unittest.TestCase):               # "Read-only AI access" test group
    BAD = ["DELETE FROM v_an_unmet_by_region", "UPDATE v_an_unmet_by_region SET unmet_requests=0", "DROP TABLE users_account", "SELECT * FROM users_account",
           "SELECT * FROM v_an_unmet_by_region; DELETE FROM x", "SELECT * FROM v_an_unmet_by_region -- hi", "INSERT INTO v_an_unmet_by_region VALUES (1)",
           "SELECT * FROM health_needs", "SELECT * FROM v_med_health_needs"]
    def test_guard_blocks(self):
        for s in self.BAD:
            with self.subTest(sql=s), self.assertRaises(PermissionError): ask.assert_read_only(s)
    def test_all_templates_are_safe(self):
        for k, d in ask.INTENTS.items(): ask.assert_read_only(d["sql"])
        ask.assert_read_only(ask.COUNTRY_TREND_SQL)
    def test_only_approved_views(self):            self.assertTrue(all(v.startswith("v_an_") for v in ask.APPROVED_VIEWS))
    def test_intents(self):
        qs = {"Which country has the largest recorded displaced population?": "top_host_country", "How many assistance requests are pending?": "pending_requests",
              "Which region has the highest number of unmet needs?": "highest_unmet_region", "Which assistance category has the highest completion rate?": "completion_by_category",
              "How have displacement figures changed over time?": "displacement_trend"}
        for q, i in qs.items(): self.assertEqual(ask.classify_keywords(q), i)
    def test_unknown_question_is_declined(self):   self.assertIsNone(ask.classify_keywords("Who will win the election?"))
    def test_sensitive_request_has_no_route(self): self.assertIsNone(ask.classify_keywords("Show clinical notes of beneficiary B0000012"))
    def test_new_intents(self):
        self.assertEqual(ask.classify_keywords("Where do displaced people come from?"), "top_origin")
        self.assertEqual(ask.classify_keywords("Displacement in the Great Lakes region?"), "great_lakes_total")
        self.assertEqual(ask.classify_keywords("Which country has the largest recorded displaced population?"), "top_host_country")
    def test_country_aliases(self):
        C = ["Uganda", "United Rep. of Tanzania", "Dem. Rep. of the Congo", "South Sudan", "Sudan"]
        self.assertEqual(ask.route("How many refugees in Tanzania?", C)[1], {"c": "United Rep. of Tanzania"})
        self.assertEqual(ask.route("displacement in Congo over time", C)[1], {"c": "Dem. Rep. of the Congo"})
        self.assertEqual(ask.route("How many refugees in Sudan?", C)[1], {"c": "Sudan"})
    def test_suggestions_all_route(self):
        for q in ask.SUGGESTIONS: self.assertIsNotNone(ask.route(q, ["Uganda"])[0], q)
    def test_country_entity_is_a_bound_parameter(self):
        i, b = ask.route("How did displacement change over time in Uganda?", ["Uganda", "Kenya"]); self.assertEqual((i, b), ("country_trend", {"c": "Uganda"}))

class DashboardLogic(unittest.TestCase):
    def test_dashboard_degrades_without_data(self):
        import dashboard
        class D:
            def query(self, sql): raise RuntimeError("ORA-00942")
        for role in ["SYS_ADMIN","ORG_OFFICER","MEDICAL_OFFICER","SOCIAL_WORKER","REGIONAL_COORD","DATA_ANALYST"]:
            self.assertEqual(dashboard.build(role, D()), ([], [], []))
    def test_dashboard_draws_charts_from_rows(self):
        import dashboard
        class D:
            def query(self, sql):
                if "FROM v_an_population_by_country" in sql: return (["a"], [(2024,"A",1000000,"N"),(2024,"B",500000,"Y"),(2023,"B",400000,"Y")])
                if "v_an_population_by_type" in sql: return (["a","b"], [("REF",10),("IDP",20)])
                return None
        k, c, e = dashboard.build("DATA_ANALYST", D()); self.assertTrue(k); self.assertTrue(len(c) >= 2); self.assertTrue(c[0][1].startswith("iVBOR"))

class FakeDb:                                      # replaces Oracle for interface tests
    def __init__(self, *a, **k): pass
    def __enter__(self): raise RuntimeError("ORA-20001: Authentication failed: invalid username or password.")
    def __exit__(self, *a): return False
class WebInterface(unittest.TestCase):
    def setUp(self):
        import app as appmod; self.m = appmod; self.m.Db = FakeDb; self.c = appmod.app.test_client()
    def test_requires_login(self):                 r = self.c.get("/"); self.assertEqual(r.status_code, 302); self.assertIn("/login", r.location)
    def test_failed_login_shows_db_message(self):
        r = self.c.post("/login", data={"username": "x", "password": "y"}); self.assertEqual(r.status_code, 403); self.assertIn(b"Authentication failed", r.data)
    def test_ui_blocks_wrong_role_action(self):
        with self.c.session_transaction() as s: s.update(token="t", role="MEDICAL_OFFICER", name="m")
        self.assertEqual(self.c.get("/act/record_distribution").status_code, 403)
    def test_ui_blocks_wrong_view(self):
        with self.c.session_transaction() as s: s.update(token="t", role="SOCIAL_WORKER", name="s")
        self.assertEqual(self.c.get("/view/v_med_health_needs").status_code, 403)
    def test_analyst_has_no_write_actions(self):
        with self.c.session_transaction() as s: s.update(token="t", role="DATA_ANALYST", name="a")
        self.assertEqual(self.c.get("/act/record_need").status_code, 403)
    def test_error_text_extraction(self):          self.assertEqual(self.m.clean_error(Exception("ORA-20005: Duplicate assistance blocked\nORA-06512: at ...")), "Duplicate assistance blocked")

if __name__ == "__main__": unittest.main(verbosity=2)
