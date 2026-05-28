import 'package:web/web.dart' as web;

const String _pendingReferCodeKey = 'doorsy.pending_auth_refer_code';

String authRedirectCurrentOrigin() => web.window.location.origin;

Future<void> authRedirectSavePendingReferCode(String? referCode) async {
  final normalizedReferCode = referCode?.trim().toLowerCase();
  if (normalizedReferCode == null || normalizedReferCode.isEmpty) {
    web.window.localStorage.removeItem(_pendingReferCodeKey);
    return;
  }

  web.window.localStorage.setItem(_pendingReferCodeKey, normalizedReferCode);
}

Future<String?> authRedirectTakePendingReferCode() async {
  final referCode = web.window.localStorage.getItem(_pendingReferCodeKey);
  web.window.localStorage.removeItem(_pendingReferCodeKey);
  return referCode == null || referCode.trim().isEmpty ? null : referCode;
}
