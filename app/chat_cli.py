"""
chat_cli.py - Step 8.4: try the chatbot in the terminal before building the website.
Run from this folder:   python chat_cli.py      (type 'quit' to stop)
"""
import db
from ai import ChatSession

_, users, _ = db.select("SELECT username, full_name, role_name, is_active FROM v_app_users ORDER BY username")
print('Users:')
for i, u in enumerate(users, 1):
    print(f"  {i}. {u['username']:10} {u['full_name']:25} {u['role_name']:20} active={u['is_active']}")
user = users[int(input('Sign in as number: ')) - 1]
session = ChatSession(user['username'], user['full_name'], user['role_name'])
print(f"\nSigned in as {user['username']} ({user['role_name']}). Ask a question, or type quit.\n")

while True:
    question = input('You: ').strip()
    if question.lower() in ('quit', 'exit', ''):
        break
    reply = session.send(question)
    print(f"\nBot ({reply['model']}):\n{reply['answer']}")
    for r in reply['results']:
        print(f"\n  [{r['title']}] {len(r['rows'])} rows" + (f", {r['chart']['type']} chart" if r['chart'] else '')
              + (f"  ERROR: {r['error']}" if r.get('error') else ''))
        print(f"  SQL used:\n  {r['sql']}")
    for a in reply['actions']:
        print(f"\n  Prepared action: {a['summary']}\n  PL/SQL: {a['plsql']}")
        if input('  Confirm? (y/n): ').strip().lower() == 'y':
            outcome = session.confirm(a['id'])
            print(('  OK  ' if outcome['ok'] else '  REFUSED  ') + outcome['message'])
        else:
            session.cancel(a['id'])
            print('  Cancelled.')
    print()
