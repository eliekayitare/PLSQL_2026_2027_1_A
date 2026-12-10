"""CCRS - Ask your system (web page).

    streamlit run python/ask_app.py

Answers questions in normal words using ONLY the CCRS.V_AI_* views, through the
read-only CCRS_AI account (see ccrs_ai.py). It never changes data.
"""
import pandas as pd
import streamlit as st

import ccrs_ai

st.set_page_config(page_title="CCRS - Ask your system", page_icon="💬", layout="centered")

EXAMPLES = [
    "Which 5 companies get the most complaints?",
    "Which companies with at least 100 complaints answer late most often?",
    "How many complaints are expected next month, and is that above capacity?",
    "Which states have the most complaints?",
    "What are the top issues for mortgages?",
    "How did the number of complaints change from 2012 to 2016?",
]


@st.cache_resource
def get_connection():
    return ccrs_ai.connect()


st.title("Consumer Complaint Resolution System")
st.subheader("Ask your system")
st.caption("Answers come only from the CCRS database views (CFPB complaints Dec 2011 - 2017 plus "
           "complaints filed in the system). The assistant is read-only: it cannot change any data, "
           "and it refuses questions the data cannot answer.")

if "history" not in st.session_state:
    st.session_state.history = []
if "question" not in st.session_state:
    st.session_state.question = ""

with st.expander("Example questions"):
    cols = st.columns(2)
    for i, ex in enumerate(EXAMPLES):
        if cols[i % 2].button(ex, key=f"ex{i}", width="stretch"):
            st.session_state.question = ex

with st.form("ask", clear_on_submit=False):
    question = st.text_input("Your question", key="question",
                             placeholder="e.g. Which banks answer late most often?")
    submitted = st.form_submit_button("Ask", type="primary")

if submitted and question.strip():
    with st.spinner("Reading the data..."):
        try:
            result = ccrs_ai.ask(question, get_connection())
        except Exception as e:                       # network, quota, database
            result = {"answer": f"Error: {e}", "sql": None, "columns": [], "rows": [], "refused": True}
    st.session_state.history.insert(0, (question, result))

for i, (q, r) in enumerate(st.session_state.history):
    with st.container(border=True):
        st.markdown(f"**You:** {q}")
        if r.get("help"):
            st.info(r["answer"])
        elif r["refused"]:
            st.warning(r["answer"])
        else:
            st.markdown(f"**Answer:** {r['answer']}")
        if r["rows"]:
            with st.expander(f"Data used ({len(r['rows'])} rows)"):
                st.dataframe(pd.DataFrame(r["rows"], columns=r["columns"]),
                             hide_index=True, width="stretch")
        if r["sql"]:
            with st.expander("Query run on the views"):
                st.code(r["sql"], language="sql")

if st.session_state.history and st.button("Clear"):
    st.session_state.history = []
    st.rerun()
