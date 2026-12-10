@echo off
rem Checks that your Gemini key and model work (nothing else).
cd /d "%~dp0"
set /p LLM_API_KEY=Gemini API key: 
set LLM_PROVIDER=openai
set LLM_BASE_URL=https://generativelanguage.googleapis.com/v1beta/openai/
set LLM_MODEL=gemini-3.5-flash-lite,gemini-3.1-flash-lite,gemini-3.8-flash,gemini-3.6-flash
python -c "import ai_engine; print('MODEL ANSWER:', ai_engine.chat([{'role':'user','content':'Reply with the single word OK'}]))"
pause
