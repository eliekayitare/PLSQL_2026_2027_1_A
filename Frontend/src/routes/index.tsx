import { createFileRoute } from "@tanstack/react-router";
import { Dashboard } from "../components/evolua/Dashboard";

// The home route ships no og:image, so serve-time hosting can inject the
// project's social preview (explicit og:image or latest screenshot).
export const Route = createFileRoute("/")({
  head: () => ({
    meta: [
      { title: "Dashboard | EVOLUA" },
      {
        name: "description",
        content:
          "Monitor EVOLUA stock, inventory value, sales and recent movements with labelled demo data.",
      },
      { property: "og:title", content: "Dashboard | EVOLUA" },
      {
        property: "og:description",
        content: "Your inventory overview, stock alerts and sales performance.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Dashboard,
});
