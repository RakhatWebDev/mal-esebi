import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:web/web.dart';

/// Draws the app again when the browser has lost its picture.
///
/// An iPhone may take the memory for drawing from an app that nobody looks at.
/// Flutter gets new canvases then, but leaves them empty until something changes
/// on the screen.
void redrawLostPicture() {
  // The canvases are in a shadow tree, and the event does not leave it.
  final picture = document.querySelector('flt-glass-pane')!.shadowRoot!;
  const EventStreamProvider<Event>('webglcontextlost')
      .forTarget(picture, useCapture: true)
      // Flutter hears of it after this and gets the new canvas.
      .listen((_) => Timer.run(SchedulerBinding.instance.scheduleForcedFrame));
}
