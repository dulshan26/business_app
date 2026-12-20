import 'dart:js_interop';

import 'package:web/web.dart';

/// Makes the browser ask first when the tab is closed or reloaded while
/// [isWorking], so a save that is still running is not lost.
void warnBeforeLeaving(bool Function() isWorking) {
  window.addEventListener(
    'beforeunload',
    ((Event event) {
      if (isWorking()) event.preventDefault();
    }).toJS,
  );
}
