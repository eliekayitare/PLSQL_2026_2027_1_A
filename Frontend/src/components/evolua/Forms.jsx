import { useState } from "react";
import { useInventory } from "./InventoryProvider";
import { categories } from "../../services/inventory";
import { Modal } from "./Shared";
import { Button, Icon } from "./Button";
export function ProductForm({ onClose, product }) {
  const { saveProduct } = useInventory();
  const [form, setForm] = useState(
    product || {
      name: "",
      sku: "",
      category: "Electronics",
      quantity: 0,
      reorder: 10,
      price: 0,
      supplier: "TechSource Ltd.",
    },
  );
  const [error, setError] = useState("");
  function change(field, value) {
    setForm((previous) => ({ ...previous, [field]: value }));
  }
  function submit(e) {
    e.preventDefault();
    try {
      saveProduct({
        ...form,
        name: form.name.trim(),
        sku: form.sku.trim(),
        quantity: Number(form.quantity),
        price: Number(form.price),
        reorder: Number(form.reorder),
      });
      onClose();
    } catch (err) {
      setError(err.message);
    }
  }
  return (
    <Modal title={product ? "Edit product" : "Add product"} onClose={onClose}>
      <form onSubmit={submit}>
        <div className="mb-3">
          <label htmlFor="product-name" className="form-label">
            Product name
          </label>
          <input
            id="product-name"
            className="form-control"
            required
            autoFocus
            value={form.name}
            onChange={(e) => change("name", e.target.value)}
          />
        </div>
        <div className="row g-3">
          <div className="col-6">
            <label htmlFor="sku" className="form-label">
              SKU
            </label>
            <input
              id="sku"
              required
              className="form-control"
              value={form.sku}
              onChange={(e) => change("sku", e.target.value)}
            />
          </div>
          <div className="col-6">
            <label htmlFor="category" className="form-label">
              Category
            </label>
            <select
              id="category"
              className="form-select"
              value={form.category}
              onChange={(e) => change("category", e.target.value)}
            >
              {categories.map((c) => (
                <option key={c}>{c}</option>
              ))}
            </select>
          </div>
          <div className="col-4">
            <label htmlFor="quantity" className="form-label">
              Quantity
            </label>
            <input
              id="quantity"
              type="number"
              min="0"
              step="1"
              required
              className="form-control"
              value={form.quantity}
              onChange={(e) => change("quantity", e.target.value)}
            />
          </div>
          <div className="col-4">
            <label htmlFor="price" className="form-label">
              Price (USD)
            </label>
            <input
              id="price"
              type="number"
              min="0"
              step="0.01"
              required
              className="form-control"
              value={form.price}
              onChange={(e) => change("price", e.target.value)}
            />
          </div>
          <div className="col-4">
            <label htmlFor="reorder" className="form-label">
              Reorder level
            </label>
            <input
              id="reorder"
              type="number"
              min="0"
              step="1"
              required
              className="form-control"
              value={form.reorder}
              onChange={(e) => change("reorder", e.target.value)}
            />
          </div>
        </div>
        <div className="mt-3">
          <label htmlFor="supplier" className="form-label">
            Supplier
          </label>
          <select
            id="supplier"
            className="form-select"
            value={form.supplier}
            onChange={(e) => change("supplier", e.target.value)}
          >
            {[
              "TechSource Ltd.",
              "Urban Textile Co.",
              "Home Essentials",
              "Office Direct",
              "Active Goods",
            ].map((s) => (
              <option key={s}>{s}</option>
            ))}
          </select>
        </div>
        <p className="form-hint">Demo changes are cleared when the page is refreshed.</p>
        {error && (
          <div className="form-error" role="alert">
            {error}
          </div>
        )}
        <div className="modal-actions">
          <Button type="button" variant="outline" onClick={onClose}>
            Cancel
          </Button>
          <Button type="submit">
            <Icon name="check-lg" />
            Save product
          </Button>
        </div>
      </form>
    </Modal>
  );
}
export function MovementForm({ onClose, initialProductId, initialType = "Stock In" }) {
  const { products, recordMovement } = useInventory();
  const [productId, setProductId] = useState(initialProductId || products[0]?.id || "");
  const [type, setType] = useState(initialType);
  const [quantity, setQuantity] = useState("");
  const [error, setError] = useState("");
  const product = products.find((p) => p.id === Number(productId));
  function submit(e) {
    e.preventDefault();
    try {
      recordMovement(productId, type, quantity);
      onClose();
    } catch (err) {
      setError(err.message);
    }
  }
  return (
    <Modal title="Record stock movement" onClose={onClose}>
      <form onSubmit={submit}>
        <label className="form-label" htmlFor="movement-product">
          Product
        </label>
        <select
          id="movement-product"
          className="form-select mb-3"
          value={productId}
          onChange={(e) => setProductId(e.target.value)}
        >
          {products.map((p) => (
            <option key={p.id} value={p.id}>
              {p.name} · {p.sku}
            </option>
          ))}
        </select>
        <label className="form-label" htmlFor="movement-type">
          Movement type
        </label>
        <select
          id="movement-type"
          className="form-select mb-3"
          value={type}
          onChange={(e) => setType(e.target.value)}
        >
          <option>Stock In</option>
          <option>Stock Out</option>
        </select>
        <label className="form-label" htmlFor="movement-quantity">
          Quantity
        </label>
        <input
          id="movement-quantity"
          autoFocus
          type="number"
          min="1"
          step="1"
          required
          className="form-control"
          value={quantity}
          onChange={(e) => setQuantity(e.target.value)}
        />
        <p className="form-hint">
          Available stock: {product?.quantity || 0} units. Negative stock is not allowed.
        </p>
        {error && (
          <div className="form-error" role="alert">
            {error}
          </div>
        )}
        <div className="modal-actions">
          <Button variant="outline" type="button" onClick={onClose}>
            Cancel
          </Button>
          <Button type="submit">
            <Icon name="check-lg" />
            Record movement
          </Button>
        </div>
      </form>
    </Modal>
  );
}
