import { useState } from "react";
import { useInventory } from "./InventoryProvider";
import { Button, Icon } from "./Button";
import { PageHeading, StatusBadge, Modal } from "./Shared";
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
  const { products, recordMovement, setNotice, sales, setSales } = useInventory();
  const [open, setOpen] = useState(false);
  const [productId, setProductId] = useState(products[0]?.id || "");
  const [quantity, setQuantity] = useState(1);
  const [customer, setCustomer] = useState("");
  const [error, setError] = useState("");
  function submit(e) {
    e.preventDefault();
    try {
      const product = products.find((p) => p.id === Number(productId));
      if (!product) throw new Error("Select a product.");
      recordMovement(product.id, "Stock Out", quantity);
      setSales((previous) => [
        {
          id: `SO-${Date.now()}`,
          customer: customer.trim(),
          product: product.name,
          quantity: Number(quantity),
          total: product.price * Number(quantity),
          date: new Date().toISOString().slice(0, 10),
        },
        ...previous,
      ]);
      setNotice("Sale recorded and inventory updated.");
      setOpen(false);
      setError("");
    } catch (err) {
      setError(err.message);
    }
  }
  return (
    <>
      <PageHeading title="Sales" subtitle="Your sales records, connected to stock movements.">
        <Button variant="outline" onClick={() => exportCsv("evolua-sales.csv", sales)}>
          <Icon name="download" />
          Export
        </Button>
        <Button onClick={() => setOpen(true)}>
          <Icon name="plus-lg" />
          Record sale
        </Button>
      </PageHeading>
      <div className="summary-band">
        <div>
          <small>Total revenue</small>
          <strong>{money(sales.reduce((s, p) => s + p.total, 0))}</strong>
        </div>
        <div>
          <small>Transactions</small>
          <strong>{sales.length}</strong>
        </div>
        <div>
          <small>Units sold</small>
          <strong>{sales.reduce((s, p) => s + p.quantity, 0)}</strong>
        </div>
      </div>
      <section className="panel">
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th>Sale</th>
                <th>Customer</th>
                <th>Product</th>
                <th>Quantity</th>
                <th>Total</th>
                <th>Date</th>
              </tr>
            </thead>
            <tbody>
              {sales.map((s) => (
                <tr key={s.id}>
                  <td>{s.id}</td>
                  <td>{s.customer}</td>
                  <td>{s.product}</td>
                  <td>{s.quantity}</td>
                  <td>{money(s.total)}</td>
                  <td>{s.date}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
      {open && (
        <Modal title="Record sale" onClose={() => setOpen(false)}>
          <form onSubmit={submit}>
            <label className="form-label" htmlFor="customer">
              Customer name
            </label>
            <input
              id="customer"
              autoFocus
              required
              className="form-control mb-3"
              value={customer}
              onChange={(e) => setCustomer(e.target.value)}
            />
            <label className="form-label" htmlFor="sale-product">
              Product
            </label>
            <select
              id="sale-product"
              className="form-select mb-3"
              value={productId}
              onChange={(e) => setProductId(e.target.value)}
            >
              {products.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name} ({p.quantity} available)
                </option>
              ))}
            </select>
            <label className="form-label" htmlFor="sale-quantity">
              Quantity
            </label>
            <input
              id="sale-quantity"
              type="number"
              min="1"
              step="1"
              required
              className="form-control"
              value={quantity}
              onChange={(e) => setQuantity(e.target.value)}
            />
            {error && (
              <div className="form-error" role="alert">
                {error}
              </div>
            )}
            <div className="modal-actions">
              <Button variant="outline" type="button" onClick={() => setOpen(false)}>
                Cancel
              </Button>
              <Button type="submit">Record sale</Button>
            </div>
          </form>
        </Modal>
      )}
    </>
  );
}
