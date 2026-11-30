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
import { categories } from "../../services/inventory";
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
export const demoTrends = {
  week: {
    labels: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],
    incoming: [120, 185, 150, 240, 195, 160, 205],
    outgoing: [80, 125, 100, 155, 140, 110, 145],
    sales: [620, 940, 800, 1420, 1190, 1680, 1540],
  },
  month: {
    labels: ["Nov 1", "Nov 5", "Nov 10", "Nov 15", "Nov 20", "Nov 23"],
    incoming: [350, 480, 390, 610, 530, 470],
    outgoing: [220, 320, 280, 390, 350, 300],
    sales: [1600, 2400, 2100, 3500, 2950, 3800],
  },
};
export function ChartPanel({ type, products = [], period = "month" }) {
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
  const series = demoTrends[period] || demoTrends.month;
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
  if (type === "category") {
    const values = categories.map((category) =>
      products.filter((p) => p.category === category).reduce((sum, p) => sum + p.quantity, 0),
    );
    const total = values.reduce((sum, n) => sum + n, 0);
    return (
      <>
        <div className="donut-wrap">
          <Doughnut
            aria-label="Stock units by category"
            data={{
              labels: categories,
              datasets: [
                {
                  data: values,
                  backgroundColor: [theme.blue, theme.teal, theme.amber, theme.purple, theme.gray],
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
          {categories.map((category, i) => (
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
        {type === "stock" ? (
          <Bar
            aria-label="Demo stock in versus stock out chart"
            options={options}
            data={{
              labels: series.labels,
              datasets: [
                {
                  label: "Stock In",
                  data: series.incoming,
                  backgroundColor: theme.blue,
                  borderRadius: 3,
                  maxBarThickness: 13,
                },
                {
                  label: "Stock Out",
                  data: series.outgoing,
                  backgroundColor: theme.teal,
                  borderRadius: 3,
                  maxBarThickness: 13,
                },
              ],
            }}
          />
        ) : (
          <Line
            aria-label="Demo sales trend chart"
            options={{
              ...options,
              scales: {
                ...options.scales,
                y: {
                  ...options.scales.y,
                  ticks: {
                    ...options.scales.y.ticks,
                    callback: (value) => (value >= 1000 ? `$${value / 1000}k` : `$${value}`),
                  },
                },
              },
            }}
            data={{
              labels: series.labels,
              datasets: [
                {
                  label: "Sales (USD)",
                  data: series.sales,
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
