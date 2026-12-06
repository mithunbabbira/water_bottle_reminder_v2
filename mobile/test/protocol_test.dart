import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate/protocol/bottle_protocol.dart';

void main() {
  test('commands are newline-terminated JSON with id and cmd', () {
    final bytes = BottleProtocol.encode(7, 'status', {});
    expect(utf8.decode(bytes), '{"id":7,"cmd":"status"}\n');
    final wifi = jsonDecode(
      utf8.decode(
        BottleProtocol.encode(3, 'wifi.add', {
          'ssid': 'My Network',
          'password': 'secret "quote"',
        }),
      ),
    );
    expect(wifi['ssid'], 'My Network');
    expect(wifi['password'], 'secret "quote"');
  });

  test('settings ranges and timezone steps are rejected before send', () {
    expect(BottleProtocol.validateSettings({'interval_min': 45}), isNull);
    expect(BottleProtocol.validateSettings({'interval_min': 0}), isNotNull);
    expect(BottleProtocol.validateSettings({'interval_min': 241}), isNotNull);
    expect(BottleProtocol.validateSettings({'tz_min': 330}), isNull);
    expect(BottleProtocol.validateSettings({'tz_min': 331}), isNotNull);
    expect(BottleProtocol.validateSettings({'dnd': true}), isNull);
    expect(BottleProtocol.validateSettings({'dnd': 1}), isNotNull);
    expect(BottleProtocol.validateSettings({'presence_enabled': true}), isNotNull);
    expect(BottleProtocol.validateSettings({'color': 0x38BDF8}), isNull);
  });

  test('wifi validation counts UTF-8 bytes and allows an open network', () {
    expect(BottleProtocol.validateWifi('home', ''), isNull);
    expect(BottleProtocol.validateWifi('home', 'short'), isNotNull);
    expect(BottleProtocol.validateWifi('', 'longenough'), isNotNull);
    expect(BottleProtocol.validateWifi('café', 'longenough'), isNull);
  });

  test('decoder reassembles chunks split inside a multibyte character', () {
    final messages = <Map<String, dynamic>>[];
    final errors = <String>[];
    final decoder = JsonLineDecoder(
      onMessage: messages.add,
      onError: errors.add,
    );
    final frame = utf8.encode('{"type":"status","today_ml":50,"note":"café"}\n');
    decoder.add(frame.sublist(0, 10));
    decoder.add(frame.sublist(10, 18));
    decoder.add(frame.sublist(18));
    expect(errors, isEmpty);
    expect(messages.single['today_ml'], 50);
    expect(messages.single['note'], 'café');
  });

  test('oversized and malformed frames are dropped without sticking', () {
    final messages = <Map<String, dynamic>>[];
    final errors = <String>[];
    final decoder = JsonLineDecoder(
      onMessage: messages.add,
      onError: errors.add,
    );
    decoder.add(List.filled(BottleProtocol.maxFrameBytes, 0x61));
    decoder.add('{"type":"event"}\n'.codeUnits);
    expect(errors, isNotEmpty);
    expect(messages, isEmpty);
    decoder.add('not-json\n'.codeUnits);
    decoder.add('{"type":"event","name":"drink","ml":40}\n'.codeUnits);
    expect(messages.single['name'], 'drink');
  });

  test('wifi results keep the strongest duplicate and cap the list', () {
    final result = WifiScanResult.fromMessage({
      'networks': [
        {'ssid': 'b', 'rssi': -70, 'secured': true},
        {'ssid': 'a', 'rssi': -40, 'secured': false},
        {'ssid': 'a', 'rssi': -80, 'secured': false},
        for (var i = 0; i < 20; i++)
          {'ssid': 'n$i', 'rssi': -90, 'secured': true},
      ],
    });
    expect(result.networks.first.ssid, 'a');
    expect(result.networks.first.rssi, -40);
    expect(result.networks.length, 15);
    expect(result.truncated, isTrue);
  });

  test('secrets are redacted and scale setup keys are required', () {
    final clean = BottleProtocol.sanitized({
      'password': 'hunter2',
      'networks': [
        {'key': 'wifi_p0', 'value': 'secret'},
      ],
    });
    expect(clean['password'], '[redacted]');
    expect(clean['networks'][0]['value'], '[redacted]');
    expect(NvsEntry('tare_offset', null, false).requiredMissing, isTrue);
    expect(NvsEntry('cal_factor', 0, true).requiredMissing, isTrue);
    expect(NvsEntry('wifi_s0', null, false).classification, 'Optional / legacy');
    expect(NvsEntry('wifi_p0', 'secret', true).displayValue, 'set');
  });

  test('status reads numbers, flags and nested settings', () {
    final status = BottleStatus({
      'active': true,
      'today_ml': 1450,
      'weight_g': null,
      'settings': {'interval_min': 45},
      'networks': [
        {'ssid': 'home', 'secured': true},
      ],
    });
    expect(status.flag('active'), isTrue);
    expect(status.flag('missing'), isFalse);
    expect(status.number('today_ml'), 1450);
    expect(status.number('weight_g'), isNull);
    expect(status.settings['interval_min'], 45);
    expect(status.networks.single['ssid'], 'home');
  });
}
