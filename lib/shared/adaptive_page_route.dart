import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

Route<T> adaptivePageRoute<T>({
  required WidgetBuilder builder,
  RouteSettings? settings,
}) {
  if (!kIsWeb) {
    return MaterialPageRoute<T>(settings: settings, builder: builder);
  }

  return PageRouteBuilder<T>(
    settings: settings,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
  );
}
