document.addEventListener("DOMContentLoaded", async function () {
    const mapArea = document.getElementById("pickup-map");
    const mapStatus = document.getElementById("map-status");

    if (!mapArea || !mapStatus) {
        return;
    }

    if (typeof Plotly === "undefined") {
        mapStatus.textContent =
            "The map could not load. Check your internet connection.";
        return;
    }

    mapStatus.textContent = "Loading NYC taxi-zone boundaries...";

    try {
        // Official NYC Open Data taxi-zone boundaries.
        const boundaryUrl =
            "https://data.cityofnewyork.us/resource/8meu-9t5y.geojson?$limit=1000";

        const response = await fetch(boundaryUrl);

        if (!response.ok) {
            throw new Error("Could not download the taxi-zone boundaries.");
        }

        const boundaries = await response.json();

        if (!Array.isArray(boundaries.features)) {
            throw new Error("Unexpected taxi-zone boundary format.");
        }

        // Match each geographic zone to its Oracle location ID.
        const validFeatures = [];

        boundaries.features.forEach(function (feature) {
            const properties = feature.properties || {};

            const locationId =
                properties.locationid ??
                properties.location_id ??
                properties.LocationID;

            if (feature.geometry && locationId !== undefined && locationId !== null) {
                feature.id = String(locationId);
                validFeatures.push(feature);
            }
        });

        if (validFeatures.length === 0) {
            throw new Error("No usable zone boundaries were returned.");
        }

        boundaries.features = validFeatures;

        const boundaryIds = new Set(
            validFeatures.map(function (feature) {
                return feature.id;
            })
        );

        // These are the top 10 zones already returned by Oracle.
        const topZones = window.pickupReports.zones.filter(function (zone) {
            return boundaryIds.has(String(zone.location_id));
        });

        if (topZones.length === 0) {
            throw new Error("The report zones did not match the map boundaries.");
        }

        // Light gray background for zones outside the top 10.
        const zoneBackground = {
            type: "choropleth",
            geojson: boundaries,
            locations: validFeatures.map(function (feature) {
                return feature.id;
            }),
            z: validFeatures.map(function () {
                return 0;
            }),
            colorscale: [
                [0, "#e6edef"],
                [1, "#e6edef"]
            ],
            showscale: false,
            marker: {
                line: {
                    color: "#ffffff",
                    width: 0.4
                }
            },
            hoverinfo: "skip"
        };

        // Color the top 10 using their pickup counts.
        const pickupDemand = {
            type: "choropleth",
            geojson: boundaries,
            locations: topZones.map(function (zone) {
                return String(zone.location_id);
            }),
            z: topZones.map(function (zone) {
                return zone.pickups;
            }),
            text: topZones.map(function (zone) {
                return zone.zone_name + ", " + zone.borough;
            }),
            colorscale: [
                [0, "#a8ddd2"],
                [1, "#087f76"]
            ],
            marker: {
                line: {
                    color: "#ffffff",
                    width: 0.6
                }
            },
            colorbar: {
                title: {
                    text: "Pickups"
                }
            },
            hovertemplate:
                "%{text}<br>%{z:,} pickups<extra></extra>"
        };

        await Plotly.newPlot(
            "pickup-map",
            [zoneBackground, pickupDemand],
            {
                margin: {
                    left: 0,
                    right: 10,
                    top: 10,
                    bottom: 10
                },
                paper_bgcolor: "rgba(0,0,0,0)",
                geo: {
                    fitbounds: "geojson",
                    visible: false
                }
            },
            {
                responsive: true,
                displaylogo: false
            }
        );

        mapStatus.textContent =
            "Showing " + topZones.length +
            " of the top 10 pickup zones for January 2025. " +
            "Gray zones are outside this top-10 report.";

    } catch (error) {
        console.error("Taxi-zone map error:", error);

        mapStatus.textContent =
            "The map could not load. Check your internet connection " +
            "and the browser console for details.";
    }
});