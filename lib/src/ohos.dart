import 'dart:async';

import 'package:flutter/services.dart';
import 'package:rxdart/rxdart.dart';

class OhosAudioDeviceInfo {
  final int id;
  final String name;
  final int deviceRole;
  final int deviceType;

  const OhosAudioDeviceInfo({
    required this.id,
    required this.name,
    required this.deviceRole,
    required this.deviceType,
  });

  bool get isInput => deviceRole == 1;
  bool get isOutput => deviceRole == 2;

  factory OhosAudioDeviceInfo.fromMap(Map<dynamic, dynamic> map) {
    return OhosAudioDeviceInfo(
      id: (map['id'] as num?)?.toInt() ?? 0,
      name: (map['name'] ?? '').toString(),
      deviceRole: (map['deviceRole'] as num?)?.toInt() ?? 0,
      deviceType: (map['deviceType'] as num?)?.toInt() ?? 0,
    );
  }
}

class OhosAudioInterruption {
  final bool begin;
  final String type;

  const OhosAudioInterruption({required this.begin, required this.type});
}

class OhosAudioDevicesChanged {
  final List<OhosAudioDeviceInfo> added;
  final List<OhosAudioDeviceInfo> removed;

  const OhosAudioDevicesChanged({
    this.added = const [],
    this.removed = const [],
  });
}

/// Native bridge for OpenHarmony `AudioSessionManager` and `AudioRoutingManager`.
class OhosAudioManager {
  static const MethodChannel _channel =
      MethodChannel('com.ryanheise.ohos_audio_manager');
  static OhosAudioManager? _instance;

  final _becomingNoisySubject = PublishSubject<void>();
  final _interruptionSubject = PublishSubject<OhosAudioInterruption>();
  final _devicesChangedSubject = PublishSubject<OhosAudioDevicesChanged>();

  factory OhosAudioManager() {
    return _instance ??= OhosAudioManager._();
  }

  OhosAudioManager._() {
    _channel.setMethodCallHandler((MethodCall call) async {
      switch (call.method) {
        case 'onBecomingNoisy':
          _becomingNoisySubject.add(null);
          break;
        case 'onAudioInterruption':
          final map = Map<String, dynamic>.from(call.arguments as Map);
          _interruptionSubject.add(OhosAudioInterruption(
            begin: map['begin'] as bool? ?? true,
            type: (map['type'] ?? 'unknown').toString(),
          ));
          break;
        case 'onDevicesChanged':
          final map = Map<String, dynamic>.from(call.arguments as Map);
          final addedRaw = (map['added'] as List<dynamic>?) ?? const [];
          final removedRaw = (map['removed'] as List<dynamic>?) ?? const [];
          _devicesChangedSubject.add(OhosAudioDevicesChanged(
            added: addedRaw
                .map((e) => OhosAudioDeviceInfo.fromMap(e as Map))
                .toList(),
            removed: removedRaw
                .map((e) => OhosAudioDeviceInfo.fromMap(e as Map))
                .toList(),
          ));
          break;
      }
    });
  }

  Stream<void> get becomingNoisyEventStream => _becomingNoisySubject.stream;
  Stream<OhosAudioInterruption> get interruptionStream =>
      _interruptionSubject.stream;
  Stream<OhosAudioDevicesChanged> get devicesChangedStream =>
      _devicesChangedSubject.stream;

  Future<int> configureSession({
    required bool mixWithOthers,
    required bool duckOthers,
    required String focusGain,
    required bool pauseWhenDucked,
  }) async {
    final res = await _channel.invokeMethod<int>(
      'configureSession',
      <String, dynamic>{
        'mixWithOthers': mixWithOthers,
        'duckOthers': duckOthers,
        'focusGain': focusGain,
        'pauseWhenDucked': pauseWhenDucked,
      },
    );
    return res ?? 0;
  }

  Future<bool> setActive(
    bool active, {
    String? focusGain,
    bool? pauseWhenDucked,
  }) async {
    final res = await _channel.invokeMethod<bool>(
      'setActive',
      <String, dynamic>{
        'active': active,
        if (focusGain != null) 'focusGain': focusGain,
        if (pauseWhenDucked != null) 'pauseWhenDucked': pauseWhenDucked,
      },
    );
    return res ?? false;
  }

  Future<List<OhosAudioDeviceInfo>> getDevices({
    bool includeInputs = true,
    bool includeOutputs = true,
  }) async {
    final list = await _channel.invokeMethod<List<dynamic>>(
      'getDevices',
      <String, dynamic>{
        'includeInputs': includeInputs,
        'includeOutputs': includeOutputs,
      },
    );
    if (list == null) return const [];
    return list
        .whereType<Map<dynamic, dynamic>>()
        .map(OhosAudioDeviceInfo.fromMap)
        .toList();
  }

  Future<void> setSpeakerphoneOn(bool enabled) {
    return _channel.invokeMethod<void>(
      'setSpeakerphoneOn',
      <String, dynamic>{'enabled': enabled},
    );
  }

  Future<bool> isSpeakerphoneOn() async {
    final res = await _channel.invokeMethod<bool>('isSpeakerphoneOn');
    return res ?? false;
  }
}
