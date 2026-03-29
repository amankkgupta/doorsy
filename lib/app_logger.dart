import 'package:flutter/foundation.dart';

class AppLogger {
  static void log(log) {
    if(kDebugMode){
      debugPrint(log);
    }
  }
}