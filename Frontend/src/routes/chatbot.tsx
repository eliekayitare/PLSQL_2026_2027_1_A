import { createFileRoute } from "@tanstack/react-router";
import { ChatPendingPage } from "../components/evolua/OtherPages";
export const Route = createFileRoute("/chatbot")({
  head: () => ({
    meta: [
      { title: "AI Inventory Chatbot | EVOLUA" },
      {
        name: "description",
        content: "AI Inventory Chatbot in the EVOLUA stock management demo workspace.",
      },
      { property: "og:title", content: "AI Inventory Chatbot | EVOLUA" },
      {
        property: "og:description",
        content: "AI Inventory Chatbot in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: ChatPendingPage,
});
