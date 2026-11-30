import { createFileRoute } from "@tanstack/react-router";
import { UsersPage } from "../components/evolua/OtherPages";
export const Route = createFileRoute("/users")({
  head: () => ({
    meta: [
      { title: "User Management | EVOLUA" },
      {
        name: "description",
        content: "User Management in the EVOLUA stock management demo workspace.",
      },
      { property: "og:title", content: "User Management | EVOLUA" },
      {
        property: "og:description",
        content: "User Management in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: UsersPage,
});
