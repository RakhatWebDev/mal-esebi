import 'dart:js_interop';

/// Starts the app from the beginning. This also stops the workers of the
/// database, which nothing else can do.
void reloadPage() => _reload();

@JS('location.reload')
external void _reload();
