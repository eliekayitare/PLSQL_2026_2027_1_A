import { createFileRoute } from "@tanstack/react-router";
import { MovementsPage } from "../components/evolua/InventoryPages";
export const Route = createFileRoute("/movements")({
  head: () => ({
    meta: [
      { title: "Stock Movements | EVOLUA" },
      {
        name: "description",
        content: "Stock Movements in the EVOLUA stock management demo workspace.",
      },
      { property: "og:title", content: "Stock Movements | EVOLUA" },
      {
        property: "og:description",
        content: "Stock Movements in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: MovementsPage,
});
