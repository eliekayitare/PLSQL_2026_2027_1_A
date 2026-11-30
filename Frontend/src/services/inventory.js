// Demo-only data. Replace reads with FastAPI calls when the backend is available.
export const initialProducts = [
  {
    id: 1,
    name: "Wireless Headphones",
    sku: "ELC-001",
    category: "Electronics",
    quantity: 248,
    reorder: 30,
    price: 89.99,
    supplier: "TechSource Ltd.",
    icon: "headphones",
  },
  {
    id: 2,
    name: "Mechanical Keyboard",
    sku: "ELC-002",
    category: "Electronics",
    quantity: 186,
    reorder: 25,
    price: 64.99,
    supplier: "TechSource Ltd.",
    icon: "keyboard",
  },
  {
    id: 3,
    name: "USB-C Hub",
    sku: "ELC-003",
    category: "Electronics",
    quantity: 12,
    reorder: 20,
    price: 39.99,
    supplier: "TechSource Ltd.",
    icon: "usb-symbol",
  },
  {
    id: 4,
    name: "Classic Cotton T-shirt",
    sku: "APP-001",
    category: "Apparel",
    quantity: 425,
    reorder: 50,
    price: 24.99,
    supplier: "Urban Textile Co.",
    icon: "bag",
  },
  {
    id: 5,
    name: "Running Sneakers",
    sku: "APP-002",
    category: "Apparel",
    quantity: 118,
    reorder: 20,
    price: 79.99,
    supplier: "Urban Textile Co.",
    icon: "box-seam",
  },
  {
    id: 6,
    name: "Ceramic Coffee Mug",
    sku: "HOM-001",
    category: "Home & Living",
    quantity: 8,
    reorder: 15,
    price: 14.99,
    supplier: "Home Essentials",
    icon: "cup-hot",
  },
  {
    id: 7,
    name: "Desk Organizer",
    sku: "OFF-001",
    category: "Office Supplies",
    quantity: 0,
    reorder: 15,
    price: 19.99,
    supplier: "Office Direct",
    icon: "inboxes",
  },
  {
    id: 8,
    name: "A5 Hardcover Notebook",
    sku: "OFF-002",
    category: "Office Supplies",
    quantity: 312,
    reorder: 40,
    price: 12.99,
    supplier: "Office Direct",
    icon: "journal",
  },
  {
    id: 9,
    name: "LED Desk Lamp",
    sku: "HOM-002",
    category: "Home & Living",
    quantity: 96,
    reorder: 20,
    price: 34.99,
    supplier: "Home Essentials",
    icon: "lamp",
  },
  {
    id: 10,
    name: "Stainless Water Bottle",
    sku: "HOM-003",
    category: "Home & Living",
    quantity: 6,
    reorder: 15,
    price: 29.99,
    supplier: "Home Essentials",
    icon: "cup-straw",
  },
  {
    id: 11,
    name: "Yoga Mat",
    sku: "SPT-001",
    category: "Sports & Outdoors",
    quantity: 158,
    reorder: 20,
    price: 34.99,
    supplier: "Active Goods",
    icon: "layers",
  },
  {
    id: 12,
    name: "Resistance Bands",
    sku: "SPT-002",
    category: "Sports & Outdoors",
    quantity: 0,
    reorder: 20,
    price: 18.99,
    supplier: "Active Goods",
    icon: "activity",
  },
];
export const categories = [
  "Electronics",
  "Apparel",
  "Home & Living",
  "Office Supplies",
  "Sports & Outdoors",
];
export const initialMovements = [
  {
    id: "MOV-006",
    product: "Wireless Headphones",
    sku: "ELC-001",
    type: "Stock In",
    quantity: 50,
    date: "2026-11-23",
    time: "10:42 AM",
    by: "Alex Morgan",
  },
  {
    id: "MOV-005",
    product: "Classic Cotton T-shirt",
    sku: "APP-001",
    type: "Stock Out",
    quantity: 24,
    date: "2026-11-23",
    time: "10:15 AM",
    by: "Sarah Chen",
  },
  {
    id: "MOV-004",
    product: "Mechanical Keyboard",
    sku: "ELC-002",
    type: "Stock In",
    quantity: 30,
    date: "2026-11-23",
    time: "09:58 AM",
    by: "Alex Morgan",
  },
  {
    id: "MOV-003",
    product: "Running Sneakers",
    sku: "APP-002",
    type: "Stock Out",
    quantity: 12,
    date: "2026-11-23",
    time: "09:30 AM",
    by: "James Wilson",
  },
  {
    id: "MOV-002",
    product: "A5 Hardcover Notebook",
    sku: "OFF-002",
    type: "Stock In",
    quantity: 100,
    date: "2026-11-22",
    time: "04:20 PM",
    by: "Sarah Chen",
  },
  {
    id: "MOV-001",
    product: "LED Desk Lamp",
    sku: "HOM-002",
    type: "Stock Out",
    quantity: 8,
    date: "2026-11-22",
    time: "02:45 PM",
    by: "James Wilson",
  },
];
export const salesRecords = [
  {
    id: "SO-1042",
    customer: "Olivia Martinez",
    product: "Wireless Headphones",
    quantity: 2,
    total: 179.98,
    date: "2026-11-23",
  },
  {
    id: "SO-1041",
    customer: "Daniel Brooks",
    product: "Running Sneakers",
    quantity: 1,
    total: 79.99,
    date: "2026-11-23",
  },
  {
    id: "SO-1040",
    customer: "Ava Johnson",
    product: "Classic Cotton T-shirt",
    quantity: 4,
    total: 99.96,
    date: "2026-11-22",
  },
  {
    id: "SO-1039",
    customer: "Noah Williams",
    product: "Mechanical Keyboard",
    quantity: 2,
    total: 129.98,
    date: "2026-11-21",
  },
];
export const purchaseOrders = [
  {
    id: "PO-2086",
    supplier: "TechSource Ltd.",
    product: "USB-C Hub",
    quantity: 60,
    total: 2399.4,
    status: "Pending",
    date: "2026-11-25",
  },
  {
    id: "PO-2085",
    supplier: "Home Essentials",
    product: "Ceramic Coffee Mug",
    quantity: 40,
    total: 599.6,
    status: "In transit",
    date: "2026-11-24",
  },
  {
    id: "PO-2084",
    supplier: "Office Direct",
    product: "Desk Organizer",
    quantity: 50,
    total: 999.5,
    status: "Pending",
    date: "2026-11-26",
  },
];
export function stockStatus(product) {
  if (product.quantity === 0) return "Out of stock";
  return product.quantity <= product.reorder ? "Low stock" : "In stock";
}
export function applyStockMovement(products, productId, type, quantity) {
  if (!Number.isInteger(quantity) || quantity <= 0)
    throw new Error("Enter a positive whole-number quantity.");
  if (!["Stock In", "Stock Out"].includes(type)) throw new Error("Choose a valid stock movement.");
  const product = products.find((item) => item.id === Number(productId));
  if (!product) throw new Error("Select a product.");
  if (type === "Stock Out" && quantity > product.quantity)
    throw new Error(`Only ${product.quantity} units are available. Stock cannot be negative.`);
  return products.map((item) =>
    item.id === product.id
      ? { ...item, quantity: item.quantity + (type === "Stock In" ? quantity : -quantity) }
      : item,
  );
}
export function inventorySummary(products) {
  return {
    count: products.length,
    quantity: products.reduce((sum, p) => sum + p.quantity, 0),
    value: products.reduce((sum, p) => sum + p.price * p.quantity, 0),
    low: products.filter((p) => stockStatus(p) === "Low stock").length,
    out: products.filter((p) => p.quantity === 0).length,
  };
}
export const money = (value) =>
  new Intl.NumberFormat("en-US", { style: "currency", currency: "USD" }).format(value);
export function exportCsv(filename, rows) {
  if (!rows.length) return;
  const keys = Object.keys(rows[0]);
  const escape = (value) => '"' + String(value).replaceAll('"', '""') + '"';
  const csv = [
    keys.map(escape).join(","),
    ...rows.map((row) => keys.map((key) => escape(row[key])).join(",")),
  ].join("\n");
  const url = URL.createObjectURL(new Blob([csv], { type: "text/csv;charset=utf-8;" }));
  const link = document.createElement("a");
  link.href = url;
  link.download = filename;
  link.click();
  URL.revokeObjectURL(url);
}
