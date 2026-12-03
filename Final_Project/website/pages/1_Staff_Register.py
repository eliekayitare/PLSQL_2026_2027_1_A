import streamlit as st
from argon2 import PasswordHasher
from argon2.exceptions import VerificationError
from src.database.register_repostory import (staff_register, get_admin_ids)

st.set_page_config(page_title="Staff Registration", page_icon="RS", layout="centered")

st.header("Only Admin")
left, right = st.columns([3, 1.5])

with left:
    with st.form("Staff Form", height=400):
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
    with right:
        if selected_id is None or name.strip()=="" or email.strip()=="" or password.strip()=="" or role is None :
            
            st.error("Please select your ID and fill all filieds")
                
        else:
            ph = PasswordHasher()
            hashed_p = ph.hash(password)
            feedback = staff_register(selected_id,name,email,hashed_p,role)
            if "saved" in feedback.lower():
                
                st.success(feedback)
            else:
                st.warning(feedback)





