document.addEventListener('DOMContentLoaded', function () {
    if (!window.Plotly || !window.insightData) return;
    const d = window.insightData;
    const config = {responsive: true, displaylogo: false};
    Plotly.newPlot('daily-demand', [{
        type: 'scatter', mode: 'lines+markers',
        x: d.daily.map(r => r.pickup_day), y: d.daily.map(r => Number(r.pickups)),
        line: {color: '#148c82', width: 3},
        hovertemplate: '%{x}<br>%{y:,} pickups<extra></extra>'
    }], {paper_bgcolor: 'rgba(0,0,0,0)', plot_bgcolor: 'rgba(0,0,0,0)',
         margin: {l: 75, r: 20, t: 20, b: 60}, yaxis: {title: {text: 'Pickups'}, rangemode: 'tozero'},
         xaxis: {title: {text: 'Pickup date'}}, font: {color: '#334a5e'}}, config);
    Plotly.newPlot('distance-fare', [{
        type: 'bar', x: d.bands.map(r => r.distance_band),
        y: d.bands.map(r => Number(r.average_fare)),
        customdata: d.bands.map(r => Number(r.trip_count)), marker: {color: '#4275a4'},
        hovertemplate: '%{x}<br>Mean fare: $%{y:,.2f}<br>Trips: %{customdata:,}<extra></extra>'
    }], {paper_bgcolor: 'rgba(0,0,0,0)', plot_bgcolor: 'rgba(0,0,0,0)',
         margin: {l: 75, r: 20, t: 20, b: 125}, yaxis: {title: {text: 'Average base fare ($)'}, rangemode: 'tozero'},
         xaxis: {type: 'category', automargin: true}, font: {color: '#334a5e'}}, config);
});
