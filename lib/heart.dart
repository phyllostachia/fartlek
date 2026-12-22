import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'training.dart';

int? decodeHeartRate(List<int> bytes) {
  if (bytes.length < 2) return null;
  final flags = bytes.first;
  if ((flags & 6) == 4) return null; // Contact detection supported, no contact.
  final wide = flags.isOdd;
  if (wide && bytes.length < 3) return null;
  final value = bytes[1] + (wide ? bytes[2] << 8 : 0);
  return value > 0 && value < 300 ? value : null;
}

class HeartMonitor extends ChangeNotifier {
  HeartMonitor(this.recording, this.elapsedMs);
  final int Function() elapsedMs;
  final session = <HeartReading>[];
  int _segment = 0;
  final bool Function() recording;
  static const channel = MethodChannel('fartlek/heart');
  final devices = <String, String>{};
  String state = 'idle';
  String? name;
  bool get connected => state == 'ready';
  bool get busy => state == 'scan' || state == 'connecting';
  int? bpm;
  final time = Stopwatch()..start();
  final points = <({int ms, int bpm})>[];
  int _sum = 0, _count = 0;
  int? peak;
  int? get average => _count == 0 ? null : (_sum / _count).round();
  Timer? _clock;
  Timer? _expiry;
  bool _bound = false, _disposed = false;
  void resetStats() {
    _sum = _count = 0;
    session.clear();
    peak = null;
  }

  Future<void> _send(String op, [String? arg]) async {
    if (!_bound) {
      channel.setMethodCallHandler(receive);
      _bound = true;
    }
    try {
      await channel.invokeMethod<void>(op, arg);
    } catch (e) {
      if (!_disposed) {
        state = e is MissingPluginException ? 'unsupported' : 'failed';
        notifyListeners();
      }
    }
  }

  void scan() {
    if (connected || busy) return;
    devices.clear();
    state = 'scan';
    notifyListeners();
    _send('scan');
  }

  void connect(String id) {
    if (!devices.containsKey(id) || connected || state == 'connecting') return;
    name = devices[id];
    state = 'connecting';
    notifyListeners();
    _send('connect', id);
  }

  void settings() => _send('settings', state);
  void stop() {
    if (state != 'scan') return;
    state = 'idle';
    _send('stop');
    notifyListeners();
  }

  void disconnect() {
    _clear();
    state = 'idle';
    _send('close');
    notifyListeners();
  }

  void _clear() {
    _clock?.cancel();
    _expiry?.cancel();
    bpm = null;
    points.clear();
    _segment++;
    name = null;
  }

  Future<void> receive(MethodCall call) async {
    if (_disposed) return;
    switch (call.method) {
      case 'device':
        if (state != 'scan') return;
        final pair = call.arguments as List;
        devices[pair.first as String] = pair.last as String;
      case 'done':
        if (state != 'scan') return;
        state = 'done';
      case 'ready':
        if (state != 'connecting') return;
        state = 'ready';
        _clock = Timer.periodic(const Duration(seconds: 1), (_) {
          final now = time.elapsedMilliseconds;

          points.removeWhere((p) => now - p.ms > 60000);
          notifyListeners();
        });
      case 'sample':
        if (!connected) return;
        bpm = decodeHeartRate(call.arguments as List<int>);
        _expiry?.cancel();
        if (bpm case final value?) {
          _expiry = Timer(const Duration(seconds: 6), () {
            bpm = null;
            notifyListeners();
          });
          points.add((ms: time.elapsedMilliseconds, bpm: value));
          if (recording()) {
            session.add((ms: elapsedMs(), bpm: value, segment: _segment));
            _count++;
            _sum += value;
            if (value > (peak ?? 0)) peak = value;
          }
        }
      default:
        _clear();
        state = call.method;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _clear();
    if (_bound) {
      channel.setMethodCallHandler(null);
      _send('close');
    }
    super.dispose();
  }
}
