function numericValue(value) {
  if (value === null || value === undefined || value === "") return null;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
}

function monthLabel(value) {
  if (!value) return "Unknown month";
  const date = new Date(value);
  return Number.isNaN(date.getTime())
    ? String(value)
    : new Intl.DateTimeFormat("en", { month: "short", year: "numeric" }).format(date);
}

function movementLabel(row) {
  const type = String(row.MOVEMENT_TYPE || "").toUpperCase();
  if (type === "STOCK_IN" || type === "RETURN") return "Stock In";
  if (type === "STOCK_OUT" || type === "SALE") return "Stock Out";
  if (type === "ADJUSTMENT") {
    return String(row.ADJUSTMENT_DIRECTION || "").toUpperCase() === "IN" ? "Stock In" : "Stock Out";
  }
  return row.MOVEMENT_TYPE || "Movement";
}

function movementDisplayLabel(row, flowType) {
  const movementType = String(row.MOVEMENT_TYPE || "").toUpperCase();

  if (String(row.REFERENCE_TYPE || "").toUpperCase() === "TRANSFER") {
    return flowType === "Stock In" ? "Transfer In" : "Transfer Out";
  }

  if (movementType === "ADJUSTMENT") {
    return `Adjustment ${flowType === "Stock In" ? "In" : "Out"}`;
  }

  return flowType;
}

export function createLiveData({
  products = [],
  stores = [],
  balances = [],
  movements = [],
  alerts = [],
  monthlySales = [],
  kpis = [],
  topProducts = [],
  storePerformance = [],
}) {
  const balanceByProduct = new Map();

  for (const balance of balances) {
    const productId = Number(balance.PRODUCT_ID);
    const existing = balanceByProduct.get(productId) || {
      quantity: 0,
      records: 0,
    };
    const quantity = numericValue(balance.QUANTITY_ON_HAND);

    if (quantity !== null) {
      existing.quantity += quantity;
      existing.records += 1;
    }

    balanceByProduct.set(productId, existing);
  }

  const productRows = products.map((product) => {
    const balance = balanceByProduct.get(Number(product.PRODUCT_ID));

    return {
      id: Number(product.PRODUCT_ID),
      name: product.PRODUCT_DESCRIPTION || product.PRODUCT_NO,
      sku: product.PRODUCT_NO,
      category: product.CATEGORY_NAME || product.SUBCATEGORY_NAME || "Uncategorized",
      quantity: balance?.records ? balance.quantity : null,
      supplier: product.SUPPLIER_CODE || "Not recorded",
      price: null,
      reorder: null,
      icon: "box-seam",
    };
  });

  const movementRows = movements.map((movement) => {
    const date = movement.MOVEMENT_DATE ? new Date(movement.MOVEMENT_DATE) : null;
    const flowType = movementLabel(movement);
    const reference = [
      movement.REFERENCE_TYPE,
      movement.REFERENCE_ID ? `#${movement.REFERENCE_ID}` : null,
      movement.NOTES,
    ]
      .filter(Boolean)
      .join(" · ");

    return {
      id: movement.MOVEMENT_ID,
      product: movement.PRODUCT_DESCRIPTION || movement.PRODUCT_NO,
      sku: movement.PRODUCT_NO,
      type: flowType,
      displayType: movementDisplayLabel(movement, flowType),
      movementType: movement.MOVEMENT_TYPE,
      quantity: numericValue(movement.QUANTITY),
      date:
        date && !Number.isNaN(date.getTime())
          ? date.toISOString().slice(0, 10)
          : "Date not recorded",
      time:
        date && !Number.isNaN(date.getTime())
          ? date.toLocaleTimeString("en", { hour: "2-digit", minute: "2-digit" })
          : "",
      by: movement.RECORDED_BY || null,
      store: movement.STORE_CODE,
      reference: reference || "—",
    };
  });

  const activeAlerts = alerts
    .filter((alert) => ["OPEN", "ACKNOWLEDGED"].includes(alert.ALERT_STATUS))
    .map((alert) => ({
      id: alert.ALERT_ID,
      productId: Number(alert.PRODUCT_ID),
      product: alert.PRODUCT_DESCRIPTION || alert.PRODUCT_NO,
      sku: alert.PRODUCT_NO,
      store: alert.STORE_CODE,
      type: alert.ALERT_TYPE,
      message: alert.ALERT_MESSAGE,
      severity: alert.SEVERITY,
      status: alert.ALERT_STATUS,
      createdAt: alert.CREATED_AT,
    }));

  const categories = [...new Set(productRows.map((product) => product.category))].sort();
  const actualSales = monthlySales.map((row) => ({
    ...row,
    label: monthLabel(row.SALES_MONTH),
    netSales: numericValue(row.NET_SALES),
    netQuantity: numericValue(row.NET_QUANTITY),
  }));
  const recordedBalances = balances
    .map((balance) => numericValue(balance.QUANTITY_ON_HAND))
    .filter((quantity) => quantity !== null);
  const netSalesTotal = actualSales.reduce((total, row) => total + (row.netSales ?? 0), 0);
  const netQuantityTotal = actualSales.reduce((total, row) => total + (row.netQuantity ?? 0), 0);

  return {
    products: productRows,
    stores,
    balances,
    movements: movementRows,
    alerts: activeAlerts,
    monthlySales: actualSales,
    kpis,
    topProducts,
    storePerformance,
    categories,
    metrics: {
      productCount: productRows.length,
      reportedQuantity: recordedBalances.reduce((total, quantity) => total + quantity, 0),
      balanceRecords: recordedBalances.length,
      outOfStockBalances: balances.filter((balance) => numericValue(balance.QUANTITY_ON_HAND) === 0)
        .length,
      activeAlertCount: activeAlerts.length,
      netSalesTotal,
      netQuantityTotal,
      salesRecordCount: actualSales.reduce(
        (total, row) => total + (numericValue(row.SALES_RECORDS) || 0),
        0,
      ),
    },
  };
}

export { monthLabel };
