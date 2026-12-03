import os
from dotenv import load_dotenv

load_dotenv()

# AI database credentials
AI_DB_USER = os.getenv("AI_DB_USER")
AI_DB_PASSWORD = os.getenv("AI_DB_PASSWORD")
AI_DB_DSN = os.getenv("AI_DB_DSN")

# Registration database credentials
REG_DB_USER = os.getenv("REG_DB_USER")
REG_DB_PASSWORD = os.getenv("REG_DB_PASSWORD")
REG_DB_DSN = os.getenv("REG_DB_DSN")


#RSHMS_Chatbot API Key
GROQ_API_KEY=os.getenv("GROQ_API_KEY")
#GROQ_API_KEY1=os.getenv("GROK_API_KEY1")

if not GROQ_API_KEY:
    raise ValueError("GROQ_API_KEY is missing from the .env file")

# if not GROQ_API_KEY1:
#     raise ValueError("GROQ_API_KEY is missing from the .env file")