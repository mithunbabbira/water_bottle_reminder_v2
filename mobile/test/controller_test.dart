import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate/ble/bottle_controller.dart';
import 'package:hydrate/ble/bottle_transport.dart';

class MemorySession implements SessionStore {
  ScannedBottle? saved;
  @override
  Future<ScannedBottle?> load() async => saved;
  @override
  Future<void> save(ScannedBottle? bottle) async => saved = bottle;
}

class ScriptedTransport implements BottleTransport {
  final _discoveries = StreamController<List<ScannedBottle>>.broadcast();
  final _notifications = StreamController<List<int>>.broadcast();
  final _drops = StreamController<void>.broadcast();
  final buffer = StringBuffer();
  final commands = <Map<String, dynamic>>[];
  int connects = 0;
  bool failConnect = false;
  bool rejectNext = false;
  int protocol = 2;
  @override
  int mtu = 23;
  @override
  Stream<List<ScannedBottle>> get discoveries => _discoveries.stream;
  @override
  Stream<List<int>> get notifications => _notifications.stream;
  @override
  Stream<void> get disconnections => _drops.stream;

  Map<String, dynamic> status = {
    'type': 'status',
    'protocol': 2,
    'firmware': '2.1.0',
    'ready': true,
    'clock_valid': true,
    'active': true,
    'state': 'idle',
    'scale_state': 'ready',
    'today_ml': 250,
    'last_drink_ml': 250,
    'next_check_sec': 600,
    'settings': {
      'start_min': 480,
      'end_min': 1290,
      'interval_min': 45,
      'beep_type': 1,
      'dnd': false,
      'color': 0x38BDF8,
    },
  };

  void emit(Map<String, dynamic> message) {
    _notifications.add(utf8.encode('${jsonEncode(message)}\n'));
  }

  void drop() => _drops.add(null);

  @override
  Future<void> scan() async {
    _discoveries.add(const [
      ScannedBottle(id: 'aa', name: 'Bottle', rssi: -50),
    ]);
  }

  @override
  Future<void> stopScan() async {}

  @override
  Future<void> connect(String id) async {
    connects += 1;
    if (failConnect) throw StateError('radio');
  }

  @override
  Future<void> write(List<int> bytes) async {
    buffer.write(utf8.decode(bytes));
    final text = buffer.toString();
    if (!text.contains('\n')) return;
    buffer.clear();
    final message = jsonDecode(text.trim()) as Map<String, dynamic>;
    commands.add(message);
    final id = message['id'];
    final reject = rejectNext;
    rejectNext = false;
    emit({
      'type': 'ack',
      'id': id,
      'ok': !reject,
      if (reject) 'error': 'Scale busy.',
    });
    if (!reject && message['cmd'] == 'status') {
      emit({...status, 'protocol': protocol});
    }
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> dispose() async {
    await _discoveries.close();
    await _notifications.close();
    await _drops.close();
  }
}

Future<void> _flush() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

void main() {
  test('connect checks protocol v2 and keeps the saved bottle', () async {
    final transport = ScriptedTransport();
    final store = MemorySession();
    final controller = BottleController(
      transport: transport,
      store: store,
      pollInterval: Duration.zero,
    );
    await controller.initialize();
    await controller.connect(const ScannedBottle(id: 'aa', name: 'Bottle'));
    expect(controller.isConnected, isTrue);
    expect(controller.snapshot?.number('today_ml'), 250);
    expect(controller.snapshot?.number('protocol'), 2);
    expect(store.saved?.id, 'aa');
    expect(transport.commands.first['cmd'], 'status');
    controller.dispose();
  });

  test('a drink event is delivered and a rejected ack surfaces', () async {
    final transport = ScriptedTransport();
    final controller = BottleController(
      transport: transport,
      store: MemorySession(),
      pollInterval: Duration.zero,
    );
    final events = <BottleEvent>[];
    controller.onEvent = events.add;
    await controller.initialize();
    await controller.connect(const ScannedBottle(id: 'aa', name: 'Bottle'));
    transport.emit({'type': 'event', 'name': 'drink', 'ml': 40});
    await _flush();
    expect(events.single.name, 'drink');
    expect(events.single.ml, 40);
    transport.rejectNext = true;
    await expectLater(controller.tare(), throwsA(isA<BottleCommandException>()));
    expect(controller.bannerError, 'Scale busy.');
    controller.dispose();
  });

  test('unexpected loss retries the saved bottle, then stops', () async {
    final transport = ScriptedTransport();
    final controller = BottleController(
      transport: transport,
      store: MemorySession(),
      pollInterval: Duration.zero,
      reconnectDelay: Duration.zero,
      maxReconnects: 1,
    );
    await controller.initialize();
    await controller.connect(const ScannedBottle(id: 'aa', name: 'Bottle', rssi: -58));
    expect(transport.connects, 1);
    transport.failConnect = true;
    transport.drop();
    await _flush();
    expect(transport.connects, 2);
    expect(controller.isConnected, isFalse);
    expect(controller.notice, contains('Find my bottle'));
    controller.dispose();
  });

  test('a manual disconnect does not reconnect', () async {
    final transport = ScriptedTransport();
    final controller = BottleController(
      transport: transport,
      store: MemorySession(),
      pollInterval: Duration.zero,
      reconnectDelay: Duration.zero,
    );
    await controller.initialize();
    await controller.connect(const ScannedBottle(id: 'aa', name: 'Bottle'));
    await controller.disconnect();
    await _flush();
    expect(transport.connects, 1);
    expect(controller.isConnected, isFalse);
    controller.dispose();
  });
}
