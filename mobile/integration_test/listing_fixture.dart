import 'dart:async';
import 'dart:convert';

import 'package:hydrate/app_model.dart';
import 'package:hydrate/ble/bottle_controller.dart';
import 'package:hydrate/ble/bottle_transport.dart';
import 'package:hydrate/data/local_store.dart';
import 'package:hydrate/logic/hydration.dart';
import 'package:hydrate/notifications/reminder_scheduler.dart';

/// A connected bottle with a week of drinks, for screenshots and widget tests.
/// The transport answers `status` with the same payload the capture uses.
Future<AppModel> connectedListingModel(DateTime now) async {
  final controller = BottleController(
    transport: ScriptedListingTransport(),
    store: MemoryListingSession(),
    pollInterval: Duration.zero,
  );
  await controller.initialize();
  await controller.connect(
    const ScannedBottle(id: 'bottle-1', name: 'Kitchen bottle', rssi: -47),
  );
  final store = MemoryStore();
  final prefs = AppPrefs(store)..load();
  await prefs.setGoal(2200);
  final log = DrinkLog(store)..load();
  const sips = <(int, int, int, int)>[
    (0, 9, 10, 240),
    (0, 11, 5, 310),
    (0, 12, 48, 280),
    (0, 14, 16, 350),
    (0, 15, 18, 300),
    (1, 8, 40, 420),
    (1, 12, 15, 680),
    (1, 16, 5, 700),
    (2, 9, 20, 1100),
    (2, 15, 40, 1200),
    (3, 10, 0, 620),
    (3, 18, 10, 620),
    (4, 8, 30, 700),
    (4, 13, 0, 700),
    (4, 19, 15, 700),
    (5, 11, 45, 800),
    (5, 17, 20, 800),
    (6, 9, 5, 450),
    (6, 14, 50, 450),
  ];
  for (final sip in sips) {
    final day = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: sip.$1));
    await log.add(
      DrinkRecord(
        at: DateTime(day.year, day.month, day.day, sip.$2, sip.$3),
        ml: sip.$4,
      ),
    );
  }
  return AppModel(
    bottle: controller,
    prefs: prefs,
    log: log,
    reminders: QuietListingReminders(),
    clock: () => now,
  );
}

class QuietListingReminders implements ReminderScheduler {
  @override
  Future<void> init() async {}
  @override
  Future<void> requestPermission() async {}
  @override
  Future<void> reschedule(List<DateTime> times) async {}
  @override
  Future<void> showNow(String title, String body) async {}
  @override
  Future<void> cancel() async {}
}

class MemoryListingSession implements SessionStore {
  ScannedBottle? saved;
  @override
  Future<ScannedBottle?> load() async => saved;
  @override
  Future<void> save(ScannedBottle? bottle) async => saved = bottle;
}

class ScriptedListingTransport implements BottleTransport {
  final _discoveries = StreamController<List<ScannedBottle>>.broadcast();
  final _notifications = StreamController<List<int>>.broadcast(sync: true);
  final _drops = StreamController<void>.broadcast();
  final _buffer = StringBuffer();

  @override
  int mtu = 185;
  @override
  Stream<List<ScannedBottle>> get discoveries => _discoveries.stream;
  @override
  Stream<List<int>> get notifications => _notifications.stream;
  @override
  Stream<void> get disconnections => _drops.stream;

  @override
  Future<void> scan() async {}
  @override
  Future<void> stopScan() async {}
  @override
  Future<void> connect(String id) async {}
  @override
  Future<void> disconnect() async {}

  @override
  Future<void> write(List<int> bytes) async {
    _buffer.write(utf8.decode(bytes));
    final text = _buffer.toString();
    if (!text.contains('\n')) return;
    _buffer.clear();
    final message = jsonDecode(text.trim()) as Map<String, dynamic>;
    final id = message['id'];
    _emit({'type': 'ack', 'id': id, 'ok': true});
    if (message['cmd'] == 'status') {
      _emit({
        'type': 'status',
        'protocol': 2,
        'firmware': '2.1.0',
        'ready': true,
        'clock_valid': true,
        'active': true,
        'state': 'idle',
        'scale_state': 'ready',
        'weight_g': 834.5,
        'today_ml': 1480,
        'last_drink_ml': 300,
        'next_check_sec': 1200,
        'settings': {
          'start_min': 8 * 60,
          'end_min': 21 * 60 + 30,
          'interval_min': 45,
          'beep_type': 1,
          'dnd': false,
          'color': 0x38BDF8,
        },
      });
    }
  }

  void _emit(Map<String, dynamic> message) {
    _notifications.add(utf8.encode('${jsonEncode(message)}\n'));
  }

  @override
  Future<void> dispose() async {
    await _discoveries.close();
    await _notifications.close();
    await _drops.close();
  }
}
