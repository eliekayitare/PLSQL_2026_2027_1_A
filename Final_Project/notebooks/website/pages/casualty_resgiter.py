import streamlit as st

st.set_page_config(page_title="Casualty Registration", page_icon=":pen", layout="wide")
st.header("Casualty Registration")
st.divider()

col_left, col_right = st.columns([3, 1.5])

# ---- Left side: form ----
with col_left:
    
    with st.form("casualty_form", clear_on_submit=True):
        st.subheader("Provide details below")
        collision_idx = st.text_input("Collision index")
        casualty_ref = st.text_input("Casualty reference")
        vehicle_ref = st.text_input("Vehicle reference")

        ped_loc = st.selectbox(
            "Pedestrian Location",
            [
                "In carriageway, crossing on pedestrian crossing",
                "In carriageway, crossing within zig‑zag lines at crossing approach",
                "In carriageway, crossing within zig‑zag lines at crossing exit",
                "In carriageway, crossing elsewhere within 50 metres of pedestrian crossing",
                "In carriageway, crossing elsewhere",
                "On footway or verge",
                "On refuge, central island or central reservation",
                "In centre of carriageway, not on refuge, central island or central reservation",
                "In carriageway, not crossing",
                "Unknown or other",
                "Not a pedestrian",
                "Data missing or out of range",
            ],
        )

        ped_move = st.selectbox(
            "Pedestrian Movement",
            [
                "Not a pedestrian",
                "Crossing from driver's nearside",
                "Crossing from driver's nearside - masked by parked or stationary vehicle",
                "Crossing from driver's offside",
                "Crossing from driver's offside - masked by parked or stationary vehicle",
                "In carriageway, not crossing",
                "In carriageway, not crossing - masked by parked or stationary vehicle",
                "Walking along in carriageway - facing traffic",
                "Walking along in carriageway - back to traffic",
                "Unknown or other",
            ],
        )

        road_work = st.selectbox(
            "Road work status",
            ["Not applicable", "Yes (legacy code)", "Not known", "Data missing or out of range"],
        )

        submitted = st.form_submit_button("Register")

# ---- Right side: feedback panel ----
with col_right:
    feedback = st.empty()  # will hold success/error messages

    if submitted:
        # Basic validation example
        if not collision_idx or not casualty_ref or not vehicle_ref:
            feedback.error("Please fill in all required fields.")
        else:
            # TODO: call your backend API / database function here
            # For demo purposes we just show a success message
            feedback.success("Casualty registered successfully (simulation).")