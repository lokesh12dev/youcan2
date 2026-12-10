import 'package:flutter_driver/driver_extension.dart';
import 'package:youcan/main.dart' as app;
import 'package:youcan/state/fit_state.dart';

Future<void> main() async {
  enableFlutterDriverExtension(handler: (command) async {
    switch (command) {
      case 'home':
        fit.onboarded = true;
        fit.goHome();
      case 'connect':
        fit.goConnect();
    }
    return 'ok';
  });
  await app.main();
}
