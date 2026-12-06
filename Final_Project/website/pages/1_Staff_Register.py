import streamlit as st
from argon2 import PasswordHasher
from argon2.exceptions import VerificationError
from src.database.register_repostory import (staff_register)
from src.database.context_repository import (
    set_user_context,
    clear_user_context
)
from src.database.oracle import get_registration_connection

from src.database.autentication  import require_login
import time


st.set_page_config(page_title="Staff Registration", page_icon="🚦", layout="centered")

require_login()


left, right = st.columns([3, 1.5])

if not st.session_state.get("user_role") =="ADMIN":
    
    st.warning("This page is for RSHMS Admin")
    time.sleep(1)
    st.switch_page("0_Home.py")

with left:
   
    if st.session_state.get("user_status") == "ACTIVE":
        st.success(
            f"Welcome {st.session_state['user_role']} "
            f"{st.session_state['user_name']}-"
            f"{st.session_state['user_id']} "
            f"({st.session_state['user_status']})"
        )
    else:
        st.warning(
            f"{st.session_state['user_name']} "
            f"({st.session_state['user_role']}-"
            f"{st.session_state['user_status']})"
        )
    with st.form("Staff Form", height=400):
       
        st.write("New staff details")
        name=st.text_input("Enter full name",placeholder="full name")
        email=st.text_input("Enter email", type="email", placeholder="example@gmail.com")
        password=st.text_input("Enter  password", type="password",placeholder="Password")
        roles=["ADMIN","OFFICER",
            'ANALYST']
        
        role=st.selectbox("Role",roles,index=None, placeholder="Select role")
        submitted = st.form_submit_button("Register")

if submitted:
    with right:
        selected_id = st.session_state["user_id"]
        if selected_id is None or name.strip()=="" or email.strip()=="" or password.strip()=="" or role is None :
            
            st.error("Please fill in all fields")
                
        else:
            ph = PasswordHasher()
            hashed_p = ph.hash(password)
            user_id = st.session_state.user_id
            user_name= st.session_state["user_name"]
            connection = get_registration_connection()
            try:
                context_message = set_user_context(connection, user_id)

                if context_message == "User context established successfully.":
                    feedback = staff_register(
                        connection, user_id, name, email, hashed_p, role
                    )

                    if "saved" in feedback.lower():
                        st.success(feedback)
                    else:
                        st.warning(feedback)
                else:
                    st.error(context_message)

            finally:
                try:
                    clear_user_context(connection)
                finally:
                    connection.close()





