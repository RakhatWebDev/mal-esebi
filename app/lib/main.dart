import 'package:flutter/widgets.dart';

import 'data/local/open_database.dart';
import 'start.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await start(openAppDatabase);
}
