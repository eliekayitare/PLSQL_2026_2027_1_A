"""Tests for the dashboard endpoints, ChartBot and the website files (no Oracle, no Ollama needed).

Run:  python -m pytest -q
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app import chatbot  # noqa: E402
from app.demo_db import DemoDatabase  # noqa: E402
from app.main import app, get_db  # noqa: E402

demo = DemoDatabase()


@pytest.fixture()
def client():
    app.dependency_overrides[get_db] = lambda: demo
    chatbot._ref_cache.update(at=0.0, data=None)
    chatbot._ollama_down.update(until=0.0, noted=False)
    yield TestClient(app)
    app.dependency_overrides.clear()


def login(client, user, pw):
    r = client.post("/auth/token", data={"username": user, "password": pw})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


def test_dashboard_endpoints(client):
    h = login(client, "viewer", "Viewer#2026")
    k = client.get("/dashboard/kpis", headers=h, params={"season": "2024B"}).json()
    assert k["season_code"] == "2024B" and k["prev_season_code"] == "2024A" and k["est_production_kg"] > 0
    assert len(client.get("/dashboard/indicators", headers=h).json()) == 5
    top = client.get("/dashboard/top-crops", headers=h, params={"top_n": 3}).json()
    assert len(top) == 3 and top[0]["est_production_kg"] >= top[1]["est_production_kg"]
    m = client.get("/dashboard/district-map", headers=h, params={"crop_id": 101}).json()
    assert len(m) == 30 and abs(sum(r["share_pct"] for r in m) - 100) < 1
    assert client.get("/dashboard/crop-trend", headers=h).status_code == 200


def test_roles_are_enforced(client):
    viewer = login(client, "viewer", "Viewer#2026")
    officer = login(client, "officer", "Officer#2026")
    admin = login(client, "admin", "Admin#2026")
    assert client.get("/dq/summary", headers=viewer).status_code == 403
    assert client.get("/dq/summary", headers=officer).status_code == 200
    assert client.get("/admin/users", headers=officer).status_code == 403
    users = client.get("/admin/users", headers=admin).json()
    assert {"admin", "officer", "viewer"} <= {u["username"] for u in users}
    assert all("password_hash" not in u for u in users)


def test_register_then_login(client):
    r = client.post("/auth/register", json={"username": "newuser", "full_name": "New User", "password": "Secret#123"})
    assert r.status_code == 201 and r.json()["role"] == "GENERAL_USER"
    assert client.post("/auth/register", json={"username": "newuser", "full_name": "X Y", "password": "Secret#123"}).status_code == 409
    login(client, "newuser", "Secret#123")


@pytest.mark.parametrize("question,intent,crop", [
    ("Show me maize production by district", "production_by_district", "Maize"),
    ("Top crops in 2024A", "top_crops", None),
    ("Does fertilizer improve beans yield?", "practice_effect", "Bush bean"),
    ("Which districts have the best cassava yield in season B", "yield_by_district", "Cassava"),
    ("Compare maize production 2024A and 2024B", "production_change", "Maize"),
    ("Potato production trend", "production_trend", "Irish potato"),
    ("average yield of sorghum", "average_yield", "Sorghum"),
    ("maize yield in Huye compared with the national average", "district_vs_national", "Maize"),
    ("hello", "help", None),
])
def test_rule_plans(question, intent, crop):
    refs = chatbot.load_refs(demo, "viewer")
    plan = chatbot.plan_with_rules(question, [], refs)
    assert plan["intent"] == intent
    assert plan["crop"] == crop


def test_follow_up_keeps_the_crop():
    refs = chatbot.load_refs(demo, "viewer")
    plan = chatbot.plan_with_rules("and the trend over time?", [{"role": "user", "content": "maize by district"}], refs)
    assert plan["intent"] == "production_trend" and plan["crop"] == "Maize"


def test_every_intent_runs(client):
    refs = chatbot.load_refs(demo, "viewer")
    for intent in chatbot.INTENTS:
        plan = {"intent": intent, "crop": "Maize", "district": "Huye", "season": "2024A",
                "season_from": "2024A", "season_to": "2024B"}
        out = chatbot.run_plan(demo, "viewer", plan, refs)
        assert out["reply"]
        if intent not in ("help", "predict_yield"):     # predict_yield needs a model: see test_predictions.py
            assert out["chart"]["labels"], intent
            assert len(out["chart"]["labels"]) == len(out["chart"]["datasets"][0]["data"])


def test_chat_endpoint_without_ollama(client, monkeypatch):
    monkeypatch.setattr(chatbot, "ollama_available", lambda: False)
    h = login(client, "viewer", "Viewer#2026")
    r = client.post("/chat", headers=h, json={"message": "Show me maize production by district"})
    body = r.json()
    assert r.status_code == 200 and body["source"] == "rules" and body["chart"]["type"] == "bar"
    assert "%" in body["reply"]


def test_chat_endpoint_with_ollama(client, monkeypatch):
    calls = []

    def fake_ollama(messages, fmt=None, temperature=0.0):
        calls.append(fmt)
        if fmt is not None:   # planning call: must return JSON that fits the schema
            return json.dumps({"intent": "yield_by_district", "crop": "Maize", "district": None,
                               "season": "2024A", "season_from": None, "season_to": None})
        return "Karongi leads maize yields in 2024A."
    monkeypatch.setattr(chatbot, "ollama_available", lambda: True)
    monkeypatch.setattr(chatbot, "_ollama_chat", fake_ollama)
    h = login(client, "viewer", "Viewer#2026")
    body = client.post("/chat", headers=h, json={"message": "where is maize yield best?"}).json()
    assert body["source"] == "ollama" and body["plan"]["intent"] == "yield_by_district"
    assert body["reply"] == "Karongi leads maize yields in 2024A."
    assert calls[0] == chatbot.PLAN_SCHEMA and calls[1] is None


def test_chat_falls_back_when_ollama_fails(client, monkeypatch):
    def broken(*a, **k):
        raise ConnectionError("no server")
    monkeypatch.setattr(chatbot, "ollama_available", lambda: True)
    monkeypatch.setattr(chatbot, "_ollama_chat", broken)
    h = login(client, "viewer", "Viewer#2026")
    body = client.post("/chat", headers=h, json={"message": "Top crops in 2024B"}).json()
    assert body["source"] == "rules" and "note" in body and body["plan"]["intent"] == "top_crops"


def test_chat_needs_login(client):
    assert client.post("/chat", json={"message": "hi"}).status_code == 401


def test_website_is_served(client):
    for path in ("/ui/login.html", "/ui/register.html", "/ui/index.html", "/ui/js/app.js",
                 "/ui/vendor/boxicons/boxicons.min.css", "/ui/js/rwanda-districts.js"):
        assert client.get(path).status_code == 200, path
    assert client.get("/", follow_redirects=False).status_code in (302, 307)


def test_no_long_dashes_or_emoji_in_website():
    root = Path(__file__).resolve().parents[1] / "frontend"
    bad = []
    for f in list(root.rglob("*.html")) + list(root.rglob("*.css")) + [p for p in root.rglob("*.js") if "vendor" not in p.parts]:
        text = f.read_text(encoding="utf-8")
        for ch in ("\u2014", "\u2013"):
            if ch in text:
                bad.append(f"{f.name}: long dash")
        if any(0x1F300 <= ord(c) <= 0x1FAFF or 0x2600 <= ord(c) <= 0x27BF for c in text):
            bad.append(f"{f.name}: emoji")
    assert not bad, bad


# ----------------------------------------------------------------- the shared page shell stays fixed
# index.html is the shell every page uses. If this test fails, index.html was edited: put page
# content in js/pages.js and menu entries in MENU instead. Change the fingerprint only for a
# deliberate change to the shell itself.
SHELL_FINGERPRINT = "a4714632886378517b5b090b8f3c032927326fe9fa1dd395511eabe718c2222a"


def _shell_fingerprint():
    import hashlib
    raw = (Path(__file__).resolve().parents[1] / "frontend" / "index.html").read_bytes()
    return hashlib.sha256(raw.replace(b"\r\n", b"\n")).hexdigest()


def test_index_shell_is_unchanged():
    assert _shell_fingerprint() == SHELL_FINGERPRINT, \
        "frontend/index.html changed. Pages belong in js/pages.js and menu entries in MENU."


def test_index_has_no_page_links_or_content():
    html = (Path(__file__).resolve().parents[1] / "frontend" / "index.html").read_text(encoding="utf-8")
    assert '<nav class="nav" id="nav" aria-label="Main menu"></nav>' in html
    assert "data-page=" not in html and '<div class="page" id="page"></div>' in html


def test_every_menu_entry_has_a_page_and_back():
    import re
    js = (Path(__file__).resolve().parents[1] / "frontend" / "js" / "pages.js").read_text(encoding="utf-8")
    menu_block = js[js.index("const MENU = ["):js.index("];", js.index("const MENU = ["))]
    menu = re.findall(r'\["(\w+)",', menu_block)
    pages = re.findall(r"^  (\w+): \{$", js[js.index("const Pages = {"):], flags=re.M)
    assert menu and sorted(menu) == sorted(pages), (menu, pages)
    assert len(set(menu)) == len(menu)
