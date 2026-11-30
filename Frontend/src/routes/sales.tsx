import { createFileRoute } from "@tanstack/react-router";
import { SalesPage } from "../components/evolua/BusinessPages";
export const Route = createFileRoute("/sales")({
  head: () => ({
    meta: [
      { title: "Sales | EVOLUA" },
      { name: "description", content: "Sales in the EVOLUA stock management demo workspace." },
      { property: "og:title", content: "Sales | EVOLUA" },
      {
        property: "og:description",
        content: "Sales in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: SalesPage,
});
