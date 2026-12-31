import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/config/config_storage.dart';
import 'package:tryton_flutter_client/core/config/tryton_config.dart';

/// Every test starts with empty configuration files in memory – the
/// user's `~/.config/tryton` is never touched.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() => TrytonConfig.instance = TrytonConfig(MemoryConfigStorage()));
  await testMain();
}
