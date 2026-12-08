# EVOLUA backend

The backend is an Express API using the existing Oracle connection pool. Start it from this
directory with `npm run dev` (or `npm start` for a non-watch run). Oracle credentials and the JWT
secret must remain in the local `.env` file.

The frontend defaults to `http://localhost:5000/api`; set `VITE_API_BASE_URL` when using a
different API host.

## Protected endpoints

- `POST /api/auth/login` and `GET /api/auth/me`
- `GET /api/analytics/kpis`
- `GET /api/analytics/monthly-sales`
- `GET /api/analytics/top-products`
- `GET /api/analytics/stores`
- `GET /api/analytics/inventory-summary`
- `GET /api/analytics/lowest-stock`
- `GET /api/inventory/products`
- `GET /api/inventory/stores`
- `GET /api/inventory/balances`
- `GET /api/inventory/movements`
- `GET /api/inventory/alerts`
- `GET /api/forecast` and `GET /api/forecast/accuracy`
- `POST /api/forecast/generate` (Admin or Analyst)
- `POST /api/chatbot/questions`

All endpoints other than login require a bearer JWT. Forecast generation is restricted by the
backend role middleware. The chatbot is read-only and requires authentication.

## Forecast implementation

Forecasting reads completed monthly positive `SALES.QTY_SOLD` totals and excludes return rows. It
generates a three-month moving average and simple exponential smoothing forecast for the month
following the latest consecutive observed sales month. Backtest MAE/RMSE use up to the latest three
available held-out months. Accuracy reports only saved forecasts for which a completed-month
actual exists.

Forecast records use the existing `EVOLUA_SALES_FORECAST` table. Its schema has no product or store
columns, so forecasts are aggregate across those dimensions. The current model does not handle
seasonality or confidence intervals. Existing historical forecast rows from the older
revenue-based procedure are not included in the unit-demand API.

## Chatbot configuration

Set `GEMINI_API_KEY` and `GEMINI_MODEL=gemini-3.5-flash-lite` in the backend's local `.env`, using
`.env.example` as a template. Keep the key server-side; do not add it to frontend environment
variables. The backend calls Gemini's `generateContent` endpoint with JSON-constrained intent output
and validates the returned structure, allowlisted intent, parameter types, lengths, dates and
limits before accessing Oracle.

Deterministic matching handles common stock and sales wording; Gemini classifies unfamiliar wording
and contextual follow-ups into validated structured intents. Neither generates SQL or the chatbot's
data answer. The backend calls the fixed `PKG_EVOLUA_CHATBOT.ASK_QUESTION` procedure, which returns a
status, its own message and a `SYS_REFCURSOR` of actual records. The API preserves that message and
record set for React.

The package supports distinct in-stock product counts, available-unit totals, zero-stock product
counts and zero-stock product/store lists in addition to the existing read operations. These
operations are allowlisted in Node.js and implemented as fixed package queries.

Conversation context is held in bounded Node.js process memory: at most 8 interpreted turns per
conversation, 500 active conversations, and a 30-minute idle lifetime. Context is keyed to the
authenticated user and contains validated interpretation, parameters, and product/store identifiers,
not stock or sales values. Follow-up data questions execute Oracle again. The conversation ID is
kept in browser session storage per user; `DELETE /api/chatbot/conversations/:conversationId` clears
the server-side context. Context is lost on backend restart and is not shared across backend
instances.

For unfiltered monthly sales and top-products requests, the new package reuses
`PKG_DASHBOARD_ANALYTICS.GET_MONTHLY_SALES` and `GET_TOP_PRODUCTS`. Other supported read operations
use fixed queries in the chatbot package; no write procedures are called.

Install `database/packages/03_evolua_chatbot_package.sql` in the `STOCK` schema after the existing
access-control and dashboard analytics packages. It adds a package only; no tables or other schema
objects are changed. Live package compilation and Oracle execution must be verified in the target
database before deployment.

## Tests

Run the backend unit and route tests with `npm test`. Run the real-database chatbot regressions
with `npm run test:oracle`; they use the configured Oracle connection and live inventory data.
