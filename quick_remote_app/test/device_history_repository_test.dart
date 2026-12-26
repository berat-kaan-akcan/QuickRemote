import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quick_remote_app/repositories/device_history_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A phone whose key store fails, as some do after a restore.
class _BrokenStorage implements FlutterSecureStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw PlatformException(code: 'keystore');
}

void main() {
  late DeviceHistoryRepository repository;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    repository = DeviceHistoryRepository();
  });

  /// Everything the plain preferences hold.
  Future<String> plainText() async {
    final prefs = await SharedPreferences.getInstance();
    return [for (final key in prefs.getKeys()) '$key=${prefs.get(key)}'].join('\n');
  }

  test('a saved PC comes back with its PIN, which is not in the preferences', () async {
    await repository.saveRecentDevice('10.0.0.2', 8090, '482913', 'Office PC');
    expect(await repository.getRecentDevices(), [
      {'name': 'Office PC', 'host': '10.0.0.2', 'port': 8090, 'pin': '482913'},
    ]);
    expect(await plainText(), contains('10.0.0.2'));
    expect(await plainText(), isNot(contains('482913')));
  });

  test('the PINs an older version saved in the preferences are moved', () async {
    SharedPreferences.setMockInitialValues({
      'recent_devices': [
        jsonEncode({'name': 'Office PC', 'host': '10.0.0.2', 'port': 8090, 'pin': '482913'}),
        jsonEncode({'name': 'Home', 'host': '10.0.0.3', 'port': 8091, 'pin': '571604'}),
      ],
    });
    final devices = await repository.getRecentDevices();
    expect(devices.map((d) => d['pin']), ['482913', '571604']);
    expect(await plainText(), allOf(isNot(contains('482913')), isNot(contains('571604'))));
    final again = await DeviceHistoryRepository().getRecentDevices();
    expect(again, devices);
  });

  test('two reads at once move the old PINs without losing one', () async {
    SharedPreferences.setMockInitialValues({
      'recent_devices': [
        jsonEncode({'name': 'Office PC', 'host': '10.0.0.2', 'port': 8090, 'pin': '482913'}),
      ],
    });
    final reads = await Future.wait([repository.getRecentDevices(), DeviceHistoryRepository().getRecentDevices()]);
    expect(reads.map((r) => r.single['pin']), ['482913', '482913']);
  });

  test('the PIN of a PC that leaves the list is deleted', () async {
    for (var i = 1; i <= 6; i++) {
      await repository.saveRecentDevice('10.0.0.$i', 8090, '10000$i', 'PC $i');
    }
    await repository.removeDevice('10.0.0.6', 8090);
    final devices = await repository.removeRecentDevice(0);
    expect(devices.map((d) => d['host']), ['10.0.0.4', '10.0.0.3', '10.0.0.2']);
    final stored = (await const FlutterSecureStorage().readAll()).values.join();
    expect(stored, allOf(contains('100002'), contains('100004')));
    for (final gone in ['100001', '100005', '100006']) {
      expect(stored, isNot(contains(gone)));
    }
  });

  test('without a working key store the PC stays in the list, without its PIN', () async {
    repository = DeviceHistoryRepository(pins: _BrokenStorage());
    final saved = await repository.saveRecentDevice('10.0.0.2', 8090, '482913', 'Office PC');
    expect(saved.single, {'name': 'Office PC', 'host': '10.0.0.2', 'port': 8090, 'pin': ''});
    expect((await repository.getRecentDevices()).single['pin'], '');
    expect(await plainText(), isNot(contains('482913')));
  });
}
