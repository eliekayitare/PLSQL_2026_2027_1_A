import { useEffect, useState } from "react";
import { Link } from "@tanstack/react-router";
import { useInventory } from "./InventoryProvider";
import { Button, Icon } from "./Button";
import { PageHeading, ProductCell, MovementTable, LiveDataStatus } from "./Shared";
import { exportCsv } from "../../services/inventory";
import { listStockMovements } from "../../services/api";
import { createLiveData } from "../../services/live-data";
import { MovementForm } from "./Forms";

const numberFormat = new Intl.NumberFormat("en-US", { maximumFractionDigits: 2 });

export function ProductsPage({ inventory = false }) {
  const { liveData, liveDataLoading, liveDataErrors, refreshLiveData } = useInventory();
  const [search, setSearch] = useState("");
  const [category, setCategory] = useState("All categories");
  const [storeId, setStoreId] = useState("All stores");
  const [tab, setTab] = useState("products");
  const resource = inventory ? "balances" : "products";
  const error = liveDataErrors[resource] || (!inventory && liveDataErrors.balances);

  if (liveDataLoading || error) {
    return (
      <>
        <PageHeading
          title={inventory ? "Inventory Management" : "Products & Categories"}
          subtitle="Browse product and stock records from the EVOLUA database."
          dataSource="Oracle"
        />
        <LiveDataStatus loading={liveDataLoading} error={error} onRetry={refreshLiveData} />
      </>
    );
  }

  const filteredProducts = liveData.products.filter(
    (product) =>
      `${product.name} ${product.sku}`.toLowerCase().includes(search.toLowerCase()) &&
      (category === "All categories" || product.category === category),
  );
  const filteredBalances = liveData.balances.filter((balance) => {
    const matchesText = `${balance.PRODUCT_NO} ${balance.PRODUCT_DESCRIPTION}`
      .toLowerCase()
      .includes(search.toLowerCase());
    const matchesStore = storeId === "All stores" || String(balance.STORE_ID) === storeId;
    return matchesText && matchesStore;
  });

  return (
    <>
      <PageHeading
        title={inventory ? "Inventory Management" : "Products & Categories"}
        subtitle={
          inventory
            ? "Current recorded stock balances by product and store."
            : "Product catalogue from the connected EVOLUA database."
        }
        dataSource="Oracle"
      >
        <Button
          variant="outline"
          onClick={() =>
            exportCsv(
              inventory ? "evolua-stock-balances.csv" : "evolua-products.csv",
              inventory ? filteredBalances : filteredProducts,
            )
          }
        >
          <Icon name="download" />
          Export
        </Button>
      </PageHeading>
      {inventory ? (
        <section className="panel">
          <div className="list-toolbar">
            <div className="list-filters">
              <input
                className="form-control"
                aria-label="Filter inventory balances"
                placeholder="Search product or SKU..."
                value={search}
                onChange={(event) => setSearch(event.target.value)}
              />
              <select
                aria-label="Filter by store"
                className="form-select"
                value={storeId}
                onChange={(event) => setStoreId(event.target.value)}
              >
                <option>All stores</option>
                {liveData.stores.map((store) => (
                  <option key={store.STORE_ID} value={String(store.STORE_ID)}>
                    {store.STORE_CODE}
                  </option>
                ))}
              </select>
            </div>
          </div>
          <div className="table-wrap mt-0">
            <table className="table">
              <thead>
                <tr>
                  <th>Product</th>
                  <th>Store</th>
                  <th>Quantity on hand</th>
                  <th>Baseline date</th>
                  <th>Last updated</th>
                </tr>
              </thead>
              <tbody>
                {filteredBalances.map((balance) => (
                  <tr key={balance.BALANCE_ID}>
                    <td>
                      <ProductCell
                        product={{
                          name: balance.PRODUCT_DESCRIPTION,
                          sku: balance.PRODUCT_NO,
                        }}
                      />
                    </td>
                    <td>{balance.STORE_CODE}</td>
                    <td>{numberFormat.format(Number(balance.QUANTITY_ON_HAND))}</td>
                    <td>
                      {balance.BASELINE_DATE
                        ? new Date(balance.BASELINE_DATE).toLocaleDateString()
                        : "Not recorded"}
                    </td>
                    <td>
                      {balance.LAST_UPDATED
                        ? new Date(balance.LAST_UPDATED).toLocaleString()
                        : "Not recorded"}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
            {!filteredBalances.length && (
              <div className="empty-state">No matching stock balance records were returned.</div>
            )}
          </div>
          <div className="table-footer">
            Showing {filteredBalances.length} of {liveData.balances.length} returned balances
          </div>
        </section>
      ) : (
        <>
          <div className="overview-toolbar">
            <div className="overview-tabs">
              <Button
                variant="plain"
                onClick={() => setTab("products")}
                className={tab === "products" ? "panel-link" : ""}
              >
                Products ({liveData.products.length})
              </Button>
              <Button variant="plain" onClick={() => setTab("categories")}>
                Categories ({liveData.categories.length})
              </Button>
            </div>
          </div>
          {tab === "categories" ? (
            <div className="content-grid">
              {liveData.categories.map((value) => {
                const categoryProducts = liveData.products.filter(
                  (product) => product.category === value,
                );
                const reportedUnits = categoryProducts.reduce(
                  (total, product) => total + (product.quantity ?? 0),
                  0,
                );

                return (
                  <section className="panel supplier-card" key={value}>
                    <Icon name="collection" />
                    <h2>{value}</h2>
                    <p>
                      {categoryProducts.length} products · {numberFormat.format(reportedUnits)}{" "}
                      reported units
                    </p>
                    <Button
                      variant="outline"
                      onClick={() => {
                        setCategory(value);
                        setTab("products");
                      }}
                    >
                      View products <Icon name="arrow-right" />
                    </Button>
                  </section>
                );
              })}
              {!liveData.categories.length && (
                <div className="empty-state">No product categories were returned.</div>
              )}
            </div>
          ) : (
            <section className="panel">
              <div className="list-toolbar">
                <div className="list-filters">
                  <input
                    className="form-control"
                    aria-label="Filter products"
                    placeholder="Search product name or SKU..."
                    value={search}
                    onChange={(event) => setSearch(event.target.value)}
                  />
                  <select
                    aria-label="Filter category"
                    className="form-select"
                    value={category}
                    onChange={(event) => setCategory(event.target.value)}
                  >
                    <option>All categories</option>
                    {liveData.categories.map((value) => (
                      <option key={value}>{value}</option>
                    ))}
                  </select>
                </div>
              </div>
              <div className="table-wrap mt-0">
                <table className="table">
                  <thead>
                    <tr>
                      <th>Product</th>
                      <th>Category</th>
                      <th>Reported stock across stores</th>
                      <th>Supplier code</th>
                    </tr>
                  </thead>
                  <tbody>
                    {filteredProducts.map((product) => (
                      <tr key={product.id}>
                        <td>
                          <ProductCell product={product} />
                        </td>
                        <td>{product.category}</td>
                        <td>
                          {product.quantity === null
                            ? "No balance record"
                            : `${numberFormat.format(product.quantity)} units`}
                        </td>
                        <td>{product.supplier}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
                {!filteredProducts.length && (
                  <div className="empty-state">No matching products were returned.</div>
                )}
              </div>
              <div className="table-footer">
                Showing {filteredProducts.length} of {liveData.products.length} products
                <span>Price and reorder-level fields are not provided by the current API.</span>
              </div>
            </section>
          )}
        </>
      )}
    </>
  );
}

export function MovementsPage() {
  const { liveData, liveDataLoading, liveDataErrors, refreshLiveData } = useInventory();
  const [filters, setFilters] = useState({
    productTerm: "",
    storeId: "",
    movementType: "",
    startDate: "",
    endDate: "",
    userId: "",
    referenceTerm: "",
  });
  const [appliedFilters, setAppliedFilters] = useState({ limit: 500 });
  const [movements, setMovements] = useState([]);
  const [movementLoading, setMovementLoading] = useState(true);
  const [movementError, setMovementError] = useState("");
  const [showMovementForm, setShowMovementForm] = useState(false);
  const [refreshVersion, setRefreshVersion] = useState(0);

  useEffect(() => {
    let active = true;
    setMovementLoading(true);
    setMovementError("");

    listStockMovements(appliedFilters)
      .then((rows) => {
        if (active) {
          setMovements(createLiveData({ movements: rows }).movements);
        }
      })
      .catch((error) => {
        if (active) {
          setMovementError(error.message);
        }
      })
      .finally(() => {
        if (active) {
          setMovementLoading(false);
        }
      });

    return () => {
      active = false;
    };
  }, [appliedFilters, refreshVersion]);

  function updateFilter(field, value) {
    setFilters((previous) => ({ ...previous, [field]: value }));
  }

  function applyFilters(event) {
    event.preventDefault();
    setAppliedFilters({
      ...filters,
      limit: 500,
    });
  }

  function clearFilters() {
    const emptyFilters = {
      productTerm: "",
      storeId: "",
      movementType: "",
      startDate: "",
      endDate: "",
      userId: "",
      referenceTerm: "",
    };
    setFilters(emptyFilters);
    setAppliedFilters({ limit: 500 });
  }

  const dataError = movementError || liveDataErrors.products || liveDataErrors.stores;

  if (liveDataLoading || movementLoading || dataError) {
    return (
      <>
        <PageHeading
          title="Stock Movements"
          subtitle="Search and manage recorded stock movements."
          dataSource="Oracle"
        />
        <LiveDataStatus
          loading={liveDataLoading || movementLoading}
          error={dataError}
          onRetry={() => {
            refreshLiveData();
            setRefreshVersion((version) => version + 1);
          }}
        />
      </>
    );
  }

  return (
    <>
      <PageHeading
        title="Stock Movements"
        subtitle="Search and manage recorded stock movements."
        dataSource="Oracle"
      >
        <Button variant="outline" onClick={() => setShowMovementForm(true)}>
          <Icon name="plus-lg" />
          Record movement
        </Button>
        <Button variant="outline" onClick={() => exportCsv("evolua-movements.csv", movements)}>
          <Icon name="download" />
          Export
        </Button>
      </PageHeading>
      <section className="panel">
        <form onSubmit={applyFilters}>
          <div className="list-toolbar">
            <div className="list-filters">
              <input
                aria-label="Filter by product or product number"
                className="form-control"
                placeholder="Product or product number"
                value={filters.productTerm}
                onChange={(event) => updateFilter("productTerm", event.target.value)}
              />
              <select
                aria-label="Filter by store"
                className="form-select"
                value={filters.storeId}
                onChange={(event) => updateFilter("storeId", event.target.value)}
              >
                <option value="">All stores</option>
                {liveData.stores.map((store) => (
                  <option key={store.STORE_ID} value={store.STORE_ID}>
                    {store.STORE_CODE}
                  </option>
                ))}
              </select>
              <select
                aria-label="Filter by movement type"
                className="form-select"
                value={filters.movementType}
                onChange={(event) => updateFilter("movementType", event.target.value)}
              >
                <option value="">All movements</option>
                <option value="STOCK_IN">Stock In</option>
                <option value="STOCK_OUT">Stock Out</option>
                <option value="TRANSFER">Transfer</option>
                <option value="ADJUSTMENT">Adjustment</option>
                <option value="RETURN">Return</option>
              </select>
            </div>
          </div>
          <div className="list-toolbar">
            <div className="list-filters">
              <input
                aria-label="Filter movement start date"
                className="form-control"
                type="date"
                value={filters.startDate}
                onChange={(event) => updateFilter("startDate", event.target.value)}
              />
              <input
                aria-label="Filter movement end date"
                className="form-control"
                type="date"
                value={filters.endDate}
                onChange={(event) => updateFilter("endDate", event.target.value)}
              />
              <input
                aria-label="Filter by user ID"
                className="form-control"
                type="number"
                min="1"
                step="1"
                placeholder="User ID"
                value={filters.userId}
                onChange={(event) => updateFilter("userId", event.target.value)}
              />
              <input
                aria-label="Filter by reference or reason"
                className="form-control"
                placeholder="Reference or reason"
                value={filters.referenceTerm}
                onChange={(event) => updateFilter("referenceTerm", event.target.value)}
              />
              <Button type="submit">
                <Icon name="search" />
                Apply filters
              </Button>
              <Button variant="outline" type="button" onClick={clearFilters}>
                Clear
              </Button>
            </div>
          </div>
        </form>
        <MovementTable movements={movements} />
        <div className="table-footer">
          Showing {movements.length} matching records · maximum 500 per search
        </div>
      </section>
      {showMovementForm && (
        <MovementForm
          onClose={() => setShowMovementForm(false)}
          onSaved={() => setRefreshVersion((version) => version + 1)}
        />
      )}
    </>
  );
}

export function AlertsPage() {
  const { liveData, liveDataLoading, liveDataErrors, refreshLiveData } = useInventory();
  const [filter, setFilter] = useState("All severities");
  const error = liveDataErrors.alerts;

  if (liveDataLoading || error) {
    return (
      <>
        <PageHeading
          title="Stock Alerts"
          subtitle="Open and acknowledged alert records from the database."
          dataSource="Oracle"
        />
        <LiveDataStatus loading={liveDataLoading} error={error} onRetry={refreshLiveData} />
      </>
    );
  }

  const alerts = liveData.alerts.filter(
    (alert) => filter === "All severities" || alert.severity === filter,
  );

  return (
    <>
      <PageHeading
        title="Stock Alerts"
        subtitle="Open and acknowledged alert records from the database."
        dataSource="Oracle"
      >
        <Link to="/purchase-orders" className="btn btn-outline">
          <Icon name="clipboard-check" />
          Purchase orders
        </Link>
      </PageHeading>
      <section className="panel">
        <div className="list-toolbar">
          <strong>{alerts.length} matching alert records</strong>
          <select
            aria-label="Alert severity filter"
            className="form-select w-auto"
            value={filter}
            onChange={(event) => setFilter(event.target.value)}
          >
            <option>All severities</option>
            {[...new Set(liveData.alerts.map((alert) => alert.severity).filter(Boolean))].map(
              (severity) => (
                <option key={severity}>{severity}</option>
              ),
            )}
          </select>
        </div>
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th>Product</th>
                <th>Store</th>
                <th>Alert</th>
                <th>Severity</th>
                <th>Status</th>
                <th>Created</th>
              </tr>
            </thead>
            <tbody>
              {alerts.map((alert) => (
                <tr key={alert.id}>
                  <td>
                    <ProductCell product={{ name: alert.product, sku: alert.sku }} />
                  </td>
                  <td>{alert.store}</td>
                  <td>{alert.message}</td>
                  <td>{alert.severity}</td>
                  <td>{alert.status}</td>
                  <td>
                    {alert.createdAt ? new Date(alert.createdAt).toLocaleString() : "Not recorded"}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          {!alerts.length && (
            <div className="empty-state">
              <Icon name="check-circle" />
              <h2>No matching alerts</h2>
              <p>The backend returned no open or acknowledged alerts matching this filter.</p>
            </div>
          )}
        </div>
      </section>
    </>
  );
}
