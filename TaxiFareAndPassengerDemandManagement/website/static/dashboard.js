document.addEventListener('DOMContentLoaded', function () {
    const data = window.taxiData;
    const config = { responsive: true, displaylogo: false };

    setInterval(function () {
        if (!document.hidden) window.location.reload();
    }, 300000);

    function chartLayout(horizontal, currency) {
        const layout = {
            margin: horizontal
                ? { left: 180, right: 25, top: 20, bottom: 45 }
                : { left: 65, right: 25, top: 20, bottom: 65 },
            paper_bgcolor: 'rgba(0,0,0,0)',
            plot_bgcolor: 'rgba(0,0,0,0)',
            font: { family: 'DM Sans, sans-serif', color: '#334a5e' },
            xaxis: { automargin: true, type: horizontal ? 'linear' : 'category' },
            yaxis: { automargin: true, type: horizontal ? 'category' : 'linear' }
        };
        if (currency) layout.xaxis.tickprefix = '$';
        return layout;
    }

    function drawChart(id, labels, values, color, horizontal, currency) {
        const trace = {
            type: 'bar',
            orientation: horizontal ? 'h' : 'v',
            x: horizontal ? values : labels,
            y: horizontal ? labels : values,
            marker: { color: color },
            hovertemplate: horizontal
                ? '%{y}<br>%{x:,.0f}<extra></extra>'
                : '%{x}<br>%{y:,.0f}<extra></extra>'
        };
        Plotly.newPlot(id, [trace], chartLayout(horizontal, currency), config)
            .catch(function (error) {
                console.error('Chart error for ' + id, error);
                document.getElementById(id).textContent = 'This chart could not be displayed.';
            });
    }

    if (typeof Plotly === 'undefined' || !data) {
        ['zones-chart', 'hours-chart', 'weekdays-chart', 'fares-chart', 'zone-map']
            .forEach(function (id) {
                const element = document.getElementById(id);
                if (element) element.textContent = 'Chart data or Plotly could not be loaded.';
            });
        return;
    }

    const zones = data.zones.slice(0, 10).reverse();
    drawChart('zones-chart', zones.map(r => r.zone_name),
        zones.map(r => Number(r.pickup_trips)), '#148c82', true, false);

    drawChart('hours-chart', data.peak.map(r => r.hour),
        data.peak.map(r => Number(r.pickups)), '#e6a746', false, false);

    drawChart('weekdays-chart', data.weekdays.map(r => r.weekday),
        data.weekdays.map(r => Number(r.daily_average)), '#4275a4', false, false);

    const fares = data.fares.slice().reverse();
    drawChart('fares-chart', fares.map(r => r.zone_name),
        fares.map(r => Number(r.total_fare)), '#61769f', true, true);

    async function drawMap() {
        const status = document.getElementById('map-status');
        try {
            const response = await fetch('/zone-boundaries');
            if (!response.ok) {
                throw new Error('Boundary request returned HTTP ' + response.status);
            }
            const geojson = await response.json();
            if (!Array.isArray(geojson.features)) {
                throw new Error('The boundary file is not a GeoJSON feature collection.');
            }

            const ids = new Set();
            geojson.features = geojson.features.filter(function (feature) {
                if (!feature.geometry || !feature.properties) return false;
                const p = feature.properties;
                const id = p.locationid ?? p.location_id ?? p.LocationID;
                if (id == null) return false;
                p.locationid = String(id);
                ids.add(String(id));
                return true;
            });

            const mapped = data.zones.filter(r => ids.has(String(r.location_id)));
            if (!mapped.length) throw new Error('No zone IDs match the boundary data.');

                        // Choose the map trace supported by the installed Plotly version.
            const version = String(Plotly.version || '0.0')
                .split('.')
                .map(Number);

            const useNewMap =
                version[0] > 2 ||
                (version[0] === 2 && version[1] >= 35);

            // Start the map over New York City.
            const mapSettings = {
                style: 'open-street-map',
                center: {
                    lat: 40.72,
                    lon: -73.96
                },
                zoom: 9.5
            };

            const mapLayout = {
                paper_bgcolor: 'rgba(0,0,0,0)',

                margin: {
                    l: 0,
                    r: 0,
                    t: 0,
                    b: 0
                },

                [useNewMap ? 'map' : 'mapbox']: mapSettings
            };

            await Plotly.newPlot(
                'zone-map',

                [{
                    type: useNewMap
                        ? 'choroplethmap'
                        : 'choroplethmapbox',

                    geojson: geojson,

                    locations: mapped.map(
                        r => String(r.location_id)
                    ),

                    z: mapped.map(
                        r => Number(r.pickup_trips)
                    ),

                    text: mapped.map(
                        r => r.zone_name + ', ' + r.borough
                    ),

                    featureidkey: 'properties.locationid',

                    colorscale: [
                        [0, '#c6e5e0'],
                        [0.03, '#77c0b6'],
                        [0.15, '#268c80'],
                        [1, '#075c55']
                    ],

                    // Partly transparent zones allow the
                    // street map underneath to remain visible.
                    marker: {
                        opacity: 0.55,
                        line: {
                            color: '#286a66',
                            width: 0.5
                        }
                    },

                    colorbar: {
                        title: {
                            text: 'Pickups'
                        }
                    },

                    hovertemplate:
                        '%{text}<br>%{z:,.0f} pickups<extra></extra>'
                }],

                mapLayout,
                config
            );

            status.textContent = mapped.length + ' zones mapped. ' +
                (data.zones.length - mapped.length) +
                ' zones have no matching boundary and remain in the table.';
        } catch (error) {
            console.error('Map error:', error);
            status.textContent = 'Map unavailable: ' + error.message +
                ' The complete pickup-zone table is available below.';
        }
    }

    drawMap();
});
