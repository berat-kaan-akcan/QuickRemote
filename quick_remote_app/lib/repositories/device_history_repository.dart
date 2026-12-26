import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The last five PCs the phone connected to.
///
/// Names and addresses are in the preferences, which are plain text; the PINs
/// are in Android's key-store backed storage, all under one key. When that
/// storage fails a PC stays in the list with an empty PIN, and the app asks
/// for the PIN as for a new PC.
class DeviceHistoryRepository {
  DeviceHistoryRepository({FlutterSecureStorage pins = const FlutterSecureStorage()}) : _storage = pins;

  static const String _key = 'recent_devices';
  static const String _pinsKey = 'recent_pins';
  static const int _maxDevices = 5;

  final FlutterSecureStorage _storage;

  /// Retrieves the list of recently connected devices from storage.
  Future<List<Map<String, dynamic>>> getRecentDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getStringList(_key) ?? [];
    if (data.isEmpty) return [];
    final devices = data.map((e) => jsonDecode(e) as Map<String, dynamic>).toList();
    // Versions before 2026-12-22 kept the PIN in the preferences: move it.
    if (devices.any((d) => d.containsKey('pin'))) return _store(devices);
    final pins = await _readPins();
    return [for (final d in devices) {...d, 'pin': pins[_id(d)] ?? ''}];
  }

  /// Saves a new device or updates an existing one, keeping only the 5 most recent.
  Future<List<Map<String, dynamic>>> saveRecentDevice(
    String host,
    int port,
    String pin,
    String name,
  ) async {
    final devices = await getRecentDevices();
    // Remove if already exists to push it to the top
    devices.removeWhere((d) => d['host'] == host && d['port'] == port);
    devices.insert(0, {'name': name, 'host': host, 'port': port, 'pin': pin});
    return _store(devices.take(_maxDevices).toList());
  }

  /// Removes the entry for [host]:[port], e.g. the old address of a PC that
  /// was found at a new one.
  Future<List<Map<String, dynamic>>> removeDevice(String host, int port) async {
    final devices = await getRecentDevices();
    devices.removeWhere((d) => d['host'] == host && d['port'] == port);
    return _store(devices);
  }

  /// Removes a device at the specified index.
  Future<List<Map<String, dynamic>>> removeRecentDevice(int index) async {
    final devices = await getRecentDevices();
    if (index < 0 || index >= devices.length) return devices;
    devices.removeAt(index);
    return _store(devices);
  }

  static String _id(Map<String, dynamic> device) => '${device['host']}|${device['port']}';

  /// Writes [devices], their PINs apart, and returns them as they were kept.
  /// The PINs go first: the old copy in the preferences is dropped only then.
  Future<List<Map<String, dynamic>>> _store(List<Map<String, dynamic>> devices) async {
    final pins = {
      for (final d in devices)
        if (d['pin'] case final String pin when pin.isNotEmpty) _id(d): pin,
    };
    var kept = true;
    try {
      await _storage.write(key: _pinsKey, value: jsonEncode(pins));
    } catch (e) {
      debugPrint('Saving the PINs failed: $e');
      kept = false;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, [for (final d in devices) jsonEncode({...d}..remove('pin'))]);
    return [for (final d in devices) {...d, 'pin': kept ? pins[_id(d)] ?? '' : ''}];
  }

  Future<Map<String, dynamic>> _readPins() async {
    try {
      final stored = await _storage.read(key: _pinsKey);
      return stored == null ? {} : jsonDecode(stored) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Reading the PINs failed: $e');
      return {};
    }
  }
}
