
import streamlit as st

from groq import RateLimitError, APIConnectionError
from src.agent import get_ai_response

def main():

    st.set_page_config(
        page_title="Chatbot",
        page_icon="🚦",
        layout="centered"
        
    )
    
    try:
        st.subheader("🚦 RSHMS AI Assistant")
        st.divider()
        if "messages" not in st.session_state:
            st.session_state.messages = []
            st.chat_message("assistant").write(
                            "Hello👋 ! Welcome to the RSHMS AI Assistant. "
                            "I'm here to help you explore road safety information "
                            "for Great Britain using the 2025 dataset. "
                            "How can I help you today?"
                        )
        for message in st.session_state.messages:
                    st.chat_message(message["role"]).write(message["content"])

        question =st.chat_input("Type your question here...")
        if question and question.strip():
            question = question.strip()
            st.session_state.messages.append({
                "role": "user",
                "content": question
                })
            
            st.chat_message("user").write(question)
            with st.chat_message("assistant"):
                try:
                    response = st.write_stream(
                        get_ai_response(st.session_state.messages)
                    )
                    st.session_state.messages.append({"role": "assistant","content":response})
                except RateLimitError:
                    response = (
                        "I'm temporarily unable to process your request "
                        "because the AI service has reached its usage limit. "
                        "Please try again later."
                    )
                    st.warning(response)
        
    except APIConnectionError:
        response=("No internet connection .")
        st.error(response)
    
if __name__ == "__main__":
    main()
