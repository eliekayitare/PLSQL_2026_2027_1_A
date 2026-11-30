import { createFileRoute } from "@tanstack/react-router";
import { ForecastingPage } from "../components/evolua/OtherPages";
export const Route = createFileRoute("/forecasting")({
  head: () => ({
    meta: [
      { title: "Demand Forecasting | EVOLUA" },
      {
        name: "description",
        content: "Demand Forecasting in the EVOLUA stock management demo workspace.",
      },
      { property: "og:title", content: "Demand Forecasting | EVOLUA" },
      {
        property: "og:description",
        content: "Demand Forecasting in the EVOLUA stock management demo workspace.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: ForecastingPage,
});
