import 'package:flutter/foundation.dart';

class AppLogger {
  static void log(String log) {
    if (kDebugMode) {
      debugPrint(log);
    }
  }
}
