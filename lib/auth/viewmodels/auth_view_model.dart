import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorstep/app_constants.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel() {
    _authSubscription = _supabase.auth.onAuthStateChange.listen((event) {
      _user = event.session?.user ?? _supabase.auth.currentSession?.user;
      _errorMessage = null;
      if (_hasCompletedBootstrap) {
        _isInitializing = false;
      }
      notifyListeners();
    });

    unawaited(_bootstrapAuth());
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
  bool _isInitializing = true;
  bool _hasCompletedBootstrap = false;

  bool get isLoggedIn => _user != null;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  String? get errorMessage => _errorMessage;
  User? get user => _user;

  Future<void> _bootstrapAuth() async {
    try {
      _user = _supabase.auth.currentSession?.user ?? _supabase.auth.currentUser;

      if (_user != null) {
        return;
      }

      await _initializeGoogleSignIn();

      final GoogleSignInAccount? googleUser =
          await _googleSignIn.attemptLightweightAuthentication();

      if (googleUser != null) {
        await _signInToSupabaseWithGoogleUser(googleUser);
      }
    } catch (e) {
      debugPrint('Auth bootstrap failed: $e');
    } finally {
      _user = _supabase.auth.currentSession?.user ?? _supabase.auth.currentUser ?? _user;
      _hasCompletedBootstrap = true;
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> _ensureUserRecord(User authUser) async {
    final existingUser = await _supabase
        .from('users')
        .select('user_id')
        .eq('user_id', authUser.id)
        .maybeSingle();

    if (existingUser != null) {
      return;
    }

    final metadata = authUser.userMetadata ?? <String, dynamic>{};
    final name =
        metadata['full_name']?.toString() ??
        metadata['name']?.toString() ??
        metadata['display_name']?.toString();

    await _supabase.from('users').insert({
      'user_id': authUser.id,
      'name': name,
      'email': authUser.email,
    });
  }

  Future<void> _initializeGoogleSignIn() async {
    if (_isGoogleInitialized) {
      return;
    }
    try {
      await _googleSignIn.initialize(
        serverClientId: AppConstants.googleWebClientId,
      );
      _isGoogleInitialized = true;
    } catch (_) {
      _errorMessage = 'Google Sign-In is not configured correctly.';
    }
  }

  Future<void> _signInToSupabaseWithGoogleUser(
    GoogleSignInAccount googleUser,
  ) async {
    final String? idToken = googleUser.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const AuthException('No Google ID token returned.');
    }

    final GoogleSignInClientAuthorization authorization =
        await googleUser.authorizationClient.authorizationForScopes(
          _googleScopes,
        ) ??
        await googleUser.authorizationClient.authorizeScopes(_googleScopes);

    final AuthResponse response = await _supabase.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: authorization.accessToken,
    );

    _user = response.user ?? _supabase.auth.currentUser;
    if (_user != null) {
      await _ensureUserRecord(_user!);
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
        scopeHint: _googleScopes,
      );

      await _signInToSupabaseWithGoogleUser(googleUser);
      _errorMessage = null;
    } on AuthException catch (error) {
      debugPrint('Supabase auth error: $error');
      _errorMessage = error.message;
    } on GoogleSignInException catch (error) {
      debugPrint('Google sign-in error: $error');
      _errorMessage = error.description ?? 'Google sign in failed.';
    } catch (e) {
      debugPrint('Unexpected auth error: $e');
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
      _supabase.auth.stopAutoRefresh();
      await _googleSignIn.signOut();
      await _supabase.auth.signOut(scope: SignOutScope.local);
      _user = null;
      _errorMessage = null;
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
