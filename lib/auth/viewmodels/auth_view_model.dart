import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/notifications/notification_service.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel() {
    _authSubscription = _supabase.auth.onAuthStateChange.listen((event) {
      _user = event.session?.user ?? _supabase.auth.currentSession?.user;
      _errorMessage = null;
      unawaited(_syncUserRecord());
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
  Map<String, dynamic>? _userRecord;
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
  String? get referCode => _userRecord?['refer_code']?.toString();
  String? get appliedReferCode =>
      _userRecord?['applied_refer_code']?.toString();

  Future<void> _bootstrapAuth() async {
    try {
      _user = _supabase.auth.currentSession?.user ?? _supabase.auth.currentUser;
      await _syncUserRecord();
    } catch (e) {
      debugPrint('Auth bootstrap failed: $e');
    } finally {
      _user =
          _supabase.auth.currentSession?.user ??
          _supabase.auth.currentUser ??
          _user;
      _hasCompletedBootstrap = true;
      _isInitializing = false;
      notifyListeners();
    }
  }

  String? _buildReferCodeFromEmail(String? email) {
    final normalizedEmail = email?.trim().toLowerCase();
    if (normalizedEmail == null || normalizedEmail.isEmpty) {
      return null;
    }

    final localPart = normalizedEmail.split('@').first.trim();
    return localPart.isEmpty ? null : localPart;
  }

  String? _sanitizeAppliedReferCode(String? referCode) {
    final normalized = referCode?.trim().toLowerCase();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  Future<void> _syncUserRecord() async {
    final authUser = _user ?? _supabase.auth.currentUser;
    if (authUser == null) {
      _userRecord = null;
      return;
    }

    try {
      final response = await _supabase
          .from('users')
          .select('user_id, refer_code, applied_refer_code')
          .eq('user_id', authUser.id)
          .maybeSingle();
      _userRecord = response == null
          ? null
          : Map<String, dynamic>.from(response);
      notifyListeners();
    } catch (error) {
      debugPrint('Unable to sync user referral record: $error');
    }
  }

  Future<void> _ensureUserRecord(
    User authUser, {
    String? appliedReferCode,
  }) async {
    final existingUser = await _supabase
        .from('users')
        .select('user_id, refer_code, applied_refer_code')
        .eq('user_id', authUser.id)
        .maybeSingle();

    if (existingUser != null) {
      _userRecord = Map<String, dynamic>.from(existingUser);
      return;
    }

    final metadata = authUser.userMetadata ?? <String, dynamic>{};
    final name =
        metadata['full_name']?.toString() ??
        metadata['name']?.toString() ??
        metadata['display_name']?.toString();
    final referCode = _buildReferCodeFromEmail(authUser.email);
    final normalizedAppliedReferCode = _sanitizeAppliedReferCode(
      appliedReferCode,
    );
    final appliedCodeToSave =
        normalizedAppliedReferCode == null ||
            normalizedAppliedReferCode == referCode
        ? null
        : normalizedAppliedReferCode;

    final insertedUser = await _supabase
        .from('users')
        .insert({
          'user_id': authUser.id,
          'name': name,
          'email': authUser.email,
          'refer_code': referCode,
          ...?appliedCodeToSave == null
              ? null
              : {'applied_refer_code': appliedCodeToSave},
        })
        .select('user_id, refer_code, applied_refer_code')
        .single();

    _userRecord = Map<String, dynamic>.from(insertedUser);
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
  }

  Future<void> signInWithGoogle({String? appliedReferCode}) async {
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
      if (_user != null) {
        await _ensureUserRecord(_user!, appliedReferCode: appliedReferCode);
        await _syncUserRecord();
      }
      await NotificationService.requestPermissionAfterSignIn();
      _errorMessage = null;
    } on AuthException catch (error) {
      debugPrint('Supabase auth error: $error');
      _errorMessage = 'Unable to sign in right now. Please try again.';
    } on GoogleSignInException catch (error) {
      debugPrint('Google sign-in error: $error');
      _errorMessage = 'Sign in failed. Please try again.';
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
      _userRecord = null;
      _errorMessage = null;
    } on AuthException catch (error) {
      debugPrint('Supabase sign out error: $error');
      _errorMessage = 'Unable to sign out right now.';
    } on GoogleSignInException catch (error) {
      debugPrint('Google sign out error: $error');
      _errorMessage = 'Unable to sign out right now.';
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
