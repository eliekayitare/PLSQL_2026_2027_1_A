import { useEffect, useState } from "react";
import {
  Chart as ChartJS,
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  BarElement,
  ArcElement,
  Tooltip,
  Filler,
  Legend,
} from "chart.js";
import { Bar, Line, Doughnut } from "react-chartjs-2";
ChartJS.register(
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  BarElement,
  ArcElement,
  Tooltip,
  Filler,
  Legend,
);
export function ChartPanel({
  type,
  products = [],
  categories = [],
  movements = [],
  monthlySales = [],
  historicalDemand = [],
  forecasts = [],
  period = "12",
}) {
  const [theme, setTheme] = useState(null);
  useEffect(() => {
    const css = getComputedStyle(document.documentElement);
    const read = (name) => css.getPropertyValue(name).trim();
    setTheme({
      blue: read("--chart-blue"),
      teal: read("--chart-teal"),
      amber: read("--chart-amber"),
      purple: read("--chart-purple"),
      gray: read("--chart-gray"),
      muted: read("--muted-foreground"),
      border: read("--border"),
      fill: read("--secondary"),
    });
  }, []);
  if (!theme) return <div className="chart-body" aria-label="Loading chart" />;
  const movementGroups = new Map();
  for (const movement of movements) {
    const key = movement.date;
    if (!key || key === "Date not recorded" || movement.quantity === null) continue;

    const group = movementGroups.get(key) || { incoming: 0, outgoing: 0 };
    if (movement.type === "Stock In") group.incoming += movement.quantity;
    if (movement.type === "Stock Out") group.outgoing += movement.quantity;
    movementGroups.set(key, group);
  }
  const movementDates = [...movementGroups.keys()].sort().slice(-Number(period === "12" ? 7 : 30));
  const salesRows = monthlySales.slice(-Number(period));
  const selectedCategories = categories.length
    ? categories
    : [...new Set(products.map((product) => product.category))].sort();
  const options = {
    responsive: true,
    maintainAspectRatio: false,
    plugins: { legend: { display: false } },
    scales: {
      x: {
        grid: { display: false },
        border: { display: false },
        ticks: { color: theme.muted, font: { size: 9, family: "DM Sans" } },
      },
      y: {
        border: { display: false },
        grid: { color: theme.border, drawTicks: false },
        ticks: {
          color: theme.muted,
          font: { size: 9, family: "DM Sans" },
          maxTicksLimit: 5,
          padding: 8,
        },
        beginAtZero: true,
      },
    },
  };
  if (type === "forecast") {
    const actualByMonth = new Map(
      historicalDemand.map((row) => [
        new Date(row.SALES_MONTH).toISOString().slice(0, 7),
        Number(row.ACTUAL_DEMAND),
      ]),
    );

    for (const forecast of forecasts) {
      if (forecast.ACTUAL_DEMAND !== null && forecast.ACTUAL_DEMAND !== undefined) {
        actualByMonth.set(
          new Date(forecast.FORECAST_MONTH).toISOString().slice(0, 7),
          Number(forecast.ACTUAL_DEMAND),
        );
      }
    }

    const months = [
      ...new Set([
        ...actualByMonth.keys(),
        ...forecasts.map((forecast) => new Date(forecast.FORECAST_MONTH).toISOString().slice(0, 7)),
      ]),
    ]
      .sort()
      .slice(-12);
    const models = [...new Set(forecasts.map((forecast) => forecast.MODEL_NAME))];

    if (!months.length) {
      return (
        <div className="empty-state">No historical demand or saved forecasts are available.</div>
      );
    }

    return (
      <div className="chart-body">
        <Line
          aria-label="Historical demand and saved forecasts"
          options={{
            ...options,
            plugins: { legend: { display: true, position: "bottom" } },
          }}
          data={{
            labels: months,
            datasets: [
              {
                label: "Actual demand (units)",
                data: months.map((month) => actualByMonth.get(month) ?? null),
                borderColor: theme.blue,
                backgroundColor: theme.fill,
                fill: false,
                borderWidth: 2,
                pointRadius: 2,
                tension: 0.2,
              },
              ...models.map((model, index) => {
                const modelForecasts = new Map(
                  forecasts
                    .filter((forecast) => forecast.MODEL_NAME === model)
                    .map((forecast) => [
                      new Date(forecast.FORECAST_MONTH).toISOString().slice(0, 7),
                      Number(forecast.FORECAST_VALUE),
                    ]),
                );

                return {
                  label: `${model.replaceAll("_", " ")} (predicted)`,
                  data: months.map((month) => modelForecasts.get(month) ?? null),
                  borderColor: [theme.teal, theme.amber, theme.purple][index % 3],
                  backgroundColor: "transparent",
                  borderDash: [5, 4],
                  fill: false,
                  borderWidth: 2,
                  pointRadius: 3,
                  spanGaps: false,
                };
              }),
            ],
          }}
        />
      </div>
    );
  }
  if (type === "category") {
    if (!products.some((product) => product.quantity !== null)) {
      return (
        <div className="empty-state">
          No product/store balance records are available to chart.
        </div>
      );
    }

    const values = selectedCategories.map((category) =>
      products
        .filter((p) => p.category === category && p.quantity !== null)
        .reduce((sum, p) => sum + p.quantity, 0),
    );
    const total = values.reduce((sum, n) => sum + n, 0);
    return (
      <>
        <div className="donut-wrap">
          <Doughnut
            aria-label="Stock units by category"
            data={{
              labels: selectedCategories,
              datasets: [
                {
                  data: values,
                  backgroundColor: selectedCategories.map(
                    (_, index) =>
                      [theme.blue, theme.teal, theme.amber, theme.purple, theme.gray][index % 5],
                  ),
                  borderWidth: 0,
                  spacing: 3,
                  borderRadius: 3,
                },
              ],
            }}
            options={{
              responsive: true,
              maintainAspectRatio: false,
              cutout: "77%",
              plugins: { legend: { display: false } },
            }}
          />
          <div className="donut-center">
            <strong>{total.toLocaleString()}</strong>
            <span>Total units</span>
          </div>
        </div>
        <div className="category-legend">
          {selectedCategories.map((category, i) => (
            <div key={category}>
              <span className={`legend-dot category-${i + 1}`} />
              <span>{category}</span>
              <strong>{total ? Math.round((values[i] / total) * 100) : 0}%</strong>
            </div>
          ))}
        </div>
      </>
    );
  }
  return (
    <>
      {type === "stock" && (
        <div className="chart-legend">
          <span>
            <span className="legend-dot" />
            Stock In
          </span>
          <span>
            <span className="legend-dot teal" />
            Stock Out
          </span>
        </div>
      )}
      <div className="chart-body">
        {type === "stock" && !movementDates.length ? (
          <div className="empty-state">No stock movement records are available.</div>
        ) : type === "sales" && !salesRows.length ? (
          <div className="empty-state">No monthly sales records are available.</div>
        ) : type === "stock" ? (
          <Bar
            aria-label="Recorded stock in versus stock out chart"
            options={options}
            data={{
              labels: movementDates,
              datasets: [
                {
                  label: "Stock In",
                  data: movementDates.map((date) => movementGroups.get(date).incoming),
                  backgroundColor: theme.blue,
                  borderRadius: 3,
                  maxBarThickness: 13,
                },
                {
                  label: "Stock Out",
                  data: movementDates.map((date) => movementGroups.get(date).outgoing),
                  backgroundColor: theme.teal,
                  borderRadius: 3,
                  maxBarThickness: 13,
                },
              ],
            }}
          />
        ) : (
          <Line
            aria-label="Recorded monthly sales trend chart"
            options={{
              ...options,
            }}
            data={{
              labels: salesRows.map((row) => row.label),
              datasets: [
                {
                  label: "Net sales amount",
                  data: salesRows.map((row) => row.netSales),
                  borderColor: theme.blue,
                  backgroundColor: theme.fill,
                  fill: true,
                  borderWidth: 2,
                  pointRadius: 0,
                  pointHoverRadius: 4,
                  tension: 0.36,
                },
              ],
            }}
          />
        )}
      </div>
    </>
  );
}
