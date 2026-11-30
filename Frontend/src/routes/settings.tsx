import { createFileRoute } from "@tanstack/react-router";
import { SettingsPage } from "../components/evolua/OtherPages";
export const Route = createFileRoute("/settings")({
  head: () => ({
    meta: [
      { title: "Settings | EVOLUA" },
      { name: "description", content: "Settings in the EVOLUA stock management demo workspace." },
      { property: "og:title", content: "Settings | EVOLUA" },
      {
        property: "og:description",
        content: "Settings in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: SettingsPage,
});
