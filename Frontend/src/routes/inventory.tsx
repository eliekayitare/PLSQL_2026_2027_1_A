import { createFileRoute } from "@tanstack/react-router";
import { ProductsPage } from "../components/evolua/InventoryPages";
export const Route = createFileRoute("/inventory")({
  head: () => ({
    meta: [
      { title: "Inventory Management | EVOLUA" },
      {
        name: "description",
        content: "Inventory Management in the EVOLUA stock management demo workspace.",
      },
      { property: "og:title", content: "Inventory Management | EVOLUA" },
      {
        property: "og:description",
        content: "Inventory Management in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: () => <ProductsPage inventory />,
});
