import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:doorsy/shared/web_app_shell.dart';

class TabletWidthPage extends StatelessWidget {
  const TabletWidthPage({super.key, required this.child});

  static const double maxWidth = 760;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final body = ColoredBox(
      color: const Color(0xFFF4FAFC),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );

    if (!kIsWeb) {
      return body;
    }

    return WebAppShell(child: body);
  }
}
