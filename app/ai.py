"""
ai.py - the chatbot: Gemini + the tools in tools.py.
One ChatSession per signed-in person. If a model is busy (503) or rate-limited (429),
the same conversation continues on the next model in GEMINI_MODELS.
"""
import os
import time

from dotenv import load_dotenv
from google import genai
from google.genai import errors, types

from tools import Toolbox

load_dotenv()
MODELS = [m.strip() for m in os.getenv('GEMINI_MODELS', 'gemini-3.5-flash-lite,gemini-3.1-flash-lite').split(',')]
client = genai.Client(api_key=os.environ['GEMINI_API_KEY'])

RULES = """You are the assistant of a website about Rwanda's export diversification, built on UN Comtrade data
(2014-2025, products as 4-digit HS codes) stored in Oracle. The signed-in user is {username} ({full_name}),
role {role}.

Rules:
- Every number you give must come from a tool result in this conversation. Never guess or use memory.
- Exports never include re-exports. Give US$ amounts in millions (e.g. $2,221.2 million) unless tiny.
- If the user names a product, call find_product first to get its 4-digit code.
- Prefer the ready-made tools. Use run_select_on_views only when none of them fits.
- When a result is limited to the top N, say so (e.g. "the 10 largest of 552"; use total_matching if given).
- Thresholds and alerts are about IMPORT growth of products Rwanda also exports.
- 2026 values are predictions, not actual data: always say so.
- To change anything (thresholds, priorities, watchlist, users), call a prepare_ tool. It does NOT run
  the change: tell the user to check the PL/SQL shown and click Confirm. Never claim it is done.
- Do not refuse actions because of the user's role: the database rules check that after Confirm.
- Keep answers short and clear: a few sentences, then the key numbers. The website shows the table,
  chart and SQL under your answer, so do not repeat SQL or long tables."""


class ChatSession:
    def __init__(self, username, full_name, role_name):
        self.toolbox = Toolbox(username, role_name)
        self.config = types.GenerateContentConfig(
            system_instruction=RULES.format(username=username, full_name=full_name, role=role_name),
            tools=self.toolbox.functions(),
            automatic_function_calling=types.AutomaticFunctionCallingConfig(maximum_remote_calls=8))
        self.history = []      # the whole conversation, kept here so it can move to another model
        self.notes = []        # results of confirmed actions, told to the AI with the next message

    def send(self, message):
        """Sends one user message. Returns the answer, the model used, the queries run and the prepared actions."""
        if self.notes:
            message = '[Website note: ' + ' '.join(self.notes) + ']\n' + message
            self.notes = []
        for model in MODELS:
            for attempt in (1, 2):
                self.toolbox.results, before = [], set(self.toolbox.actions)
                try:
                    chat = client.chats.create(model=model, config=self.config, history=self.history)
                    response = chat.send_message(message)
                except (errors.ServerError, errors.ClientError) as e:
                    if e.code not in (429, 503):
                        raise
                    time.sleep(2)
                    continue
                self.history = chat.get_history()
                new_actions = [a for i, a in self.toolbox.actions.items() if i not in before]
                return {'answer': response.text or '(no answer text)', 'model': model,
                        'results': self.toolbox.results, 'actions': new_actions}
        return {'answer': 'All AI models are busy right now. Please try again in a minute.',
                'model': None, 'results': [], 'actions': []}

    def confirm(self, action_id):
        outcome = self.toolbox.confirm(action_id)
        self.notes.append(('Confirmed and done: ' if outcome['ok'] else 'Confirmed but refused by the '
                           'database: ') + outcome['message'])
        return outcome

    def cancel(self, action_id):
        self.toolbox.cancel(action_id)
        self.notes.append(f'The user cancelled prepared action {action_id}.')
