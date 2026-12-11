import streamlit as st
from src.database.register_repostory import(get_pedestrian_location,
                                            get_pedestrian_movement,
                                            registerCasualty
                                            )
from src.database.autentication import require_login
from src.database.context_repository import (
    set_user_context,
    clear_user_context
)
from src.database.oracle import get_registration_connection

import time

st.set_page_config(page_title="Casualty Registration", page_icon="🚦", layout="wide")

require_login()

if not st.session_state.get("user_role") =="ANALYST":
    
    st.warning("This page is for RSHMS Data Analyst")
    time.sleep(1)
    st.switch_page("0_Home.py")

left, right = st.columns([3, 1.5])

# ---- Left side: form ----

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
            f"{st.session_state['user_status']})")
    
    with st.form("casualty_form", height=400):
        severity_class={
            "Fatal":1,
            "Serious":2,
            "Slight":3
        }

        casualty_class_dic={
            "Driver / rider":1,
            "Vehicle / pillion passenger":2,
            "Pedestrian":3
        }

        gender={
            "F":1,
            "M":2
        }

        select_class={"Driver / rider":1,"Vehicle / pillion passenger":2,"Pedestrian":3}
        st.subheader("Register casualty")
        st.write("Provide casualty details below")

        collision_idx = st.text_input("Collision index",placeholder="Collisison index")
        casualty_ref = st.text_input("Casualty reference",placeholder="Casulaty referrence")
        vehicle_ref = st.text_input("Vehicle reference",placeholder="Vehicle referrence")
        casualty_class=st.selectbox("Select casualty class",["Driver / rider","Vehicle / pillion passenger","Pedestrian"], index=0, placeholder="Select class")
        selected_severity = st.selectbox("Casualty Severity", ["Fatal", "Serious", "Slight"], index=0, placeholder="Select a severity")
        severity=severity_class[selected_severity]
        selected_sex = st.selectbox("Casualty Sex", ["F", "M"], index=0, placeholder="Select Sex")
        sex=gender[selected_sex]
        age=st.number_input("Enter the age of casualty", placeholder="Enter the age")
        ped_location = [
            "In carriageway, crossing on pedestrian crossing",
            "In carriageway, crossing within zig-zag lines at crossing approach",
            "In carriageway, crossing within zig-zag lines at crossing exit",
            "On footway or verge"

            ]
        ped_location_dic = {
                    "In carriageway, crossing on pedestrian crossing":1,
                    "In carriageway, crossing within zig-zag lines at crossing approach":2,
                    "In carriageway, crossing within zig-zag lines at crossing exit":3,
                    "On footway or verge":6
        
         }
        ped_loc=st.selectbox("Pedestrian Location",ped_location, placeholder="Select location")
        ped_mov=["Not a pedestrian",
                    "Crossing from driver's nearside",
                    "Crossing from driver's offside",
                    "In carriageway, not crossing",
                    "Walking along in carriageway - facing traffic"
                  ]
        ped_mov_dic={
            "":9,
            "Not a pedestrian":0,
            "Crossing from driver's nearside":1,
            "Crossing from driver's offside":3,
            "In carriageway, not crossing":5,
            "Walking along in carriageway - facing traffic":8
            }
        ped_movement = st.selectbox("Pedestrian Movement",ped_mov, placeholder="Select movement")
        road_work_status={"Not applicable":0, "Yes":1, "Not known":2, "Data missing or out of range":-1}
        status_list=["Not applicable", "Yes", "Not known", "Data missing or out of range"]
        road_work = st.selectbox("Road work status",status_list, placeholder="Select status")

        ped_loc=ped_location_dic[ped_loc]
        ped_movement=ped_mov_dic[ped_movement]
        road_work=road_work_status[road_work]
        casualty_class=casualty_class_dic[casualty_class]
        submitted = st.form_submit_button("Register")

if submitted:
    
    with left:
        if (collision_idx.strip() or casualty_ref.strip() or vehicle_ref.strip()) =="" or age <=0:
            st.warning("Please fill in all required fields.")
        else:
            user_id=st.session_state.get("user_id")
            user_name=st.session_state.get("user_name")
            connection=get_registration_connection()
            try:
                context_message=set_user_context(connection, st.session_state["user_id"])
                if context_message == "User context established successfully.":

                    feedback=registerCasualty(connection,user_id,collision_idx,casualty_ref,vehicle_ref,casualty_class,severity,sex,age,ped_loc,ped_movement,road_work)
                    if "saved successful" in feedback:
                        st.success(feedback)
                    else:
                        st.warning(feedback)
                else:
                    st.warning(context_message);
            finally:
                try:
                    clear_user_context(connection)
                finally:
                    connection.close()

        