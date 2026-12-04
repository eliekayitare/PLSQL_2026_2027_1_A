"""Phase 7 Part A: checks that the LLM key in .env works. Run: python python/test_llm.py"""
import os, json, urllib.request, urllib.error
from dotenv import load_dotenv

load_dotenv()
key = os.getenv("LLM_API_KEY", "").strip()
model = os.getenv("LLM_MODEL", "gemini-2.5-flash").strip()
print("Provider:", os.getenv("LLM_PROVIDER"), "| Model:", model, "| Key length:", len(key), "| Key starts with:", key[:2])

url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
body = json.dumps({"contents": [{"parts": [{"text": "Reply with exactly: LLM OK"}]}]}).encode()
req = urllib.request.Request(url, data=body, headers={
    "Content-Type": "application/json", "x-goog-api-key": key})
try:
    with urllib.request.urlopen(req, timeout=60) as r:
        data = json.load(r)
    print("Answer:", data["candidates"][0]["content"]["parts"][0]["text"].strip())
except urllib.error.HTTPError as e:
    print("HTTP error", e.code)
    print(e.read().decode()[:600])
