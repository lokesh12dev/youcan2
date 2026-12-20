import 'package:web/web.dart' as web;

/// Full-page navigation avoids the popup blocker that can cancel an OAuth
/// window opened after asynchronous work.
void redirectTo(String url) => web.window.location.assign(url);
