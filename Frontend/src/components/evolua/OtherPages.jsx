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
  createUser,
  listAuditLogs,
  listStockThresholds,
  listUserRoles,
  listUsers,
  readApiData,
  saveStockThreshold,
  updateUser,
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
function forecastEvaluationLabel(periods) {
  const monthCount = Number(periods);
  if (!Number.isInteger(monthCount) || monthCount < 1) return "Not recorded";
  if (monthCount === 12) return "Required 12-month chronological evaluation";
  return `${monthCount}-month shorter chronological fallback`;
}

function parseOptionalScopeId(value, label) {
  const trimmed = value.trim();
  if (!trimmed) return null;
  if (!/^[1-9]\d*$/.test(trimmed) || !Number.isSafeInteger(Number(trimmed))) {
    throw new Error(`${label} must be a positive integer.`);
  }
  return Number(trimmed);
}

export function ForecastingPage() {
  const { user } = useAuth();
  const [forecastData, setForecastData] = useState(null);
  const [accuracy, setAccuracy] = useState([]);
  const [target, setTarget] = useState("SALES_QUANTITY");
  const [horizon, setHorizon] = useState(1);
  const [scopeInputs, setScopeInputs] = useState({ productId: "", storeId: "" });
  const [scope, setScope] = useState({ productId: null, storeId: null });
  const [evaluationResult, setEvaluationResult] = useState(null);
  const [loading, setLoading] = useState(true);
  const [generating, setGenerating] = useState(false);
  const [error, setError] = useState("");
  const [actionMessage, setActionMessage] = useState("");
  const canGenerate = ["ADMIN", "ANALYST"].includes(String(user?.role).toUpperCase());
  const loadForecastData = useCallback(async () => {
    setLoading(true);
    setError("");

    try {
      const query = new URLSearchParams({ target, horizon: String(horizon) });
      if (scope.productId !== null) query.set("productId", String(scope.productId));
      if (scope.storeId !== null) query.set("storeId", String(scope.storeId));
      const [forecastResponse, accuracyResponse] = await Promise.all([
        readApiData(`forecast?${query.toString()}`),
        readApiData(`forecast/accuracy?${query.toString()}`),
      ]);
      setForecastData(forecastResponse);
      setAccuracy(accuracyResponse);
    } catch (loadError) {
      setError(loadError instanceof Error ? loadError.message : "Unable to load forecast data.");
    } finally {
      setLoading(false);
    }
  }, [horizon, scope.productId, scope.storeId, target]);

  useEffect(() => {
    loadForecastData();
  }, [loadForecastData]);

  async function generateForecast() {
    setGenerating(true);
    setError("");
    setActionMessage("");

    try {
      const response = await apiRequest("/forecast/generate", {
        method: "POST",
        body: JSON.stringify({ target, horizon, ...scope }),
      });
      const evaluation = response.data?.evaluationPeriod;
      setEvaluationResult(response.data || null);
      setActionMessage(
        evaluation?.type === "SHORTER_CHRONOLOGICAL_FALLBACK"
          ? `Forecasts were saved using a ${evaluation.months}-month shorter chronological fallback. Both methods used the same test months; the required twelve-month evaluation remains unavailable.`
          : `Forecasts were saved using ${evaluation?.months || 12} shared chronological test months.`,
      );
      await loadForecastData();
    } catch (generateError) {
      setError(
        generateError instanceof Error ? generateError.message : "Unable to generate forecasts.",
      );
    } finally {
      setGenerating(false);
    }
  }

  function applyForecastScope() {
    try {
      setScope({
        productId: parseOptionalScopeId(scopeInputs.productId, "Product ID"),
        storeId: parseOptionalScopeId(scopeInputs.storeId, "Store ID"),
      });
      setActionMessage("");
      setError("");
    } catch (scopeError) {
      setError(scopeError instanceof Error ? scopeError.message : "Invalid forecast scope.");
    }
  }

  function clearForecastScope() {
    setScopeInputs({ productId: "", storeId: "" });
    setScope({ productId: null, storeId: null });
  }

  const forecasts = forecastData?.forecasts || [];
  const historicalDemand = forecastData?.historicalDemand || [];
  const historyCoverage = forecastData?.historyCoverage;
  const forecastStorage = forecastData?.forecastStorage;
  const forecastStorageReady = forecastStorage?.ready !== false;
  const numberFormat = new Intl.NumberFormat("en-US", { maximumFractionDigits: 2 });

  return (
    <>
      <PageHeading
        title="Demand Forecasting"
        subtitle="Completed-month sales and saved predictions for the selected target and scope."
        dataSource="Oracle"
      >
        {canGenerate && (
          <Button
            onClick={generateForecast}
            disabled={
              generating ||
              loading ||
              historyCoverage?.canGenerate === false ||
              !forecastStorageReady
            }
          >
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
            {!forecastStorageReady && (
              <p className="mb-3" role="alert">
                Forecast saving is unavailable because Oracle forecast storage is missing or has
                incompatible schema components (
                {[...(forecastStorage.missingColumns || []), ...(forecastStorage.missingConstraints || [])].join(", ")}).
                Apply{" "}
                {forecastStorage.migration} before generating forecasts. Existing forecast records
                are preserved by this additive migration.
              </p>
            )}
            {historyCoverage?.canGenerate === false && (
              <p className="mb-3" role="status">
                Forecast generation is unavailable: Oracle has {historyCoverage.consecutiveMonths}{" "}
                consecutive completed sales months. At least{" "}
                {historyCoverage.minimumRequiredForForecast} are needed for training and one shared
                test month.
                {historyCoverage.firstConsecutiveMonth && historyCoverage.latestMonth
                  ? ` The available consecutive range is ${new Date(`${historyCoverage.firstConsecutiveMonth}T00:00:00`).toLocaleDateString()} through ${new Date(`${historyCoverage.latestMonth}T00:00:00`).toLocaleDateString()}.`
                  : ""}
                No forecast or accuracy result will be produced until that minimum is met.
              </p>
            )}
            {historyCoverage?.canGenerate &&
              !historyCoverage.requiredTwelveMonthEvaluationAvailable && (
                <p className="mb-3" role="status">
                  The required twelve-month evaluation is unavailable: Oracle has{" "}
                  {historyCoverage.consecutiveMonths} consecutive completed sales months;{" "}
                  {historyCoverage.minimumRequiredForTwelveMonthEvaluation} are needed.                   Forecast calculation
                    {forecastStorageReady ? " and saving are available" : " will be available after the storage migration"}
                    {" "}using a separately labelled {historyCoverage.fallbackEvaluationMonths}
                  -month shorter chronological fallback. Both methods will use those exact same
                  test months. The fallback is not the required twelve-month evaluation.
                  {historyCoverage.firstConsecutiveMonth && historyCoverage.latestMonth
                    ? ` Available history: ${new Date(`${historyCoverage.firstConsecutiveMonth}T00:00:00`).toLocaleDateString()} through ${new Date(`${historyCoverage.latestMonth}T00:00:00`).toLocaleDateString()}.`
                    : ""}
                </p>
            )}
            <div className="row g-3">
              <div className="col-md-4">
                <label className="form-label" htmlFor="forecast-target">Forecast target</label>
                <select id="forecast-target" className="form-select" value={target} onChange={(event) => setTarget(event.target.value)}>
                  <option value="SALES_QUANTITY">Sales quantity</option>
                  <option value="SALES_AMOUNT">Sales amount</option>
                </select>
              </div>
              <div className="col-md-4">
                <label className="form-label" htmlFor="forecast-horizon">Forecast horizon</label>
                <select id="forecast-horizon" className="form-select" value={horizon} onChange={(event) => setHorizon(Number(event.target.value))}>
                  {[1, 3, 6, 9, 12].map((months) => <option key={months} value={months}>{months} month{months === 1 ? "" : "s"}</option>)}
                </select>
              </div>
              <div className="col-md-4">
                <label className="form-label" htmlFor="forecast-product-id">Product ID (optional)</label>
                <input
                  id="forecast-product-id"
                  className="form-control"
                  type="number"
                  min="1"
                  step="1"
                  value={scopeInputs.productId}
                  onChange={(event) => setScopeInputs((current) => ({ ...current, productId: event.target.value }))}
                />
              </div>
              <div className="col-md-4">
                <label className="form-label" htmlFor="forecast-store-id">Store ID (optional)</label>
                <input
                  id="forecast-store-id"
                  className="form-control"
                  type="number"
                  min="1"
                  step="1"
                  value={scopeInputs.storeId}
                  onChange={(event) => setScopeInputs((current) => ({ ...current, storeId: event.target.value }))}
                />
              </div>
              <div className="col-12 d-flex align-items-center gap-2">
                <button className="btn btn-outline-secondary" type="button" onClick={applyForecastScope}>
                  Apply scope
                </button>
                <button className="btn btn-link" type="button" onClick={clearForecastScope}>
                  Clear scope
                </button>
                <span className="form-text">
                  Enter Oracle IDs to include only matching sales. Blank IDs use all products or stores.
                </span>
              </div>
            </div>
          </div>
          {evaluationResult && (
            <section className="panel mb-4">
              <div className="panel-heading">
                <div>
                  <h2>
                    {forecastEvaluationLabel(evaluationResult.evaluationPeriod?.months)} model
                    comparison
                  </h2>
                  <p className="panel-subtitle">
                    Both models were evaluated on the same chronological test months. Selected
                    model: {evaluationResult.selectedModel?.replaceAll("_", " ")}.
                    {!evaluationResult.evaluationPeriod?.requiredTwelveMonthEvaluationAvailable &&
                      " This shorter fallback does not satisfy the required twelve-month evaluation."}
                  </p>
                </div>
              </div>
              <div className="table-wrap">
                <table className="table">
                  <thead>
                    <tr>
                      <th>Test month</th>
                      <th>Actual</th>
                      <th>Moving average prediction</th>
                      <th>Moving average error</th>
                      <th>Linear regression prediction</th>
                      <th>Linear regression error</th>
                    </tr>
                  </thead>
                  <tbody>
                    {(evaluationResult.evaluationMonths || []).map((row) => (
                      <tr key={row.month}>
                        <td>{new Date(`${row.month}T00:00:00`).toLocaleDateString()}</td>
                        <td>{numberFormat.format(row.actual)}</td>
                        <td>{numberFormat.format(row.movingAverage.predicted)}</td>
                        <td>{numberFormat.format(row.movingAverage.error)}</td>
                        <td>{numberFormat.format(row.linearRegression.predicted)}</td>
                        <td>{numberFormat.format(row.linearRegression.error)}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
              <p className="panel-subtitle px-3">
                MAE — moving average: {numberFormat.format(evaluationResult.comparison.movingAverage.mae)};
                linear regression: {numberFormat.format(evaluationResult.comparison.linearRegression.mae)}.
                RMSE — moving average: {numberFormat.format(evaluationResult.comparison.movingAverage.rmse)};
                linear regression: {numberFormat.format(evaluationResult.comparison.linearRegression.rmse)}.
              </p>
            </section>
          )}
          <section className="panel">
            <div className="panel-heading">
              <div>
                <h2>Historical demand and predictions</h2>
                <p className="panel-subtitle">
                  Actual completed-month {target === "SALES_AMOUNT" ? "sales amount" : "unit sales"} versus saved predictions
                  {" "}for horizon {horizon}, product {scope.productId ?? "all"}, store {scope.storeId ?? "all"}.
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
                  <small> {target === "SALES_AMOUNT" ? "amount" : "units"} predicted</small>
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
                    <th>Horizon</th>
                    <th>Product ID</th>
                    <th>Store ID</th>
                    <th>Predicted demand</th>
                    <th>Actual demand</th>
                    <th>Backtest MAE</th>
                    <th>Backtest RMSE</th>
                    <th>Evaluation</th>
                    <th>Training through</th>
                  </tr>
                </thead>
                <tbody>
                  {forecasts.map((forecast) => (
                    <tr key={forecast.FORECAST_ID}>
                      <td>{new Date(forecast.FORECAST_MONTH).toLocaleDateString()}</td>
                      <td>{forecast.MODEL_NAME.replaceAll("_", " ")}</td>
                      <td>{forecast.FORECAST_HORIZON} months</td>
                      <td>{forecast.PRODUCT_ID ?? "All"}</td>
                      <td>{forecast.STORE_ID ?? "All"}</td>
                      <td>{numberFormat.format(Number(forecast.FORECAST_VALUE))} {target === "SALES_AMOUNT" ? "amount" : "units"}</td>
                      <td>
                        {forecast.ACTUAL_DEMAND === null || forecast.ACTUAL_DEMAND === undefined
                          ? "Not available"
                          : `${numberFormat.format(Number(forecast.ACTUAL_DEMAND))} ${target === "SALES_AMOUNT" ? "amount" : "units"}`}
                      </td>
                      <td>
                        {forecast.MAE === null ? "—" : numberFormat.format(Number(forecast.MAE))}
                      </td>
                      <td>
                        {forecast.RMSE === null ? "—" : numberFormat.format(Number(forecast.RMSE))}
                      </td>
                      <td>{forecastEvaluationLabel(forecast.EVALUATION_PERIODS)}</td>
                      <td>{new Date(forecast.TRAINING_END_MONTH).toLocaleDateString()}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {!forecasts.length && (
                <div className="empty-state">
                  <h2>No saved forecasts</h2>
                  <p>
                    Forecasts require at least four consecutive completed sales months. The required
                    twelve-month evaluation needs fifteen; shorter available histories can use only
                    the separately labelled fallback.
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
                    <th>Evaluation type</th>
                    <th>MAE</th>
                    <th>RMSE</th>
                  </tr>
                </thead>
                <tbody>
                  {accuracy.map((row) => (
                    <tr key={`${row.MODEL_NAME}-${row.TARGET_NAME}-${row.TRAINING_END_MONTH}-${row.EVALUATION_PERIODS}`}>
                      <td>{row.MODEL_NAME.replaceAll("_", " ")}</td>
                      <td>{row.EVALUATION_PERIODS}</td>
                      <td>{forecastEvaluationLabel(row.EVALUATION_PERIODS)}</td>
                      <td>{numberFormat.format(Number(row.MAE))}</td>
                      <td>{numberFormat.format(Number(row.RMSE))}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {!accuracy.length && (
                <div className="empty-state">
                  Accuracy appears after forecasts are generated from actual Oracle sales history.
                </div>
              )}
            </div>
          </section>
          <div className="settings-section">
            <h2>Method and limitations</h2>
            <p>
              Three-month moving average and linear regression use completed monthly sales,
              excluding return rows, filtered by the selected target, product, and store. Both methods use the same chronological test months for MAE and
              RMSE, with predictions made only from observations available before each test month.
              Results with fewer than twelve test months are explicitly labelled as a shorter fallback;
              they do not satisfy the required twelve-month evaluation.
            </p>
            <p>
              Forecast generation requires at least four consecutive observed months. The required
              twelve-month evaluation requires fifteen; shorter available histories use the clearly
              labelled fallback only. Missing months are not treated as zero sales. These aggregate
              models do not account for product/store-level variation, seasonality or confidence
              intervals.
            </p>
          </div>
        </>
      )}
    </>
  );
}
export function UsersPage() {
  const { user } = useAuth();
  const [users, setUsers] = useState([]);
  const [roles, setRoles] = useState([]);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const [newUser, setNewUser] = useState({
    username: "",
    fullName: "",
    email: "",
    password: "",
    roleName: "",
  });
  async function refreshUsers() {
    setLoading(true);
    setError("");
    try {
      const [userRows, roleRows] = await Promise.all([
        listUsers(),
        listUserRoles(),
      ]);
      setUsers(userRows);
      setRoles(roleRows);
      setNewUser((previous) => ({
        ...previous,
        roleName: previous.roleName || roleRows[0]?.ROLE_NAME || "",
      }));
    } catch (requestError) {
      setError(
        requestError instanceof Error
          ? requestError.message
          : "User records could not be loaded from Oracle.",
      );
    } finally {
      setLoading(false);
    }
  }
  useEffect(() => {
    if (user?.role === "ADMIN") refreshUsers();
  }, [user?.role]);

  async function submitNewUser(event) {
    event.preventDefault();
    setSaving(true);
    setError("");
    setNotice("");
    try {
      await createUser(newUser);
      setNewUser({
        username: "",
        fullName: "",
        email: "",
        password: "",
        roleName: roles[0]?.ROLE_NAME || "",
      });
      setNotice("User created and recorded in Oracle.");
      await refreshUsers();
    } catch (requestError) {
      setError(
        requestError instanceof Error
          ? requestError.message
          : "The user could not be created.",
      );
    } finally {
      setSaving(false);
    }
  }

  function changeUser(userId, field, value) {
    setUsers((previous) =>
      previous.map((entry) =>
        entry.USER_ID === userId ? { ...entry, [field]: value } : entry,
      ),
    );
  }

  async function saveUser(entry) {
    setSaving(true);
    setError("");
    setNotice("");
    const changes = {
      fullName: entry.FULL_NAME,
      email: entry.EMAIL,
    };
    if (Number(entry.USER_ID) !== Number(user?.userId)) {
      changes.roleName = entry.ROLE_NAME;
      changes.isActive = entry.IS_ACTIVE === "Y";
    }
    try {
      const saved = await updateUser(entry.USER_ID, changes);
      setUsers((previous) =>
        previous.map((current) =>
          current.USER_ID === saved.USER_ID ? saved : current,
        ),
      );
      setNotice("User changes saved and audited in Oracle.");
    } catch (requestError) {
      setError(
        requestError instanceof Error
          ? requestError.message
          : "The user could not be updated.",
      );
      await refreshUsers();
    } finally {
      setSaving(false);
    }
  }

  if (user?.role !== "ADMIN") return <RestrictedPage />;
  return (
    <>
      <PageHeading
        title="User Management"
        subtitle="Manage authenticated Oracle accounts, roles, and active status."
        dataSource="Oracle"
      />
      {error && <div className="alert alert-danger" role="alert">{error}</div>}
      {notice && <div className="alert alert-success" role="status">{notice}</div>}
      <section className="panel mb-4">
        <div className="panel-header">
          <div>
            <h2>Create user</h2>
            <p className="form-hint">Passwords are hashed by the backend and never returned.</p>
          </div>
        </div>
        <form className="p-3" onSubmit={submitNewUser}>
          <div className="row g-3">
            <div className="col-md-6">
              <label className="form-label" htmlFor="new-username">Username</label>
              <input
                id="new-username"
                className="form-control"
                value={newUser.username}
                onChange={(event) => setNewUser({ ...newUser, username: event.target.value })}
                required
                maxLength={50}
              />
            </div>
            <div className="col-md-6">
              <label className="form-label" htmlFor="new-full-name">Full name</label>
              <input
                id="new-full-name"
                className="form-control"
                value={newUser.fullName}
                onChange={(event) => setNewUser({ ...newUser, fullName: event.target.value })}
                required
                maxLength={150}
              />
            </div>
            <div className="col-md-6">
              <label className="form-label" htmlFor="new-email">Email</label>
              <input
                id="new-email"
                type="email"
                className="form-control"
                value={newUser.email}
                onChange={(event) => setNewUser({ ...newUser, email: event.target.value })}
                required
                maxLength={150}
              />
            </div>
            <div className="col-md-6">
              <label className="form-label" htmlFor="new-password">Temporary password</label>
              <input
                id="new-password"
                type="password"
                className="form-control"
                value={newUser.password}
                onChange={(event) => setNewUser({ ...newUser, password: event.target.value })}
                required
                minLength={12}
                maxLength={128}
                autoComplete="new-password"
              />
            </div>
            <div className="col-md-6">
              <label className="form-label" htmlFor="new-role">Role</label>
              <select
                id="new-role"
                className="form-select"
                value={newUser.roleName}
                onChange={(event) => setNewUser({ ...newUser, roleName: event.target.value })}
                required
              >
                {roles.map((role) => (
                  <option key={role.ROLE_ID} value={role.ROLE_NAME}>{role.ROLE_NAME}</option>
                ))}
              </select>
            </div>
            <div className="col-12">
              <Button type="submit" disabled={saving || loading || !roles.length}>
                <Icon name="person-plus" />
                Create account
              </Button>
            </div>
          </div>
        </form>
      </section>
      <section className="panel">
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th>Username</th>
                <th>Full name</th>
                <th>Email</th>
                <th>Role</th>
                <th>Status</th>
                <th>Action</th>
              </tr>
            </thead>
            <tbody>
              {users.map((entry) => (
                <tr key={entry.USER_ID}>
                  <td>{entry.USERNAME}</td>
                  <td>
                    <input
                      aria-label={`Full name for ${entry.USERNAME}`}
                      className="form-control"
                      value={entry.FULL_NAME}
                      maxLength={150}
                      onChange={(event) => changeUser(entry.USER_ID, "FULL_NAME", event.target.value)}
                    />
                  </td>
                  <td>
                    <input
                      aria-label={`Email for ${entry.USERNAME}`}
                      className="form-control"
                      type="email"
                      value={entry.EMAIL}
                      maxLength={150}
                      onChange={(event) => changeUser(entry.USER_ID, "EMAIL", event.target.value)}
                    />
                  </td>
                  <td>
                    <select
                      aria-label={`Role for ${entry.USERNAME}`}
                      className="form-select"
                      value={entry.ROLE_NAME}
                      disabled={Number(entry.USER_ID) === Number(user?.userId)}
                      onChange={(event) => changeUser(entry.USER_ID, "ROLE_NAME", event.target.value)}
                    >
                      {roles.map((role) => (
                        <option key={role.ROLE_ID} value={role.ROLE_NAME}>{role.ROLE_NAME}</option>
                      ))}
                    </select>
                  </td>
                  <td>
                    <label className="form-check">
                      <input
                        className="form-check-input"
                        type="checkbox"
                        aria-label={`Active status for ${entry.USERNAME}`}
                        checked={entry.IS_ACTIVE === "Y"}
                        disabled={Number(entry.USER_ID) === Number(user?.userId)}
                        onChange={(event) => changeUser(entry.USER_ID, "IS_ACTIVE", event.target.checked ? "Y" : "N")}
                      />
                      <span className="form-check-label">{entry.IS_ACTIVE === "Y" ? "Active" : "Inactive"}</span>
                    </label>
                  </td>
                  <td><Button type="button" variant="outline" disabled={saving} onClick={() => saveUser(entry)}>Save</Button></td>
                </tr>
              ))}
              {!loading && users.length === 0 && (
                <tr><td colSpan={6}>No Oracle users were found.</td></tr>
              )}
            </tbody>
          </table>
        </div>
        <div className="table-footer">{loading ? "Loading Oracle users…" : `${users.length} account(s) from Oracle.`}</div>
      </section>
      <div className="settings-section">
        <h2>Role permissions</h2>
        <p>ADMIN: manage user accounts, thresholds, audit logs, and permitted stock operations.</p>
        <p>STOCK_MANAGER: manage permitted stock operations and stock thresholds.</p>
        <p>STOCK_CLERK: record stock in and out; transfers require STOCK_MANAGER or ADMIN.</p>
        <p>ANALYST: read-only access. Backend routes and PL/SQL enforce permissions.</p>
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
  const { user } = useAuth();
  const [audit, setAudit] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  async function refreshAudit() {
    setLoading(true);
    setError("");
    try {
      setAudit(await listAuditLogs(500));
    } catch (requestError) {
      setError(
        requestError instanceof Error
          ? requestError.message
          : "Oracle audit records could not be loaded.",
      );
    } finally {
      setLoading(false);
    }
  }
  useEffect(() => {
    if (user?.role === "ADMIN") refreshAudit();
  }, [user?.role]);
  if (user?.role !== "ADMIN") return <RestrictedPage />;
  const exportRows = audit.map((entry) => ({
    action: entry.ACTION_TYPE,
    detail: entry.ACTION_DETAILS,
    table: entry.TABLE_NAME,
    recordId: entry.RECORD_ID,
    by: entry.FULL_NAME || entry.USERNAME || entry.USER_ID,
    date: entry.ACTION_DATE,
  }));
  return (
    <>
      <PageHeading title="Audit Logs" subtitle="Recorded actions from the Oracle audit log." dataSource="Oracle">
        <Button variant="outline" onClick={() => exportCsv("evolua-audit.csv", exportRows)}>
          <Icon name="download" />
          Export
        </Button>
      </PageHeading>
      {error && <div className="alert alert-danger" role="alert">{error}</div>}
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
              {audit.map((entry) => (
                <tr key={entry.AUDIT_ID}>
                  <td>{entry.ACTION_TYPE}</td>
                  <td>{entry.ACTION_DETAILS}</td>
                  <td>{entry.FULL_NAME || entry.USERNAME || entry.USER_ID || "System"}</td>
                  <td>{entry.ACTION_DATE ? new Date(entry.ACTION_DATE).toLocaleString() : "—"}</td>
                </tr>
              ))}
              {!loading && audit.length === 0 && (
                <tr><td colSpan={4}>No Oracle audit records were returned.</td></tr>
              )}
            </tbody>
          </table>
        </div>
        <div className="table-footer">{loading ? "Loading Oracle audit records…" : `Showing ${audit.length} most recent record(s).`}</div>
      </section>
    </>
  );
}
export function SettingsPage() {
  const { setNotice, liveData } = useInventory();
  const { user } = useAuth();
  const [workspace, setWorkspace] = useState("EVOLUA Workspace");
  const [alerts, setAlerts] = useState(true);
  const [thresholds, setThresholds] = useState([]);
  const [thresholdLoading, setThresholdLoading] = useState(true);
  const [thresholdSaving, setThresholdSaving] = useState(false);
  const [thresholdError, setThresholdError] = useState("");
  const [thresholdForm, setThresholdForm] = useState({
    productId: "",
    storeId: "",
    minimumQuantity: "",
    reorderQuantity: "",
  });
  async function refreshThresholds() {
    setThresholdLoading(true);
    setThresholdError("");
    try {
      setThresholds(await listStockThresholds());
    } catch (requestError) {
      setThresholdError(
        requestError instanceof Error
          ? requestError.message
          : "Oracle stock thresholds could not be loaded.",
      );
    } finally {
      setThresholdLoading(false);
    }
  }
  useEffect(() => {
    if (["ADMIN", "STOCK_MANAGER"].includes(user?.role)) refreshThresholds();
  }, [user?.role]);
  async function submitThreshold(event) {
    event.preventDefault();
    setThresholdSaving(true);
    setThresholdError("");
    try {
      const saved = await saveStockThreshold({
        productId: Number(thresholdForm.productId),
        storeId: Number(thresholdForm.storeId),
        minimumQuantity: Number(thresholdForm.minimumQuantity),
        reorderQuantity: Number(thresholdForm.reorderQuantity),
      });
      setThresholds((previous) => {
        const existing = previous.some(
          (entry) =>
            entry.PRODUCT_ID === saved.PRODUCT_ID &&
            entry.STORE_ID === saved.STORE_ID,
        );
        return existing
          ? previous.map((entry) =>
              entry.PRODUCT_ID === saved.PRODUCT_ID &&
              entry.STORE_ID === saved.STORE_ID
                ? saved
                : entry,
            )
          : [...previous, saved];
      });
      setNotice("Stock threshold saved to Oracle and audited.");
    } catch (requestError) {
      setThresholdError(
        requestError instanceof Error
          ? requestError.message
          : "The stock threshold could not be saved.",
      );
    } finally {
      setThresholdSaving(false);
    }
  }
  if (!["ADMIN", "STOCK_MANAGER"].includes(user?.role)) return <RestrictedPage />;
  return (
    <>
      <PageHeading title="Settings" subtitle="Oracle-backed stock rules and workspace preferences." dataSource="Oracle" />
      {thresholdError && <div className="alert alert-danger" role="alert">{thresholdError}</div>}
      <section className="panel mb-4">
        <div className="panel-header">
          <div>
            <h2>Stock thresholds</h2>
            <p className="form-hint">Minimum and reorder quantities are persisted in Oracle and used by stock alerts.</p>
          </div>
        </div>
        <form className="p-3" onSubmit={submitThreshold}>
          <div className="row g-3">
            <div className="col-md-6">
              <label className="form-label" htmlFor="threshold-product">Product</label>
              <select
                id="threshold-product"
                className="form-select"
                value={thresholdForm.productId}
                onChange={(event) => setThresholdForm({ ...thresholdForm, productId: event.target.value })}
                required
              >
                <option value="">Select a product</option>
                {(liveData.products || []).map((product) => (
                  <option key={product.id} value={product.id}>{product.sku} — {product.name}</option>
                ))}
              </select>
            </div>
            <div className="col-md-6">
              <label className="form-label" htmlFor="threshold-store">Store</label>
              <select
                id="threshold-store"
                className="form-select"
                value={thresholdForm.storeId}
                onChange={(event) => setThresholdForm({ ...thresholdForm, storeId: event.target.value })}
                required
              >
                <option value="">Select a store</option>
                {(liveData.stores || []).map((store) => (
                  <option key={store.STORE_ID} value={store.STORE_ID}>{store.STORE_CODE}</option>
                ))}
              </select>
            </div>
            <div className="col-md-6">
              <label className="form-label" htmlFor="minimum-quantity">Minimum quantity</label>
              <input
                id="minimum-quantity"
                type="number"
                min="0"
                step="0.01"
                className="form-control"
                value={thresholdForm.minimumQuantity}
                onChange={(event) => setThresholdForm({ ...thresholdForm, minimumQuantity: event.target.value })}
                required
              />
            </div>
            <div className="col-md-6">
              <label className="form-label" htmlFor="reorder-quantity">Reorder quantity</label>
              <input
                id="reorder-quantity"
                type="number"
                min="0"
                step="0.01"
                className="form-control"
                value={thresholdForm.reorderQuantity}
                onChange={(event) => setThresholdForm({ ...thresholdForm, reorderQuantity: event.target.value })}
                required
              />
            </div>
            <div className="col-12">
              <Button type="submit" disabled={thresholdSaving}>
                <Icon name="check-lg" />
                Save threshold
              </Button>
            </div>
          </div>
        </form>
        <div className="table-wrap">
          <table className="table">
            <thead><tr><th>Product</th><th>Store</th><th>Minimum</th><th>Reorder</th><th>Action</th></tr></thead>
            <tbody>
              {thresholds.map((entry) => (
                <tr key={entry.THRESHOLD_ID}>
                  <td>{entry.PRODUCT_NO} — {entry.PRODUCT_DESCRIPTION}</td>
                  <td>{entry.STORE_CODE}</td>
                  <td>{entry.MINIMUM_QUANTITY}</td>
                  <td>{entry.REORDER_QUANTITY}</td>
                  <td>
                    <Button
                      type="button"
                      variant="outline"
                      onClick={() => setThresholdForm({
                        productId: String(entry.PRODUCT_ID),
                        storeId: String(entry.STORE_ID),
                        minimumQuantity: String(entry.MINIMUM_QUANTITY),
                        reorderQuantity: String(entry.REORDER_QUANTITY),
                      })}
                    >
                      Edit
                    </Button>
                  </td>
                </tr>
              ))}
              {!thresholdLoading && thresholds.length === 0 && (
                <tr><td colSpan={5}>No active Oracle stock thresholds were found.</td></tr>
              )}
            </tbody>
          </table>
        </div>
        <div className="table-footer">{thresholdLoading ? "Loading Oracle thresholds…" : `${thresholds.length} active threshold(s).`}</div>
      </section>
      <form
        onSubmit={(e) => {
          e.preventDefault();
          setNotice("Workspace preferences are saved for this browser session only.");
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
          <span className="stock-badge">Oracle-backed thresholds and stock movements</span>
          <p className="mt-3">Express / Oracle Database</p>
          <p>
            Stock balances, movement history, audit records, user accounts and stock thresholds are served by authenticated Oracle-backed APIs.
            Workspace name, currency, timezone and notification preference remain browser-session preferences.
          </p>
        </section>
        <Button type="submit" className="mt-4">
          <Icon name="check-lg" />
          Save local preferences
        </Button>
      </form>
    </>
  );
}
export function ChatPendingPage() {
  const { user } = useAuth();
  const { refreshLiveData } = useInventory();
  const conversationStorageKey = user?.userId
    ? `evolua_chat_conversation_${user.userId}`
    : null;
  const [messages, setMessages] = useState([
    {
      id: 0,
      role: "assistant",
      content:
        "Ask about recorded stock balances, products, low-stock alerts, movements, sales history, store inventory or saved forecasts. You can also request a stock-out; Oracle validates it and asks for explicit confirmation before any stock changes.",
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
      if (
        response.status === "OK" &&
        response.records?.some((record) => record.MOVEMENT_ID)
      ) {
        await refreshLiveData();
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
            "Ask about recorded stock balances, products, low-stock alerts, movements, sales history, store inventory or saved forecasts. You can also request a stock-out; Oracle validates it and asks for explicit confirmation before any stock changes.",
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
        subtitle="Ask about stock, products, forecasts, and request stock-outs."
        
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
              <p>Thinking…</p>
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
            placeholder="Ask about Oracle data or request a stock-out..."
            disabled={sending}
          />
          <Button type="submit" disabled={sending || !question.trim()}>
            <Icon name="send" />
            Send
          </Button>
        </form>
        <p className="chatbot-disclaimer">
          The assistant uses validated EVOLUA request patterns and allowlisted Oracle data.
          Stock-outs are checked against Oracle and require explicit confirmation before the
          approved movement package is called.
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
