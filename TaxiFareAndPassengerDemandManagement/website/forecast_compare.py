"""Compare the two documented daily methods on the January holdout."""
from datetime import date, datetime, timedelta
from math import sqrt


def compare(history, zone_ids, start=date(2025, 1, 25), days=7):
    counts = {}
    for row in history:
        day = row['pickup_day']
        if isinstance(day, datetime):
            day = day.date()
        counts[(int(row['location_id']), day)] = int(row['pickup_trips'])

    errors = {'PREVIOUS_WEEK': [], 'THREE_WEEK_AVERAGE': []}
    zero_actual = 0
    for zone in zone_ids:
        zone = int(zone)
        for offset in range(days):
            day = start + timedelta(days=offset)
            actual = counts.get((zone, day), 0)
            zero_actual += actual == 0
            previous = [counts.get((zone, day - timedelta(days=7 * week)), 0) for week in (1, 2, 3)]
            average = (sum(previous) + 1) // 3
            errors['PREVIOUS_WEEK'].append(previous[0] - actual)
            errors['THREE_WEEK_AVERAGE'].append(average - actual)

    if not errors['PREVIOUS_WEEK']:
        raise ValueError('No zones available for comparison')
    return [dict(model=name, zone_days=len(values), zero_actual=zero_actual,
                 mae=round(sum(abs(value) for value in values) / len(values), 2),
                 rmse=round(sqrt(sum(value * value for value in values) / len(values)), 2))
            for name, values in errors.items()]
