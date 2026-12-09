document.addEventListener("DOMContentLoaded", function () {
    const chartIds = [
        "pickup-zones-chart",
        "pickup-hours-chart",
        "weekday-chart"
    ];

    if (typeof Plotly === "undefined") {
        chartIds.forEach(function (id) {
            document.getElementById(id).textContent =
                "The charts could not load. Check your internet connection.";
        });
        return;
    }

    const reports = window.pickupReports;

    const chartConfig = {
        responsive: true,
        displaylogo: false
    };

    const chartFont = {
        family: "Arial, sans-serif",
        color: "#203548"
    };

    // Busiest pickup zones: reverse the rows so the largest bar is at the top.
    const zones = reports.zones.slice().reverse();

    Plotly.newPlot(
        "pickup-zones-chart",
        [{
            type: "bar",
            orientation: "h",
            x: zones.map(function (row) { return row.pickups; }),
            y: zones.map(function (row) { return row.zone_name; }),
            marker: { color: "#168478" },
            hovertemplate: "%{y}<br>%{x:,} pickups<extra></extra>"
        }],
        {
            margin: { left: 180, right: 20, top: 20, bottom: 45 },
            font: chartFont,
            paper_bgcolor: "rgba(0,0,0,0)",
            plot_bgcolor: "rgba(0,0,0,0)",
            xaxis: { title: { text: "Pickups" } },
            yaxis: { automargin: true }
        },
        chartConfig
    );

    // Five busiest pickup hours.
    Plotly.newPlot(
        "pickup-hours-chart",
        [{
            type: "bar",
            x: reports.hours.map(function (row) { return row.hour; }),
            y: reports.hours.map(function (row) { return row.pickups; }),
            marker: { color: "#e6a746" },
            hovertemplate: "%{x}<br>%{y:,} pickups<extra></extra>"
        }],
        {
            margin: { left: 65, right: 20, top: 20, bottom: 50 },
            font: chartFont,
            paper_bgcolor: "rgba(0,0,0,0)",
            plot_bgcolor: "rgba(0,0,0,0)",
            yaxis: { title: { text: "Pickups" }, automargin: true }
        },
        chartConfig
    );

    // Average daily pickups for each weekday.
    Plotly.newPlot(
        "weekday-chart",
        [{
            type: "bar",
            x: reports.weekdays.map(function (row) { return row.weekday; }),
            y: reports.weekdays.map(function (row) {
                return row.daily_average;
            }),
            marker: { color: "#477da3" },
            hovertemplate: "%{x}<br>%{y:,} daily average<extra></extra>"
        }],
        {
            margin: { left: 65, right: 20, top: 20, bottom: 70 },
            font: chartFont,
            paper_bgcolor: "rgba(0,0,0,0)",
            plot_bgcolor: "rgba(0,0,0,0)",
            yaxis: { title: { text: "Average pickups per day" }, automargin: true },
            xaxis: { automargin: true }
        },
        chartConfig
    );
});