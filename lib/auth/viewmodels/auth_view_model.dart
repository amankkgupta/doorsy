import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_logger.dart';
import 'package:doorsy/app_constants.dart';
import 'package:doorsy/auth/auth_redirect_store.dart';
import 'package:doorsy/notifications/notification_service.dart';
import 'package:doorsy/payments/payment_gateway_config.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel() {
    _authSubscription = _supabase.auth.onAuthStateChange.listen((event) {
      _user = event.session?.user ?? _supabase.auth.currentSession?.user;
      _errorMessage = null;
      unawaited(_completeAuthSessionIfNeeded());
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
  String? _pendingHomeSnackBarMessage;
  String? _pendingAppliedReferCode;
  bool _isLoading = false;
  bool _isSigningIn = false;
  bool _isSigningOut = false;
  bool _isGoogleInitialized = false;
  bool _isInitializing = true;
  bool _hasCompletedBootstrap = false;
  bool _isCompletingAuthSession = false;

  bool get isLoggedIn => _user != null;
  bool get isLoading => _isLoading;
  bool get isSigningIn => _isSigningIn;
  bool get isSigningOut => _isSigningOut;
  bool get isInitializing => _isInitializing;
  String? get errorMessage => _errorMessage;
  User? get user => _user;
  String? get referCode => _userRecord?['refer_code']?.toString();
  String? get appliedReferCode =>
      _userRecord?['applied_refer_code']?.toString();

  String? takePendingHomeSnackBarMessage() {
    final message = _pendingHomeSnackBarMessage;
    _pendingHomeSnackBarMessage = null;
    return message;
  }

  Future<void> _bootstrapAuth() async {
    try {
      _user = _supabase.auth.currentSession?.user ?? _supabase.auth.currentUser;
      await _completeAuthSessionIfNeeded();
    } catch (e) {
      AppLogger.log('Auth bootstrap failed: $e');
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

  Future<String?> validateReferCode(String? referCode) async {
    final normalizedReferCode = _sanitizeAppliedReferCode(referCode);
    if (normalizedReferCode == null) {
      return null;
    }

    try {
      final response = await _supabase
          .from('refer_code')
          .select('refer_code')
          .ilike('refer_code', normalizedReferCode)
          .maybeSingle();
      AppLogger.log('Refer code validation response: $response');

      final matchedReferCode = response?['refer_code']?.toString();
      return matchedReferCode == null || matchedReferCode.isEmpty
          ? null
          : matchedReferCode;
    } catch (e) {
      AppLogger.log('Refer code validation failed: $e');
      rethrow;
    }
  }

  Future<void> _syncUserRecord() async {
    final authUser = _user ?? _supabase.auth.currentUser;
    if (authUser == null) {
      _userRecord = null;
      return;
    }

    try {
      final responses = await Future.wait<dynamic>([
        _supabase
            .from('users')
            .select('applied_refer_code')
            .eq('user_id', authUser.id)
            .maybeSingle(),
        _supabase
            .from('refer_code')
            .select('refer_code')
            .eq('user_id', authUser.id)
            .maybeSingle(),
      ]);
      final userResponse = responses[0] as Map<String, dynamic>?;
      final referCodeResponse = responses[1] as Map<String, dynamic>?;

      if (userResponse == null && referCodeResponse == null) {
        _userRecord = null;
      } else {
        _userRecord = <String, dynamic>{
          if (userResponse?['applied_refer_code'] != null)
            'applied_refer_code': userResponse!['applied_refer_code'],
          if (referCodeResponse?['refer_code'] != null)
            'refer_code': referCodeResponse!['refer_code'],
        };
      }
      notifyListeners();
    } catch (error) {
      AppLogger.log('Unable to sync user referral record: $error');
    }
  }

  Future<void> _completeAuthSessionIfNeeded({String? appliedReferCode}) async {
    final authUser = _user ?? _supabase.auth.currentUser;
    if (authUser == null || _isCompletingAuthSession) {
      return;
    }

    _isCompletingAuthSession = true;
    try {
      final pendingWebReferCode = kIsWeb
          ? await AuthRedirectStore.takePendingReferCode()
          : null;
      final pendingReferCode =
          appliedReferCode ?? _pendingAppliedReferCode ?? pendingWebReferCode;
      await _ensureUserRecord(authUser, appliedReferCode: pendingReferCode);
      if (pendingReferCode != null) {
        _pendingAppliedReferCode = null;
      }
      await _syncUserRecord();
    } finally {
      _isCompletingAuthSession = false;
    }
  }

  Future<void> _ensureUserRecord(
    User authUser, {
    String? appliedReferCode,
  }) async {
    final existingUser = await _supabase
        .from('users')
        .select('user_id, applied_refer_code')
        .eq('user_id', authUser.id)
        .maybeSingle();

    if (existingUser != null) {
      if (_sanitizeAppliedReferCode(appliedReferCode) != null) {
        _pendingHomeSnackBarMessage =
            'User already exists. Ineligible for referral.';
      }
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
          ...?appliedCodeToSave == null
              ? null
              : {'applied_refer_code': appliedCodeToSave},
        })
        .select('applied_refer_code')
        .single();

    if (referCode != null) {
      try {
        final response = await _supabase
            .from('refer_code')
            .insert({'user_id': authUser.id, 'refer_code': referCode})
            .select()
            .maybeSingle();
        AppLogger.log('Refer code insert response: $response');
      } catch (e) {
        AppLogger.log('Refer code insert failed: $e');
        // Rollback the created user to keep both-or-none semantics.
        try {
          await _supabase.from('users').delete().eq('user_id', authUser.id);
          AppLogger.log(
            'Rolled back user after refer_code insert failure for user ${authUser.id}',
          );
        } catch (deleteErr) {
          AppLogger.log(
            'Failed to rollback user after refer_code failure: $deleteErr',
          );
        }
        rethrow;
      }
    }

    _userRecord = <String, dynamic>{
      ...Map<String, dynamic>.from(insertedUser),
      ...?referCode == null ? null : {'refer_code': referCode},
    };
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

  Future<void> _clearFailedSignInSession() async {
    try {
      _supabase.auth.stopAutoRefresh();
      if (!kIsWeb) {
        await _googleSignIn.signOut();
      }
      await _supabase.auth.signOut(scope: SignOutScope.local);
    } catch (e) {
      AppLogger.log('Failed to clear sign-in session: $e');
    } finally {
      _user = null;
      _userRecord = null;
    }
  }

  Future<void> signInWithGoogle({String? appliedReferCode}) async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;
    _isSigningIn = true;
    _isSigningOut = false;
    _errorMessage = null;
    var hasAuthenticatedWithProvider = false;
    notifyListeners();

    try {
      _pendingAppliedReferCode = _sanitizeAppliedReferCode(appliedReferCode);

      if (kIsWeb) {
        final redirectOrigin = AuthRedirectStore.currentOrigin();
        if (redirectOrigin.isEmpty) {
          throw const AuthException('Web auth redirect origin is unavailable.');
        }

        await AuthRedirectStore.savePendingReferCode(_pendingAppliedReferCode);
        final didLaunch = await _supabase.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: redirectOrigin,
          scopes: _googleScopes.join(' '),
        );
        if (!didLaunch) {
          await AuthRedirectStore.savePendingReferCode(null);
          _pendingAppliedReferCode = null;
          throw const AuthException('Unable to launch Google sign-in.');
        }
        return;
      }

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
      hasAuthenticatedWithProvider = true;
      if (_user != null) {
        await _completeAuthSessionIfNeeded(appliedReferCode: appliedReferCode);
      }
      await NotificationService.requestPermissionAfterSignIn();
      if (_user != null) {
        await NotificationService.bindUserAndSyncToken(_user!.id);
        // Re-fetch server-side feature flags (requires authenticated user).
        // PaymentGatewayConfig reads flags including `is_chat_enable` —
        // await initialize here so UI rebuild (notifyListeners below)
        // will pick up the refreshed flag values immediately after sign-in.
        await PaymentGatewayConfig.initialize();
      }
      _errorMessage = null;
    } on AuthException catch (error) {
      if (hasAuthenticatedWithProvider) {
        await _clearFailedSignInSession();
      }
      AppLogger.log('Supabase auth error: $error');
      _errorMessage = 'Unable to sign in right now. Please try again.';
    } on GoogleSignInException catch (error) {
      AppLogger.log('Google sign-in error: $error');
      _errorMessage = 'Sign in failed. Please try again.';
    } catch (e) {
      if (hasAuthenticatedWithProvider) {
        await _clearFailedSignInSession();
      }
      AppLogger.log('Unexpected auth error: $e');
      _errorMessage = 'Unable to sign in with Google right now.';
    } finally {
      _isSigningIn = false;
      _isLoading = false;
      if (_user == null) {
        _pendingAppliedReferCode = null;
      }
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;
    _isSigningOut = true;
    _isSigningIn = false;
    _errorMessage = null;
    notifyListeners();

    try {
      await NotificationService.markCurrentUserInactive();
      _supabase.auth.stopAutoRefresh();
      if (!kIsWeb) {
        await _googleSignIn.signOut();
      }
      await _supabase.auth.signOut(scope: SignOutScope.local);
      _user = null;
      _userRecord = null;
      _pendingAppliedReferCode = null;
      _errorMessage = null;
    } on AuthException catch (error) {
      AppLogger.log('Supabase sign out error: $error');
      _errorMessage = 'Unable to sign out right now.';
    } on GoogleSignInException catch (error) {
      AppLogger.log('Google sign out error: $error');
      _errorMessage = 'Unable to sign out right now.';
    } catch (_) {
      _errorMessage = 'Unable to sign out right now.';
    } finally {
      _isSigningOut = false;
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
