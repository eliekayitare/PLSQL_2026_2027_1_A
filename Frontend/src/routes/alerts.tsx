import { createFileRoute } from "@tanstack/react-router";
import { AlertsPage } from "../components/evolua/InventoryPages";
export const Route = createFileRoute("/alerts")({
  head: () => ({
    meta: [
      { title: "Stock Alerts | EVOLUA" },
      {
        name: "description",
        content: "Stock Alerts in the EVOLUA stock management demo workspace.",
      },
      { property: "og:title", content: "Stock Alerts | EVOLUA" },
      {
        property: "og:description",
        content: "Stock Alerts in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: AlertsPage,
});
