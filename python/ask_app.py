"""CCRS - Ask your system (web page).

    streamlit run python/ask_app.py

A chat page that answers questions in normal words using ONLY the CCRS.V_AI_*
views, through the read-only CCRS_AI account (see ccrs_ai.py). It never changes data.
"""
import pandas as pd
import streamlit as st

import ccrs_ai

st.set_page_config(page_title="CCRS - Ask your system", page_icon="💬", layout="centered")

EXAMPLES = [
    "Which states have the most complaints?",
    "Which 5 companies get the most complaints?",
    "Which companies with at least 100 complaints answer late most often?",
    "How many complaints are expected next month, and is that above capacity?",
    "What are the top issues for mortgages?",
    "How did the number of complaints change from 2012 to 2016?",
]


@st.cache_resource
def get_connection():
    return ccrs_ai.connect()


def show(result):
    """Draw one assistant answer."""
    if result.get("help"):
        st.info(result["answer"])
    elif result["refused"]:
        st.warning(result["answer"])
    else:
        if result.get("advice"):
            st.caption("💡 Suggestions based on the complaint data. Each point quotes a fact below.")
        st.markdown(result["answer"])
    if result["rows"]:
        label = "Facts used" if result.get("advice") else "Data used"
        with st.expander(f"{label} ({len(result['rows'])} rows)"):
            st.dataframe(pd.DataFrame(result["rows"], columns=result["columns"]),
                         hide_index=True, width="stretch")
    if result["sql"]:
        with st.expander("Query run on the views"):
            st.code(result["sql"], language="sql")


def answer(question):
    try:
        return ccrs_ai.ask(question, get_connection())
    except Exception as e:                           # network, quota, database
        return {"answer": f"Sorry, something went wrong: {e}", "sql": None,
                "columns": [], "rows": [], "refused": True}


# ---------------------------------------------------------------- page ----
st.title("💬 Ask your system")
st.caption("Consumer Complaint Resolution System. Answers come only from the CCRS database views "
           "(19,797 CFPB complaints, Dec 2011 - 2017, plus complaints filed in the system). "
           "Read-only: it cannot change any data.")

if "chat" not in st.session_state:
    st.session_state.chat = []          # list of (question, result)

# example questions: one click asks
pending = None
if not st.session_state.chat:
    st.markdown("**Try one of these:**")
cols = st.columns(2)
for i, ex in enumerate(EXAMPLES):
    if cols[i % 2].button(ex, key=f"ex{i}", width="stretch"):
        pending = ex

# earlier messages
for q, r in st.session_state.chat:
    with st.chat_message("user"):
        st.markdown(q)
    with st.chat_message("assistant"):
        show(r)

typed = st.chat_input("Ask about complaints, companies, states, the forecast...")
question = typed or pending
if question:
    with st.chat_message("user"):
        st.markdown(question)
    with st.chat_message("assistant"):
        with st.spinner("Reading the data..."):
            result = answer(question)
        show(result)
    st.session_state.chat.append((question, result))

if st.session_state.chat:
    if st.sidebar.button("Clear the conversation"):
        st.session_state.chat = []
        st.rerun()
st.sidebar.markdown("**What I can answer**")
st.sidebar.markdown("Products and issues - companies and late answers - states - complaints per "
                    "month or year - next month's forecast and capacity - open and overdue cases - "
                    "officer workload.\n\nType **help** any time.")
