import { useState } from "react";
import { Link } from "@tanstack/react-router";
import { useInventory } from "./InventoryProvider";
import { Button, Icon } from "./Button";
import { ChartPanel } from "./Charts";
import { PageHeading, ProductCell, MovementTable } from "./Shared";
import { inventorySummary, money, exportCsv } from "../../services/inventory";
import { ProductForm, MovementForm } from "./Forms";
import { canManageCatalog } from "../../services/permissions";
export function Dashboard() {
  const { products, movements, role, sales } = useInventory();
  const [period, setPeriod] = useState("month");
  const [modal, setModal] = useState("");
  const summary = inventorySummary(products);
  const totalSales = sales.reduce((sum, s) => sum + s.total, 0);
  const alerts = products.filter((p) => p.quantity <= p.reorder);
  const metrics = [
    {
      label: "Total Products",
      value: summary.count,
      icon: "box-seam",
      note: "Across 5 categories",
      color: "",
    },
    {
      label: "Stock Quantity",
      value: summary.quantity.toLocaleString(),
      icon: "stack",
      note: "Units in inventory",
      color: "violet",
    },
    {
      label: "Inventory Value",
      value: money(summary.value).replace(".00", ""),
      icon: "wallet2",
      note: "Current retail value",
      color: "success",
    },
    {
      label: "Low Stock",
      value: summary.low.toString().padStart(2, "0"),
      icon: "exclamation-triangle",
      note: "Products need attention",
      color: "warning",
    },
    {
      label: "Out of Stock",
      value: summary.out.toString().padStart(2, "0"),
      icon: "box",
      note: "Restock recommended",
      color: "danger",
    },
    {
      label: "Total Sales",
      value: money(totalSales),
      icon: "cart3",
      note: `${sales.length} demo sales records`,
      color: "success",
    },
  ];
  return (
    <>
      <PageHeading
        title="Dashboard"
        subtitle="Welcome back, Alex. Here’s what’s happening with your inventory today."
      >
        <Button
          variant="outline"
          onClick={() => exportCsv("evolua-inventory-report.csv", products)}
        >
          <Icon name="download" /> Export Report
        </Button>
        {canManageCatalog(role) && (
          <Button onClick={() => setModal("product")}>
            <Icon name="plus-lg" /> Add Product
          </Button>
        )}
      </PageHeading>
      <div className="overview-toolbar">
        <div className="overview-tabs">
          <Link to="/" className="selected">
            Overview
          </Link>
          <Link to="/analytics">Performance</Link>
        </div>
        <div className="date-filter">
          <span className="date-label">
            <Icon name="calendar3" /> Demo trend period
          </span>
          <select
            aria-label="Trend period"
            className="form-select"
            value={period}
            onChange={(e) => setPeriod(e.target.value)}
          >
            <option value="month">This month</option>
            <option value="week">This week</option>
          </select>
          <Button
            variant="icon"
            aria-label="Record stock movement"
            title="Record stock movement"
            onClick={() => setModal("movement")}
          >
            <Icon name="sliders2" />
          </Button>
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
            <div
              className={`metric-note ${["warning", "danger"].includes(metric.color) ? metric.color : ""}`}
            >
              {["warning", "danger"].includes(metric.color) && <Icon name="arrow-right" />}{" "}
              {metric.note}
            </div>
          </div>
        ))}
      </div>
      <div className="charts-grid">
        <section className="panel">
          <div className="panel-heading">
            <div>
              <h2>Stock In vs. Stock Out</h2>
              <p className="panel-subtitle">Inventory movement · demo trend dataset</p>
            </div>
            <Icon name="arrow-left-right" />
          </div>
          <ChartPanel type="stock" period={period} />
        </section>
        <section className="panel">
          <div className="panel-heading">
            <div>
              <h2>Sales Trend</h2>
              <p className="panel-subtitle">Revenue over time · demo trend dataset</p>
            </div>
            <span className="stock-badge info">USD</span>
          </div>
          <ChartPanel type="sales" period={period} />
        </section>
        <section className="panel category-panel">
          <div className="panel-heading">
            <div>
              <h2>Inventory by Category</h2>
              <p className="panel-subtitle">Current stock distribution</p>
            </div>
          </div>
          <ChartPanel type="category" products={products} />
        </section>
      </div>
      <div className="bottom-grid">
        <section className="panel">
          <div className="panel-heading">
            <div>
              <h2>Recent Stock Movements</h2>
              <p className="panel-subtitle">The latest activity in your inventory</p>
            </div>
            <Link to="/movements" className="panel-link">
              View all <Icon name="arrow-right" />
            </Link>
          </div>
          <MovementTable movements={movements.slice(0, 5)} compact />
          <div className="table-footer">
            <span>
              Showing {Math.min(5, movements.length)} of {movements.length} movements
            </span>
            <span>
              <span className="status-dot" /> Updated just now
            </span>
          </div>
        </section>
        <section className="panel">
          <div className="panel-heading">
            <div>
              <h2>
                Stock Alerts<span className="alert-heading-count">{alerts.length}</span>
              </h2>
              <p className="panel-subtitle">Products that need your attention</p>
            </div>
            <Link to="/alerts" className="panel-link">
              View all <Icon name="arrow-right" />
            </Link>
          </div>
          <div className="alert-list">
            {alerts.slice(0, 5).map((product) => (
              <div className="alert-row" key={product.id}>
                <ProductCell product={product} />
                <div className={`alert-stock ${product.quantity === 0 ? "empty" : ""}`}>
                  <strong>{product.quantity} units</strong>
                  <small>Min: {product.reorder}</small>
                </div>
                <span className={`stock-badge ${product.quantity === 0 ? "danger" : "warning"}`}>
                  {product.quantity === 0 ? "Out of stock" : "Low stock"}
                </span>
              </div>
            ))}
            {!alerts.length && <div className="p-4">All stock levels are healthy.</div>}
          </div>
          <div className="alert-panel-note">
            <Icon name="exclamation-circle" />
            {alerts.length} products are at or below their reorder level.
          </div>
        </section>
      </div>
      <div className="insight-band">
        <Icon name="lightbulb" className="insight-icon" />
        <div>
          <strong>A little insight goes a long way.</strong>
          <p>Stay ahead of your stock needs with demand forecasting and inventory insights.</p>
        </div>
        <Link to="/forecasting">
          Explore forecasting <Icon name="arrow-right" />
        </Link>
      </div>
      {modal === "product" && <ProductForm onClose={() => setModal("")} />}{" "}
      {modal === "movement" && <MovementForm onClose={() => setModal("")} />}
    </>
  );
}
