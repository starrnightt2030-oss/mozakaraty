import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';

/// الرمز السري والبصمة.
class Auth {
  static final _local = LocalAuthentication();

  static String newSalt() {
    final r = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  static String hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt::$pin::mozakaraty')).toString();

  static Future<bool> biometricAvailable() async {
    try {
      final supported = await _local.isDeviceSupported();
      final can = await _local.canCheckBiometrics;
      if (!supported || !can) return false;
      final list = await _local.getAvailableBiometrics();
      return list.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> biometric(String reason) async {
    try {
      return await _local.authenticate(localizedReason: reason, biometricOnly: true);
    } catch (_) {
      return false;
    }
  }
}
