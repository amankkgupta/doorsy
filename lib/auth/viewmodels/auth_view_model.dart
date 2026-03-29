import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorstep/app_constants.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel() {
    _user = _supabase.auth.currentUser;
    _authSubscription = _supabase.auth.onAuthStateChange.listen((event) {
      _user = event.session?.user;
      _errorMessage = null;
      notifyListeners();
    });

    unawaited(_initializeGoogleSignIn());
  }

  final SupabaseClient _supabase = Supabase.instance.client;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  static const List<String> _googleScopes = <String>[
    'email',
    'profile',
    'openid',
  ];

  StreamSubscription<AuthState>? _authSubscription;
  User? _user;
  String? _errorMessage;
  bool _isLoading = false;
  bool _isGoogleInitialized = false;

  bool get isLoggedIn => _user != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  User? get user => _user;

  Future<void> _initializeGoogleSignIn() async {
    if (_isGoogleInitialized) {
      return;
    }
    print("aman init google sdk");

    try {
      await _googleSignIn.initialize(
        serverClientId: AppConstants.googleWebClientId,
      );
      _isGoogleInitialized = true;
      // await _googleSignIn.attemptLightweightAuthentication();
    } catch (_) {
      _errorMessage = 'Google Sign-In is not configured correctly.';
      notifyListeners();
    }
  }

  String? get _clientId {
    if (kIsWeb) {
      return null;
    }

    switch (defaultTargetPlatform) {
      default:
        return null;
    }
  }

  Future<void> signInWithGoogle() async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (!_isGoogleInitialized) {
        await _initializeGoogleSignIn();
      }

      if (!_googleSignIn.supportsAuthenticate()) {
        throw const AuthException(
          'Google Sign-In is not supported on this platform.',
        );
      }

      final GoogleSignInAccount googleUser = await _googleSignIn.authenticate(
        // scopeHint: _googleScopes,
      );

      final String? idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException('No Google ID token returned.');
      }

      // final GoogleSignInClientAuthorization authorization =
      //     await googleUser.authorizationClient.authorizationForScopes(
      //       _googleScopes,
      //     ) ??
      //     await googleUser.authorizationClient.authorizeScopes(_googleScopes);

      // await _supabase.auth.signInWithIdToken(
      //   provider: OAuthProvider.google,
      //   idToken: idToken,
      //   accessToken: authorization.accessToken,
      // );
    } on AuthException catch (error) {
      print("aman authaa $error");
      _errorMessage = error.message;
    } on GoogleSignInException catch (error) {
      print("aman authg $error");
      _errorMessage = error.description ?? 'Google sign in failed.';
    } catch (e) {
      print("aman auth $e");
      _errorMessage = 'Unable to sign in with Google right now.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _googleSignIn.signOut();
      await _supabase.auth.signOut();
    } on AuthException catch (error) {
      _errorMessage = error.message;
    } on GoogleSignInException catch (error) {
      _errorMessage = error.description ?? 'Google sign out failed.';
    } catch (_) {
      _errorMessage = 'Unable to sign out right now.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
