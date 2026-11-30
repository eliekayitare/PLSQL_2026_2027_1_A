import { createContext, useContext, useState } from "react";
import {
  initialProducts,
  initialMovements,
  applyStockMovement,
  salesRecords,
  purchaseOrders,
} from "../../services/inventory";
import { canManageCatalog } from "../../services/permissions";
const InventoryContext = createContext(null);
export function InventoryProvider({ children }) {
  const [products, setProducts] = useState(initialProducts);
  const [movements, setMovements] = useState(initialMovements);
  const [sales, setSales] = useState(salesRecords);
  const [orders, setOrders] = useState(purchaseOrders);
  const [role, setRole] = useState("Administrator");
  const [notice, setNotice] = useState("");
  const [audit, setAudit] = useState([
    {
      action: "Demo workspace opened",
      by: "Alex Morgan",
      date: "2026-11-23",
      detail: "Administrator demo session",
    },
  ]);
  function recordMovement(productId, type, quantity) {
    const next = applyStockMovement(products, productId, type, Number(quantity));
    const product = products.find((p) => p.id === Number(productId));
    if (!product) return;
    const now = new Date();
    const entry = {
      id: `MOV-${Date.now()}`,
      product: product.name,
      sku: product.sku,
      type,
      quantity: Number(quantity),
      date: now.toISOString().slice(0, 10),
      time: now.toLocaleTimeString("en-US", { hour: "2-digit", minute: "2-digit" }),
      by: "Alex Morgan",
    };
    setProducts(next);
    setMovements((previous) => [entry, ...previous]);
    setAudit((previous) => [
      {
        action: type,
        by: "Alex Morgan",
        date: entry.date,
        detail: `${quantity} × ${product.name}`,
      },
      ...previous,
    ]);
    setNotice(`${type} recorded for ${product.name}.`);
  }
  function saveProduct(product) {
    if (!canManageCatalog(role)) throw new Error("This demo role cannot edit the product catalog.");
    if (
      products.some((p) => p.sku.toLowerCase() === product.sku.toLowerCase() && p.id !== product.id)
    )
      throw new Error("This SKU already exists.");
    if (product.quantity < 0 || !Number.isInteger(product.quantity))
      throw new Error("Stock must be a non-negative whole number.");
    if (product.reorder < 0 || !Number.isInteger(product.reorder) || product.price < 0)
      throw new Error("Enter valid non-negative prices and reorder levels.");
    setProducts((previous) =>
      product.id
        ? previous.map((p) => (p.id === product.id ? product : p))
        : [...previous, { ...product, id: Date.now(), icon: "box-seam" }],
    );
    setAudit((previous) => [
      {
        action: product.id ? "Product updated" : "Product created",
        by: "Alex Morgan",
        date: new Date().toISOString().slice(0, 10),
        detail: product.name,
      },
      ...previous,
    ]);
    setNotice(product.id ? "Product updated." : "Product added to demo inventory.");
  }
  return (
    <InventoryContext.Provider
      value={{
        products,
        movements,
        sales,
        setSales,
        orders,
        setOrders,
        role,
        setRole,
        notice,
        setNotice,
        recordMovement,
        saveProduct,
        audit,
      }}
    >
      {children}
    </InventoryContext.Provider>
  );
}
export function useInventory() {
  return useContext(InventoryContext);
}
