SELECT COUNT(*) AS trips_loaded FROM trips;
SELECT COUNT(*) AS trips_rejected FROM rejected_trips;
SELECT COUNT(*) AS long_trip_flags FROM trip_flags WHERE flag_type = 'LONG_TRIP';
SELECT method, mae_trips FROM prediction_eval ORDER BY mae_trips;