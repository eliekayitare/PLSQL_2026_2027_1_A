import pandas as pd
import streamlit as st
from src.database.oracle import BENCHMARK_SUMMARY, is_forbidden_query, query_project_data

st.set_page_config(page_title="Health Pulse Assistant", layout="wide")
st.title("Health Pulse Rwanda Assistant")
st.caption(
    "Ask any read-only question across districts, provinces, facilities, ACT stock, climate, "
    "vector control (nets/IRS), breeding streaks, outbreak alerts, 4-week forecasts, or WHO benchmarks."
)

with st.expander("Example questions anyone can ask"):
    st.markdown(
        "- *How many confirmed cases in Kigali?*\n"
        "- *Which districts have the highest incidence per 1,000?*\n"
        "- *What is the 4-week forecast and ACT stock status in Gasabo?*\n"
        "- *Show breeding streaks and climate conditions*\n"
        "- *Show health facilities and ACT stock on hand*\n"
        "- *What are the 2017, 2023, and 2024 Rwanda malaria benchmarks?*"
    )

if "messages" not in st.session_state:
    st.session_state.messages = [
        {
            "role": "assistant",
            "content": (
                "Hello! Ask me any question about **Health Pulse Rwanda** data—such as confirmed/suspected cases "
                "by district or province, climate & breeding streaks, vector control, alerts, ACT stock, or 4-week forecasts.\n\n"
                f"*{BENCHMARK_SUMMARY}*"
            ),
            "df": None,
        }
    ]

limit = st.sidebar.slider("Max rows returned", min_value=1, max_value=50, value=15)
if st.sidebar.button("Clear Chat"):
    st.session_state.messages = st.session_state.messages[:1]
    st.rerun()

for msg in st.session_state.messages:
    with st.chat_message(msg["role"]):
        st.markdown(msg["content"])
        if msg.get("df") is not None and not msg["df"].empty:
            st.dataframe(msg["df"], use_container_width=True)

prompt = st.chat_input("Ask anything about Health Pulse Rwanda data...")
if prompt:
    st.session_state.messages.append({"role": "user", "content": prompt, "df": None})
    with st.chat_message("user"):
        st.markdown(prompt)

    if is_forbidden_query(prompt):
        reply = (
            "**Read-only security guard triggered:** Write or DDL commands "
            "(`INSERT`, `UPDATE`, `DELETE`, `DROP`, `ALTER`, `TRUNCATE`, `GRANT`, `REVOKE`, `MERGE`, `CREATE`) "
            "are blocked to protect Oracle schema `FIACRE`."
        )
        st.session_state.messages.append({"role": "assistant", "content": reply, "df": None})
        with st.chat_message("assistant"):
            st.warning(reply)
    else:
        try:
            _, answer_text, rows = query_project_data(prompt, limit=limit)
            df = pd.DataFrame(rows)
            st.session_state.messages.append({"role": "assistant", "content": answer_text, "df": df})
            with st.chat_message("assistant"):
                st.markdown(answer_text)
                if not df.empty:
                    st.dataframe(df, use_container_width=True)
                else:
                    st.info("No matching rows returned for this query.")
        except Exception as exc:
            err_msg = f"Oracle read error: `{exc}`"
            st.session_state.messages.append({"role": "assistant", "content": err_msg, "df": None})
            with st.chat_message("assistant"):
                st.error(err_msg)