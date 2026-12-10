@echo off
rem Starts the website. Passwords and the API key are typed here and are never saved in a file.
cd /d "%~dp0"
set /p FOOD_AFFORD_PWD=Password of Oracle user food_afford: 
set /p LLM_API_KEY=Gemini API key (press Enter to skip the AI page): 
set LLM_PROVIDER=openai
set LLM_BASE_URL=https://generativelanguage.googleapis.com/v1beta/openai/
set LLM_MODEL=gemini-3.5-flash-lite,gemini-3.1-flash-lite,gemini-3.8-flash,gemini-3.6-flash
python -m streamlit run app.py
pause
