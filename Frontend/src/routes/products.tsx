import { createFileRoute } from "@tanstack/react-router";
import { ProductsPage } from "../components/evolua/InventoryPages";
export const Route = createFileRoute("/products")({
  head: () => ({
    meta: [
      { title: "Products & Categories | EVOLUA" },
      {
        name: "description",
        content: "Products & Categories in the EVOLUA stock management demo workspace.",
      },
      { property: "og:title", content: "Products & Categories | EVOLUA" },
      {
        property: "og:description",
        content: "Products & Categories in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: ProductsPage,
});
