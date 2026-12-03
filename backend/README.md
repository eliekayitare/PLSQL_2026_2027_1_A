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

The chatbot uses the locally installed Ollama server. Set `OLLAMA_MODEL` to the exact installed
model name. `OLLAMA_HOST` is optional and defaults to `http://127.0.0.1:11434`; `OLLAMA_TIMEOUT_MS`
defaults to 20000.

Ollama classifies the request into an allowlisted intent only. Backend code calls fixed Oracle
services, never model-generated SQL, and formats the answer from returned database rows. No user
credentials, access tokens or database connection information are sent to Ollama.

## Tests

Run the backend unit and route tests with `npm test`.
