import { useState } from "react";
import { Link } from "@tanstack/react-router";
import { useInventory } from "./InventoryProvider";
import { Icon } from "./Button";
import { ChartPanel } from "./Charts";
import { PageHeading, ProductCell, MovementTable, LiveDataStatus } from "./Shared";

const numberFormat = new Intl.NumberFormat("en-US", {
  maximumFractionDigits: 2,
});

export function Dashboard() {
  const { liveData, liveDataLoading, liveDataErrors, refreshLiveData } = useInventory();
  const [period, setPeriod] = useState("12");
  const requiredResources = ["products", "balances", "movements", "alerts", "monthlySales"];
  const failedResource = requiredResources.find((resource) => liveDataErrors[resource]);
  const error = failedResource ? `${failedResource}: ${liveDataErrors[failedResource]}` : null;

  if (liveDataLoading || error) {
    return (
      <>
        <PageHeading
          title="Dashboard"
          subtitle="A current view of recorded EVOLUA inventory and sales."
          dataSource="Oracle"
        />
        <LiveDataStatus loading={liveDataLoading} error={error} onRetry={refreshLiveData} />
      </>
    );
  }

  const metrics = [
    {
      label: "Products",
      value: liveData.metrics.productCount,
      icon: "box-seam",
      note: "From the Oracle product catalogue",
      color: "",
    },
    {
      label: "Reported stock",
      value: numberFormat.format(liveData.metrics.reportedQuantity),
      icon: "stack",
      note: `${liveData.metrics.balanceRecords} recorded product/store balances`,
      color: "violet",
    },
    {
      label: "Net sales amount",
      value: numberFormat.format(liveData.metrics.netSalesTotal),
      icon: "cart3",
      note: `${numberFormat.format(liveData.metrics.salesRecordCount)} recorded sales rows · currency not specified`,
      color: "success",
    },
    {
      label: "Active alerts",
      value: liveData.metrics.activeAlertCount,
      icon: "exclamation-triangle",
      note: "Open or acknowledged Oracle alerts",
      color: liveData.metrics.activeAlertCount ? "warning" : "",
    },
    {
      label: "Zero-stock balances",
      value: liveData.metrics.outOfStockBalances,
      icon: "box",
      note: "Recorded product/store balances with zero quantity",
      color: liveData.metrics.outOfStockBalances ? "danger" : "",
    },
  ];

  return (
    <>
      <PageHeading
        title="Dashboard"
        subtitle="A current view of recorded EVOLUA inventory and sales."
        dataSource="Oracle"
      />
      <div className="overview-toolbar">
        <div className="overview-tabs">
          <Link to="/" className="selected">
            Overview
          </Link>
          <Link to="/analytics">Performance</Link>
        </div>
        <div className="date-filter">
          <span className="date-label">
            <Icon name="calendar3" /> Sales history
          </span>
          <select
            aria-label="Sales history period"
            className="form-select"
            value={period}
            onChange={(event) => setPeriod(event.target.value)}
          >
            <option value="12">Last 12 months</option>
            <option value="24">Last 24 months</option>
          </select>
        </div>
      </div>
      <div className="metrics-grid">
        {metrics.map((metric) => (
          <div className="metric-card" key={metric.label}>
            <div className="metric-top">
              <span className="metric-label">{metric.label}</span>
              <span className={`metric-icon ${metric.color}`}>
                <Icon name={metric.icon} />
              </span>
            </div>
            <div className="metric-value">{metric.value}</div>
            <div className="metric-note">{metric.note}</div>
          </div>
        ))}
      </div>
      <div className="charts-grid">
        <section className="panel">
          <div className="panel-heading">
            <div>
              <h2>Recorded Stock Movements</h2>
              <p className="panel-subtitle">Latest movement dates returned by the backend</p>
            </div>
            <Icon name="arrow-left-right" />
          </div>
          <ChartPanel type="stock" movements={liveData.movements} period={period} />
        </section>
        <section className="panel">
          <div className="panel-heading">
            <div>
              <h2>Monthly Net Sales</h2>
              <p className="panel-subtitle">Historical amounts reported by Oracle</p>
            </div>
          </div>
          <ChartPanel type="sales" monthlySales={liveData.monthlySales} period={period} />
        </section>
        <section className="panel category-panel">
          <div className="panel-heading">
            <div>
              <h2>Reported Stock by Category</h2>
              <p className="panel-subtitle">Based on balances returned by Oracle</p>
            </div>
          </div>
          <ChartPanel
            type="category"
            categories={liveData.categories}
            products={liveData.products}
          />
        </section>
      </div>
      <div className="bottom-grid">
        <section className="panel">
          <div className="panel-heading">
            <div>
              <h2>Recent Stock Movements</h2>
              <p className="panel-subtitle">The latest records returned by the backend</p>
            </div>
            <Link to="/movements" className="panel-link">
              View all <Icon name="arrow-right" />
            </Link>
          </div>
          <MovementTable movements={liveData.movements.slice(0, 5)} compact />
          <div className="table-footer">
            <span>
              Showing {Math.min(5, liveData.movements.length)} of {liveData.movements.length}{" "}
              returned records
            </span>
            <span>Oracle data</span>
          </div>
        </section>
        <section className="panel">
          <div className="panel-heading">
            <div>
              <h2>
                Active Stock Alerts
                <span className="alert-heading-count">{liveData.alerts.length}</span>
              </h2>
              <p className="panel-subtitle">Open or acknowledged database alerts</p>
            </div>
            <Link to="/alerts" className="panel-link">
              View all <Icon name="arrow-right" />
            </Link>
          </div>
          
          <div className="alert-list">
            
            {liveData.alerts.slice(0, 5).map((alert) => (
              
              <div className="alert-row" key={alert.id}>
                
                <ProductCell product={{ name: alert.product, sku: alert.sku }} />
                <div className="alert-stock">
                  <br />
                  <strong>{alert.store}</strong>
                  <small>{alert.message}</small>
                </div>
                
                <span
                  className={`stock-badge ${alert.severity === "CRITICAL" ? "danger" : "warning"}`}
                >
                  {alert.severity}
                </span>
              </div>
            ))}
            {!liveData.alerts.length && (
              <div className="p-4">The backend returned no open or acknowledged alerts.</div>
            )}
          </div>
        </section>
      </div>
      <div className="insight-band">
        <Icon name="lightbulb" className="insight-icon" />
        <div>
          <strong>Use recorded data to plan ahead.</strong>
          <p>
            Forecasts use historical Oracle sales quantities and are clearly marked as predictions.
          </p>
        </div>
        <Link to="/forecasting">
          Explore forecasting <Icon name="arrow-right" />
        </Link>
      </div>
    </>
  );
}
