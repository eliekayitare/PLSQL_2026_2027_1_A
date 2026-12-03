import streamlit as st
from argon2 import PasswordHasher
from argon2.exceptions import VerificationError
from src.database.register_repostory import (staff_register, get_admin_ids)

st.set_page_config(page_title="Staff Registration", page_icon="RS", layout="centered")

st.header("Only Admin")
left, right = st.columns([2,1.4])

with left:
    with st.form("Staff Form", height=350):
        admin_id=get_admin_ids()
       
        selected_id=st.selectbox("Admin ID",admin_id,index=None ,placeholder="Select your id")
        st.divider()
        st.write("New staff details")
        name=st.text_input("Enter full name",placeholder="full name")
        email=st.text_input("Enter email", type="email", placeholder="example@gmail.com")
        password=st.text_input("Enter  password", type="password",placeholder="Password")
        roles=["ADMIN","ROAD_SAFETY_OFFICER",
            'ROAD_SAFETY_DATA_ANALYST']
        
        role=st.selectbox("Role",roles,index=None, placeholder="Select role")
        submitted = st.form_submit_button("Register")

if submitted:
    if selected_id is None:
        with right:
            st.error("Please select your ID")
    if name.strip()=="" or email.strip()=="" or password.strip()=="" or role is None :
        with right:
            st.error("Please fill all filieds")
            
    else:
        ph = PasswordHasher()
        hashed_p = ph.hash(password)
        feedback = staff_register(selected_id,name,email,hashed_p,role)
        if "saved" in feedback.lower():
            with right:
                st.success(feedback)
        else:
            with right:
                st.error(feedback)





