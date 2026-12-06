import { useCallback, useEffect, useState } from "react";
import { useInventory } from "./InventoryProvider";
import { Button, Icon } from "./Button";
import { LiveDataStatus, PageHeading, StatusBadge, Modal } from "./Shared";
import { listSales } from "../../services/api";
import { money, exportCsv } from "../../services/inventory";
export function SuppliersPage() {
  const { products } = useInventory();
  const suppliers = [...new Set(products.map((p) => p.supplier))];
  return (
    <>
      <PageHeading title="Suppliers" subtitle="The partners behind your inventory." />
      <div className="content-grid">
        {suppliers.map((name) => {
          const supplierProducts = products.filter((p) => p.supplier === name);
          return (
            <section className="panel supplier-card" key={name}>
              <Icon name="truck" />
              <h2>{name}</h2>
              <p>Active supplier · demo record</p>
              <dl>
                <dt>Products supplied</dt>
                <dd>{supplierProducts.length}</dd>
                <dt>Categories</dt>
                <dd>{[...new Set(supplierProducts.map((p) => p.category))].join(", ")}</dd>
                <dt>Contact details</dt>
                <dd>Not available in demo dataset</dd>
              </dl>
            </section>
          );
        })}
      </div>
    </>
  );
}
export function PurchaseOrdersPage() {
  const { role, recordMovement, products, setNotice, orders, setOrders } = useInventory();
  const [error, setError] = useState("");
  function receive(order) {
    try {
      const product = products.find((p) => p.name === order.product);
      if (!product) throw new Error("Product no longer exists.");
      recordMovement(product.id, "Stock In", order.quantity);
      setOrders((previous) =>
        previous.map((p) => (p.id === order.id ? { ...p, status: "Received" } : p)),
      );
      setNotice(`${order.id} received and stock updated.`);
    } catch (err) {
      setError(err.message);
    }
  }
  return (
    <>
      <PageHeading
        title="Purchase Orders"
        subtitle="Track incoming orders and receive stock from your suppliers."
      >
        <Button variant="outline" onClick={() => exportCsv("evolua-purchase-orders.csv", orders)}>
          <Icon name="download" />
          Export
        </Button>
      </PageHeading>
      {error && (
        <div className="form-error" role="alert">
          {error}
        </div>
      )}
      <section className="panel">
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th>Order</th>
                <th>Supplier / product</th>
                <th>Quantity</th>
                <th>Total</th>
                <th>Expected date</th>
                <th>Status</th>
                <th>Action</th>
              </tr>
            </thead>
            <tbody>
              {orders.map((o) => (
                <tr key={o.id}>
                  <td>{o.id}</td>
                  <td>
                    <strong>{o.supplier}</strong>
                    <div className="form-hint">{o.product}</div>
                  </td>
                  <td>{o.quantity}</td>
                  <td>{money(o.total)}</td>
                  <td>{o.date}</td>
                  <td>
                    <StatusBadge status={o.status} />
                  </td>
                  <td>
                    {o.status !== "Received" && role !== "Stock Clerk" && (
                      <Button variant="outline" onClick={() => receive(o)}>
                        <Icon name="box-arrow-in-down" />
                        Receive
                      </Button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <div className="table-footer">{orders.length} demo purchase orders</div>
      </section>
    </>
  );
}
export function SalesPage() {
  const [filters, setFilters] = useState({
    productTerm: "",
    storeCode: "",
    startDate: "",
    endDate: "",
  });
  const [activeFilters, setActiveFilters] = useState({});
  const [limit, setLimit] = useState(100);
  const [salesData, setSalesData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  const loadSales = useCallback(async () => {
    setLoading(true);
    setError("");

    try {
      setSalesData(await listSales({ ...activeFilters, limit }));
    } catch (requestError) {
      setError(
        requestError instanceof Error
          ? requestError.message
          : "Sales records could not be loaded.",
      );
    } finally {
      setLoading(false);
    }
  }, [activeFilters, limit]);

  useEffect(() => {
    loadSales();
  }, [loadSales]);

  const sales = salesData?.records || [];
  const summary = salesData?.summary || {};
  const numberFormat = new Intl.NumberFormat("en-US", {
    maximumFractionDigits: 2,
  });

  function applyFilters(e) {
    e.preventDefault();
    setLimit(100);
    setActiveFilters({ ...filters });
  }

  function clearFilters() {
    const emptyFilters = {
      productTerm: "",
      storeCode: "",
      startDate: "",
      endDate: "",
    };
    setFilters(emptyFilters);
    setLimit(100);
    setActiveFilters({});
  }

  function formatDate(value) {
    if (!value) return "—";
    const datePart = String(value).slice(0, 10);
    return /^\d{4}-\d{2}-\d{2}$/.test(datePart) ? datePart : String(value);
  }

  return (
    <>
      <PageHeading
        title="Sales"
        subtitle="Recorded sales imported from Oracle, with database-backed search and totals."
        dataSource="Oracle SALES"
      >
        <Button variant="outline" onClick={() => exportCsv("evolua-sales.csv", sales)}>
          <Icon name="download" />
          Export
        </Button>
      </PageHeading>
      <form className="row g-3 align-items-end mb-3" onSubmit={applyFilters}>
        <div className="col-md-4">
          <label className="form-label" htmlFor="sales-product-filter">
            Product or product number
          </label>
          <input
            id="sales-product-filter"
            className="form-control"
            value={filters.productTerm}
            onChange={(event) =>
              setFilters((current) => ({ ...current, productTerm: event.target.value }))
            }
          />
        </div>
        <div className="col-md-2">
          <label className="form-label" htmlFor="sales-store-filter">
            Store code
          </label>
          <input
            id="sales-store-filter"
            className="form-control"
            value={filters.storeCode}
            onChange={(event) =>
              setFilters((current) => ({ ...current, storeCode: event.target.value }))
            }
          />
        </div>
        <div className="col-md-2">
          <label className="form-label" htmlFor="sales-start-date">
            From
          </label>
          <input
            id="sales-start-date"
            type="date"
            className="form-control"
            value={filters.startDate}
            onChange={(event) =>
              setFilters((current) => ({ ...current, startDate: event.target.value }))
            }
          />
        </div>
        <div className="col-md-2">
          <label className="form-label" htmlFor="sales-end-date">
            To
          </label>
          <input
            id="sales-end-date"
            type="date"
            className="form-control"
            value={filters.endDate}
            onChange={(event) =>
              setFilters((current) => ({ ...current, endDate: event.target.value }))
            }
          />
        </div>
        <div className="col-md-2 d-flex gap-2">
          <Button type="submit" disabled={loading}>
            Search
          </Button>
          <Button type="button" variant="outline" onClick={clearFilters} disabled={loading}>
            Clear
          </Button>
        </div>
      </form>
      {error && (
        <div className="form-error mb-3" role="alert">
          {error}
          <Button variant="outline" className="ms-2" onClick={loadSales}>
            Retry
          </Button>
        </div>
      )}
      <div className="summary-band">
        <div>
          <small>Net sales amount · currency unspecified</small>
          <strong>{numberFormat.format(Number(summary.NET_SALES) || 0)}</strong>
        </div>
        <div>
          <small>Transactions</small>
          <strong>{numberFormat.format(Number(summary.TRANSACTION_COUNT) || 0)}</strong>
        </div>
        <div>
          <small>Sales records</small>
          <strong>{numberFormat.format(Number(summary.RECORD_COUNT) || 0)}</strong>
        </div>
      </div>
      <section className="panel">
        <LiveDataStatus loading={loading && !salesData} error={null} />
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th>Record</th>
                <th>Product</th>
                <th>Store</th>
                <th>Channel / sale type</th>
                <th>Quantity</th>
                <th>Sales amount</th>
                <th>Transactions</th>
                <th>Date</th>
              </tr>
            </thead>
            <tbody>
              {sales.map((s) => (
                <tr key={s.SALE_ID}>
                  <td>{s.SALE_ID}</td>
                  <td>
                    <strong>{s.PRODUCT_DESCRIPTION || s.PRODUCT_NO}</strong>
                    <div className="form-hint">{s.PRODUCT_NO}</div>
                  </td>
                  <td>{s.STORE_CODE}</td>
                  <td>
                    {s.CHANNEL_NAME}
                    <div className="form-hint">
                      {Number(s.IS_RETURN) === 1 ? "Return" : s.SALES_TYPE}
                    </div>
                    {s.REASON_OF_RETURN && (
                      <div className="form-hint">{s.REASON_OF_RETURN}</div>
                    )}
                  </td>
                  <td>{numberFormat.format(Number(s.QTY_SOLD) || 0)}</td>
                  <td>{numberFormat.format(Number(s.SALES_AMOUNT) || 0)}</td>
                  <td>{numberFormat.format(Number(s.NUMBER_OF_TRANSACTIONS) || 0)}</td>
                  <td>{formatDate(s.TRANSACTION_DATE)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        {!loading && sales.length === 0 && !error && (
          <div className="empty-state">No Oracle sales records match these filters.</div>
        )}
        {sales.length > 0 && (
          <div className="table-footer d-flex justify-content-between align-items-center">
            <span>
              Showing {sales.length} of {Number(summary.RECORD_COUNT) || 0} matching database
              records.
            </span>
            {sales.length < Number(summary.RECORD_COUNT) && limit < 500 && (
              <Button
                variant="outline"
                onClick={() => setLimit((current) => Math.min(current + 100, 500))}
                disabled={loading}
              >
                Load more
              </Button>
            )}
          </div>
        )}
        <p className="form-hint mt-3 mb-0">
          Sales are read from imported Oracle records. Manual sale entry is unavailable because
          the current database model requires a staged source record for every sale.
        </p>
      </section>
    </>
  );
}
