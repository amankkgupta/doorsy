import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_routes.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/auth/viewmodels/auth_view_model.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthViewModel>(
      builder: (context, authViewModel, _) {
        return SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 48,
                  ),
                  child: authViewModel.isInitializing
                      ? const _ProfileLoadingState()
                      : authViewModel.isLoggedIn
                          ? _SignedInProfile(authViewModel: authViewModel)
                          : _SignedOutProfile(authViewModel: authViewModel),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ProfileLoadingState extends StatelessWidget {
  const _ProfileLoadingState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120B6E8A),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: CircularProgressIndicator(),
        ),
      ),
    );
  }
}

class _SignedOutProfile extends StatelessWidget {
  const _SignedOutProfile({required this.authViewModel});

  final AuthViewModel authViewModel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120B6E8A),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppTheme.seedColor, AppTheme.splashLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(
              Icons.person_rounded,
              color: Colors.white,
              size: 38,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Profile',
            style: TextStyle(
              color: AppTheme.primaryTextColor,
              fontSize: 26,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Sign in with Google to manage your profile, track orders, and continue applications.',
            style: TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          if (authViewModel.errorMessage != null) ...[
            const SizedBox(height: 16),
            Text(
              authViewModel.errorMessage!,
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton.icon(
              onPressed: !authViewModel.isLoading
                  ? authViewModel.signInWithGoogle
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.seedColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              icon: authViewModel.isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.login_rounded),
              label: Text(
                authViewModel.isLoading ? 'Starting...' : 'Sign in with Google',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignedInProfile extends StatelessWidget {
  const _SignedInProfile({required this.authViewModel});

  static const List<({String title, IconData icon})> _profileItems = [
    (title: 'Privacy Policy', icon: Icons.privacy_tip_outlined),
    (title: 'Terms & Conditions', icon: Icons.gavel_outlined),
  ];

  final AuthViewModel authViewModel;

  @override
  Widget build(BuildContext context) {
    final user = authViewModel.user!;
    final metadata = user.userMetadata ?? <String, dynamic>{};
    final fullName = metadata['full_name']?.toString() ?? 'Signed in user';
    final email = user.email ?? 'No email available';
    final avatarUrl = metadata['avatar_url']?.toString();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120B6E8A),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: const Color(0xFFD9F0F7),
                backgroundImage:
                    avatarUrl != null && avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                child: avatarUrl == null || avatarUrl.isEmpty
                    ? const Icon(
                        Icons.person_rounded,
                        color: AppTheme.seedColor,
                        size: 30,
                      )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName,
                      style: const TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      email,
                      style: const TextStyle(
                        color: AppTheme.secondaryTextColor,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _ProfileMenuTile(
            title: 'Documents',
            icon: Icons.description_outlined,
            onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.documents,
            ),
          ),
          const SizedBox(height: 16),
          ..._profileItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ProfileMenuTile(
                title: item.title,
                icon: item.icon,
                onTap: () => _openExternalUrl(AppConstants.policyUrl),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: _ProfileHelpActions(),
          ),
          _ProfileMenuTile(
            title: 'Sign Out',
            icon: Icons.logout_rounded,
            isDanger: true,
            trailing: authViewModel.isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.seedColor,
                      ),
                    ),
                  )
                : null,
            onTap: authViewModel.isLoading ? null : authViewModel.signOut,
          ),
          if (authViewModel.errorMessage != null) ...[
            const SizedBox(height: 16),
            Text(
              authViewModel.errorMessage!,
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static Future<void> _openExternalUrl(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null) {
      return;
    }

    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _ProfileHelpActions extends StatelessWidget {
  const _ProfileHelpActions();

  static const _supportEmail = 'support@devhoppers.com';
  static const _whatsAppMessage = 'Hello Devhoppers support';

  Future<void> _openEmail(BuildContext context) async {
    final uri = Uri(
      scheme: 'mailto',
      path: _supportEmail,
      queryParameters: const {'subject': 'Support Request'},
    );

    final launched = await launchUrl(uri);
    if (launched || !context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Unable to open email app'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  Future<void> _openWhatsApp(BuildContext context) async {
    final primaryUri = Uri.parse(
      'whatsapp://send?text=${Uri.encodeComponent(_whatsAppMessage)}',
    );
    final launchedPrimary = await launchUrl(primaryUri);
    if (launchedPrimary || !context.mounted) {
      return;
    }

    final fallbackUri = Uri.parse(
      'https://wa.me/?text=${Uri.encodeComponent(_whatsAppMessage)}',
    );
    final launchedFallback = await launchUrl(
      fallbackUri,
      mode: LaunchMode.externalApplication,
    );
    if (launchedFallback || !context.mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Unable to open WhatsApp'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ProfileMenuTile(
          title: 'support@devhoppers.com',
          icon: Icons.mail_outline_rounded,
          onTap: () => _openEmail(context),
        ),
        const SizedBox(height: 12),
        _ProfileMenuTile(
          title: 'Connect on WhatsApp',
          icon: Icons.support_agent_rounded,
          onTap: () => _openWhatsApp(context),
        ),
      ],
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.title,
    required this.icon,
    this.isDanger = false,
    this.trailing,
    this.onTap,
  });

  final String title;
  final IconData icon;
  final bool isDanger;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = isDanger ? const Color(0xFFD24B4B) : AppTheme.primaryTextColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FBFD),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFDCEBF1)),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              trailing ??
                  Icon(
                    Icons.chevron_right_rounded,
                    color: isDanger
                        ? const Color(0xFFD24B4B)
                        : AppTheme.secondaryTextColor,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
