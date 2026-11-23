"""
test_gemini.py  -  Step 8.3
One full round trip before building the website:
  your question -> Gemini -> Gemini asks our Python function for data -> the function reads
  V_YEARLY_TRADE in Oracle as CHATBOT_APP -> Gemini writes the answer from those real numbers.

Needs a .env file in this folder with GEMINI_API_KEY, GEMINI_MODELS and ORACLE_PASSWORD.
Run from this folder:   python test_gemini.py
"""
import os
import time
import oracledb
from dotenv import load_dotenv
from google import genai
from google.genai import types, errors

load_dotenv()                                   # reads the .env file next to this script
# Models to try in order: if the first is busy, the next one answers (important during the demo)
MODELS = [m.strip() for m in os.getenv('GEMINI_MODELS', 'gemini-3.5-flash-lite,gemini-3.1-flash-lite').split(',')]

conn = oracledb.connect(user='chatbot_app', password=os.environ['ORACLE_PASSWORD'],
                        dsn='localhost:1521/XEPDB1')
conn.current_schema = 'FINAL_PROJECT'
queries = []                                    # every query Gemini made us run, exactly as run


def runnable_sql(sql, binds):
    """The exact query with the bind values written in, so it can be pasted into SQL Developer."""
    for name, value in binds.items():
        literal = str(value) if isinstance(value, (int, float)) else "'" + str(value).replace("'", "''") + "'"
        sql = sql.replace(':' + name, literal)
    return sql + ';'


def run_query(sql, **binds):
    """Runs a SELECT on a view as CHATBOT_APP and remembers it for display under the answer."""
    queries.append(runnable_sql(sql, binds))
    with conn.cursor() as cur:
        cur.execute(sql, binds)
        cols = [c[0].lower() for c in cur.description]
        return [dict(zip(cols, row)) for row in cur.fetchall()]


def get_yearly_trade(year: int) -> dict:
    """Returns Rwanda's exports, re-exports, imports and trade balances (US$) for one year, 2014-2025.
    Exports never include re-exports."""
    rows = run_query("SELECT * FROM v_yearly_trade WHERE trade_year = :y", y=year)
    return rows[0] if rows else {'error': f'No data for {year}. Data covers 2014-2025.'}


client = genai.Client(api_key=os.environ['GEMINI_API_KEY'])
config = types.GenerateContentConfig(
    system_instruction='You answer questions about Rwanda trade. Use only numbers returned by '
                       'the tools; never guess. Give US$ amounts in millions.',
    tools=[get_yearly_trade])                   # the SDK runs the function for Gemini automatically


def ask(question):
    """Tries each model; a busy model (503) or a rate limit (429) is retried once, then the next model is used."""
    for model in MODELS:
        for attempt in (1, 2):
            try:
                chat = client.chats.create(model=model, config=config)
                return model, chat.send_message(question)
            except (errors.ServerError, errors.ClientError) as e:
                if e.code not in (429, 503):
                    raise                       # a real error (bad key, unknown model): show it
                print(f'  {model} busy ({e.code}), attempt {attempt}')
                time.sleep(3)
    raise RuntimeError('All models are busy right now. Try again in a minute.')


question = 'How much did Rwanda export and import in 2025, and what was the trade balance?'
print('Question:', question)
model, response = ask(question)
print('Answered by model:', model)
print('\nAnswer:\n' + response.text)
print('\nSQL used:')
print('\n'.join(queries) if queries else 'NONE (the answer did not come from Oracle!)')
conn.close()
