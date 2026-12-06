import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate/logic/hydration.dart';
import 'package:hydrate/protocol/bottle_protocol.dart';

BottleStatus status(Map<String, dynamic> fields) => BottleStatus({
  'protocol': 2,
  'clock_valid': true,
  'active': true,
  'state': 'idle',
  'scale_state': 'ready',
  'settings': <String, dynamic>{},
  ...fields,
});

void main() {
  test('progress ring math clamps at the goal', () {
    final progress = DayProgress(todayMl: 1450, goalMl: 2200);
    expect(progress.percent, 66);
    expect(progress.remainingMl, 750);
    expect(progress.goalMet, isFalse);
    final done = DayProgress(todayMl: 2300, goalMl: 2200);
    expect(done.fraction, 1);
    expect(done.remainingMl, 0);
    expect(done.goalMet, isTrue);
    expect(DayProgress(todayMl: 10, goalMl: 0).fraction, 0);
  });

  test('night mode is shown when the bottle is outside its hours', () {
    final home = describeHome(
      connected: true,
      connecting: false,
      scanning: false,
      status: status({
        'active': false,
        'state': 'paused',
        'settings': {'start_min': 480, 'end_min': 1290},
      }),
      now: DateTime(2026, 5, 18, 22),
    );
    expect(home.connected, isTrue);
    expect(home.connection, 'Connected');
    expect(home.headline, 'Night mode — reminders paused');
    expect(home.detail, contains('tomorrow'));
  });

  test('a missing clock is not described as night mode', () {
    final home = describeHome(
      connected: true,
      connecting: false,
      scanning: false,
      status: status({'clock_valid': false, 'active': false, 'state': 'paused'}),
    );
    expect(home.headline, 'Set the time — reminders are paused');
  });

  test('disconnected, reminding and scale setup use plain words', () {
    expect(
      describeHome(
        connected: false,
        connecting: false,
        scanning: false,
        status: null,
      ).headline,
      'Not connected',
    );
    expect(
      describeHome(
        connected: true,
        connecting: false,
        scanning: false,
        status: status({'state': 'reminder', 'next_check_sec': 0}),
      ).headline,
      'Time for a sip',
    );
    expect(
      describeHome(
        connected: true,
        connecting: false,
        scanning: false,
        status: status({'scale_state': 'need_tare'}),
      ).detail,
      contains('empty base'),
    );
  });

  test('reminder times stay inside the window, including overnight', () {
    final day = upcomingReminders(
      now: DateTime(2026, 5, 18, 7, 50),
      startMin: 8 * 60,
      endMin: 9 * 60,
      intervalMin: 30,
      limit: 5,
    );
    expect(day, [
      DateTime(2026, 5, 18, 8),
      DateTime(2026, 5, 18, 8, 30),
      DateTime(2026, 5, 19, 8),
      DateTime(2026, 5, 19, 8, 30),
      DateTime(2026, 5, 20, 8),
    ]);
    final overnight = upcomingReminders(
      now: DateTime(2026, 5, 18, 23, 30),
      startMin: 22 * 60,
      endMin: 2 * 60,
      intervalMin: 60,
      limit: 4,
    );
    expect(overnight.first, DateTime(2026, 5, 19, 0));
    expect(overnight[1], DateTime(2026, 5, 19, 1));
    expect(
      upcomingReminders(
        now: DateTime(2026, 5, 18, 12),
        startMin: 600,
        endMin: 600,
        intervalMin: 30,
      ),
      isEmpty,
    );
  });

  test('history groups days, marks the goal, and exports 30 days', () {
    final history = DrinkHistory([
      DrinkRecord(at: DateTime(2026, 5, 18, 8, 30), ml: 450),
      DrinkRecord(at: DateTime(2026, 5, 18, 12, 40), ml: 350),
      DrinkRecord(at: DateTime(2026, 5, 17, 8), ml: 200),
      DrinkRecord(at: DateTime(2026, 4, 1, 8), ml: 999),
    ]);
    expect(history.add(DrinkRecord(at: DateTime(2026, 5, 18, 8, 31), ml: 450)), isFalse);
    final days = history.lastDays(DateTime(2026, 5, 18, 15), 7, 700);
    expect(days, hasLength(7));
    expect(days.last.ml, 800);
    expect(days.last.goalMet, isTrue);
    expect(days[5].ml, 200);
    expect(days[5].goalMet, isFalse);
    final csv = history.toCsv(DateTime(2026, 5, 18, 15));
    expect(csv.split('\n').first, 'date,time,millilitres,source');
    expect(csv, contains('2026-05-18,08:30,450,bottle'));
    expect(csv, isNot(contains('2026-04-01')));
    expect(formatDayHeading(DateTime(2026, 5, 18), DateTime(2026, 5, 18, 9)), 'Today · May 18');
  });

  test('a status bump does not double count a drink event', () {
    final tracker = IntakeTracker();
    final at = DateTime(2026, 5, 18, 10);
    expect(tracker.deltaFromStatus(100, at), isNull);
    tracker.noteDrinkEvent(at.add(const Duration(seconds: 1)));
    expect(tracker.deltaFromStatus(250, at.add(const Duration(seconds: 2))), isNull);
    expect(tracker.deltaFromStatus(400, at.add(const Duration(seconds: 30))), 150);
    expect(tracker.deltaFromStatus(20, at.add(const Duration(hours: 20))), isNull);
  });

  test('bottle clock shows local time and moves forward from the last report', () {
    final reported = DateTime.utc(2026, 12, 6, 10);
    final epoch = reported.millisecondsSinceEpoch ~/ 1000;
    final view = describeBottleClock(
      connected: true,
      status: BottleStatus({
        'clock_valid': true,
        'epoch': epoch,
        'tz_min': 330,
        'time_source': 'ntp',
        'settings': const <String, dynamic>{},
      }),
      now: reported.add(const Duration(seconds: 12)),
      reportedAt: reported,
    );
    expect(view.ready, isTrue);
    expect(view.timeLabel, '3:30:12 PM');
    expect(view.dateLabel, '6 Dec 2026');
    expect(view.sourceLabel, 'Set from the internet.');
    expect(view.zoneLabel, contains('India'));
  });

  test('a missing bottle clock is not shown as a time', () {
    final missing = describeBottleClock(
      connected: true,
      status: BottleStatus({
        'clock_valid': false,
        'time_source': 'unset',
        'settings': const <String, dynamic>{},
      }),
      now: DateTime.utc(2026, 12, 6),
    );
    expect(missing.ready, isFalse);
    expect(missing.timeLabel, 'Not set');
    expect(
      describeBottleClock(
        connected: false,
        status: null,
        now: DateTime.utc(2026, 12, 6),
      ).sourceLabel,
      contains('Connect'),
    );
  });

  test('live weight uses the latest grams and a clear offline state', () {
    final live = describeScale(
      connected: true,
      stale: false,
      status: BottleStatus({
        'weight_g': 1234.2,
        'scale_state': 'ready',
        'settings': const <String, dynamic>{},
      }),
    );
    expect(live.value, '1,234 g');
    expect(live.caption, contains('updating live'));
    final old = describeScale(
      connected: true,
      stale: true,
      status: BottleStatus({
        'weight_g': 10,
        'scale_state': 'ready',
        'settings': const <String, dynamic>{},
      }),
    );
    expect(old.caption, contains('old'));
    expect(
      describeScale(connected: false, stale: false, status: null).value,
      '—',
    );
    expect(timezoneWords(330), contains('India'));
    expect(wifiTimeWords('no_networks'), contains('No Wi-Fi'));
  });

  test('goal and timezone helpers stay in range', () {
    expect(clampGoal(100), 500);
    expect(clampGoal(9000), 5000);
    expect(snapTimezone(331), 330);
    expect(formatClock(8 * 60), '8:00 AM');
    expect(formatClock(21 * 60 + 30), '9:30 PM');
    expect(signalWords(-58), 'Strong');
  });
}
