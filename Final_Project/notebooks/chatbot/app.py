
import streamlit as st

from src.database.chatbot_repository import (
    get_total_collisions,
    get_severity_summary
)


def main():
    st.set_page_config(
        page_title="RSHMS",
        page_icon="🚦",
        layout="centered"
    )

 
#    Ai asitant which use data fromdatabse whose source is specific in roads in uk great britain 
#    A question which is not specific to roads in uk great britain will be answered by the assistant with a generic answer which is not specific to roads in uk great britain
# A question which is specific to roads in uk great britain will be answered by the assistant with a specific answer which is specific to roads in uk great britain which is based on the data from the database whose source is specific in roads in uk great britain
# 
# AI must explain if is asked who it is it say that its an AI assistant which is trained on data from the database whose source is specific in roads in uk great britain and it can answer questions related to road safety and hotspot management based on that data. It should also mention that for questions not related to roads in uk great britain, it will provide generic answers.
#   
  

    st.title("🚦 RSHMS AI Assistant")

    st.caption(
        "Road Safety and Hotspot Management System"
    )

    st.divider()

    st.chat_message("assistant").write(
        "Hello! 👋 How can I help you with road safety today?"
    )
    question =st.chat_input("Type your question here...")
   
    if question:
        st.chat_message("user").write(question)
        question = question.lower() if question else None
        if "how are you" in question or "how's it going" in question:
            st.chat_message("assistant").write(
                "I'm doing well, thank you! How can I assist you with road safety today?"
            )
        elif "hello" in question or "hi" in question:
            st.chat_message("assistant").write(
                "Hello! How can I assist you with road safety today?"
            )
        elif "who are you" in question or "what is your name" in question:
            st.chat_message("assistant").write(
                "I am the RSHMS AI Assistant, here to help you with road safety and hotspot management."
            )
        
        else:
            st.chat_message("assistant").write("Hey! I am here to help you with road safety and hotspot management. Please ask me any questions you have regarding road safety, traffic incidents, or hotspot locations.")



   

    
        
if __name__ == "__main__":
    main()
