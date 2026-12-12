import os

# Connection settings (no passwords here: users type their own at login)
DSN = "localhost:1521/XEPDB1"     # Oracle 21c XE, pluggable database
SCHEMA = "retail_app."            # owner of the tables and views

# Read-only account used by the AI chatbot: it can only read approved views (see 07_ai_reader.sql)
AI_USER = "ai_reader"
AI_PASSWORD = os.environ.get("AI_PASSWORD", "Reader2026")
