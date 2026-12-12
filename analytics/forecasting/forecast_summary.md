# Forecast comparison (generated 2026-12-12)

Series: yearly displaced population (REF+ASY+IDP+OIP) by country of asylum, 20 countries (Great Lakes focus countries plus the 15 largest hosts in 2026), data up to 2026.

**Data preparation.** Sum the four displaced categories per country and year; fill only interior gaps by linear interpolation; require >= 15 years.

**Methods.** Moving average: mean of the last 3 observations (flat forecast). Linear regression: OLS trend on the last 10 years.

**Evaluation.** Rolling-origin backtest: for each of the last 8 years, forecast one year ahead using only earlier data; metrics MAE, RMSE, MAPE and WAPE.

## Method comparison

                   mean_MAPE  median_MAPE   mean_MAE  mean_RMSE  WAPE_pct
method                                                                   
Linear regression      22.47        19.60  607917.52  761429.78     18.59
Moving average         17.40        14.09  539749.28  714459.92     16.50


**Result on this dataset.** By WAPE the better method is **Moving average**; linear regression has the lower MAPE in 7 of 20 countries.

**Forecast period.** 2027-2029 (estimates, not certainties).

## Locations where demand may increase (positive linear trend, ranked by projected absolute change)

                 country  last_observed  lr_estimate  lr_change_abs  lr_change_pct
                   Sudan      9570961.0   14330434.1      4759473.1           49.7
                 Ukraine      3873827.0    5496791.3      1622964.3           41.9
United States of America      3789639.0    5263376.9      1473737.9           38.9
  Dem. Rep. of the Congo      5955715.0    7367304.1      1411589.1           23.7
                 Myanmar      3948628.0    5306444.3      1357816.3           34.4
                   Yemen      5265887.0    6411628.8      1145741.8           21.8
                 Germany      2948521.0    3886856.9       938335.9           31.8
                 Nigeria      3851649.0    4744931.6       893282.6           23.2
                 Somalia      3380370.0    4240715.3       860345.3           25.5
             Afghanistan      3253855.0    3991784.2       737929.2           22.7


## Limitations
- Displacement changes abruptly with conflict; both methods are blind to future shocks.
- Annual points only; few observations per country; no covariates (conflict events, funding, climate).
- Moving average cannot project growth by construction; linear regression can overshoot after a plateau.
- Statistics are end-of-year stocks, not flows; definitions and coverage change over time.
- The backtest uses recent years only; results may differ in other periods.
