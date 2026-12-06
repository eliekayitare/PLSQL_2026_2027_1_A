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
export function MovementForm({
  onClose,
  onSaved,
  initialProductId,
  initialType = "STOCK_IN",
}) {
  const { liveData, recordLiveMovement } = useInventory();
  const products = liveData.products;
  const stores = liveData.stores;
  const normalizedType = initialType.toUpperCase().replaceAll(" ", "_");
  const [productId, setProductId] = useState(initialProductId || products[0]?.id || "");
  const [type, setType] = useState(
    ["STOCK_IN", "STOCK_OUT", "TRANSFER"].includes(normalizedType)
      ? normalizedType
      : "STOCK_IN",
  );
  const [storeId, setStoreId] = useState("");
  const [destinationStoreId, setDestinationStoreId] = useState("");
  const [quantity, setQuantity] = useState("");
  const [movementDate, setMovementDate] = useState(new Date().toISOString().slice(0, 10));
  const [referenceType, setReferenceType] = useState("");
  const [referenceId, setReferenceId] = useState("");
  const [reason, setReason] = useState("");
  const [notes, setNotes] = useState("");
  const [requestKey, setRequestKey] = useState("");
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  async function submit(event) {
    event.preventDefault();
    setError("");

    if (!requestKey && typeof globalThis.crypto?.randomUUID !== "function") {
      setError("This browser cannot securely create a movement request key.");
      return;
    }

    const key = requestKey || globalThis.crypto.randomUUID();
    setRequestKey(key);
    setSaving(true);

    try {
      await recordLiveMovement({
        movementType: type,
        productId: Number(productId),
        quantity: Number(quantity),
        movementDate,
        requestKey: key,
        ...(type === "TRANSFER"
          ? {
              sourceStoreId: Number(storeId),
              destinationStoreId: Number(destinationStoreId),
            }
          : { storeId: Number(storeId) }),
        ...(type === "STOCK_OUT" ? { reason } : {}),
        ...(type !== "TRANSFER"
          ? {
              referenceType: referenceType.trim() || undefined,
              referenceId: referenceId ? Number(referenceId) : undefined,
            }
          : {}),
        notes: notes.trim() || undefined,
      });
      onSaved?.();
      onClose();
    } catch (submitError) {
      setError(submitError.message);
    } finally {
      setSaving(false);
    }
  }

  return (
    <Modal
      title={type === "TRANSFER" ? "Transfer stock" : "Record stock movement"}
      onClose={onClose}
    >
      <form onSubmit={submit}>
        <label className="form-label" htmlFor="movement-product">
          Product
        </label>
        <select
          id="movement-product"
          className="form-select mb-3"
          value={productId}
          onChange={(event) => setProductId(event.target.value)}
          required
        >
          <option value="">Select a product</option>
          {products.map((product) => (
            <option key={product.id} value={product.id}>
              {product.name} · {product.sku}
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
          onChange={(event) => setType(event.target.value)}
        >
          <option value="STOCK_IN">Stock In</option>
          <option value="STOCK_OUT">Stock Out</option>
          <option value="TRANSFER">Transfer</option>
        </select>
        {type === "TRANSFER" ? (
          <>
            <label className="form-label" htmlFor="movement-source-store">
              Source store
            </label>
            <select
              id="movement-source-store"
              className="form-select mb-3"
              value={storeId}
              onChange={(event) => setStoreId(event.target.value)}
              required
            >
              <option value="">Select a source store</option>
              {stores.map((store) => (
                <option key={store.STORE_ID} value={store.STORE_ID}>
                  {store.STORE_CODE}
                </option>
              ))}
            </select>
            <label className="form-label" htmlFor="movement-destination-store">
              Destination store
            </label>
            <select
              id="movement-destination-store"
              className="form-select mb-3"
              value={destinationStoreId}
              onChange={(event) => setDestinationStoreId(event.target.value)}
              required
            >
              <option value="">Select a destination store</option>
              {stores
                .filter((store) => String(store.STORE_ID) !== storeId)
                .map((store) => (
                  <option key={store.STORE_ID} value={store.STORE_ID}>
                    {store.STORE_CODE}
                  </option>
                ))}
            </select>
          </>
        ) : (
          <>
            <label className="form-label" htmlFor="movement-store">
              {type === "STOCK_IN" ? "Destination store" : "Source store"}
            </label>
            <select
              id="movement-store"
              className="form-select mb-3"
              value={storeId}
              onChange={(event) => setStoreId(event.target.value)}
              required
            >
              <option value="">Select a store</option>
              {stores.map((store) => (
                <option key={store.STORE_ID} value={store.STORE_ID}>
                  {store.STORE_CODE}
                </option>
              ))}
            </select>
          </>
        )}
        <label className="form-label" htmlFor="movement-quantity">
          Quantity
        </label>
        <input
          id="movement-quantity"
          autoFocus
          type="number"
          min="0.01"
          step="0.01"
          required
          className="form-control mb-3"
          value={quantity}
          onChange={(event) => setQuantity(event.target.value)}
        />
        <label className="form-label" htmlFor="movement-date">
          Movement date
        </label>
        <input
          id="movement-date"
          type="date"
          required
          className="form-control mb-3"
          value={movementDate}
          onChange={(event) => setMovementDate(event.target.value)}
        />
        {type === "STOCK_OUT" && (
          <>
            <label className="form-label" htmlFor="movement-reason">
              Reason
            </label>
            <input
              id="movement-reason"
              required
              maxLength={200}
              className="form-control mb-3"
              value={reason}
              onChange={(event) => setReason(event.target.value)}
            />
          </>
        )}
        {type !== "TRANSFER" && (
          <>
            <label className="form-label" htmlFor="movement-reference-type">
              Source / reference type
            </label>
            <input
              id="movement-reference-type"
              maxLength={30}
              className="form-control mb-3"
              value={referenceType}
              onChange={(event) => setReferenceType(event.target.value)}
            />
            <label className="form-label" htmlFor="movement-reference-id">
              Reference ID
            </label>
            <input
              id="movement-reference-id"
              type="number"
              min="1"
              step="1"
              className="form-control mb-3"
              value={referenceId}
              onChange={(event) => setReferenceId(event.target.value)}
            />
          </>
        )}
        <label className="form-label" htmlFor="movement-notes">
          Explanation
        </label>
        <textarea
          id="movement-notes"
          maxLength={500}
          className="form-control mb-3"
          value={notes}
          onChange={(event) => setNotes(event.target.value)}
        />
        {error && (
          <div className="form-error" role="alert">
            {error}
          </div>
        )}
        <div className="modal-actions">
          <Button variant="outline" type="button" onClick={onClose} disabled={saving}>
            Cancel
          </Button>
          <Button type="submit" disabled={saving || !products.length || !stores.length}>
            <Icon name="check-lg" />
            {saving ? "Saving..." : "Record movement"}
          </Button>
        </div>
      </form>
    </Modal>
  );
}
