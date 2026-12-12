# Revision Assistant Platform: how to run it

## What must be installed (once)
1. Node.js 18 or newer (https://nodejs.org)
2. Oracle Database (you use Oracle AI Database 26ai Free, service FREEPDB1). The database user `revision` must exist: run `database/00_create_user.sql` once as SYSTEM, connected to FREEPDB1.
3. Ollama (https://ollama.com), then in a terminal: `ollama pull mistral`. Needed only for the AI quiz generator, the AI assistant and the website chatbot's fallback answers. The first answer is slow on a computer without a graphics card.

## First time
1. Double-click `backend\setup.bat`. It installs packages, creates `.env` from `.env.example` (Notepad opens: set `ORACLE_PASSWORD`, `JWT_SECRET`, `JWT_REFRESH_SECRET`, check `ORACLE_CONNECT_STRING=localhost:1521/FREEPDB1`), builds all tables, packages and triggers, and can create an admin account.
2. Double-click `backend\start-backend.bat`. You should see that Oracle is connected and the server is on port 5000.
3. Double-click `frontend\start-frontend.bat`. Open http://localhost:3000 (Vite prints the address).

## Every day after that
Make sure Oracle and Ollama are running, then start-backend.bat and start-frontend.bat.

## Without the .bat files
```
cd backend
npm install
npm run db:reset                (wipes all data)
npm run admin:create -- you@example.com "StrongPassword1" Your Name
npm run dev

cd frontend
npm install
npm run dev
```

## Accounts
- Register creates a Student or a Teacher. Admin cannot be chosen on the register page; create it with `npm run admin:create`.
- After `db:reset` every account is gone: register again.

## Where things are in the app
- Learn: lessons, practice per topic, weak topics, level progression
- Reports: add school marks (PDF upload is optional, or type them) and see the integrity checks
- Review Reports (teacher/admin): approve or reject flagged reports
- Guidance: pathway (S3) or programme (S6/L5) recommendations from marks, practice and interests
- The pathway and programme entries are SAMPLE data. Replace them with official criteria before real use.

## Common problems
- `rs is not recognized`: you typed it outside nodemon. Use `npm run dev`.
- `Network error` on the website: the backend is not running, or frontend\.env does not point to http://localhost:5000/api. Restart the frontend after changing .env.
- AI does not answer: start Ollama and check `ollama list` shows mistral.
- `db:reset` fails: copy the full error text and send it to Claude.
- `check-env.bat` collects version information if something about Oracle is unclear. It never prints your passwords.
