document.addEventListener('DOMContentLoaded', function () {
    const data = window.questionData;
    if (!data || !window.Plotly) return;
    const config = {responsive: true, displaylogo: false};
    const fmt = new Intl.NumberFormat('en-US', {maximumFractionDigits: 0});
    const money = new Intl.NumberFormat('en-US', {style: 'currency', currency: 'USD'});
    const two = new Intl.NumberFormat('en-US', {minimumFractionDigits: 2, maximumFractionDigits: 2});
    const num = value => Number(value);
    const dateText = value => value ? String(value).slice(0, 10) : 'date unavailable';
    function findings(id, lines) {
        const target = document.getElementById(id);
        target.replaceChildren();
        (lines.length ? lines : ['No data is available for this selection.']).forEach(line => {
            const item = document.createElement('li'); item.textContent = line; target.appendChild(item);
        });
    }
    function chart(id, traces, horizontal, axisTitle) {
        const el = document.getElementById(id);
        if (!traces.length || !traces[0].x.length) { el.textContent = 'No data for this selection.'; return; }
        const layout = {
            paper_bgcolor: 'rgba(0,0,0,0)', plot_bgcolor: 'rgba(0,0,0,0)',
            margin: horizontal ? {l: 185, r: 20, t: 20, b: 55} : {l: 75, r: 20, t: 20, b: 95},
            font: {family: 'DM Sans, sans-serif', color: '#334a5e'},
            xaxis: {automargin: true}, yaxis: {automargin: true, rangemode: 'tozero'}
        };
        if (horizontal) layout.xaxis.title = {text: axisTitle};
        else layout.yaxis.title = {text: axisTitle};
        Plotly.newPlot(id, traces, layout, config).catch(err => {console.error(err); el.textContent = 'Chart could not be displayed.';});
    }
    function bar(id, labels, values, axisTitle, horizontal, color, custom, hover) {
        chart(id, [{type: 'bar', orientation: horizontal ? 'h' : 'v',
            x: horizontal ? values : labels, y: horizontal ? labels : values,
            customdata: custom || labels, marker: {color},
            hovertemplate: hover || (horizontal ? '%{y}<br>%{x:,.0f}<extra></extra>' : '%{x}<br>%{y:,.0f}<extra></extra>')}], horizontal, axisTitle);
    }

    // Q1: the same pickup-zone counts power the bar chart and map.
    const zones = data.zones.slice().sort((a,b) => num(b.pickup_trips) - num(a.pickup_trips));
    const positiveZones = zones.filter(r => num(r.pickup_trips) > 0);
    const top10 = positiveZones.slice(0,10).reverse();
    bar('q1-chart', top10.map(r => r.zone_name), top10.map(r => num(r.pickup_trips)), 'Accepted pickups', true, '#148c82');
    const q1 = [];
    if (positiveZones.length) {
        const total = zones.reduce((sum,r) => sum + num(r.pickup_trips), 0);
        const lead = positiveZones[0];
        q1.push(`${lead.zone_name} has ${fmt.format(lead.pickup_trips)} pickups, the highest count in the selected period.`);
        if (positiveZones.length > 1) q1.push(`${positiveZones[1].zone_name} follows with ${fmt.format(positiveZones[1].pickup_trips)} pickups.`);
        if (total > 0) q1.push(`The 10 busiest zones account for ${two.format(100 * positiveZones.slice(0,10).reduce((a,r) => a + num(r.pickup_trips), 0) / total)}% of pickups in the selected period.`);
    }
    findings('q1-findings', q1);

    async function map() {
        const status = document.getElementById('q1-map-status');
        try {
            const response = await fetch('/zone-boundaries');
            if (!response.ok) throw new Error('Boundary request returned HTTP ' + response.status);
            const geometry = await response.json();
            if (!Array.isArray(geometry.features)) throw new Error('Boundary data is not a feature collection.');
            const ids = new Set();
            geometry.features = geometry.features.filter(f => {
                if (!f.geometry || !f.properties) return false;
                const id = f.properties.locationid ?? f.properties.location_id ?? f.properties.LocationID;
                if (id == null) return false;
                f.properties.locationid = String(id); ids.add(String(id)); return true;
            });
            const mapped = zones.filter(r => ids.has(String(r.location_id)));
            if (!mapped.length) throw new Error('No zone IDs match the boundary data.');
            const version = String(Plotly.version || '0.0').split('.').map(Number);
            const modern = version[0] > 2 || (version[0] === 2 && version[1] >= 35);
            const layout = {margin:{l:0,r:0,t:0,b:0}, [modern ? 'map' : 'mapbox']:
                {style:'open-street-map', center:{lat:40.72,lon:-73.96}, zoom:9.5}};
            await Plotly.newPlot('q1-map', [{type:modern?'choroplethmap':'choroplethmapbox',
                geojson:geometry, locations:mapped.map(r=>String(r.location_id)),
                z:mapped.map(r=>num(r.pickup_trips)), text:mapped.map(r=>r.zone_name+', '+r.borough),
                featureidkey:'properties.locationid',
                colorscale:[[0,'#c6e5e0'],[0.03,'#77c0b6'],[0.15,'#268c80'],[1,'#075c55']],
                marker:{opacity:0.55,line:{color:'#286a66',width:0.5}}, colorbar:{title:{text:'Pickups'}},
                hovertemplate:'%{text}<br>%{z:,.0f} pickups<extra></extra>'}], layout, config);
            status.textContent = `${mapped.length} zones mapped; ${zones.length - mapped.length} zone IDs have no matching boundary.`;
        } catch (err) { console.error(err); status.textContent = 'Map unavailable: ' + err.message; }
    }
    map();

    // Q2: peak hours and per-weekday averages are separate, compatible measures.
    const hours = data.hours.slice().sort((a,b)=>num(b.pickups)-num(a.pickups));
    const weekdays = data.weekdays.filter(r => r.daily_average != null && num(r.days) > 0).sort((a,b)=>num(b.daily_average)-num(a.daily_average));
    bar('q2-hours', hours.map(r=>String(r.hour)), hours.map(r=>num(r.pickups)), 'Pickups', false, '#e6a746');
    bar('q2-weekdays', weekdays.map(r=>r.weekday), weekdays.map(r=>num(r.daily_average)), 'Average pickups per day', false, '#4275a4');
    const q2=[];
    if (hours.length && num(hours[0].pickups)>0) { const hour=String(hours[0].hour); const label=/^\d{1,2}$/.test(hour) ? hour.padStart(2,'0')+':00' : hour; q2.push(`The busiest reported pickup hour is ${label} with ${fmt.format(hours[0].pickups)} pickups in the selected period.`); }
    if (weekdays.length && num(weekdays[0].daily_average)>0) q2.push(`${weekdays[0].weekday} has the highest average, ${fmt.format(weekdays[0].daily_average)} pickups per observed day.`);
    if (weekdays.length>1 && weekdays[weekdays.length-1].daily_average != null) {let w=weekdays[weekdays.length-1];q2.push(`${w.weekday} has the lowest average, ${fmt.format(w.daily_average)} pickups per observed day.`);}
    findings('q2-findings',q2);

    // Q3: period averages and average base fare by distance band.
    const summary = data.summary[0];
    const bands = data.bands.slice().sort((a,b)=>num(a.distance_group)-num(b.distance_group));
    bar('q3-bands', bands.map(r=>r.distance_band), bands.map(r=>num(r.average_fare)), 'Average base fare ($)', false, '#5583ad',
        bands.map(r=>num(r.trip_count)), '%{x}<br>Average base fare: $%{y:,.2f}<br>Trips: %{customdata:,.0f}<extra></extra>');
    const q3=[];
    if (summary && num(summary.trips)>0) {
        q3.push(`${fmt.format(summary.trips)} accepted trips were included in the selected period.`);
        if (summary.average_fare != null) q3.push(`The average base fare was ${money.format(summary.average_fare)} per trip.`);
        if (summary.average_distance != null) q3.push(`The average trip distance was ${two.format(summary.average_distance)} miles.`);
    }
    findings('q3-findings',q3);

    // Q4: recorded fare means base fare, grouped by pickup zone.
    const fares=data.fares.slice().sort((a,b)=>num(b.total_fare)-num(a.total_fare));
    const fareBars=fares.slice(0,10).reverse();
    bar('q4-chart',fareBars.map(r=>r.zone_name),fareBars.map(r=>num(r.total_fare)), 'Total base fare ($)',true,'#61769f',null,'%{y}<br>$%{x:,.2f}<extra></extra>');
    const q4=[];
    if (fares.length && num(fares[0].pickups)>0) {
        q4.push(`${fares[0].zone_name} has the highest recorded base-fare total: ${money.format(fares[0].total_fare)}.`);
        if (fares[0].average_fare != null) q4.push(`Its average base fare is ${money.format(fares[0].average_fare)} across ${fmt.format(fares[0].pickups)} pickups.`);
        if (fares.length>1) q4.push(`${fares[1].zone_name} follows with ${money.format(fares[1].total_fare)} in recorded base fares.`);
    }
    findings('q4-findings',q4);

    // Q5: report the selected run exactly as stored, including its own dates.
    const daily=data.daily.slice().sort((a,b)=>dateText(a.forecast_day).localeCompare(dateText(b.forecast_day)));
    chart('q5-daily', [{type:'scatter',mode:'lines+markers',x:daily.map(r=>dateText(r.forecast_day)),
        y:daily.map(r=>num(r.predicted_pickups)),line:{color:'#148c82',width:3},
        hovertemplate:'%{x}<br>%{y:,.0f} predicted pickups<extra></extra>'}],false,'Predicted pickups');
    const forecasts=data.forecasts.slice().sort((a,b)=>num(b.predicted_pickups)-num(a.predicted_pickups));
    const topForecasts=forecasts.slice(0,10).reverse();
    bar('q5-zones',topForecasts.map(r=>`${r.zone_name} · ${dateText(r.forecast_period_start)}`),
        topForecasts.map(r=>num(r.predicted_pickups)),'Predicted pickups',true,'#8671a9');
    const q5=[];
    if (data.run) q5.push(`Selected run ${data.run.run_id}: ${data.run.model_name}. Its reported period begins ${dateText(data.run.test_start_date)} and ends before ${dateText(data.run.test_end_date)}.`);
    if (daily.length) {const best=daily.slice().sort((a,b)=>num(b.predicted_pickups)-num(a.predicted_pickups))[0];q5.push(`The highest predicted daily total in the returned run is ${fmt.format(best.predicted_pickups)} pickups on ${dateText(best.forecast_day)}.`);}
    if (forecasts.length) q5.push(`The largest returned zone-day forecast is ${fmt.format(forecasts[0].predicted_pickups)} pickups in ${forecasts[0].zone_name} on ${dateText(forecasts[0].forecast_period_start)}.`);
    findings('q5-findings',q5);
});
