import streamlit as st


st.set_page_config(page_title="Login", page_icon="R", layout="centered")
st.header("RSHMS")
left, right = st.columns([2,1])

with left:
    with st.form("Login form"):
        st.subheader("Login")

        email=st.text_input("Email", type="email",placeholder="example@gmail.com")
        password=st.text_input("Password", type="password", placeholder="Password")
        submitted = st.form_submit_button("Register")
        

    

if email == "joe@gmail.com" and password =="123":
    with right:
        st.success(f"Welcome back")
else:
    with right:
        st.warning("You are not allowed to log-in")
