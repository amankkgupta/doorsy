import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'package:doorsy/auth/viewmodels/auth_view_model.dart';
import 'package:doorsy/home/viewmodels/home_view_model.dart';

class AppProviders {
  static List<SingleChildWidget> get providers => [
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) => AuthViewModel(),
        ),
        ChangeNotifierProvider<HomeViewModel>(
          create: (_) => HomeViewModel(),
        ),
      ];
}
