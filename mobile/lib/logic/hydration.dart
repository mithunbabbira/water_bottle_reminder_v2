import '../protocol/bottle_protocol.dart';

/// Local daily goal and the bottle's `today_ml` reading.
class DayProgress {
  const DayProgress({required this.todayMl, required this.goalMl});

  final double todayMl;
  final int goalMl;

  double get fraction {
    if (goalMl <= 0) return 0;
    final value = todayMl / goalMl;
    if (value.isNaN) return 0;
    return value.clamp(0.0, 1.0);
  }

  int get percent => (fraction * 100).round();

  int get remainingMl {
    final left = goalMl - todayMl.round();
    return left < 0 ? 0 : left;
  }

  bool get goalMet => goalMl > 0 && todayMl >= goalMl;
}

/// Words for the home screen. Connection and the bottle's mode stay separate
/// so both can be shown at once.
class HomeStatus {
  const HomeStatus({
    required this.connection,
    required this.connected,
    required this.headline,
    this.detail,
  });

  final String connection;
  final bool connected;
  final String headline;
  final String? detail;
}

HomeStatus describeHome({
  required bool connected,
  required bool connecting,
  required bool scanning,
  BottleStatus? status,
  DayProgress? progress,
  DateTime? now,
}) {
  if (scanning) {
    return const HomeStatus(
      connection: 'Looking nearby',
      connected: false,
      headline: 'Looking for your bottle',
      detail: 'Keep it close and powered on.',
    );
  }
  if (connecting) {
    return const HomeStatus(
      connection: 'Connecting',
      connected: false,
      headline: 'Connecting to your bottle',
      detail: 'This usually takes a few seconds.',
    );
  }
  if (!connected || status == null) {
    return const HomeStatus(
      connection: 'Not connected',
      connected: false,
      headline: 'Not connected',
      detail: 'Bring the bottle close, then tap Find my bottle.',
    );
  }

  final clockOk = status.flag('clock_valid');
  final active = status.flag('active');
  final state = status.text('state', 'idle');
  final scale = status.text('scale_state', 'ready');
  final settings = status.settings;
  final start = settings['start_min'] is int ? settings['start_min'] as int : null;
  final end = settings['end_min'] is int ? settings['end_min'] as int : null;

  String headline;
  if (!clockOk) {
    headline = 'Set the time — reminders are paused';
  } else if (!active) {
    headline = 'Night mode — reminders paused';
  } else if (state == 'paused') {
    headline = status.flag('phone_present')
        ? 'Reminders paused'
        : "Reminders paused — this phone isn't nearby";
  } else if (state == 'scale_error' || scale == 'fault') {
    headline = 'The scale needs a check';
  } else if (state == 'warming') {
    headline = 'Waking up';
  } else if (state == 'reminder') {
    headline = 'Time for a sip';
  } else if (state == 'missing_alert') {
    headline = 'Put the bottle back on its base';
  } else if (state == 'missing') {
    headline = 'The bottle is off its base';
  } else if (state == 'settling') {
    headline = 'Measuring your sip';
  } else if (progress?.goalMet == true) {
    headline = 'Goal reached for today';
  } else if (state == 'idle') {
    headline = 'On track';
  } else {
    headline = 'Bottle is ready';
  }

  String? detail;
  if (scale == 'need_tare') {
    detail = 'Take the bottle off the base, then set the empty base.';
  } else if (scale == 'need_cal') {
    detail = 'Add a known weight so sips can be counted.';
  } else if (scale == 'no_data') {
    detail = 'Waiting for the scale.';
  } else if (!clockOk) {
    detail = "Use this phone's time in Settings.";
  } else if (!active && start != null && end != null) {
    detail = resumeDetail(now ?? DateTime.now(), start, end);
  } else if (state == 'idle' || state == 'reminder') {
    final next = nextCheckPhrase(status.number('next_check_sec'));
    if (next != null) detail = 'Next reminder $next';
  }

  return HomeStatus(
    connection: 'Connected',
    connected: true,
    headline: headline,
    detail: detail,
  );
}

String? nextCheckPhrase(num? seconds) {
  if (seconds == null) return null;
  if (seconds <= 0) return 'is due now';
  final minutes = (seconds / 60).ceil();
  if (minutes < 60) return 'in $minutes min';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (rest == 0) return 'in $hours h';
  return 'in $hours h $rest min';
}

String resumeDetail(DateTime now, int startMin, int endMin) {
  if (startMin == endMin) {
    return 'Reminders are turned off until the start and end times differ.';
  }
  final next = nextWindowOpen(now, startMin, endMin);
  if (next == null) return 'Reminders are paused.';
  final tomorrow = next.day != now.day || next.month != now.month;
  final when = formatClock(next.hour * 60 + next.minute);
  return tomorrow
      ? 'Reminders resume tomorrow at $when.'
      : 'Reminders resume at $when.';
}

/// Next time the active window opens. Null when [now] is already inside it.
DateTime? nextWindowOpen(DateTime now, int startMin, int endMin) {
  if (startMin == endMin) return null;
  if (startMin < 0 || endMin < 0 || startMin > 1439 || endMin > 1439) {
    return null;
  }
  final minute = now.hour * 60 + now.minute;
  final inside = startMin < endMin
      ? minute >= startMin && minute < endMin
      : minute >= startMin || minute < endMin;
  if (inside) return null;
  var day = DateTime(now.year, now.month, now.day);
  if (minute >= startMin) day = day.add(const Duration(days: 1));
  return DateTime(day.year, day.month, day.day, startMin ~/ 60, startMin % 60);
}

/// Reminder times aligned to the start of the active window.
List<DateTime> upcomingReminders({
  required DateTime now,
  required int startMin,
  required int endMin,
  required int intervalMin,
  int limit = 8,
}) {
  if (limit <= 0 || intervalMin < 1 || startMin == endMin) return const [];
  if (startMin < 0 || endMin < 0 || startMin > 1439 || endMin > 1439) {
    return const [];
  }
  final results = <DateTime>[];
  for (var day = 0; day < 4 && results.length < limit; day++) {
    final date = DateTime(now.year, now.month, now.day).add(Duration(days: day));
    for (final minute in _windowMinutes(startMin, endMin, intervalMin)) {
      final at = DateTime(
        date.year,
        date.month,
        date.day,
        minute ~/ 60,
        minute % 60,
      );
      if (at.isAfter(now)) results.add(at);
      if (results.length >= limit) break;
    }
  }
  return results;
}

/// Minutes on one calendar day that fall inside the window. An overnight
/// window contributes its morning tail and the next evening on that day.
List<int> _windowMinutes(int startMin, int endMin, int intervalMin) {
  final minutes = <int>[];
  if (startMin < endMin) {
    for (var minute = startMin; minute < endMin; minute += intervalMin) {
      minutes.add(minute);
    }
    return minutes;
  }
  final spent = (24 * 60 - startMin) % intervalMin;
  final firstMorning = spent == 0 ? 0 : intervalMin - spent;
  for (var minute = firstMorning; minute < endMin; minute += intervalMin) {
    minutes.add(minute);
  }
  for (var minute = startMin; minute < 24 * 60; minute += intervalMin) {
    minutes.add(minute);
  }
  return minutes;
}

String formatClock(int minuteOfDay) {
  final clamped = minuteOfDay.clamp(0, 1439);
  final hour24 = clamped ~/ 60;
  final minute = clamped % 60;
  final suffix = hour24 >= 12 ? 'PM' : 'AM';
  final hour = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return '$hour:${minute.toString().padLeft(2, '0')} $suffix';
}

String formatTimeOfDay(DateTime time) => formatClock(time.hour * 60 + time.minute);

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatDayHeading(DateTime day, DateTime today) {
  final date = DateTime(day.year, day.month, day.day);
  final start = DateTime(today.year, today.month, today.day);
  final label = date == start
      ? 'Today'
      : date == start.subtract(const Duration(days: 1))
      ? 'Yesterday'
      : _weekday(date.weekday);
  return '$label · ${_months[date.month - 1]} ${date.day}';
}

String _weekday(int weekday) =>
    const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekday - 1];

String weekdayLetter(DateTime day) =>
    const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][day.weekday - 1];

class DrinkRecord {
  const DrinkRecord({
    required this.at,
    required this.ml,
    this.source = 'bottle',
  });

  final DateTime at;
  final int ml;
  final String source;

  Map<String, dynamic> toJson() => {
    'at': at.toIso8601String(),
    'ml': ml,
    'source': source,
  };

  static DrinkRecord? fromJson(Object? value) {
    if (value is! Map) return null;
    final at = DateTime.tryParse(value['at']?.toString() ?? '');
    final ml = value['ml'];
    if (at == null || ml is! num || ml <= 0 || ml > 5000) return null;
    final source = value['source']?.toString();
    return DrinkRecord(
      at: at.toLocal(),
      ml: ml.round(),
      source: source == null || source.isEmpty ? 'bottle' : source,
    );
  }
}

/// In-memory drink log. Persistence is handled by [DrinkLog].
class DrinkHistory {
  DrinkHistory([List<DrinkRecord>? seed])
    : records = List.of(seed ?? const [])..sort((a, b) => b.at.compareTo(a.at));

  final List<DrinkRecord> records;

  bool add(DrinkRecord record) {
    if (record.ml <= 0) return false;
    final duplicate = records.any(
      (existing) =>
          (existing.at.difference(record.at).inSeconds).abs() < 90 &&
          (existing.ml - record.ml).abs() <= 2,
    );
    if (duplicate) return false;
    records.add(record);
    records.sort((a, b) => b.at.compareTo(a.at));
    if (records.length > 400) {
      records.removeRange(400, records.length);
    }
    return true;
  }

  Map<DateTime, List<DrinkRecord>> groupedByDay() {
    final groups = <DateTime, List<DrinkRecord>>{};
    for (final record in records) {
      final day = DateTime(record.at.year, record.at.month, record.at.day);
      groups.putIfAbsent(day, () => []).add(record);
    }
    return groups;
  }

  List<DayTotal> lastDays(DateTime today, int count, int goalMl) {
    final start = DateTime(today.year, today.month, today.day);
    final totals = <DayTotal>[];
    for (var offset = count - 1; offset >= 0; offset--) {
      final day = start.subtract(Duration(days: offset));
      final ml = records
          .where(
            (record) =>
                record.at.year == day.year &&
                record.at.month == day.month &&
                record.at.day == day.day,
          )
          .fold<int>(0, (sum, record) => sum + record.ml);
      totals.add(DayTotal(day: day, ml: ml, goalMl: goalMl));
    }
    return totals;
  }

  String toCsv(DateTime now, {int days = 30}) {
    final start = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: days - 1));
    final lines = <String>['date,time,millilitres,source'];
    final selected = records.where((record) => !record.at.isBefore(start)).toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    for (final record in selected) {
      final date =
          '${record.at.year.toString().padLeft(4, '0')}-${record.at.month.toString().padLeft(2, '0')}-${record.at.day.toString().padLeft(2, '0')}';
      final time =
          '${record.at.hour.toString().padLeft(2, '0')}:${record.at.minute.toString().padLeft(2, '0')}';
      lines.add('$date,$time,${record.ml},${_csv(record.source)}');
    }
    return lines.join('\n');
  }
}

String _csv(String value) {
  if (value.contains(',') || value.contains('"') || value.contains('\n')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

class DayTotal {
  const DayTotal({required this.day, required this.ml, required this.goalMl});

  final DateTime day;
  final int ml;
  final int goalMl;

  bool get goalMet => goalMl > 0 && ml >= goalMl;
}

/// Avoids counting the same sip twice when a drink event and a later
/// `today_ml` update both arrive.
class IntakeTracker {
  double? _today;
  DateTime? _lastEventAt;

  void noteDrinkEvent(DateTime at) => _lastEventAt = at;

  int? deltaFromStatus(double todayMl, DateTime at) {
    final previous = _today;
    _today = todayMl;
    if (previous == null || todayMl + 0.5 < previous) return null;
    final delta = todayMl - previous;
    if (delta < 5) return null;
    final last = _lastEventAt;
    if (last != null && at.difference(last).abs() < const Duration(seconds: 8)) {
      return null;
    }
    return delta.round();
  }
}

int clampGoal(int ml) => ml.clamp(500, 5000);

int snapTimezone(int minutes) {
  final snapped = (minutes / 15).round() * 15;
  return snapped.clamp(-720, 840);
}

String formatGrouped(int value) {
  final text = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    if (i > 0 && (text.length - i) % 3 == 0) buffer.write(',');
    buffer.write(text[i]);
  }
  return value < 0 ? '-$buffer' : buffer.toString();
}

/// What the bottle reports for its clock, moved forward to [now] when we know
/// when that report arrived.
class BottleClockView {
  const BottleClockView({
    required this.ready,
    required this.timeLabel,
    required this.dateLabel,
    required this.sourceLabel,
    required this.zoneLabel,
  });

  final bool ready;
  final String timeLabel;
  final String? dateLabel;
  final String sourceLabel;
  final String? zoneLabel;
}

BottleClockView describeBottleClock({
  required bool connected,
  BottleStatus? status,
  required DateTime now,
  DateTime? reportedAt,
}) {
  if (!connected || status == null) {
    return const BottleClockView(
      ready: false,
      timeLabel: '—',
      dateLabel: null,
      sourceLabel: 'Connect the bottle to see its clock.',
      zoneLabel: null,
    );
  }
  final tzRaw = status.number('tz_min') ?? status.settings['tz_min'];
  final tz = tzRaw is num ? snapTimezone(tzRaw.toInt()) : null;
  final zone = tz == null ? null : timezoneWords(tz);
  final epoch = status.number('epoch');
  final valid =
      status.flag('clock_valid') && epoch != null && epoch >= 1700000000;
  if (!valid) {
    return BottleClockView(
      ready: false,
      timeLabel: 'Not set',
      dateLabel: null,
      sourceLabel:
          'The bottle does not have the time yet, so reminders stay paused.',
      zoneLabel: zone,
    );
  }
  var utc = DateTime.fromMillisecondsSinceEpoch(epoch!.toInt() * 1000, isUtc: true);
  if (reportedAt != null) {
    final elapsed = now.difference(reportedAt);
    if (!elapsed.isNegative && elapsed < const Duration(minutes: 10)) {
      utc = utc.add(elapsed);
    }
  }
  final local = utc.add(Duration(minutes: tz ?? 0));
  final second = local.second.toString().padLeft(2, '0');
  final clock = formatClock(local.hour * 60 + local.minute);
  final split = clock.split(' ');
  return BottleClockView(
    ready: true,
    timeLabel: '${split.first}:$second ${split.last}',
    dateLabel: '${local.day} ${_months[local.month - 1]} ${local.year}',
    sourceLabel: clockSourceWords(status.text('time_source', 'unset')),
    zoneLabel: zone,
  );
}

String clockSourceWords(String source) => switch (source) {
  'ntp' => 'Set from the internet.',
  'app' => 'Set from this phone.',
  'rtc' => 'Using the clock saved on the bottle.',
  _ => 'The bottle has not said where this time came from.',
};

String timezoneWords(int minutes) {
  final snapped = snapTimezone(minutes);
  final sign = snapped < 0 ? '−' : '+';
  final absolute = snapped.abs();
  final hours = absolute ~/ 60;
  final mins = (absolute % 60).toString().padLeft(2, '0');
  final offset = 'UTC$sign$hours:$mins';
  const places = <int, String>{
    -600: 'Hawaii',
    -180: 'Argentina',
    0: 'UTC',
    120: 'South Africa',
    180: 'Kenya and Saudi Arabia',
    240: 'UAE',
    330: 'India and Sri Lanka',
    345: 'Nepal',
    420: 'Thailand and Vietnam',
    480: 'Singapore and China',
    540: 'Japan and Korea',
    570: 'Darwin',
  };
  final place = places[snapped];
  return place == null ? offset : '$place, $offset';
}

String wifiTimeWords(String state) => switch (state) {
  'synced' => 'The bottle got the time from the internet.',
  'syncing' || 'connecting' => 'The bottle is getting the time from Wi-Fi.',
  'failed' => 'The bottle could not get the time from Wi-Fi.',
  'no_networks' => 'No Wi-Fi network is saved on the bottle.',
  'idle' => 'Wi-Fi stays off until the bottle needs the internet time.',
  _ => 'Wi-Fi time has not been checked yet.',
};

class ScaleReading {
  const ScaleReading({required this.value, required this.caption});

  final String value;
  final String caption;
}

ScaleReading describeScale({
  required bool connected,
  required bool stale,
  BottleStatus? status,
}) {
  if (!connected || status == null) {
    return const ScaleReading(
      value: '—',
      caption: 'Connect the bottle to see the weight.',
    );
  }
  final grams = status.number('weight_g');
  if (grams == null) {
    final caption = switch (status.text('scale_state', '')) {
      'need_tare' => 'Set the empty base before this weight can be trusted.',
      'need_cal' => 'Save a known weight in Settings so this reading is useful.',
      'fault' => 'The scale needs a check.',
      'no_data' => 'Waiting for the scale.',
      _ => 'Waiting for a reading.',
    };
    return ScaleReading(value: '—', caption: caption);
  }
  return ScaleReading(
    value: '${formatGrouped(grams.round())} g',
    caption: stale
        ? 'Last reading. It may be a few seconds old.'
        : 'Bottle and water on the base, updating live.',
  );
}

String signalWords(int rssi) =>
    rssi >= -60 ? 'Strong' : rssi >= -75 ? 'Fair' : 'Weak';

/// Colours the bottle LED can show. Values match the Mac app palette.
const ledChoices = <(String, int)>[
  ('Soft blue', 0x38BDF8),
  ('Green', 0x28DC50),
  ('Violet', 0x8000FF),
  ('Amber', 0xFFB400),
  ('Off', 0x000000),
];

const beepChoices = <(String, int)>[
  ('Off', 0),
  ('Once', 1),
  ('Twice', 2),
  ('Long', 3),
];
