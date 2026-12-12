import 'package:timezone/timezone.dart' as timezone;

final _colombo = timezone.getLocation('Asia/Colombo');

timezone.TZDateTime _cutoff(DateTime now, {int dayOffset = 0}) {
  final local = timezone.TZDateTime.from(now, _colombo);
  return timezone.TZDateTime(
    _colombo,
    local.year,
    local.month,
    local.day + dayOffset,
    1,
    30,
  );
}

DateTime latestAffiliateWidgetCutoff(DateTime now) {
  final today = _cutoff(now);
  return today.isAfter(now) ? _cutoff(now, dayOffset: -1) : today;
}

Duration untilNextAffiliateWidgetCutoff(DateTime now) {
  final today = _cutoff(now);
  return (today.isAfter(now) ? today : _cutoff(now, dayOffset: 1)).difference(
    now,
  );
}
