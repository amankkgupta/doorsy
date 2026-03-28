import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'package:doorstep/home/viewmodels/home_view_model.dart';

class AppProviders {
  static List<SingleChildWidget> get providers => [
        ChangeNotifierProvider<HomeViewModel>(
          create: (_) => HomeViewModel(),
        ),
      ];
}
