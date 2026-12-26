import 'package:flutter/widgets.dart';

import 'data/local/open_database.dart';
import 'start.dart';
import 'ui/shell/lost_picture.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  redrawLostPicture();
  await start(openAppDatabase);
}
