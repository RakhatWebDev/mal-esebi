import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'iphone_browser_stub.dart'
    if (dart.library.js_interop) 'iphone_browser_web.dart';

/// Whether the app is open in a browser of an iPhone and not from its Home
/// Screen. The two keep their records apart, and the browser may erase its own
/// when the site is not opened for a week.
final inIphoneBrowserProvider = Provider<bool>((ref) => inIphoneBrowser);
