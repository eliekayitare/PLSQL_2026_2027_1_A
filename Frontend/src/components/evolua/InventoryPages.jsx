import { useState } from "react";
import { Link } from "@tanstack/react-router";
import { useInventory } from "./InventoryProvider";
import { Button, Icon } from "./Button";
import { PageHeading, ProductCell, StatusBadge, MovementTable } from "./Shared";
import { ProductForm, MovementForm } from "./Forms";
import {
  categories,
  stockStatus,
  inventorySummary,
  money,
  exportCsv,
} from "../../services/inventory";
export function ProductsPage({ inventory = false }) {
  const { products, role } = useInventory();
  const [search, setSearch] = useState("");
  const [category, setCategory] = useState("All categories");
  const [status, setStatus] = useState("All statuses");
  const [tab, setTab] = useState("products");
  const [modal, setModal] = useState(null);
  const filtered = products.filter(
    (p) =>
      `${p.name} ${p.sku}`.toLowerCase().includes(search.toLowerCase()) &&
      (category === "All categories" || p.category === category) &&
      (status === "All statuses" || stockStatus(p) === status),
  );
  const summary = inventorySummary(products);
  return (
    <>
      <PageHeading
        title={inventory ? "Inventory Management" : "Products & Categories"}
        subtitle={
          inventory
            ? "Keep every stock level in check, from incoming units to outgoing orders."
            : "Your product catalog, organized and up to date."
        }
      >
        <Button variant="outline" onClick={() => exportCsv("evolua-products.csv", filtered)}>
          <Icon name="download" />
          Export
        </Button>
        {inventory ? (
          <Button onClick={() => setModal({ type: "movement" })}>
            <Icon name="arrow-left-right" />
            Record movement
          </Button>
        ) : (
          role !== "Stock Clerk" && (
            <Button onClick={() => setModal({ type: "product" })}>
              <Icon name="plus-lg" />
              Add Product
            </Button>
          )
        )}
      </PageHeading>
      {!inventory && (
        <div className="overview-toolbar">
          <div className="overview-tabs">
            <Button
              variant="plain"
              onClick={() => setTab("products")}
              className={tab === "products" ? "panel-link" : ""}
            >
              Products ({products.length})
            </Button>
            <Button variant="plain" onClick={() => setTab("categories")}>
              Categories ({categories.length})
            </Button>
          </div>
        </div>
      )}
      {inventory && (
        <div className="summary-band">
          <div>
            <small>Total units</small>
            <strong>{summary.quantity.toLocaleString()}</strong>
          </div>
          <div>
            <small>Inventory value</small>
            <strong>{money(summary.value)}</strong>
          </div>
          <div>
            <small>Needs attention</small>
            <strong>{summary.low + summary.out} products</strong>
          </div>
        </div>
      )}
      {tab === "categories" ? (
        <div className="content-grid">
          {categories.map((c) => (
            <section className="panel supplier-card" key={c}>
              <Icon name="collection" />
              <h2>{c}</h2>
              <p>
                {products.filter((p) => p.category === c).length} products ·{" "}
                {products.filter((p) => p.category === c).reduce((s, p) => s + p.quantity, 0)} units
              </p>
              <Button
                variant="outline"
                onClick={() => {
                  setCategory(c);
                  setTab("products");
                }}
              >
                View products
                <Icon name="arrow-right" />
              </Button>
            </section>
          ))}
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
                onChange={(e) => setSearch(e.target.value)}
              />
              <select
                aria-label="Filter category"
                className="form-select"
                value={category}
                onChange={(e) => setCategory(e.target.value)}
              >
                <option>All categories</option>
                {categories.map((c) => (
                  <option key={c}>{c}</option>
                ))}
              </select>
              <select
                className="form-select"
                aria-label="Filter stock status"
                value={status}
                onChange={(e) => setStatus(e.target.value)}
              >
                {["All statuses", "In stock", "Low stock", "Out of stock"].map((s) => (
                  <option key={s}>{s}</option>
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
                  <th>Quantity</th>
                  <th>Reorder level</th>
                  <th>Unit price</th>
                  <th>Status</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {filtered.map((p) => (
                  <tr key={p.id}>
                    <td>
                      <ProductCell product={p} />
                    </td>
                    <td>{p.category}</td>
                    <td>{p.quantity}</td>
                    <td>{p.reorder}</td>
                    <td>{money(p.price)}</td>
                    <td>
                      <StatusBadge product={p} />
                    </td>
                    <td>
                      {inventory ? (
                        <Button
                          variant="icon"
                          title="Record movement"
                          aria-label={`Record movement for ${p.name}`}
                          onClick={() => setModal({ type: "movement", product: p })}
                        >
                          <Icon name="arrow-left-right" />
                        </Button>
                      ) : (
                        role !== "Stock Clerk" && (
                          <Button
                            variant="icon"
                            title="Edit product"
                            aria-label={`Edit ${p.name}`}
                            onClick={() => setModal({ type: "product", product: p })}
                          >
                            <Icon name="pencil" />
                          </Button>
                        )
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
            {!filtered.length && <div className="empty-state">No matching products.</div>}
          </div>
          <div className="table-footer">
            Showing {filtered.length} of {products.length} products<span>Demo catalog</span>
          </div>
        </section>
      )}
      {modal?.type === "product" && (
        <ProductForm product={modal.product} onClose={() => setModal(null)} />
      )}{" "}
      {modal?.type === "movement" && (
        <MovementForm initialProductId={modal.product?.id} onClose={() => setModal(null)} />
      )}
    </>
  );
}
export function MovementsPage() {
  const { movements } = useInventory();
  const [type, setType] = useState("All movements");
  const [search, setSearch] = useState("");
  const [open, setOpen] = useState(false);
  const filtered = movements.filter(
    (m) =>
      (type === "All movements" || m.type === type) &&
      `${m.product} ${m.sku}`.toLowerCase().includes(search.toLowerCase()),
  );
  return (
    <>
      <PageHeading
        title="Stock Movements"
        subtitle="A clear record of every stock-in and stock-out transaction."
      >
        <Button variant="outline" onClick={() => exportCsv("evolua-movements.csv", filtered)}>
          <Icon name="download" />
          Export
        </Button>
        <Button onClick={() => setOpen(true)}>
          <Icon name="plus-lg" />
          Record movement
        </Button>
      </PageHeading>
      <section className="panel">
        <div className="list-toolbar">
          <div className="list-filters">
            <input
              aria-label="Filter movements"
              className="form-control"
              placeholder="Search product or SKU..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
            <select
              aria-label="Movement filter"
              className="form-select"
              value={type}
              onChange={(e) => setType(e.target.value)}
            >
              <option>All movements</option>
              <option>Stock In</option>
              <option>Stock Out</option>
            </select>
          </div>
        </div>
        <MovementTable movements={filtered} />
        <div className="table-footer">{filtered.length} movements · demo records</div>
      </section>
      {open && <MovementForm onClose={() => setOpen(false)} />}
    </>
  );
}
export function AlertsPage() {
  const { products } = useInventory();
  const [filter, setFilter] = useState("All alerts");
  const [product, setProduct] = useState(null);
  const alerts = products.filter(
    (p) => p.quantity <= p.reorder && (filter === "All alerts" || stockStatus(p) === filter),
  );
  return (
    <>
      <PageHeading
        title="Stock Alerts"
        subtitle="Know what needs replenishing before your next order."
      >
        <Link to="/purchase-orders" className="btn btn-outline">
          <Icon name="clipboard-check" />
          Purchase orders
        </Link>
      </PageHeading>
      <section className="panel">
        <div className="list-toolbar">
          <strong>{alerts.length} products need attention</strong>
          <select
            aria-label="Alert filter"
            className="form-select w-auto"
            value={filter}
            onChange={(e) => setFilter(e.target.value)}
          >
            <option>All alerts</option>
            <option>Low stock</option>
            <option>Out of stock</option>
          </select>
        </div>
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th>Product</th>
                <th>Available</th>
                <th>Reorder level</th>
                <th>Supplier</th>
                <th>Status</th>
                <th>Action</th>
              </tr>
            </thead>
            <tbody>
              {alerts.map((p) => (
                <tr key={p.id}>
                  <td>
                    <ProductCell product={p} />
                  </td>
                  <td>{p.quantity} units</td>
                  <td>{p.reorder} units</td>
                  <td>{p.supplier}</td>
                  <td>
                    <StatusBadge product={p} />
                  </td>
                  <td>
                    <Button variant="outline" onClick={() => setProduct(p)}>
                      <Icon name="plus-lg" />
                      Restock
                    </Button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          {!alerts.length && (
            <div className="empty-state">
              <Icon name="check-circle" />
              <h2>No stock alerts</h2>
              <p>All matching stock levels are above their reorder levels.</p>
            </div>
          )}
        </div>
      </section>
      {product && <MovementForm initialProductId={product.id} onClose={() => setProduct(null)} />}
    </>
  );
}
