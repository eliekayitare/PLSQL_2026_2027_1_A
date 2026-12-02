
import streamlit as st
from groq import Groq
from groq import RateLimitError, APIConnectionError
from src.config import (GROQ_API_KEY,GROQ_API_KEY1)
from src.available_functions import available_functions
from src.tools import tools
from system_prompt import SYSTEM_PROMPT


client = Groq(api_key=GROQ_API_KEY1)


def get_ai_response(chat_history):
    
    messages = [
        {"role": "system", "content": SYSTEM_PROMPT}
    ] + chat_history

    response = client.chat.completions.create(
        model="openai/gpt-oss-120b", 
        messages=messages,
        tools=tools,
        tool_choice="auto")
    
    if response.choices[0].message.tool_calls:
        messages.append(response.choices[0].message)
        for tool_call in response.choices[0].message.tool_calls:
            function_name = tool_call.function.name
            function_to_call = available_functions[function_name]
            function_result = function_to_call()
            messages.append({
                "role": "tool",
                "tool_call_id": tool_call.id,
                "content": str(function_result)
            })
    response = client.chat.completions.create(
    model="openai/gpt-oss-20b",
    messages=messages,
    tools=tools,
    tool_choice="auto",
    stream=True
    )
        
    for chunk in response:
        content = chunk.choices[0].delta.content
        if content:
            yield content


def main():
    st.set_page_config(
        page_title="RSHMS",
        page_icon="🚦",
        layout="centered"
        
    )
    
    
    
    try:
        st.title("🚦 RSHMS AI Assistant")
        st.divider()
        if "messages" not in st.session_state:
            st.session_state.messages = []
            st.chat_message("assistant").write(
                            "👋 Hello! Welcome to the RSHMS AI Assistant. "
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
        response=("Internet connection interrupted.")
        st.error(response)
    
if __name__ == "__main__":
    main()
