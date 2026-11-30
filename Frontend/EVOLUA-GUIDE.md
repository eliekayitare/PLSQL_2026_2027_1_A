# EVOLUA project guide

## Run in VS Code

Install Bun, open this project folder, run `bun install`, then `bun run dev`. The terminal shows the local address. Run `bun run test` for the stock safety tests.

## Where to change features

- `src/components/evolua/`: plain JavaScript React components for the dashboard, forms, navigation, inventory, sales, purchase orders and reports.
- `src/services/inventory.js`: labelled demo records, stock validation, summaries and CSV exports.
- `src/services/api.js`: simple future FastAPI service functions. They are not connected or called yet.
- `src/styles.css`: Bootstrap imports and EVOLUA design tokens and styles.
- `src/routes/`: small platform-required TanStack navigation wrappers. The application features use JavaScript; the platform bootstrap and route wrappers remain TypeScript. React Router cannot replace this platform's router.
- `src/test/inventory.test.js`: tests for preventing negative stock, zero stock, reorder levels and inventory totals.

## Demo boundaries

Inventory, sales, orders and audit changes are stored in React state and survive page navigation, but reset on a browser refresh. No Supabase, Firebase or paid backend has been enabled. Role selection previews interface permissions only; it is not secure authentication.

Chart trends are an illustrative dataset, separately labelled from current inventory totals. Moving Average uses that demo stock-out series. Random Forest is an unavailable integration slot, not a fabricated prediction.

Chat conversations and storage are waiting for the history choices to be finalized. Private user histories and actual grounded database answers require the future FastAPI backend and user sign-in system.

## Future FastAPI / Oracle integration

Keep database credentials only in the Python server environment. Replace demo reads and writes with authenticated FastAPI calls. Authorize every request on the server; do not trust the demo role selector.

The chatbot endpoint must be read-only. Use pre-approved query functions or an allowlisted query plan against actual Oracle results; never execute arbitrary AI-generated SQL. Return a clear unavailable state when a dataset cannot be queried, and a zero only when an executed query actually returns zero. Isolate conversation records by authenticated user ID, not a role or browser-selected username.

## Presentation flow

1. Open the dashboard and discuss the demo-data labels.
2. Add a product and find it in Products & Categories.
3. Record stock-out greater than available stock to demonstrate validation.
4. Record a valid movement and verify the new quantity and movement log.
5. Receive a purchase order and verify inventory increases.
6. Record a sale and verify the dashboard total changes.
7. Show stock alerts, category charts and the Moving Average calculation.
8. Preview the three interface roles and explain the backend security boundary.
