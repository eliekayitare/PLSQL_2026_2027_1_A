"""Ask your system: Gemini turns a question into one SELECT on the v_ai_ views, the query runs as the read-only AI_READER user, and Gemini phrases the answer from the rows only."""

import json
import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

import oracledb
import pandas as pd
from dotenv import load_dotenv

load_dotenv(Path(__file__).resolve().parent.parent / '.env')

MAX_ROWS = 100
ROWS_FOR_ANSWER = 40
NO_DATA = "I don't have that data in Almanac, so I can't answer it."
REFUSED = "I can only read Almanac's data. I can't add, change or delete anything."
BLOCKED = "I can't answer that one: I can only read Almanac's published figures."
SOURCES = {'v_ai_item_yearly': 'yearly crop and livestock figures',
           'v_ai_yearly_change': 'change from the year before',
           'v_ai_five_year_change': 'change over the last five years',
           'v_ai_forecasts': "next year's forecast",
           'v_ai_production_share': 'share of total production',
           'v_ai_dependence': 'dependence on the largest items',
           'v_ai_low_output_years': 'years when many items fell',
           'v_ai_alerts': 'Almanac alerts'}

CHANGE_REQUEST = re.compile(
    r'^\s*(please\s+)?(delete|remove|drop|update|insert|add|change|modify|edit|set|approve|close|create|'
    r'truncate|alter|grant|reset|clear|erase)\b', re.IGNORECASE)
FORBIDDEN = re.compile(
    r'\b(insert|update|delete|merge|drop|alter|create|truncate|grant|revoke|execute|exec|begin|declare|call|'
    r'commit|rollback|savepoint|lock|rename|into|dbms_\w*|utl_\w*|sys)\b', re.IGNORECASE)
CLAUSE_END = (r'(?=\bwhere\b|\bgroup\b|\border\b|\bhaving\b|\bfetch\b|\bunion\b|\bintersect\b|\bminus\b|'
              r'\bjoin\b|\binner\b|\bleft\b|\bright\b|\bfull\b|\bcross\b|\bconnect\b|\bstart\b|\)|$)')


class GeminiError(Exception):
    pass


@dataclass
class AskResult:
    question: str
    outcome: str
    answer: str
    sql: str = ''
    views: list = field(default_factory=list)
    rows: pd.DataFrame = field(default_factory=pd.DataFrame)


def reader_connection():
    conn = oracledb.connect(user=os.environ['AI_READER_USER'],
                            password=os.environ['AI_READER_PASSWORD'],
                            dsn=os.environ['ORACLE_DSN'])
    with conn.cursor() as cur:
        cur.execute(f"ALTER SESSION SET CURRENT_SCHEMA = {schema_owner()}")
    return conn


def schema_owner():
    owner = os.environ.get('ALMANAC_SCHEMA', os.environ.get('ORACLE_USER', 'almanac')).upper()
    if not re.fullmatch(r'[A-Z][A-Z0-9_]*', owner):
        raise ValueError(f'Bad schema name: {owner}')
    return owner


def reader_identity(conn):
    with conn.cursor() as cur:
        cur.execute("SELECT USER FROM dual")
        user = cur.fetchone()[0]
        cur.execute("SELECT privilege FROM user_sys_privs ORDER BY privilege")
        system_rights = [r[0] for r in cur.fetchall()]
        cur.execute("""SELECT table_name, privilege FROM user_tab_privs
                       WHERE grantee = USER ORDER BY table_name""")
        object_rights = cur.fetchall()
    return {'user': user,
            'system_rights': system_rights,
            'views': [t for t, p in object_rights if p == 'SELECT'],
            'other_rights': [f'{p} on {t}' for t, p in object_rights if p != 'SELECT']}


def describe_views(conn):
    with conn.cursor() as cur:
        cur.execute("""SELECT c.table_name, c.column_name, c.data_type, t.comments
                       FROM   all_tab_columns c
                       LEFT JOIN all_tab_comments t ON t.owner = c.owner AND t.table_name = c.table_name
                       WHERE  c.owner = :owner AND c.table_name LIKE 'V\\_AI\\_%' ESCAPE '\\'
                       ORDER BY c.table_name, c.column_id""", owner=schema_owner())
        rows = cur.fetchall()
    views = {}
    for table, column, data_type, comment in rows:
        views.setdefault(table, {'about': comment or '', 'columns': []})['columns'].append(f'{column.lower()} {data_type}')
    return views


def check_sql(sql, allowed):
    text = sql.strip().rstrip(';').strip()
    if not text:
        raise ValueError('The query is empty.')
    bare = re.sub(r"'(?:[^']|'')*'", "''", text)
    if ';' in bare or '--' in bare or '/*' in bare:
        raise ValueError('Only one plain SELECT is allowed.')
    if not re.match(r'(select|with)\b', bare, re.IGNORECASE):
        raise ValueError('The query must start with SELECT.')
    bad = FORBIDDEN.search(bare)
    if bad:
        raise ValueError(f'The query uses "{bad.group(0)}", which is not allowed.')
    if re.search(r'\bfor\s+update\b', bare, re.IGNORECASE):
        raise ValueError('FOR UPDATE is not allowed.')

    ctes = {m.lower() for m in re.findall(r'(?:\bwith\b|,)\s*([a-z_]\w*)\s+as\s*\(', bare, re.IGNORECASE)}
    allowed = {v.lower() for v in allowed}
    owner = schema_owner().lower()
    used = set()
    sources = re.findall(r'\bfrom\b(?=(.*?)' + CLAUSE_END + ')', bare, re.IGNORECASE | re.DOTALL)
    sources += re.findall(r'\bjoin\s+([^\s(]+)', bare, re.IGNORECASE)
    for chunk in sources:
        for part in chunk.split(','):
            part = part.strip()
            if not part or part.startswith('('):
                continue
            name = part.split()[0].lower()
            if '.' in name:
                schema, name = name.split('.', 1)
                if schema != owner:
                    raise ValueError(f'The query reads from another schema ({schema}).')
            if name in ctes or name == 'dual':
                continue
            if name not in allowed:
                raise ValueError(f'The query reads from {name}, which is not one of the v_ai_ views.')
            used.add(name)
    if not used:
        raise ValueError('The query does not read from any v_ai_ view.')
    return text, sorted(used)


def run_select(conn, sql):
    conn.rollback()
    with conn.cursor() as cur:
        cur.execute("SET TRANSACTION READ ONLY")
        cur.execute(f"SELECT * FROM ({sql}) FETCH FIRST {MAX_ROWS} ROWS ONLY")
        columns = [d[0].lower() for d in cur.description]
        rows = cur.fetchall()
    conn.rollback()
    return pd.DataFrame(rows, columns=columns)


SQL_PROMPT = """You write Oracle SQL for Almanac, a database of Rwanda's crop and livestock production (FAOSTAT, 1961 to 2024, forecasts for 2025).

You may read only these views:
{views}

Reply with JSON only: {{"sql": "<one Oracle SELECT>" or null, "reason": "answer" | "change_request" | "no_data"}}.
Rules:
- Write exactly one SELECT (or WITH ... SELECT). No semicolon, no comments, no INSERT, UPDATE, DELETE, MERGE, DDL or PL/SQL.
- Use only the views above, by their exact names. Use Oracle syntax: FETCH FIRST n ROWS ONLY, never LIMIT.
- Match item names loosely: UPPER(item_name) LIKE '%MAIZE%'.
- Return the columns that answer the question plus item_name and year where relevant, and round numbers to 2 decimals.
- If the question asks to add, change, approve, close or delete anything, return {{"sql": null, "reason": "change_request"}}.
- If none of the views holds the data the question needs (for example prices, rainfall, districts or other countries), return {{"sql": null, "reason": "no_data"}}. Never guess."""

ANSWER_PROMPT = """Question: {question}

The query that was run on {views}:
{sql}

Its result ({count} rows{cut}):
{rows}

Answer the question in one to three plain sentences, using only numbers that appear in the result and their units.
If the result does not answer the question, say that Almanac does not have that data. Do not add a source line."""


def gemini_client():
    from google import genai
    return genai.Client(api_key=os.environ['GEMINI_API_KEY'])


def ask_gemini(client, prompt, system=None, as_json=False):
    from google.genai import errors, types
    config = types.GenerateContentConfig(system_instruction=system, temperature=0,
                                         response_mime_type='application/json' if as_json else 'text/plain')
    try:
        response = client.models.generate_content(model=os.environ.get('GEMINI_MODEL', 'gemini-3.5-flash-lite'),
                                                  contents=prompt, config=config)
    except errors.APIError as problem:
        raise GeminiError(f'Gemini refused the request ({problem.code}): {problem.message}') from None
    return (response.text or '').strip()


def ask(question, conn=None, client=None):
    question = (question or '').strip()
    if not question:
        return AskResult(question, 'no_data', 'Please type a question.')
    if CHANGE_REQUEST.match(question):
        return AskResult(question, 'refused', REFUSED)

    own_conn = conn is None
    conn = conn or reader_connection()
    client = client or gemini_client()
    try:
        views = describe_views(conn)
        catalogue = '\n'.join(f"- {name.lower()}: {v['about']}\n  columns: {', '.join(v['columns'])}"
                              for name, v in views.items())
        reply = ask_gemini(client, question, system=SQL_PROMPT.format(views=catalogue), as_json=True)
        try:
            plan = json.loads(reply)
        except json.JSONDecodeError:
            return AskResult(question, 'error', 'The AI reply could not be read. Please ask again.')

        if not plan.get('sql'):
            if plan.get('reason') == 'change_request':
                return AskResult(question, 'refused', REFUSED)
            return AskResult(question, 'no_data', NO_DATA)

        try:
            sql, used = check_sql(plan['sql'], views.keys())
        except ValueError as problem:
            return AskResult(question, 'refused', BLOCKED, sql=f"-- blocked: {problem}\n{plan['sql']}")

        rows = run_select(conn, sql)
        if rows.empty:
            return AskResult(question, 'no_data', NO_DATA, sql=sql, views=used, rows=rows)

        shown = rows.head(ROWS_FOR_ANSWER)
        prompt = ANSWER_PROMPT.format(question=question, views=', '.join(used), sql=sql, count=len(rows),
                                      cut=f', first {len(shown)} shown' if len(rows) > len(shown) else '',
                                      rows=shown.to_csv(index=False))
        answer = ask_gemini(client, prompt)
        named = '; '.join(f'{SOURCES.get(v, v)} (view {v})' for v in used)
        return AskResult(question, 'answered', f'{answer}\n\nSource: {named}', sql=sql, views=used, rows=rows)
    except GeminiError as problem:
        return AskResult(question, 'error', str(problem))
    except oracledb.DatabaseError as problem:
        return AskResult(question, 'error', f'The database refused the query: {problem.args[0].message}')
    finally:
        if own_conn:
            conn.close()


DEMO = ['What was the maize yield in 2024?',
        'What was the price of beans in Kigali in 2023?',
        'Delete all the alerts.']

if __name__ == '__main__':
    connection = reader_connection()
    me = reader_identity(connection)
    print(f"Connected as {me['user']} | system rights: {', '.join(me['system_rights'])} | "
          f"can read: {', '.join(me['views'])} | other rights: {', '.join(me['other_rights']) or 'none'}\n")
    for q in sys.argv[1:] or DEMO:
        result = ask(q, conn=connection)
        print(f'Q: {result.question}\n[{result.outcome}] {result.answer}')
        if result.sql:
            print(f'SQL: {result.sql}')
        print()
    connection.close()
