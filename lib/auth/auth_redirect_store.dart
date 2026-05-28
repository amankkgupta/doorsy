import 'auth_redirect_store_stub.dart'
    if (dart.library.html) 'auth_redirect_store_web.dart';

class AuthRedirectStore {
  AuthRedirectStore._();

  static String currentOrigin() => authRedirectCurrentOrigin();

  static Future<void> savePendingReferCode(String? referCode) {
    return authRedirectSavePendingReferCode(referCode);
  }

  static Future<String?> takePendingReferCode() {
    return authRedirectTakePendingReferCode();
  }
}
