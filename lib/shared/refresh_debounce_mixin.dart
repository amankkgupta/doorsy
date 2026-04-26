import 'dart:async';

import 'package:flutter/material.dart';

mixin RefreshDebounceMixin<T extends StatefulWidget> on State<T> {
  static const Duration refreshDebounceDuration = Duration(seconds: 10);

  Timer? _refreshDebounceTimer;
  bool _isRefreshDebouncing = false;

  bool get isRefreshDebouncing => _isRefreshDebouncing;

  Future<void> runDebouncedRefresh(Future<void> Function() refresh) async {
    if (_isRefreshDebouncing) {
      return;
    }

    setState(() {
      _isRefreshDebouncing = true;
    });
    _refreshDebounceTimer?.cancel();
    _refreshDebounceTimer = Timer(refreshDebounceDuration, () {
      if (!mounted) {
        return;
      }
      setState(() {
        _isRefreshDebouncing = false;
      });
    });

    await refresh();
  }

  @override
  void dispose() {
    _refreshDebounceTimer?.cancel();
    super.dispose();
  }
}
