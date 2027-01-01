import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/config_init.dart';
import 'features/notifications/notifications.dart' show rootMessengerKey;
import 'shared/errors/display_errors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installDisplayErrors(rootMessengerKey);
  registerAppLicenses();
  await initTrytonConfig();
  runApp(const ProviderScope(child: TrytonFlutterClientApp()));
}

/// The licences of the app's own content for `showLicensePage` ("About"
/// → third-party licences): this client (COPYRIGHT), the Lato font (OFL)
/// and Tryton's icons (Apache 2.0).
void registerAppLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (package, asset) in const [
      ('tryton_flutter_client', 'COPYRIGHT'),
      ('Lato font', 'assets/fonts/Lato-OFL.txt'),
      ('Tryton icons', 'assets/icons/tryton/LICENSE'),
    ]) {
      yield LicenseEntryWithLineBreaks(
          [package], await rootBundle.loadString(asset));
    }
  });
}
