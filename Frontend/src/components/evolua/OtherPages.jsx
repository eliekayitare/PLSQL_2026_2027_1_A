import { useState } from "react";
import { useInventory } from "./InventoryProvider";
import { Button, Icon } from "./Button";
import { PageHeading, StatusBadge } from "./Shared";
import { ChartPanel, demoTrends } from "./Charts";
import { inventorySummary, money, exportCsv } from "../../services/inventory";
export function AnalyticsPage() {
  const { products, movements } = useInventory();
  const [period, setPeriod] = useState("month");
  const summary = inventorySummary(products);
  return (
    <>
      <PageHeading
        title="Analytics & Reports"
        subtitle="Turn inventory data into a clearer view of your business."
      >
        <Button variant="outline" onClick={() => exportCsv("evolua-report.csv", products)}>
          <Icon name="download" />
          Download inventory report
        </Button>
      </PageHeading>
      <div className="summary-band">
        <div>
          <small>Inventory value</small>
          <strong>{money(summary.value)}</strong>
        </div>
        <div>
          <small>Stock movements</small>
          <strong>{movements.length}</strong>
        </div>
        <div>
          <small>Available units</small>
          <strong>{summary.quantity}</strong>
        </div>
        <select
          aria-label="Analytics period"
          className="form-select w-auto ms-auto align-self-center"
          value={period}
          onChange={(e) => setPeriod(e.target.value)}
        >
          <option value="month">This month</option>
          <option value="week">This week</option>
        </select>
      </div>
      <div className="charts-grid">
        <section className="panel">
          <div className="panel-heading">
            <h2>Stock Movement Analysis</h2>
          </div>
          <ChartPanel type="stock" period={period} />
        </section>
        <section className="panel">
          <div className="panel-heading">
            <h2>Sales Report</h2>
          </div>
          <ChartPanel type="sales" period={period} />
        </section>
        <section className="panel category-panel">
          <div className="panel-heading">
            <h2>Inventory by Category</h2>
          </div>
          <ChartPanel type="category" products={products} />
        </section>
      </div>
      <p className="forecast-note">
        Trend charts use a separate illustrative demo dataset. Inventory totals reflect current demo
        product records.
      </p>
    </>
  );
}
export function ForecastingPage() {
  const [windowSize, setWindowSize] = useState(3);
  const values = demoTrends.week.outgoing;
  const prediction = Math.round(values.slice(-windowSize).reduce((s, n) => s + n, 0) / windowSize);
  return (
    <>
      <PageHeading
        title="Demand Forecasting"
        subtitle="Plan ahead with transparent predictions and clear data sources."
      />
      <div className="settings-section">
        <h2>Moving Average</h2>
        <label htmlFor="forecast-window" className="form-label">
          Forecast window
        </label>
        <select
          id="forecast-window"
          className="form-select w-auto"
          value={windowSize}
          onChange={(e) => setWindowSize(Number(e.target.value))}
        >
          <option value="3">Last 3 days</option>
          <option value="5">Last 5 days</option>
          <option value="7">Last 7 days</option>
        </select>
        <p className="forecast-note">
          Source: 7-day illustrative stock-out series. This is not a trained production forecast.
        </p>
      </div>
      <div className="forecast-tiles">
        <section className="forecast-tile">
          <h2>Next-day aggregate demand</h2>
          <div className="metric-value">{prediction} units</div>
          <p>
            Simple average of the last {windowSize} demo days. No confidence interval is available.
          </p>
          <p>Recent observations: {values.join(", ")} units</p>
        </section>
        <section className="forecast-tile">
          <h2>Random Forest</h2>
          <span className="stock-badge warning">Not connected</span>
          <p className="mt-3">
            Prediction results are unavailable. A trained Python model and historical dataset are
            required.
          </p>
          <p>No prediction has been inferred.</p>
        </section>
      </div>
    </>
  );
}
export function UsersPage() {
  const { role } = useInventory();
  const users = [
    { name: "Alex Morgan", email: "alex@example.com", role: "Administrator" },
    { name: "Sarah Chen", email: "sarah@example.com", role: "Inventory Manager" },
    { name: "James Wilson", email: "james@example.com", role: "Stock Clerk" },
  ];
  if (role !== "Administrator") return <RestrictedPage />;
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
        <div className="table-footer">Demo members only · no authentication service connected</div>
      </section>
      <div className="settings-section">
        <h2>Role permissions</h2>
        <p>Administrator: all pages and inventory actions.</p>
        <p>Inventory Manager: inventory, sales, suppliers, purchase orders and reporting.</p>
        <p>
          Stock Clerk: view products, record stock movements and sales, view alerts and reports.
        </p>
        <p>
          These are interface previews only. Real access control and private user histories must be
          enforced by your future backend.
        </p>
      </div>
    </>
  );
}
function RestrictedPage() {
  return (
    <div className="empty-state">
      <Icon name="shield-lock" />
      <h2>Administrator view</h2>
      <p>This page is not available for the selected demo role.</p>
    </div>
  );
}
export function AuditPage() {
  const { audit, role } = useInventory();
  if (role !== "Administrator") return <RestrictedPage />;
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
  const { role, setNotice } = useInventory();
  const [workspace, setWorkspace] = useState("EVOLUA Workspace");
  const [alerts, setAlerts] = useState(true);
  if (role !== "Administrator") return <RestrictedPage />;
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
          <span className="stock-badge warning">Demo mode · not connected</span>
          <p className="mt-3">Python FastAPI / Oracle Database</p>
          <p>
            No live database or authentication connection is configured. Database credentials belong
            only on your future server.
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
  return (
    <>
      <PageHeading title="AI Inventory Chatbot" subtitle="Your read-only inventory assistant." />
      <div className="empty-state">
        <Icon name="database-lock" />
        <h2>Conversation setup pending</h2>
        <p>
          Separate user conversations are planned. Choose how chat history should be saved to
          complete the interface.
        </p>
        <span className="stock-badge warning">Database not connected</span>
        <p>
          Live answers and private user histories need your future FastAPI and sign-in service. No
          inventory records will be changed by the assistant.
        </p>
      </div>
    </>
  );
}
