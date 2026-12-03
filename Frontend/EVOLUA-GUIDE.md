# EVOLUA project guide

## Run locally

Start the backend and frontend in separate terminals from the repository root.

Backend:

```powershell
cd .\backend
npm run dev
```

Frontend:

```powershell
cd .\Frontend
bun run dev
```

The backend uses the existing Oracle connection settings from its local `.env` file. Do not commit
that file or database credentials. The frontend API base URL can be set with
`VITE_API_BASE_URL`; by default it uses `http://localhost:5000/api`.

## Live Oracle views

The authenticated frontend sends its JWT through `src/services/api.js`. The dashboard, analytics,
product catalogue, inventory balances, stock movements, alerts and forecasting pages read data from
the Express API. These screens are read-only because the connected API currently exposes read
endpoints for those records, not product or movement write endpoints.

The current inventory API does not provide product price or reorder thresholds. The interface does
not calculate those values or infer a low-stock state from quantity alone. Stock alerts are shown
from the database alert records.

Sales, suppliers, purchase orders, audit logs and workspace preference workflows that lack
corresponding API endpoints remain labelled demo-only.

## Demand forecasting

The backend forecasts aggregate monthly positive `SALES.QTY_SOLD`, excluding return rows and
excluding the current partial month. It saves three-month moving-average and simple-exponential-
smoothing predictions in the existing `EVOLUA_SALES_FORECAST` table. Backtests use up to the latest
three observations with preceding history; actual-versus-predicted accuracy is reported only when
closed-month actual sales exist for a saved forecast month.

At least four consecutive months with recorded sales are required. A missing month is not treated
as zero demand. The current forecast table has no product or store identifiers, so forecasts are
aggregate across products and stores. The models do not account for seasonality and do not provide
confidence intervals.

## EVOLUA chatbot

The authenticated `POST /api/chatbot/questions` endpoint sends the question from React to Gemini for
strictly structured intent classification. Configure `GEMINI_API_KEY` and
`GEMINI_MODEL=gemini-3.5-flash-lite` in `backend/.env`; the API key must never be exposed to the
frontend. The backend validates the JSON intent and parameters, then calls the fixed
`PKG_EVOLUA_CHATBOT.ASK_QUESTION` procedure. Gemini does not generate SQL or answer with database
facts. React displays the exact response message and actual records returned by PL/SQL.

The chatbot supports recorded stock, product details, threshold-based low stock, movements, monthly
sales, top products, store inventory, saved unit-demand forecasts and active alerts. Unfiltered
monthly sales and top-products requests reuse `PKG_DASHBOARD_ANALYTICS`; other read operations use
the new read-only chatbot package. Conversation history stays in the current browser session and is
not stored in Oracle. Install `backend/database/packages/03_evolua_chatbot_package.sql` in the
`STOCK` schema before using the endpoint.

## Validation commands

```powershell
cd .\backend
npm test
```

```powershell
cd .\Frontend
npm run test
npm run lint
npm run build
```
