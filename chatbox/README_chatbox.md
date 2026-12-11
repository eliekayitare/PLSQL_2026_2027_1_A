# Ask the data (chatbox)

A small chatbox for the Metro Bike Share system. Type a question in normal words, the AI answers using only the v_ai_* views.

## Safety rules (from the project brief)
- The app connects to Oracle as AI_READER, which can only SELECT the v_ai_* views.
- The AI never writes SQL and never changes data.
- If the views do not contain the answer, the AI says it has no data.

## Run it
1. Install Python 3.10 or newer.
2. In a terminal, go into this folder and run: `pip install -r requirements.txt`
3. Set your OpenAI key for this terminal only (never write it in a file or push it to Git):
   - Windows Command Prompt: `set OPENAI_API_KEY=your-key-here`
   - PowerShell: `$env:OPENAI_API_KEY="your-key-here"`
4. Start it: `streamlit run app_ask.py`
5. A page opens at http://localhost:8501 (check the Oracle DSN in the sidebar).

Free option: choose "Ollama (local, free)" in the sidebar after installing Ollama and running `ollama pull llama3.2:3b`.
