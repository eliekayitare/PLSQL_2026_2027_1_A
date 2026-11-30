import { createFileRoute } from "@tanstack/react-router";
import { AuditPage } from "../components/evolua/OtherPages";
export const Route = createFileRoute("/audit-logs")({
  head: () => ({
    meta: [
      { title: "Audit Logs | EVOLUA" },
      { name: "description", content: "Audit Logs in the EVOLUA stock management demo workspace." },
      { property: "og:title", content: "Audit Logs | EVOLUA" },
      {
        property: "og:description",
        content: "Audit Logs in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: AuditPage,
});
