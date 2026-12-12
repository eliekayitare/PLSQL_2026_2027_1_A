"""Chat client for the AI chatbot. Two FREE options, chosen by environment variables:

1) LOCAL (default): Ollama on this computer. No account, nothing leaves the laptop. Slower.
       ollama pull qwen2.5-coder:3b            (optional: $env:OLLAMA_MODEL = "...")

2) FAST CLOUD (free tier): any OpenAI-compatible service, for example Groq (fast, free key from console.groq.com):
       $env:AI_API_KEY  = "gsk_..."
       $env:AI_BASE_URL = "https://api.groq.com/openai/v1"
       $env:AI_MODEL    = "llama-3.3-70b-versatile"     (pick any model listed in the Groq console)
   Needs internet. Your question and the returned rows (approved views only, public data) are sent to that service.
"""
import json
import os
import re
import urllib.error
import urllib.request


class LLMUnavailable(Exception):
    """The AI service is not running, not reachable, refused the key, or did not answer in time."""


def provider():
    return "openai" if os.environ.get("AI_API_KEY", "").strip() else "ollama"


def model_name():
    if provider() == "openai":
        return os.environ.get("AI_MODEL", "llama-3.3-70b-versatile")
    return os.environ.get("OLLAMA_MODEL", "qwen2.5-coder:3b")


def _strip_thinking(text):
    return re.sub(r"<think>.*?</think>", "", text or "", flags=re.DOTALL).strip()


def _ollama(system, messages, max_tokens, temperature, json_schema, timeout):
    base = os.environ.get("OLLAMA_URL", "http://127.0.0.1:11434").rstrip("/")
    payload = {"model": model_name(), "stream": False, "keep_alive": "30m",
               "messages": [{"role": "system", "content": system}] + messages,
               "options": {"temperature": temperature, "num_predict": max_tokens}}
    if json_schema:
        payload["format"] = json_schema
    req = urllib.request.Request(base + "/api/chat", data=json.dumps(payload).encode("utf-8"),
                                 headers={"content-type": "application/json"})
    try:
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))   # never via a proxy
        with opener.open(req, timeout=timeout) as resp:
            data = json.load(resp)
    except urllib.error.HTTPError as exc:
        if exc.code == 404:
            raise LLMUnavailable(f"the model '{model_name()}' is not installed (run: ollama pull {model_name()})")
        raise LLMUnavailable(f"Ollama returned error {exc.code}")
    except (urllib.error.URLError, TimeoutError, OSError) as exc:
        reason = getattr(exc, "reason", exc)
        raise LLMUnavailable(f"Ollama did not answer in time or could not be reached [{type(reason).__name__}: {reason}]")
    return (data.get("message") or {}).get("content", "")


def _openai_compatible(system, messages, max_tokens, temperature, json_schema, timeout):
    base = os.environ.get("AI_BASE_URL", "https://api.groq.com/openai/v1").rstrip("/")
    model = model_name()
    base_payload = {"model": model, "temperature": temperature,
                    # thinking models spend part of the budget on hidden reasoning, so leave room
                    "max_tokens": max(max_tokens, 1500),
                    "messages": [{"role": "system", "content": system}] + messages}
    full = dict(base_payload)
    if json_schema:
        full["response_format"] = {"type": "json_object"}        # the prompt asks for JSON
    if "gpt-oss" in model:
        full["reasoning_effort"] = "low"                          # short reasoning = fast answers
    headers = {"content-type": "application/json", "User-Agent": "retail-project/1.0",
               "Authorization": "Bearer " + os.environ["AI_API_KEY"].strip()}

    def post(payload):
        req = urllib.request.Request(base + "/chat/completions", data=json.dumps(payload).encode("utf-8"),
                                     headers=headers)
        with urllib.request.urlopen(req, timeout=min(timeout, 60)) as resp:
            return json.load(resp)

    try:
        try:
            data = post(full)
        except urllib.error.HTTPError as exc:
            if exc.code == 400 and full != base_payload:          # an optional setting was not accepted
                data = post(base_payload)
            else:
                raise
    except urllib.error.HTTPError as exc:
        detail = ""
        try:
            detail = json.loads(exc.read().decode("utf-8", "replace")).get("error", {}).get("message", "")[:160]
        except Exception:
            pass
        if exc.code in (401, 403):
            raise LLMUnavailable("the API key was refused (check AI_API_KEY)")
        if exc.code == 429:
            raise LLMUnavailable("the free limit was reached; wait a minute and try again")
        raise LLMUnavailable(f"the service rejected the request (error {exc.code}) for model '{model}': {detail}")
    except (urllib.error.URLError, TimeoutError, OSError) as exc:
        raise LLMUnavailable(f"the AI service could not be reached; check the internet [{getattr(exc, 'reason', exc)}]")
    return (data["choices"][0]["message"].get("content") or "")


def complete(system, messages, max_tokens=700, temperature=0, json_schema=None, timeout=240):
    """Send one chat request and return the reply text."""
    fn = _openai_compatible if provider() == "openai" else _ollama
    return _strip_thinking(fn(system, messages, max_tokens, temperature, json_schema, timeout))