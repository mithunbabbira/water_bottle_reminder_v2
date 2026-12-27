import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../protocol/bottle_protocol.dart';
import 'bottle_transport.dart';

class BottleCommandException implements Exception {
  const BottleCommandException(this.message);
  final String message;
  @override
  String toString() => message;
}

class _Request {
  _Request(this.id, this.command);
  final int id;
  final String command;
  final done = Completer<void>();
  bool acknowledged = false;
  bool receivedStatus = false;
  bool nvsEnded = false;
  bool wifiScanReceived = false;
  bool phoneReceived = false;
  String? failure;
  WifiScanResult? wifiScan;
  PhoneScanResult? phoneScan;

  void maybeComplete() {
    if (done.isCompleted) return;
    final ready =
        acknowledged &&
        (command != 'status' || receivedStatus) &&
        (command != 'nvs' || nvsEnded) &&
        (command != 'wifi.scan' || wifiScanReceived) &&
        (command != 'phone.scan' || phoneReceived);
    if (!ready) return;
    if (failure != null) {
      done.completeError(BottleCommandException(failure!));
    } else {
      done.complete();
    }
  }
}

class BottleEvent {
  const BottleEvent(this.name, this.ml);
  final String name;
  final num? ml;
}

/// Talks to one saved bottle. A scan never connects by itself.
class BottleController extends ChangeNotifier {
  BottleController({
    BottleTransport? transport,
    SessionStore? store,
    this.ackTimeout = const Duration(seconds: 8),
    this.scanTimeout = const Duration(seconds: 25),
    this.phoneTimeout = const Duration(seconds: 30),
    this.reconnectDelay = const Duration(seconds: 2),
    this.pollInterval = const Duration(seconds: 4),
    this.maxReconnects = 3,
  }) : _transport = transport ?? FlutterBottleTransport(),
       _store = store ?? PreferencesSessionStore();

  final BottleTransport _transport;
  final SessionStore _store;
  final Duration ackTimeout;
  final Duration scanTimeout;
  final Duration phoneTimeout;
  final Duration reconnectDelay;
  final Duration pollInterval;
  final int maxReconnects;

  late final JsonLineDecoder _decoder = JsonLineDecoder(
    onMessage: _onMessage,
    onError: (message) {
      if (!_disposed) reportError(message);
    },
  );
  final devices = <ScannedBottle>[];
  final nvsEntries = <String, NvsEntry>{};
  final logLines = <String>[];

  BottleStatus? snapshot;
  ScannedBottle? connected;
  ScannedBottle? remembered;
  DateTime? lastStatusAt;
  String? bannerError;
  String? notice;
  String connectionLabel = 'Not connected';
  bool scanning = false;
  bool connecting = false;
  bool scanBusy = false;
  bool phoneScanBusy = false;
  bool nvsLoading = false;
  List<WifiNetwork> wifiNetworks = const [];
  String? wifiScanError;
  List<ClassicPhone> phones = const [];
  int? phoneScanId;
  String? phoneError;
  int? connectedRssi;

  void Function(BottleEvent event)? onEvent;

  StreamSubscription<List<ScannedBottle>>? _discoveries;
  StreamSubscription<List<int>>? _notifications;
  StreamSubscription<void>? _drops;
  Timer? _poll;
  Timer? _reconnect;
  _Request? _request;
  Future<void>? _queue;
  final _secrets = <String>{};
  bool _disposed = false;
  bool _initialized = false;
  bool _manualDisconnect = false;
  bool _suppressDisconnect = false;
  bool rememberConnection = true;
  int _generation = 0;
  int _scanGeneration = 0;
  int _nextId = 1;
  int _pending = 0;
  int _reconnects = 0;

  bool get busy => _pending > 0 || connecting || scanBusy || phoneScanBusy;
  bool get isConnected => connected != null;
  bool get stale =>
      isConnected &&
      (lastStatusAt == null ||
          DateTime.now().difference(lastStatusAt!) >
              const Duration(seconds: 6));

  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    _initialized = true;
    _decoder.reset();
    _discoveries = _transport.discoveries.listen((found) {
      if (_disposed || !scanning) return;
      devices
        ..clear()
        ..addAll(found);
      notifyListeners();
    });
    _notifications = _transport.notifications.listen(
      _decoder.add,
      onError: (_) => reportError('The bottle update could not be read.'),
    );
    _drops = _transport.disconnections.listen((_) {
      unawaited(_lostConnection());
    });
    try {
      remembered = await _store.load();
      if (_disposed) return;
      if (remembered != null) {
        await connect(remembered!, reconnect: true);
      }
    } catch (_) {
      reportError('Could not restore the saved bottle. You can connect again.');
    }
  }

  void reportError(String message) {
    if (_disposed) return;
    bannerError = _safe(message);
    notice = null;
    _log('Error: $bannerError');
    notifyListeners();
  }

  void clearBanner() {
    bannerError = null;
    notifyListeners();
  }

  void dismissNotice() {
    notice = null;
    notifyListeners();
  }

  String _safe(String text) {
    var result = text;
    for (final secret in _secrets) {
      if (secret.isNotEmpty) result = result.replaceAll(secret, '[redacted]');
    }
    return result.length > 240 ? '${result.substring(0, 240)}…' : result;
  }

  Future<void> startScan() async {
    if (scanning || connecting || isConnected || _disposed) return;
    final scan = ++_scanGeneration;
    scanning = true;
    devices.clear();
    bannerError = null;
    notice = null;
    notifyListeners();
    try {
      await _transport.scan();
      if (devices.isEmpty && !_disposed && scan == _scanGeneration) {
        notice = 'No bottle found. Power it on, move closer, and try again.';
      }
    } catch (_) {
      if (_disposed || scan != _scanGeneration) return;
      reportError(
        'Could not look for a bottle. Turn Bluetooth on and allow access, then try again.',
      );
    } finally {
      if (!_disposed && scan == _scanGeneration) {
        scanning = false;
        notifyListeners();
      }
    }
  }

  Future<void> stopScan() async {
    final scan = ++_scanGeneration;
    try {
      await _transport.stopScan();
    } catch (_) {}
    if (_disposed || scan != _scanGeneration) return;
    scanning = false;
    notifyListeners();
  }

  Future<void> connect(ScannedBottle device, {bool reconnect = false}) async {
    if (connecting || isConnected || _disposed) return;
    _reconnect?.cancel();
    _manualDisconnect = false;
    if (!reconnect) {
      _reconnects = 0;
      rememberConnection = true;
    }
    final generation = ++_generation;
    connecting = true;
    connectionLabel = reconnect ? 'Reconnecting' : 'Connecting';
    bannerError = null;
    snapshot = null;
    lastStatusAt = null;
    nvsEntries.clear();
    _resetWifi();
    _resetPhones();
    _decoder.reset();
    notifyListeners();
    try {
      await stopScan();
      if (_disposed || generation != _generation) return;
      await _transport.connect(device.id);
      if (_disposed || generation != _generation) return;
      connected = device;
      connectedRssi = device.rssi;
      connectionLabel = 'Connected';
      await sendCommand('status');
      if (snapshot?.number('protocol') != 2) {
        throw const BottleCommandException(
          'This bottle needs a matching update before the app can use it.',
        );
      }
      _reconnects = 0;
      if (rememberConnection) {
        remembered = device;
        try {
          await _store.save(device);
        } catch (_) {
          reportError(
            'Connected, but this phone could not remember the bottle.',
          );
        }
      }
      _startPoll();
    } catch (error) {
      if (generation == _generation && !_disposed) {
        await _cleanup();
        connectionLabel = 'Connection failed';
        reportError(
          error is BottleCommandException ? error.message : 'Could not connect. Check that the bottle is on and Bluetooth is allowed.',
        );
        if (reconnect && !_manualDisconnect) _scheduleReconnect(device);
      }
    } finally {
      if (generation == _generation) connecting = false;
      notifyListeners();
    }
  }

  void _startPoll() {
    _poll?.cancel();
    if (pollInterval <= Duration.zero) return;
    _poll = Timer.periodic(pollInterval, (_) {
      notifyListeners();
      if (!busy &&
          isConnected &&
          (lastStatusAt == null ||
              DateTime.now().difference(lastStatusAt!) >= pollInterval * 2)) {
        unawaited(sendCommand('status').catchError((Object _) {}));
      }
    });
  }

  Future<void> disconnect() async {
    _manualDisconnect = true;
    _reconnect?.cancel();
    ++_generation;
    connecting = false;
    await _cleanup();
    connectionLabel = 'Not connected';
    notifyListeners();
  }

  Future<void> forget() async {
    rememberConnection = false;
    remembered = null;
    try {
      await _store.save(null);
    } catch (_) {
      reportError('Could not forget the saved bottle.');
    }
    if (isConnected) await disconnect();
    notifyListeners();
  }

  Future<void> _cleanup() async {
    _suppressDisconnect = true;
    _poll?.cancel();
    _poll = null;
    connected = null;
    snapshot = null;
    lastStatusAt = null;
    _request?.fail('Connection closed before the bottle answered.');
    _resetWifi();
    _resetPhones();
    _decoder.reset();
    try {
      await _transport.disconnect();
    } catch (_) {}
    _suppressDisconnect = false;
  }

  Future<void> _lostConnection() async {
    if (_disposed || _manualDisconnect || _suppressDisconnect) return;
    if (!isConnected && !connecting) return;
    final last = connected ?? remembered;
    ++_generation;
    connecting = false;
    await _cleanup();
    connectionLabel = 'Not connected';
    reportError(
      'Connection lost. Live numbers will return when the bottle is back.',
    );
    if (last != null && rememberConnection && remembered?.id == last.id) {
      notice = 'Trying your saved bottle again.';
      _scheduleReconnect(last);
    }
    notifyListeners();
  }

  void _scheduleReconnect(ScannedBottle device) {
    if (_reconnects >= maxReconnects || _manualDisconnect || _disposed) {
      notice =
          'Could not reconnect. Tap Find my bottle when you are close to it.';
      notifyListeners();
      return;
    }
    final attempt = _reconnects;
    _reconnects += 1;
    final delay = reconnectDelay * (1 << attempt);
    _reconnect?.cancel();
    _reconnect = Timer(delay, () {
      if (!_disposed && !_manualDisconnect && !isConnected && !connecting) {
        unawaited(connect(device, reconnect: true));
      }
    });
  }

  Future<void> sendCommand(
    String command, [
    Map<String, dynamic> fields = const {},
  ]) {
    final generation = _generation;
    final data = Map<String, dynamic>.from(fields);
    final secret = data['password'];
    if (secret is String && secret.isNotEmpty) _secrets.add(secret);
    _pending++;
    notifyListeners();
    final task = (_queue ?? Future<void>.value()).then((_) async {
      if (_disposed || generation != _generation || !isConnected) {
        throw const BottleCommandException('Connect to your bottle first.');
      }
      final request = _Request(_nextId++, command);
      final payload = BottleProtocol.encode(request.id, command, data);
      _request = request;
      final timeout = command == 'wifi.scan'
          ? scanTimeout
          : command == 'phone.scan'
          ? phoneTimeout
          : command == 'nvs'
          ? const Duration(seconds: 15)
          : ackTimeout;
      final completion = request.done.future.timeout(
        timeout,
        onTimeout: () => throw BottleCommandException(
          command == 'wifi.scan'
              ? 'Looking for Wi-Fi took too long. Move the bottle closer to the router and try again.'
              : 'The bottle did not answer. Move closer and try again.',
        ),
      );
      unawaited(completion.catchError((Object _) {}));
      _log(
        '→ ${jsonEncode(BottleProtocol.sanitized({'cmd': command, ...data}))}',
      );
      try {
        final size = math.max(1, math.min(20, _transport.mtu - 3));
        for (var offset = 0; offset < payload.length; offset += size) {
          if (generation != _generation || _disposed || !isConnected) {
            throw const BottleCommandException(
              'Connection closed while sending.',
            );
          }
          await _transport
              .write(
                payload.sublist(
                  offset,
                  math.min(offset + size, payload.length),
                ),
              )
              .timeout(ackTimeout);
        }
        await completion;
        if (command == 'wifi.scan' &&
            generation == _generation &&
            request.wifiScan != null) {
          wifiNetworks = request.wifiScan!.networks;
          wifiScanError = null;
        }
        if (command == 'phone.scan' &&
            generation == _generation &&
            request.phoneScan != null) {
          phones = request.phoneScan!.devices;
          phoneScanId = request.id;
          phoneError = null;
        }
      } on BottleCommandException {
        rethrow;
      } on TimeoutException {
        throw const BottleCommandException(
          'Sending to the bottle took too long. Reconnect and try again.',
        );
      } catch (_) {
        throw const BottleCommandException(
          'The bottle did not receive that. Reconnect and try again.',
        );
      } finally {
        if (identical(_request, request) && !request.done.isCompleted) {
          request.done.complete();
        }
        if (identical(_request, request)) _request = null;
      }
    });
    late final Future<void> tail;
    final result = task
        .catchError((Object error) {
          if (!_disposed && generation == _generation) {
            reportError(
              error is BottleCommandException
                  ? error.message
                  : 'That could not be sent to the bottle.',
            );
          }
          throw error;
        })
        .whenComplete(() {
          _pending = math.max(0, _pending - 1);
          if (identical(_queue, tail)) _queue = null;
          notifyListeners();
        });
    tail = result.then((_) {}, onError: (Object _) {});
    _queue = tail;
    return result;
  }

  Future<void> refreshStatus() => sendCommand('status');

  Future<void> saveSettings(Map<String, dynamic> values) async {
    final error = BottleProtocol.validateSettings(values);
    if (error != null) {
      reportError('Those settings are outside what the bottle accepts.');
      throw const BottleCommandException(
        'Those settings are outside what the bottle accepts.',
      );
    }
    await _mutate('settings', values);
  }

  Future<void> syncTime({int? timezoneMinutes}) async {
    final now = DateTime.now();
    final tz = timezoneMinutes ?? now.timeZoneOffset.inMinutes;
    final error = BottleProtocol.validateSettings({'tz_min': tz});
    if (error != null) {
      throw const BottleCommandException(
        'This phone’s time zone cannot be saved on the bottle.',
      );
    }
    final epoch = now.millisecondsSinceEpoch ~/ 1000;
    if (epoch < 1700000000) {
      throw const BottleCommandException('This phone’s clock looks wrong.');
    }
    await _mutate('time.set', {'epoch': epoch, 'tz_min': tz});
  }

  Future<void> tare() => _mutate('tare');

  Future<void> calibrate(num grams) async {
    if (!grams.isFinite || grams <= 0 || grams > 10000) {
      throw const BottleCommandException(
        'Enter a weight between 1 and 10000 grams.',
      );
    }
    await _mutate('calibrate', {'grams': grams});
  }

  Future<void> scanWifi() async {
    scanBusy = true;
    wifiScanError = null;
    wifiNetworks = const [];
    notifyListeners();
    try {
      await sendCommand('wifi.scan');
    } catch (_) {
      wifiScanError = bannerError;
      rethrow;
    } finally {
      scanBusy = false;
      notifyListeners();
    }
  }

  Future<void> addWifi(String ssid, String password) async {
    final error = BottleProtocol.validateWifi(ssid, password);
    if (error != null) throw BottleCommandException(error);
    await _mutate('wifi.add', {'ssid': ssid, 'password': password});
  }

  Future<void> removeWifi(String ssid) =>
      _mutate('wifi.remove', {'ssid': ssid});

  Future<void> syncWifi() => _mutate('wifi.sync');

  Future<void> scanPhones() async {
    phoneScanBusy = true;
    phoneError = null;
    phones = const [];
    phoneScanId = null;
    notifyListeners();
    try {
      await sendCommand('phone.scan');
    } catch (_) {
      phoneError = bannerError;
      rethrow;
    } finally {
      phoneScanBusy = false;
      notifyListeners();
    }
  }

  Future<void> selectPhone(String address) async {
    final scanId = phoneScanId;
    if (scanId == null || !phones.any((phone) => phone.address == address)) {
      throw const BottleCommandException(
        'Search again, then choose a phone from the list.',
      );
    }
    await _mutate('phone.select', {'address': address, 'scan_id': scanId});
  }

  Future<void> clearPhone() => _mutate('phone.clear');

  Future<void> refreshNvs() async {
    nvsLoading = true;
    nvsEntries.clear();
    notifyListeners();
    try {
      await sendCommand('nvs');
    } finally {
      nvsLoading = false;
      notifyListeners();
    }
  }

  Future<void> _mutate(
    String command, [
    Map<String, dynamic> fields = const {},
  ]) async {
    notice = null;
    bannerError = null;
    final session = _generation;
    void requireSession() {
      if (_disposed || session != _generation || !isConnected) {
        throw const BottleCommandException(
          'Connection changed before verification.',
        );
      }
    }

    await sendCommand(command, fields);
    requireSession();
    await refreshStatus();
    requireSession();
    final status = snapshot;
    if (status == null ||
        status.data['ready'] == false ||
        status.flag('storage_fault') ||
        (command == 'settings' &&
            fields.entries.any(
              (field) => status.settings[field.key] != field.value,
            ))) {
      const message =
          'Could not confirm the saved values. Check the bottle and try again.';
      reportError(message);
      throw const BottleCommandException(message);
    }
    notice = 'Saved on the bottle.';
    notifyListeners();
  }

  void _onMessage(Map<String, dynamic> message) {
    if (_disposed || (!isConnected && !connecting)) return;
    final type = message['type'];
    final request = _request;
    if (type == 'ack') {
      if (request == null || message['id'] != request.id) return;
      if (message['ok'] == true) {
        request.acknowledged = true;
        request.maybeComplete();
      } else {
        request.fail(
          _safe(message['error']?.toString() ?? 'The bottle said no.'),
        );
      }
    } else if (type == 'status') {
      if (message['protocol'] is! num || message['settings'] is! Map) {
        reportError('The bottle sent an incomplete update.');
        return;
      }
      snapshot = BottleStatus(
        Map<String, dynamic>.from(BottleProtocol.sanitized(message) as Map),
      );
      lastStatusAt = DateTime.now();
      if (message['ready'] == false || message['storage_fault'] == true) {
        reportError(
          'The bottle could not save its memory. Restart it. If this keeps happening, the base needs service.',
        );
      }
      if (request?.command == 'status') {
        request!.receivedStatus = true;
        request.maybeComplete();
      }
    } else if (type == 'event') {
      const names = {
        'drink',
        'refill',
        'lifted',
        'returned',
        'reminder',
        'missing_alert',
        'paused',
        'scale_error',
      };
      final name = message['name']?.toString() ?? '';
      if (!names.contains(name)) return;
      final ml = message['ml'] is num ? message['ml'] as num : null;
      onEvent?.call(BottleEvent(name, ml));
      _log('← $name${ml == null ? '' : ' · $ml ml'}');
    } else if (type == 'wifi.scan') {
      if (request == null ||
          request.command != 'wifi.scan' ||
          message['id'] != request.id) {
        return;
      }
      request.wifiScanReceived = true;
      if (message['ok'] == false) {
        request.failure = _safe(
          message['error']?.toString() ?? 'Wi-Fi search failed.',
        );
      } else {
        try {
          request.wifiScan = WifiScanResult.fromMessage(message);
        } on FormatException {
          request.failure =
              'Wi-Fi search returned an unusable result. Try again.';
        }
      }
      request.maybeComplete();
    } else if (type == 'phone.scan') {
      if (request == null ||
          request.command != 'phone.scan' ||
          message['id'] != request.id) {
        return;
      }
      request.phoneReceived = true;
      if (message['ok'] == false) {
        request.failure = _safe(
          message['error']?.toString() ?? 'Phone search failed.',
        );
      } else {
        try {
          request.phoneScan = PhoneScanResult.fromMessage(message);
        } on FormatException {
          request.failure =
              'Phone search returned an unusable result. Try again.';
        }
      }
      request.maybeComplete();
    } else if (type is String &&
        type.startsWith('nvs.') &&
        request?.command == 'nvs' &&
        message['id'] == request!.id) {
      if (type == 'nvs.entry' && message['key'] is String) {
        final key = message['key'] as String;
        final value = BottleProtocol.isSecretKey(key)
            ? (message['value'] == 'empty' || message['value'] == null
                  ? 'empty'
                  : 'set')
            : message['value'];
        nvsEntries[key] = NvsEntry(key, value, message['stored'] == true);
      }
      if (type == 'nvs.end') {
        request.nvsEnded = true;
        request.maybeComplete();
      }
    }
    notifyListeners();
  }

  void _resetWifi() {
    scanBusy = false;
    wifiNetworks = const [];
    wifiScanError = null;
  }

  void _resetPhones() {
    phoneScanBusy = false;
    phones = const [];
    phoneScanId = null;
    phoneError = null;
  }

  void _log(String text) {
    logLines.insert(0, _safe(text));
    if (logLines.length > 40) logLines.removeLast();
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    _reconnect?.cancel();
    unawaited(_discoveries?.cancel());
    unawaited(_notifications?.cancel());
    unawaited(_drops?.cancel());
    unawaited(_transport.dispose());
    super.dispose();
  }
}

extension on _Request {
  void fail(String message) {
    failure = message;
    if (!done.isCompleted) done.completeError(BottleCommandException(message));
  }
}
