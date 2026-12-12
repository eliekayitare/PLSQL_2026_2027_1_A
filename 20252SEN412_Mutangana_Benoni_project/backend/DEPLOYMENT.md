# Putting the Revision Assistant Platform on the internet

Three parts, three hosts:

| Part | Host | Cost |
|---|---|---|
| Oracle database (your PL/SQL) | Oracle Cloud Autonomous Database | Always Free tier exists; check current limits |
| Backend (Express + Socket.IO) | Render (Web Service) | free tier sleeps when idle |
| Frontend (React) | Vercel | free |

Do them in this order. Keep every password and secret out of GitHub.

## 1. Database on Oracle Cloud
1. Create an Oracle Cloud account and an **Autonomous Database** (Transaction Processing, "Always Free" if offered to you). Set an ADMIN password.
2. Open the database > **Database connection**. Under mTLS settings choose **Allow TLS connections only** (Edit > Mutual TLS authentication: not required) and set network access to **Secure access from anywhere** (or add your backend host's IP). This lets the backend connect with a plain connection string and no wallet.
3. In **Database actions > SQL**, as ADMIN, create the app user:
   ```
   CREATE USER revision IDENTIFIED BY "ChooseAStrongPassword1#";
   GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE, CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE TO revision;
   ALTER USER revision QUOTA UNLIMITED ON DATA;
   ```
4. Copy the **TLS connection string** (Database connection > TLS > pick the `_low` service). It is a long `(description=...)` text.
5. On your computer, in `backend\.env` put the cloud values for ORACLE_USER, ORACLE_PASSWORD and ORACLE_CONNECT_STRING (paste the whole string on one line), then run once:
   ```
   npm run db:reset
   npm run admin:create -- you@example.com "StrongPassword1" Your Name
   ```
   This builds all tables, packages and triggers in the cloud database. (If you must use the wallet instead of TLS, unzip it, set ORACLE_WALLET_DIR and ORACLE_WALLET_PASSWORD; the code supports it.)
6. Restore your local values in `.env` afterwards if you still want to develop locally.

## 2. Backend on Render
1. Put the project on GitHub. Make sure `.env` is in `.gitignore` and is NOT committed.
2. Render > New > Web Service > connect the repo. Root directory `backend`, build `npm install`, start `npm start` (or use `backend/render.yaml`).
3. Environment variables: NODE_ENV=production, ORACLE_USER, ORACLE_PASSWORD, ORACLE_CONNECT_STRING, JWT_SECRET and JWT_REFRESH_SECRET (long random, different), FRONTEND_URLS (your Vercel address, set after step 3), and OPENAI_API_KEY if you want AI online.
4. When it is live, open `https://YOUR-BACKEND.onrender.com/api/health`. It should answer.

## 3. Frontend on Vercel
1. Vercel > New Project > the same repo, root directory `frontend`, framework Vite.
2. Environment variables:
   ```
   VITE_API_BASE_URL=https://YOUR-BACKEND.onrender.com/api
   VITE_SOCKET_URL=https://YOUR-BACKEND.onrender.com
   ```
3. Deploy. `frontend/vercel.json` makes page refreshes work.
4. Go back to Render and set `FRONTEND_URLS=https://YOUR-SITE.vercel.app`, then redeploy the backend (otherwise the browser shows a CORS or network error).

## AI online
Ollama will not exist on the server. The AI quiz and assistant routes fall back to OpenAI when `OPENAI_API_KEY` is set (this costs money per use). The website help chatbot answers its built-in FAQ without any AI. For a presentation you can also show the AI features from your laptop with Ollama.

## Before real students use it
- Strong, unique JWT secrets and database password.
- Replace the SAMPLE pathway and programme data with official criteria.
- Fix the known security items (group chat membership check, token-expiry handling).
- Student marks are personal data: confirm the school or AUCA allows hosting them.
- Free Render services sleep: the first request after idle can take about a minute.
