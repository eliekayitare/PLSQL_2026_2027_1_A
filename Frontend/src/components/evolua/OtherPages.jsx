import { useCallback, useEffect, useRef, useState } from "react";
import { useInventory } from "./InventoryProvider";
import { Button, Icon } from "./Button";
import { PageHeading, StatusBadge } from "./Shared";
import { ChartPanel } from "./Charts";
import { exportCsv } from "../../services/inventory";
import { LiveDataStatus } from "./Shared";
import {
  apiRequest,
  askInventoryQuestion,
  clearInventoryConversation,
  readApiData,
} from "../../services/api";
import { useAuth } from "./AuthProvider";
export function AnalyticsPage() {
  const { liveData, liveDataLoading, liveDataErrors, refreshLiveData } = useInventory();
  const [period, setPeriod] = useState("12");
  const failedResource = [
    "products",
    "movements",
    "monthlySales",
    "storePerformance",
    "topProducts",
  ].find((resource) => liveDataErrors[resource]);
  const error = failedResource ? `${failedResource}: ${liveDataErrors[failedResource]}` : null;

  if (liveDataLoading || error) {
    return (
      <>
        <PageHeading
          title="Analytics & Reports"
          subtitle="Analysis of recorded EVOLUA sales and inventory data."
          dataSource="Oracle"
        />
        <LiveDataStatus loading={liveDataLoading} error={error} onRetry={refreshLiveData} />
      </>
    );
  }

  const numberFormat = new Intl.NumberFormat("en-US", { maximumFractionDigits: 2 });
  return (
    <>
      <PageHeading
        title="Analytics & Reports"
        subtitle="Analysis of recorded EVOLUA sales and inventory data."
        dataSource="Oracle"
      >
        <Button
          variant="outline"
          onClick={() => exportCsv("evolua-report.csv", liveData.monthlySales)}
        >
          <Icon name="download" />
          Download sales report
        </Button>
      </PageHeading>
      <div className="summary-band">
        <div>
          <small>Net sales amount</small>
          <strong>{numberFormat.format(liveData.metrics.netSalesTotal)}</strong>
        </div>
        <div>
          <small>Sales records</small>
          <strong>{numberFormat.format(liveData.metrics.salesRecordCount)}</strong>
        </div>
        <div>
          <small>Store performance records</small>
          <strong>{liveData.storePerformance.length}</strong>
        </div>
        <select
          aria-label="Sales history period"
          className="form-select w-auto ms-auto align-self-center"
          value={period}
          onChange={(e) => setPeriod(e.target.value)}
        >
          <option value="12">Last 12 months</option>
          <option value="24">Last 24 months</option>
        </select>
      </div>
      <div className="charts-grid">
        <section className="panel">
          <div className="panel-heading">
            <h2>Stock Movement Analysis</h2>
          </div>
          <ChartPanel type="stock" movements={liveData.movements} period={period} />
        </section>
        <section className="panel">
          <div className="panel-heading">
            <h2>Sales Report</h2>
          </div>
          <ChartPanel type="sales" monthlySales={liveData.monthlySales} period={period} />
        </section>
        <section className="panel category-panel">
          <div className="panel-heading">
            <h2>Inventory by Category</h2>
          </div>
          <ChartPanel
            type="category"
            products={liveData.products}
            categories={liveData.categories}
          />
        </section>
      </div>
      <div className="content-grid mt-4">
        <section className="panel">
          <div className="panel-heading">
            <h2>Top Products by Net Sales</h2>
          </div>
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th>Product</th>
                  <th>Net sales amount</th>
                  <th>Net quantity</th>
                  <th>Sales records</th>
                </tr>
              </thead>
              <tbody>
                {liveData.topProducts.map((product) => (
                  <tr key={product.PRODUCT_ID}>
                    <td>
                      {product.PRODUCT_NO} · {product.PRODUCT_DESCRIPTION}
                    </td>
                    <td>{numberFormat.format(Number(product.NET_SALES) || 0)}</td>
                    <td>{numberFormat.format(Number(product.NET_QUANTITY) || 0)}</td>
                    <td>{numberFormat.format(Number(product.SALES_RECORDS) || 0)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
            {!liveData.topProducts.length && (
              <div className="empty-state">No product sales records are available.</div>
            )}
          </div>
        </section>
        <section className="panel">
          <div className="panel-heading">
            <h2>Store Performance</h2>
          </div>
          <div className="table-wrap">
            <table className="table">
              <thead>
                <tr>
                  <th>Store</th>
                  <th>Net sales amount</th>
                  <th>Net quantity</th>
                </tr>
              </thead>
              <tbody>
                {liveData.storePerformance.map((store) => (
                  <tr key={store.STORE_ID}>
                    <td>{store.STORE_CODE}</td>
                    <td>{numberFormat.format(Number(store.NET_SALES) || 0)}</td>
                    <td>{numberFormat.format(Number(store.NET_QUANTITY) || 0)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
            {!liveData.storePerformance.length && (
              <div className="empty-state">No store sales records are available.</div>
            )}
          </div>
        </section>
      </div>
    </>
  );
}
export function ForecastingPage() {
  const { user } = useAuth();
  const [forecastData, setForecastData] = useState(null);
  const [accuracy, setAccuracy] = useState([]);
  const [loading, setLoading] = useState(true);
  const [generating, setGenerating] = useState(false);
  const [error, setError] = useState("");
  const [actionMessage, setActionMessage] = useState("");
  const canGenerate = ["ADMIN", "ANALYST"].includes(String(user?.role).toUpperCase());
  const loadForecastData = useCallback(async () => {
    setLoading(true);
    setError("");

    try {
      const [forecastResponse, accuracyResponse] = await Promise.all([
        readApiData("forecast"),
        readApiData("forecast/accuracy"),
      ]);
      setForecastData(forecastResponse);
      setAccuracy(accuracyResponse);
    } catch (loadError) {
      setError(loadError instanceof Error ? loadError.message : "Unable to load forecast data.");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    loadForecastData();
  }, [loadForecastData]);

  async function generateForecast() {
    setGenerating(true);
    setError("");
    setActionMessage("");

    try {
      await apiRequest("/forecast/generate", {
        method: "POST",
        body: JSON.stringify({ alpha: 0.3 }),
      });
      setActionMessage("Forecasts were generated and saved from recorded sales history.");
      await loadForecastData();
    } catch (generateError) {
      setError(
        generateError instanceof Error ? generateError.message : "Unable to generate forecasts.",
      );
    } finally {
      setGenerating(false);
    }
  }

  const forecasts = forecastData?.forecasts || [];
  const historicalDemand = forecastData?.historicalDemand || [];
  const numberFormat = new Intl.NumberFormat("en-US", { maximumFractionDigits: 2 });

  return (
    <>
      <PageHeading
        title="Demand Forecasting"
        subtitle="Recorded monthly unit sales and saved demand predictions."
        dataSource="Oracle"
      >
        {canGenerate && (
          <Button onClick={generateForecast} disabled={generating || loading}>
            <Icon name="graph-up-arrow" />
            {generating ? "Generating..." : "Generate forecast"}
          </Button>
        )}
      </PageHeading>
      {(loading || error) && (
        <LiveDataStatus loading={loading} error={error} onRetry={loadForecastData} />
      )}
      {actionMessage && (
        <div className="app-notice" role="status">
          {actionMessage}
        </div>
      )}
      {!loading && !error && (
        <>
          <div className="settings-section">
            <h2>Forecast scope</h2>
            <p>
              Forecasts use aggregate recorded sales quantity across all products and stores.
              Product/store selection is unavailable because the existing forecast table stores no
              product or store identifiers.
            </p>
          </div>
          <section className="panel">
            <div className="panel-heading">
              <div>
                <h2>Historical demand and predictions</h2>
                <p className="panel-subtitle">
                  Actual completed-month unit sales versus saved predictions
                </p>
              </div>
            </div>
            <ChartPanel type="forecast" historicalDemand={historicalDemand} forecasts={forecasts} />
          </section>
          <div className="content-grid mt-4">
            {forecasts.slice(0, 2).map((forecast) => (
              <section
                className="forecast-tile"
                key={`${forecast.FORECAST_MONTH}-${forecast.MODEL_NAME}`}
              >
                <h2>{forecast.MODEL_NAME.replaceAll("_", " ")}</h2>
                <div className="metric-value">
                  {numberFormat.format(Number(forecast.FORECAST_VALUE))}
                  <small> units predicted</small>
                </div>
                <p>Forecast period: {new Date(forecast.FORECAST_MONTH).toLocaleDateString()}</p>
                <p>Trained through: {new Date(forecast.TRAINING_END_MONTH).toLocaleDateString()}</p>
                {forecast.ACTUAL_DEMAND !== null && forecast.ACTUAL_DEMAND !== undefined ? (
                  <p>
                    Recorded actual demand: {numberFormat.format(Number(forecast.ACTUAL_DEMAND))}{" "}
                    units
                  </p>
                ) : (
                  <p>Actual demand for this forecast period is not available yet.</p>
                )}
              </section>
            ))}
          </div>
          <section className="panel mt-4">
            <div className="panel-heading">
              <h2>Saved forecasts</h2>
            </div>
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>Forecast month</th>
                    <th>Model</th>
                    <th>Predicted demand</th>
                    <th>Actual demand</th>
                    <th>Backtest MAE</th>
                    <th>Backtest RMSE</th>
                    <th>Training through</th>
                  </tr>
                </thead>
                <tbody>
                  {forecasts.map((forecast) => (
                    <tr key={forecast.FORECAST_ID}>
                      <td>{new Date(forecast.FORECAST_MONTH).toLocaleDateString()}</td>
                      <td>{forecast.MODEL_NAME.replaceAll("_", " ")}</td>
                      <td>{numberFormat.format(Number(forecast.FORECAST_VALUE))} units</td>
                      <td>
                        {forecast.ACTUAL_DEMAND === null || forecast.ACTUAL_DEMAND === undefined
                          ? "Not available"
                          : `${numberFormat.format(Number(forecast.ACTUAL_DEMAND))} units`}
                      </td>
                      <td>
                        {forecast.MAE === null ? "—" : numberFormat.format(Number(forecast.MAE))}
                      </td>
                      <td>
                        {forecast.RMSE === null ? "—" : numberFormat.format(Number(forecast.RMSE))}
                      </td>
                      <td>{new Date(forecast.TRAINING_END_MONTH).toLocaleDateString()}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {!forecasts.length && (
                <div className="empty-state">
                  <h2>No saved forecasts</h2>
                  <p>
                    Generate one when there are at least four consecutive completed sales months.
                  </p>
                </div>
              )}
            </div>
          </section>
          <section className="panel mt-4">
            <div className="panel-heading">
              <h2>Out-of-sample accuracy</h2>
            </div>
            <div className="table-wrap">
              <table className="table">
                <thead>
                  <tr>
                    <th>Model</th>
                    <th>Actual forecast periods</th>
                    <th>MAE</th>
                    <th>RMSE</th>
                  </tr>
                </thead>
                <tbody>
                  {accuracy.map((row) => (
                    <tr key={row.MODEL_NAME}>
                      <td>{row.MODEL_NAME.replaceAll("_", " ")}</td>
                      <td>{row.EVALUATION_PERIODS}</td>
                      <td>{numberFormat.format(Number(row.MAE))}</td>
                      <td>{numberFormat.format(Number(row.RMSE))}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {!accuracy.length && (
                <div className="empty-state">
                  Accuracy will appear only after a saved forecast month has matching actual sales
                  data.
                </div>
              )}
            </div>
          </section>
          <div className="settings-section">
            <h2>Method and limitations</h2>
            <p>
              Three-month moving average and simple exponential smoothing (alpha 0.3) use completed
              monthly positive sales quantities, excluding return rows. Backtest errors use up to
              the latest three observations with prior history; accuracy is separately calculated
              only where actual sales exist for a saved forecast month.
            </p>
            <p>
              A forecast requires at least four consecutive observed months. Missing months are not
              treated as zero sales. These aggregate models do not account for product/store-level
              variation, seasonality or confidence intervals.
            </p>
          </div>
        </>
      )}
    </>
  );
}
export function UsersPage() {
  const { user } = useAuth();
  const users = [
    { name: "Alex Morgan", email: "alex@example.com", role: "Administrator" },
    { name: "Sarah Chen", email: "sarah@example.com", role: "Inventory Manager" },
    { name: "James Wilson", email: "james@example.com", role: "Stock Clerk" },
  ];
  if (user?.role !== "ADMIN") return <RestrictedPage />;
  return (
    <>
      <PageHeading title="User Management" subtitle="Workspace members and their demo roles." />
      <section className="panel">
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th>User</th>
                <th>Email (demo)</th>
                <th>Role</th>
                <th>Status</th>
              </tr>
            </thead>
            <tbody>
              {users.map((u) => (
                <tr key={u.email}>
                  <td>{u.name}</td>
                  <td>{u.email}</td>
                  <td>{u.role}</td>
                  <td>
                    <StatusBadge status="Active" />
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <div className="table-footer">
          Demo member records only · account sign-in is authenticated by the backend
        </div>
      </section>
      <div className="settings-section">
        <h2>Role permissions</h2>
        <p>Administrator: all pages and inventory actions.</p>
        <p>Inventory Manager: inventory, sales, suppliers, purchase orders and reporting.</p>
        <p>
          Stock Clerk: view products, record stock movements and sales, view alerts and reports.
        </p>
        <p>
          These directory records are presentation-only. Access to this page is restricted by the
          authenticated backend role.
        </p>
      </div>
    </>
  );
}
function RestrictedPage() {
  return (
    <div className="empty-state">
      <Icon name="shield-lock" />
      <h2>Administrator access required</h2>
      <p>Your authenticated account does not have permission to open this page.</p>
    </div>
  );
}
export function AuditPage() {
  const { audit } = useInventory();
  const { user } = useAuth();
  if (user?.role !== "ADMIN") return <RestrictedPage />;
  return (
    <>
      <PageHeading title="Audit Logs" subtitle="A record of changes made in this demo session.">
        <Button variant="outline" onClick={() => exportCsv("evolua-audit.csv", audit)}>
          <Icon name="download" />
          Export
        </Button>
      </PageHeading>
      <section className="panel">
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th>Action</th>
                <th>Detail</th>
                <th>User</th>
                <th>Date</th>
              </tr>
            </thead>
            <tbody>
              {audit.map((a, i) => (
                <tr key={i}>
                  <td>{a.action}</td>
                  <td>{a.detail}</td>
                  <td>{a.by}</td>
                  <td>{a.date}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </>
  );
}
export function SettingsPage() {
  const { setNotice } = useInventory();
  const { user } = useAuth();
  const [workspace, setWorkspace] = useState("EVOLUA Workspace");
  const [alerts, setAlerts] = useState(true);
  if (user?.role !== "ADMIN") return <RestrictedPage />;
  return (
    <>
      <PageHeading title="Settings" subtitle="Workspace preferences and connection status." />
      <form
        onSubmit={(e) => {
          e.preventDefault();
          setNotice("Demo preferences saved for this session.");
        }}
      >
        <section className="settings-section">
          <h2>Workspace details</h2>
          <label htmlFor="workspace-name" className="form-label">
            Workspace name
          </label>
          <input
            id="workspace-name"
            required
            className="form-control"
            value={workspace}
            onChange={(e) => setWorkspace(e.target.value)}
          />
          <div className="row mt-3">
            <div className="col-6">
              <label className="form-label" htmlFor="currency">
                Currency
              </label>
              <select id="currency" className="form-select">
                <option>USD — US Dollar</option>
              </select>
            </div>
            <div className="col-6">
              <label className="form-label" htmlFor="timezone">
                Time zone
              </label>
              <select id="timezone" className="form-select">
                <option>UTC</option>
              </select>
            </div>
          </div>
        </section>
        <section className="settings-section">
          <h2>Notifications</h2>
          <div className="form-check form-switch">
            <input
              className="form-check-input"
              type="checkbox"
              id="email-alerts"
              checked={alerts}
              onChange={(e) => setAlerts(e.target.checked)}
            />
            <label className="form-check-label" htmlFor="email-alerts">
              Stock alert email preference
            </label>
          </div>
          <p className="form-hint">Email delivery is unavailable until a backend is connected.</p>
        </section>
        <section className="settings-section">
          <h2>Data connection</h2>
          <span className="stock-badge warning">Oracle reads · demo-only writes</span>
          <p className="mt-3">Express / Oracle Database</p>
          <p>
            Read-only inventory, sales, analytics, forecast and chatbot endpoints use the backend.
            Product, movement and preference writes are not connected to Oracle.
          </p>
        </section>
        <Button type="submit" className="mt-4">
          <Icon name="check-lg" />
          Save demo preferences
        </Button>
      </form>
    </>
  );
}
export function ChatPendingPage() {
  const { user } = useAuth();
  const conversationStorageKey = user?.userId
    ? `evolua_chat_conversation_${user.userId}`
    : null;
  const [messages, setMessages] = useState([
    {
      id: 0,
      role: "assistant",
      content:
        "Ask about recorded stock balances, products, low-stock alerts, movements, sales history, top products, store inventory or saved forecasts. I report database results for supported data questions and ask when something needs clarification.",
    },
  ]);
  const [question, setQuestion] = useState("");
  const [sending, setSending] = useState(false);
  const [clearing, setClearing] = useState(false);
  const [error, setError] = useState("");
  const nextId = useRef(1);
  const messageList = useRef(null);

  useEffect(() => {
    if (messageList.current) {
      messageList.current.scrollTop = messageList.current.scrollHeight;
    }
  }, [messages, sending]);

  async function sendQuestion(event) {
    event.preventDefault();
    const submittedQuestion = question.trim();

    if (!submittedQuestion || sending) return;

    setQuestion("");
    setError("");
    setMessages((previous) => [
      ...previous,
      { id: nextId.current++, role: "user", content: submittedQuestion },
    ]);
    setSending(true);

    try {
      const conversationId = conversationStorageKey
        ? sessionStorage.getItem(conversationStorageKey)
        : null;
      const response = await askInventoryQuestion(
        submittedQuestion,
        conversationId || undefined,
      );
      if (conversationStorageKey && response.conversationId) {
        sessionStorage.setItem(conversationStorageKey, response.conversationId);
      }
      setMessages((previous) => [
        ...previous,
        {
          id: nextId.current++,
          role: "assistant",
          content: response.message,
          records: response.records,
        },
      ]);
    } catch (requestError) {
      setError(
        requestError instanceof Error
          ? requestError.message
          : "The assistant could not complete the request.",
      );
    } finally {
      setSending(false);
    }
  }

  async function startNewConversation() {
    if (sending || clearing) return;

    const conversationId = conversationStorageKey
      ? sessionStorage.getItem(conversationStorageKey)
      : null;

    setError("");
    setClearing(true);

    try {
      if (conversationId) {
        await clearInventoryConversation(conversationId);
        sessionStorage.removeItem(conversationStorageKey);
      }

      setMessages([
        {
          id: 0,
          role: "assistant",
          content:
            "Ask about recorded stock balances, products, low-stock alerts, movements, sales history, top products, store inventory or saved forecasts. I report database results for supported data questions and ask when something needs clarification.",
        },
      ]);
      nextId.current = 1;
    } catch (requestError) {
      setError(
        requestError instanceof Error
          ? requestError.message
          : "The conversation could not be cleared.",
      );
    } finally {
      setClearing(false);
    }
  }

  return (
    <>
      <PageHeading
        title="AI Inventory Chatbot"
        subtitle="Read-only Oracle data answers, with clarification when a request is ambiguous or unsupported."
        dataSource="Intent matching + Gemini + Oracle"
      />
      <section className="panel chatbot-panel">
        <div className="d-flex justify-content-end px-3 pt-3">
          <Button
            type="button"
            variant="outline-secondary"
            onClick={startNewConversation}
            disabled={sending || clearing}
          >
            <Icon name="plus-circle" />
            New conversation
          </Button>
        </div>
        <div
          className="chatbot-messages"
          aria-live="polite"
          aria-label="Conversation"
          ref={messageList}
        >
          {messages.map((message) => (
            <article
              className={`chatbot-message ${message.role === "user" ? "chatbot-message-user" : ""}`}
              key={message.id}
            >
              <strong>{message.role === "user" ? "You" : "EVOLUA assistant"}</strong>
              <p>{message.content}</p>
              {message.records?.length > 0 && <ChatbotRecords records={message.records} />}
            </article>
          ))}
          {sending && (
            <div className="chatbot-message" role="status">
              <strong>EVOLUA assistant</strong>
              <p>Checking Oracle records…</p>
            </div>
          )}
        </div>
        {error && (
          <div className="alert alert-danger m-3 mb-0" role="alert">
            {error}
          </div>
        )}
        <form className="chatbot-form" onSubmit={sendQuestion}>
          <label className="visually-hidden" htmlFor="chatbot-question">
            Ask about EVOLUA data
          </label>
          <input
            id="chatbot-question"
            className="form-control"
            value={question}
            maxLength={500}
            onChange={(event) => setQuestion(event.target.value)}
            placeholder="Ask about actual stock, sales or forecasts..."
            disabled={sending}
          />
          <Button type="submit" disabled={sending || !question.trim()}>
            <Icon name="send" />
            Send
          </Button>
        </form>
        <p className="chatbot-disclaimer">
          Gemini classifies questions and follow-ups only. Supported data queries use the
          allowlisted Oracle package, which creates the response message and records. Clarification
          prompts are used when an operation is unsupported or ambiguous.
        </p>
      </section>
    </>
  );
}

function ChatbotRecords({ records }) {
  if (!Array.isArray(records) || records.length === 0) return null;

  const columns = Object.keys(records[0]);

  function displayValue(value) {
    if (value === null || value === undefined) return "-";
    if (typeof value === "object") return JSON.stringify(value);
    return String(value);
  }

  return (
    <div className="table-wrap chatbot-records">
      <table className="table" aria-label="Oracle records">
        <thead>
          <tr>
            {columns.map((column) => (
              <th key={column} scope="col">
                {column.replace(/_/g, " ")}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {records.map((record, rowIndex) => (
            <tr key={rowIndex}>
              {columns.map((column) => (
                <td key={column}>{displayValue(record[column])}</td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
