document.addEventListener('DOMContentLoaded', () => {
  if (!document.getElementById('forecast-chart')) return;
  const rows = window.forecastData;
  Plotly.newPlot('forecast-chart', [{x: rows.map(r => r.forecast_day.slice(0,10)), y: rows.map(r => Number(r.predicted_pickups)), type:'scatter', mode:'lines+markers', line:{color:'#148c82',width:3}, marker:{size:8}, hovertemplate:'%{x}<br>%{y:,.0f} predicted pickups<extra></extra>'}], {margin:{l:70,r:25,t:20,b:55}, paper_bgcolor:'rgba(0,0,0,0)', plot_bgcolor:'rgba(0,0,0,0)', font:{family:'DM Sans, sans-serif',color:'#334a5e'}, yaxis:{title:{text:'Predicted pickups'},gridcolor:'#edf1f2'}, xaxis:{automargin:true}}, {responsive:true,displaylogo:false});
});
