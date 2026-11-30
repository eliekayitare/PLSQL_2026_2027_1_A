import { createFileRoute } from "@tanstack/react-router";
import { AnalyticsPage } from "../components/evolua/OtherPages";
export const Route = createFileRoute("/analytics")({
  head: () => ({
    meta: [
      { title: "Analytics & Reports | EVOLUA" },
      {
        name: "description",
        content: "Analytics & Reports in the EVOLUA stock management demo workspace.",
      },
      { property: "og:title", content: "Analytics & Reports | EVOLUA" },
      {
        property: "og:description",
        content: "Analytics & Reports in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: AnalyticsPage,
});
