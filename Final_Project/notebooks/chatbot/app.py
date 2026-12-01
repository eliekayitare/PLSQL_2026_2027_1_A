import time
import streamlit as st

from src.database.chatbot_repository import (
    get_total_collisions,
    get_severity_summary
)

def stream_response(response):
    for char in response:
        yield char
        time.sleep(0.02)

                      
def main():
    st.set_page_config(
        page_title="RSHMS",
        page_icon="🚦",
        layout="centered"
    )

 
# Ai asitant which use data fromdatabse whose source is specific in roads in uk great britain 
#A question which is not specific to roads in uk great britain will be answered by the assistant with a generic answer which is not specific to roads in uk great britain
# A question which is specific to roads in uk great britain will be answered by the assistant with a specific answer which is specific to roads in uk great britain which is based on the data from the database whose source is specific in roads in uk great britain
# 
# AI must explain if is asked who it is it say that its an AI assistant which is trained on data from the database whose source is specific in roads in uk great britain and it can answer questions related to road safety and hotspot management based on that data. It should also mention that for questions not related to roads in uk great britain, it will provide generic answers.
#   
  

    st.title("🚦 RSHMS AI Assistant")
    
    question =st.chat_input("Type your question here...")
   
    if question:
        st.chat_message("user").write(question)
        question = question.lower() if question else None


        if "hello" in question or "hi" in question or "hey" in question or "greetings" in question or "good morning" in question or "good afternoon" in question or "good evening" in question or "what's up" in question or "howdy" in question:
                    response = "Hello! How can I assist you with road safety today?"
                    st.chat_message("assistant").write_stream((stream_response(response)))

        elif "how are you" in question or "how's it going" in question:
            response = "I'm doing well, thank you! How can I assist you with road safety today?"
            st.chat_message("assistant").write_stream((stream_response(response)))
       
        
        elif "who are you" in question or "what is your name" in question:
            response = (
                "I am the RSHMS AI Assistant, designed to help with "
                "road safety and hotspot management in Great Britain. "
                "I can retrieve and use information from the RSHMS "
                "road safety database to answer questions about "
                "collisions, vehicles, casualties, road conditions, "
                "and collision hotspots. For questions outside "
                "this area, I can also provide general information "
                "using my general knowledge."
            )

            st.chat_message("assistant").write_stream(
                (stream_response(response))
            )

            
        elif "predict" in question or "tomorrow" in question or "next week" in question or "next month" in question or "next year" in question or "future" in question or "forecast" in question:
            response = "I am sorry, but I cannot predict future events. However, I can provide you with information and insights based on historical data related to road safety and hotspot management of great britain."
            st.chat_message("assistant").write_stream((stream_response(response)))

        
        
        elif any(term in question for term in ["ok", "okay", "sure", "yes"]):
            response = "Great! If you have any questions related to road safety and hotspot management in Great Britain, please feel free to ask."
            st.chat_message("assistant").write_stream((stream_response(response)))

        elif any(term in question for term in [
             "thank you", "thanks"," appreciate it", "grateful", "thankful", "thanks a lot", "thanks so much", "thanks a bunch", "thanks a ton", "thanks a million"]):
            response = "You're welcome! If you have any more questions or need further assistance regarding road safety and hotspot management in Great Britain, feel free to ask."
            st.chat_message("assistant").write_stream((stream_response(response)))    

        elif any(term in question for term in [
             "goodbye", "bye"," see you later", "farewell", "take care", "see you soon", "catch you later", "talk to you later"]):
            response = "Goodbye! If you have any more questions or need further assistance regarding road safety and hotspot management in Great Britain, feel free to ask."
            st.chat_message("assistant").write_stream((stream_response(response)))

        elif any(term in question for term in [
            "wow",
            "amazing",
            " incredible", 
            "awesome", 
            "fantastic", 
            "great", 
            "excellent", 
            "outstanding", 
            "remarkable",
            "good job", 
            "well done", 
            "nice work", 
            "impressive", 
            "brilliant", 
            "superb", 
            "fabulous", 
            "terrific", 
            "marvelous", 
            "exceptional",
            "good"]) :

            response = "Thank you! I'm glad you feel that way. If you have any more questions or need further assistance regarding road safety and hotspot management in Great Britain, feel free to ask."
            st.chat_message("assistant").write_stream((stream_response(response)))
        elif any(term in question for term in [
                    "total collisions",
                    "how many collisions",
                    "number of collisions",
                    "collision count",
                    "collision total",
                    "total number of accidents",
                    "how many accidents"
                ]):
        
                    total = get_total_collisions()
        
                    response = (
                        f"According to the RSHMS database, "
                        f"a total of {total:,} collisions have been recorded "
                        f"in Great Britain."
                        f"If you have any more questions, I'm here to help!"
                    )
        
                    st.chat_message("assistant").write_stream(
                        stream_response(response)
                    )

        elif any(term in question for term in [
                    "severity summary",
                    "collision severity",
                    "accident severity",
                    "severity statistics",
                    "severity breakdown",
                    "severity report",
                ]):
        
                severity_summary = get_severity_summary()
                summary_text = ""

                for row in severity_summary:
                    severity = row['severity'] if row['severity'] else "Unknown"
                    total = row['total_collisions']

                    summary_text += f"**About {total:,} Collisions was {severity}.**\n"
                                
                response = (
                    f"According to the RSHMS database, "
                    f"Here is the severity summary of collisions in Great Britain:\n\n"
                    f"{summary_text}"
                    f"If you have any more questions, I'm here to help!"
                )
    
                st.chat_message("assistant").write_stream(
                    stream_response(response)
                )
        
        else:
            message = "Hey! I am here to help you with road safety and hotspot management. Please ask me any questions you have regarding road safety, traffic incidents, or hotspot locations in great britain."
            st.chat_message("assistant").write_stream((stream_response(message)))
            if "sure?" in question or "yes" in question or "ok" in question or "okay" in question:
                response = "Great! Please go ahead and ask your question related to road safety and hotspot management in great britain."
                st.chat_message("assistant").write_stream((stream_response(response)))



   

    
        
if __name__ == "__main__":
    main()
