# =====================================================
# Metro Bike Share: "Ask the data" chatbox
# Run with:  streamlit run app_ask.py
#
# How it works (simple):
#  1. The app connects to Oracle as AI_READER. That user can ONLY read
#     the v_ai_* views (it cannot see tables and cannot change anything).
#  2. The app reads those views (small summary tables).
#  3. The AI gets the question + those summary tables and must answer ONLY
#     from them. If the answer is not there, it must say it has no data.
# The AI never writes SQL and never touches the database.
# =====================================================

import os

import oracledb
import streamlit as st
from openai import OpenAI
from google import genai
from google.genai import types

# The views the AI may read: (name, what it contains, sort the rows by the first column?)
VIEWS = [
    ("v_ai_overview",         "Totals for the whole data: trips, dates, revenue, average fare, stations, bikes", False),
    ("v_ai_monthly",          "Trips and revenue for each month", True),
    ("v_ai_daily",            "Trips and revenue for each day, with the weekday", True),
    ("v_ai_weekday",          "Average trips per day for each day of the week", False),
    ("v_ai_hourly",           "Number of trips for each hour of the day (0 to 23)", True),
    ("v_ai_stations",         "The 30 busiest start stations with their coordinates", False),
    ("v_ai_routes",           "The 20 most used routes (start station to end station)", False),
    ("v_ai_pass_revenue",     "Trips, revenue, average fare and average minutes for each pass type", False),
    ("v_ai_bike_types",       "Standard versus electric bikes: trips, average minutes, average fare", False),
    ("v_ai_route_types",      "One Way versus Round Trip: trips and average minutes", False),
    ("v_ai_forecast",         "Predicted trips and revenue for the next days (two methods)", False),
    ("v_ai_prediction_error", "How accurate each prediction method was (smaller error is better)", False),
    ("v_ai_flags",            "How many trips are flagged for review, by type and status", False),
]

NO_DATA_ANSWER = ("I don't have that data. I can only answer from the views in this system "
                  "(trips, revenue, stations, routes, pass types, bike types and predictions).")

SYSTEM_PROMPT = f"""You are the assistant of the Metro Bike Share trip system.
Answer the user's question using ONLY the data below. The data comes from database views.
Rules:
1. Never invent numbers or facts. Use only the data below.
2. If the data below does not contain the answer, reply exactly: {NO_DATA_ANSWER}
3. Always say which view the answer comes from, like this: (source: v_ai_monthly).
4. Keep answers short (one to three sentences). Do simple calculations only when needed and show the numbers used.
5. Revenue and fares are calculated by this system from the pass type, the bike type and the trip duration. The trip data is from Metro Bike Share, Los Angeles, Q3 2026.

DATA:
"""


@st.cache_data(ttl=300, show_spinner=False)
def load_data(dsn, user, password):
    """Connect as the read-only user and read all v_ai_* views."""
    conn = oracledb.connect(user=user, password=password, dsn=dsn)
    try:
        cur = conn.cursor()
        cur.execute("SELECT USER FROM dual")
        connected_as = cur.fetchone()[0]
        tables = {}
        for name, description, sort_first in VIEWS:
            cur.execute("SELECT * FROM BIKESHARE." + name)
            columns = [c[0].lower() for c in cur.description]
            rows = cur.fetchall()
            if sort_first:
                rows = sorted(rows, key=lambda r: (r[0] is None, r[0]))
            tables[name] = (description, columns, rows)
        return connected_as, tables
    finally:
        conn.close()


def tables_to_text(tables):
    """Turn the views into plain text for the AI."""
    parts = []
    for name, (description, columns, rows) in tables.items():
        parts.append("VIEW " + name + ": " + description)
        parts.append(", ".join(columns))
        for row in rows:
            parts.append(", ".join("" if v is None else str(v) for v in row))
        parts.append("")
    return "\n".join(parts)


def ask_ai(provider, api_key, model, system_text, history):
    """Send the question to the AI and return its answer."""
    if provider == "Gemini":
        client = genai.Client(
            api_key=api_key,
            http_options={"api_version": "v1beta"},
        )
        contents = []
        for msg in history:
            role = "model" if msg["role"] == "assistant" else "user"
            contents.append(
                types.Content(
                    role=role,
                    parts=[types.Part.from_text(text=msg["content"])],
                )
            )
        reply = client.models.generate_content(
            model=model,
            contents=contents,
            config=types.GenerateContentConfig(
                system_instruction=system_text,
                temperature=0,
            ),
        )
        return reply.text or ""

    # Ollama (free, runs on your laptop) speaks the same language as OpenAI
    client = OpenAI(base_url="http://localhost:11434/v1", api_key="ollama")
    messages = [{"role": "system", "content": system_text}] + history
    reply = client.chat.completions.create(model=model, messages=messages, temperature=0)
    return reply.choices[0].message.content


# ------------------------------------------------ the page
st.set_page_config(page_title="Ask the data", layout="centered")
st.title("Metro Bike Share: ask the data")

with st.sidebar:
    st.header("Settings")
    provider = st.selectbox("AI provider", ["Gemini", "Ollama (local, free)"])
    if provider == "Gemini":
        api_key = st.text_input("Gemini API key", os.getenv("GEMINI_API_KEY", ""), type="password")
        model = st.text_input("Model", os.getenv("GEMINI_MODEL", "gemini-2.5-flash"))
    else:
        api_key = ""
        model = st.text_input("Model", "llama3.2:3b")
    st.header("Database")
    dsn = st.text_input("Oracle DSN", os.getenv("ORACLE_DSN", "localhost:1521/XEPDB1"))
    db_user = "ai_reader"
    st.text_input("Oracle user", db_user, disabled=True)
    db_password = st.text_input("Oracle password", os.getenv("AI_READER_PASSWORD", "AiReader_2026"), type="password")
    st.header("Try these")
    st.markdown("- What is the busiest hour of the day?\n"
                "- Which pass type brings the most revenue?\n"
                "- How many trips were taken in September?\n"
                "- Which method predicts demand better?\n"
                "- *Which station will win a prize next year?* (the AI must say it has no data)")

# connect and read the views
try:
    connected_as, tables = load_data(dsn, db_user, db_password)
except Exception as error:
    st.error("Could not connect to Oracle as AI_READER. Check the DSN and the password in the sidebar.\n\n" + str(error))
    st.stop()

st.caption("Connected to Oracle as **" + connected_as + "** (read-only: it can only SELECT the v_ai_* views).")
with st.expander("What data can the AI read?"):
    for name, (description, columns, rows) in tables.items():
        st.write("**" + name + "** (" + str(len(rows)) + " rows): " + description)

system_text = SYSTEM_PROMPT + tables_to_text(tables)

if "messages" not in st.session_state:
    st.session_state.messages = []

if st.sidebar.button("Clear chat"):
    st.session_state.messages = []
    st.rerun()

for message in st.session_state.messages:
    with st.chat_message(message["role"]):
        st.markdown(message["content"])

question = st.chat_input("Ask a question about the bike trips...")
if question:
    st.session_state.messages.append({"role": "user", "content": question})
    with st.chat_message("assistant"):
     if provider == "Gemini" and not api_key:
         answer = "Please paste your Gemini API key in the sidebar first."
     else:
         try:
             with st.spinner("Thinking..."):
                    answer = ask_ai(
                        provider,
                        api_key,
                        model,
                        system_text,
                        [{"role": "user", "content": question}],
                    )
         except Exception as error:
             answer = f"The AI could not answer: {type(error).__name__}: {error}"
     st.markdown(answer)