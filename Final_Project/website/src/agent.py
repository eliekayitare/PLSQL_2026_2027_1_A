from groq import Groq
from src.config import (GROQ_API_KEY)
from src.available_functions import available_functions
from src.tools import tools
from src.system_prompt import SYSTEM_PROMPT


client = Groq(api_key=GROQ_API_KEY)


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
