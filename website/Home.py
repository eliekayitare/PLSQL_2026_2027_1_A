import streamlit as st

st.set_page_config(page_title="Health Pulse Rwanda", layout="wide")

st.title("Health Pulse Rwanda")
st.caption("Read-only surveillance & climate analytics connected to Oracle schema FIACRE (XEPDB1)")

c1, c2, c3, c4 = st.columns(4)
c1.metric("2017 Confirmed Peak", "5,940,533", "711.44 / 1,000")
c2.metric("2023 Drop", "549,326", "National trough")
c3.metric("2024 Rebound", "807,113", "Post-2023 rise")
c4.metric("2023 Climate Benchmark", "142 / 365 days", "Max streak: 17 days")

st.divider()
st.markdown(
    """
    ### Navigation
    * Use the left sidebar to open **Chatbot** (`1_Chatbot.py`) to ask questions against `V_Q1`–`V_Q6` or test the read-only security guard.
    * Open **Dashboard** (`2_Dashboard.py`) to inspect live view tables and district charts.
    """
)