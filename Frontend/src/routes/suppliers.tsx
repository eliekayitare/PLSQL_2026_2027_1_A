import { createFileRoute } from "@tanstack/react-router";
import { SuppliersPage } from "../components/evolua/BusinessPages";
export const Route = createFileRoute("/suppliers")({
  head: () => ({
    meta: [
      { title: "Suppliers | EVOLUA" },
      { name: "description", content: "Suppliers in the EVOLUA stock management demo workspace." },
      { property: "og:title", content: "Suppliers | EVOLUA" },
      {
        property: "og:description",
        content: "Suppliers in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: SuppliersPage,
});
