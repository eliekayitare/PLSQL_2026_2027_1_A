import { createFileRoute } from "@tanstack/react-router";
import { PurchaseOrdersPage } from "../components/evolua/BusinessPages";
export const Route = createFileRoute("/purchase-orders")({
  head: () => ({
    meta: [
      { title: "Purchase Orders | EVOLUA" },
      {
        name: "description",
        content: "Purchase Orders in the EVOLUA stock management demo workspace.",
      },
      { property: "og:title", content: "Purchase Orders | EVOLUA" },
      {
        property: "og:description",
        content: "Purchase Orders in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: PurchaseOrdersPage,
});
