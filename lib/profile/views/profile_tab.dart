import 'package:flutter/material.dart';
import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_routes.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/auth/viewmodels/auth_view_model.dart';
import 'package:doorsy/home/viewmodels/home_view_model.dart';
import 'package:provider/provider.dart';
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
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 32,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(bottom: 16),
                        child: Text(
                          'Profile',
                          style: TextStyle(
                            color: AppTheme.primaryTextColor,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      authViewModel.isInitializing
                          ? const _ProfileLoadingState()
                          : _SignedInProfile(authViewModel: authViewModel),
                    ],
                  ),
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
      padding: const EdgeInsets.all(20),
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

class _SignedInProfile extends StatelessWidget {
  const _SignedInProfile({required this.authViewModel});

  static const List<({String title, IconData icon, String url})> _profileItems =
      [
        (
          title: 'Privacy Policy',
          icon: Icons.assignment_turned_in_outlined,
          url: AppConstants.policyUrl,
        ),
        (
          title: 'Terms & Conditions',
          icon: Icons.assignment_outlined,
          url: AppConstants.termsUrl,
        ),
        (
          title: 'Refund & Cancellation',
          icon: Icons.assignment_turned_in_outlined,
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
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFD9F0F7),
                ),
                clipBehavior: Clip.hardEdge,
                child: avatarUrl != null && avatarUrl.isNotEmpty
                    ? Image.network(
                        avatarUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Icon(
                              Icons.person_outline_rounded,
                              color: AppTheme.seedColor,
                              size: 30,
                            ),
                          );
                        },
                      )
                    : const Center(
                        child: Icon(
                          Icons.person_outline_rounded,
                          color: AppTheme.seedColor,
                          size: 30,
                        ),
                      ),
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
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _ProfileQuickTile(
                    title: 'Invite friends',
                    icon: Icons.person_outline_rounded,
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.referAndEarn),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _ProfileQuickTile(
                    title: 'Secure Vault',
                    icon: Icons.assignment_outlined,
                    onTap: () =>
                        Navigator.pushNamed(context, AppRoutes.documents),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ..._profileItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ProfileMenuTile(
                title: item.title,
                icon: item.icon,
                onTap: () => _openExternalUrl(item.url),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ProfileMenuTile(
              title: 'Contact Us',
              icon: Icons.chat_bubble_outline_rounded,
              onTap: () => Navigator.pushNamed(context, AppRoutes.contactUs),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ProfileMenuTile(
              title: 'About Us',
              icon: Icons.home_outlined,
              onTap: () => Navigator.pushNamed(context, AppRoutes.aboutUs),
            ),
          ),
          _ProfileMenuTile(
            title: 'Sign Out',
            icon: Icons.person_outline_rounded,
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
            onTap: authViewModel.isLoading
                ? null
                : () async {
                    context.read<HomeViewModel>().updateCurrentIndex(
                      HomeViewModel.homeTabIndex,
                    );
                    await authViewModel.signOut();
                  },
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.center,
            child: TextButton(
              onPressed: () =>
                  _openExternalUrl('mailto:${AppConstants.supportEmail}'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                foregroundColor: AppTheme.secondaryTextColor,
              ),
              child: const Text(
                'Request Account Deletion',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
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
    final color = isDanger
        ? const Color(0xFFD24B4B)
        : AppTheme.primaryTextColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FBFD),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFDCEBF1)),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontSize: 15,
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

class _ProfileQuickTile extends StatelessWidget {
  const _ProfileQuickTile({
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
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FBFD),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFDCEBF1)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AppTheme.seedColor, size: 28),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.primaryTextColor,
                  fontSize: 14,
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
