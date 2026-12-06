import streamlit as st
import time
from argon2 import PasswordHasher
from argon2.exceptions import VerificationError
from src.database.autentication import(verify_password)
from src.database.register_repostory import(get_user_details)


st.set_page_config(page_title="Login", page_icon="🚦", layout="centered")
st.header("RSHMS")
left, right = st.columns([2,1])

with left:
    with st.form("Login form",height=380):
        st.subheader("Login")

        email=st.text_input("Email", type="email",placeholder="example@gmail.com")
        password=st.text_input("Password", type="password", placeholder="Password")
        submitted = st.form_submit_button("Login")
        

if submitted:
    if (email.strip() or email.strip()) == "":
        with right:
            st.warning("Please fill all fields")
    else:

        ph=PasswordHasher()

        feedback=verify_password(ph, email, password);
        if feedback== 'ok':
            user_details=get_user_details(email)

            st.session_state["user_id"]=user_details[0]
            st.session_state["user_name"]=user_details[1]
            st.session_state["user_role"]=user_details[2]
            st.session_state["user_status"]=user_details[3]
            st.session_state["logged_in"]=True
            
            if st.session_state.get("user_role") =="ADMIN":
                with right:
                    st.success(f"Welcome {st.session_state['user_name']}")
                time.sleep(1.5)
                st.switch_page("pages/1_Staff_Register.py")

            elif st.session_state.get("user_role")=="ANALYST":
                with right:
                    st.success(f"Welcome {st.session_state['user_name']}")
                time.sleep(1.5)
                st.switch_page("pages/2_Casualty_Register.py")
            else:
                with right:
                    st.success(f"Welcome {st.session_state['user_name']}")
                    time.sleep(1.5)
                    st.switch_page("0_Home.py")


        else:
            with right:
                st.warning(feedback)
    
    