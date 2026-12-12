import { Button, Icon } from "./Button";
import { stockStatus } from "../../services/inventory";
export function PageHeading({ title, subtitle, children, dataSource }) {
  return (
    <div className="page-heading">
      <div>
        <h1>
          {title}
          <span className="demo-tag">{dataSource ? `LIVE · ${dataSource}` : "ORACLE DATA"}</span>
        </h1>
        <p className="page-subtitle">{subtitle}</p>
      </div>
      <div className="page-heading-actions">{children}</div>
    </div>
  );
}
export function LiveDataStatus({ loading, error, onRetry }) {
  if (loading) {
    return (
      <div className="empty-state" role="status">
        <p>Loading live EVOLUA data…</p>
      </div>
    );
  }

  if (error) {
    return (
      <div className="empty-state" role="alert">
        <h2>Live data unavailable</h2>
        <p>{error}</p>
        {onRetry && (
          <Button variant="outline" onClick={onRetry}>
            Retry
          </Button>
        )}
      </div>
    );
  }

  return null;
}
export function ProductCell({ product }) {
  return (
    <div className="product-cell">
      <span className="product-thumb">
        <Icon name={product.icon || "box-seam"} />
      </span>
      <div>
        <strong>{product.name || product.product}</strong>
        <small>{product.sku}</small>
      </div>
    </div>
  );
}
export function StatusBadge({ product, status }) {
  const value = status || stockStatus(product);
  return (
    <span
      className={`stock-badge ${["Low stock", "Pending", "In transit"].includes(value) ? "warning" : value === "Out of stock" ? "danger" : ""}`}
    >
      <span className="status-dot" />
      {value}
    </span>
  );
}
export function MovementTable({ movements, compact = false }) {
  return (
    <div className="table-wrap">
      <table className="table">
        <thead>
          <tr>
            <th>Product</th>
            <th>Type</th>
            {!compact && <th>Store</th>}
            <th>Quantity</th>
            <th>Date & time</th>
            {!compact && (
              <>
                <th>Reference / reason</th>
                <th>Recorded by</th>
              </>
            )}
          </tr>
        </thead>
        <tbody>
          {movements.map((m) => (
            <tr key={m.id}>
              <td>
                <ProductCell
                  product={{
                    name: m.product,
                    sku: m.sku,
                    icon: m.sku.startsWith("ELC") ? "headphones" : "box-seam",
                  }}
                />
              </td>
              <td>
                <span className={`stock-badge ${m.type === "Stock Out" ? "info" : ""}`}>
                  <Icon name={m.type === "Stock In" ? "arrow-down-left" : "arrow-up-right"} />
                  {m.displayType || m.type}
                </span>
              </td>
              {!compact && <td>{m.store || "—"}</td>}
              <td className={m.type === "Stock In" ? "positive-quantity" : "negative-quantity"}>
                {m.type === "Stock In" ? "+" : "−"}
                {m.quantity}
              </td>
              <td className="table-time">
                {m.date}
                <small>{m.time}</small>
              </td>
              {!compact && (
                <>
                  <td>{m.reference || "—"}</td>
                  <td>{m.by || "—"}</td>
                </>
              )}
            </tr>
          ))}
        </tbody>
      </table>
      {!movements.length && <div className="empty-state">No matching movements.</div>}
    </div>
  );
}
export function Modal({ title, onClose, children }) {
  return (
    <div className="modal-backdrop-custom" onClick={onClose}>
      <section
        className="app-modal"
        onClick={(e) => e.stopPropagation()}
        role="dialog"
        aria-modal="true"
        aria-label={title}
        onKeyDown={(e) => {
          if (e.key === "Escape") onClose();
        }}
      >
        <div className="modal-heading">
          <h2>{title}</h2>
          <Button variant="icon" onClick={onClose} aria-label="Close dialog">
            <Icon name="x-lg" />
          </Button>
        </div>
        {children}
      </section>
    </div>
  );
}
