import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_theme.dart';
import 'package:doorsy/auth/viewmodels/auth_view_model.dart';

class ReferAndEarnScreen extends StatelessWidget {
  const ReferAndEarnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthViewModel>(
      builder: (context, authViewModel, _) {
        final referCode =
            authViewModel.referCode ??
            authViewModel.user?.email?.split('@').first.toLowerCase() ??
            '';

        return Scaffold(
          backgroundColor: const Color(0xFFF3FAFD),
          appBar: AppBar(
            title: const Text('Invite friends'),
            backgroundColor: Colors.transparent,
            foregroundColor: AppTheme.primaryTextColor,
            elevation: 0,
            scrolledUnderElevation: 0,
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0E7A95), Color(0xFF1496B5)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Invite friends to Doorsy',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFDCEBF1)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your referral code',
                        style: TextStyle(
                          color: AppTheme.secondaryTextColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Share your referral code with friends and family. Help your friends discover and book trusted doorstep services with Doorsy, all from home.',
                        style: TextStyle(
                          color: AppTheme.secondaryTextColor,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FBFD),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFDCEBF1)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                referCode.isEmpty ? 'Unavailable' : referCode,
                                style: const TextStyle(
                                  color: AppTheme.primaryTextColor,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: referCode.isEmpty
                                  ? null
                                  : () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: referCode),
                                      );
                                      if (!context.mounted) {
                                        return;
                                      }
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Referral code copied',
                                            ),
                                          ),
                                        );
                                    },
                              icon: const Icon(Icons.copy_rounded),
                              tooltip: 'Copy code',
                            ),
                          ],
                        ),
                      ),
                      if ((authViewModel.appliedReferCode ?? '')
                          .isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Applied code on your account: ${authViewModel.appliedReferCode}',
                          style: const TextStyle(
                            color: AppTheme.secondaryTextColor,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: referCode.isEmpty
                        ? null
                        : () {
                            final message =
                                'Join me on Doorsy for doorstep services.\n\n'
                                'Use my referral code: $referCode\n'
                                'Download the app: ${AppConstants.playStoreUrl}';
                            Share.share(message, subject: 'Doorsy referral');
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.seedColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    icon: const Icon(Icons.share_rounded),
                    label: const Text(
                      'Share referral code',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
