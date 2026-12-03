import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// أصوات التنبيهات داخل التطبيق.
class Sfx {
  static bool enabled = true;
  static final _player = AudioPlayer();

  static Future<void> _play(String name) async {
    if (!enabled) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('sounds/$name.wav'), volume: 0.8);
    } catch (_) {}
  }

  static void success() {
    HapticFeedback.mediumImpact();
    _play('success');
  }

  static void alert() {
    HapticFeedback.heavyImpact();
    _play('alert');
  }

  static void error() {
    HapticFeedback.vibrate();
    _play('error');
  }

  static void tap() {
    HapticFeedback.selectionClick();
    _play('tap');
  }
}
