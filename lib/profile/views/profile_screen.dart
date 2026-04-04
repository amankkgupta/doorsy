import 'package:flutter/material.dart';

import 'package:doorsy/app_theme.dart';
import 'package:doorsy/profile/views/profile_tab.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF3FAFD),
      body: SafeArea(
        child: Column(
          children: const [
            Padding(
              padding: EdgeInsets.fromLTRB(12, 12, 20, 8),
              child: Row(
                children: [
                  _ProfileBackButton(),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Profile',
                      style: TextStyle(
                        color: AppTheme.primaryTextColor,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ProfileTab(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileBackButton extends StatelessWidget {
  const _ProfileBackButton();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => Navigator.of(context).maybePop(),
      icon: const Icon(
        Icons.arrow_back_rounded,
        color: AppTheme.primaryTextColor,
      ),
      tooltip: 'Back',
    );
  }
}
