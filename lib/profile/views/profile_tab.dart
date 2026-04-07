import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:doorsy/app_constants.dart';
import 'package:doorsy/assets.dart';
import 'package:doorsy/app_routes.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/auth/viewmodels/auth_view_model.dart';
import 'package:url_launcher/url_launcher.dart';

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
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 32,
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
      padding: const EdgeInsets.all(22),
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

  static const List<({String title, IconData icon, String url})> _profileItems =
      _SignedInProfile._profileItems;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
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
          const Text(
            'Sign in with Google to manage your profile, track orders, and continue applications.',
            style: TextStyle(
              color: AppTheme.secondaryTextColor,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x12000000),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: OutlinedButton(
                onPressed: !authViewModel.isLoading
                    ? authViewModel.signInWithGoogle
                    : null,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1F1F1F),
                  side: const BorderSide(color: Color(0xFFDADCE0)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (authViewModel.isLoading)
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF5F6368),
                          ),
                        ),
                      )
                    else
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Image.asset(
                          AppAssets.googleLogo,
                          width: 22,
                          height: 22,
                          fit: BoxFit.contain,
                        ),
                      ),
                    const SizedBox(width: 12),
                    Text(
                      authViewModel.isLoading
                          ? 'Starting...'
                          : 'Sign in with Google',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1F1F1F),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'By continuing, you agree to our privacy policy and terms and conditions.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.secondaryTextColor,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 20),
          ..._profileItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ProfileMenuTile(
                title: item.title,
                icon: item.icon,
                onTap: () => _SignedInProfile._openExternalUrl(item.url),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ProfileMenuTile(
              title: 'Contact Us',
              icon: Icons.support_agent_rounded,
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.contactUs,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ProfileMenuTile(
              title: 'About Us',
              icon: Icons.info_outline_rounded,
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.aboutUs,
              ),
            ),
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
}

class _SignedInProfile extends StatelessWidget {
  const _SignedInProfile({required this.authViewModel});

  static const List<({String title, IconData icon, String url})> _profileItems = [
    (
      title: 'Privacy Policy',
      icon: Icons.privacy_tip_outlined,
      url: AppConstants.policyUrl,
    ),
    (
      title: 'Terms & Conditions',
      icon: Icons.gavel_outlined,
      url: AppConstants.termsUrl,
    ),
    (
      title: 'Refund & Cancellation',
      icon: Icons.receipt_long_outlined,
      url: AppConstants.refundPolicyUrl,
    ),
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
      padding: const EdgeInsets.all(22),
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
          Row(
            children: [
              Expanded(
                child: _ProfileQuickActionCard(
                  title: 'Secure Vault',
                  icon: Icons.lock_outline_rounded,
                  onTap: () => Navigator.pushNamed(
                    context,
                    AppRoutes.documents,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ProfileQuickActionCard(
                  title: 'Orders',
                  icon: Icons.assignment_outlined,
                  onTap: () => Navigator.pushNamed(
                    context,
                    AppRoutes.orderHistory,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ..._profileItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ProfileMenuTile(
                title: item.title,
                icon: item.icon,
                onTap: () => _openExternalUrl(item.url),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ProfileMenuTile(
              title: 'Contact Us',
              icon: Icons.support_agent_rounded,
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.contactUs,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ProfileMenuTile(
              title: 'About Us',
              icon: Icons.info_outline_rounded,
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.aboutUs,
              ),
            ),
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
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.center,
            child: TextButton(
              onPressed: () => _openExternalUrl(
                'mailto:${AppConstants.supportEmail}',
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                foregroundColor: AppTheme.secondaryTextColor,
              ),
              child: const Text(
                'Request Account Deletion',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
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

class _ProfileQuickActionCard extends StatelessWidget {
  const _ProfileQuickActionCard({
    required this.title,
    required this.icon,
    this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 112),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FBFD),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFDCEBF1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(
                icon,
                color: AppTheme.seedColor,
                size: 28,
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.primaryTextColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
