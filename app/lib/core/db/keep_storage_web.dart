import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Asks the browser not to clear rides that aren't uploaded yet when it runs
/// low on space. It may say no.
void keepStorage() {
  if (!web.window.navigator.has('storage')) return;
  web.window.navigator.storage.persist().toDart.then(
    (_) {},
    onError: (Object _) {},
  );
}
