import streamlit as st
from src.database.register_repostory import(get_pedestrian_location,
                                            get_pedestrian_movement,
                                            )
from src.database.autentication  import require_login
import time

st.set_page_config(page_title="Casualty Registration", page_icon="🚦", layout="wide")

require_login()

if not st.session_state.get("user_role") =="ANALYST":
    
    st.warning("This page is for RSHMS Data Analyst")
    time.sleep(1)
    st.switch_page("0_Home.py")

st.header("RSHMS Data Analyst")
st.divider()
left, right = st.columns([3, 1.5])

# ---- Left side: form ----
with left:
    
    with st.form("casualty_form", height=400):
        
       
        st.subheader("Provide casualty details below")
        collision_idx = st.text_input("Collision index",placeholder="Collisison index")
        casualty_ref = st.text_input("Casualty reference",placeholder="Casulaty referrence")
        vehicle_ref = st.text_input("Vehicle reference",placeholder="Vehicle referrence")

        ped_location = get_pedestrian_location()
        ped_loc=st.selectbox(
            "Pedestrian Location",ped_location, index=None, placeholder="Select location")
        ped_movement=get_pedestrian_movement()
        ped_move = st.selectbox(
            "Pedestrian Movement",
            ped_movement,index=None, placeholder="Select movement"
        )

        status_list=["Not applicable", "Yes (legacy code)", "Not known", "Data missing or out of range"]
        road_work = st.selectbox(
            "Road work status",status_list,index=None, placeholder="Select status"
        )

        submitted = st.form_submit_button("Register")

# ---- Right side: feedback panel ----
with right:
    st.success("error/succes messages will appear here")  # will hold success/error messages

    if submitted:
        # Basic validation example
        if not collision_idx or not casualty_ref or not vehicle_ref:
            st.error("Please fill in all required fields.")
        else:
            # TODO: call your backend API / database function here
            # For demo purposes we just show a success message
            st.success("Casualty registered successfully (simulation).")