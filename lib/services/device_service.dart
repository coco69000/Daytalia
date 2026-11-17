import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

class DeviceService {
  static const String _prefKey = 'daytalia_device_fingerprint';

  /// Récupère ou génère une empreinte d'appareil unique persistée
  static Future<String> getDeviceFingerprint() async {
    final prefs = await SharedPreferences.getInstance();
    String? fingerprint = prefs.getString(_prefKey);
    if (fingerprint == null || fingerprint.isEmpty) {
      final rand = Random.secure();
      final values = List<int>.generate(16, (i) => rand.nextInt(256));
      fingerprint =
          values.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      await prefs.setString(_prefKey, fingerprint);
    }
    return fingerprint;
  }
}
