import streamlit as st


st.set_page_config(page_title="Login", page_icon="R", layout="centered")
st.header("RSHMS Logging")
left, right = st.columns([2,1])

with left:
    with st.container(height=300):
        st.subheader("Login")

        username=st.text_input("Username")
        password=st.text_input("Password")
        action = st.button("Login")

    

if username == "joe" and password =="123":
    with right:
        st.success(f"Welcome back {username}")
