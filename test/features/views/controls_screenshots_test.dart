import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/screen/screen.dart';
import 'package:tryton_flutter_client/core/theme/app_theme.dart';
import 'package:tryton_flutter_client/core/theme/tryton_sizes.dart';
import 'package:tryton_flutter_client/core/theme/ui_scale.dart';
import 'package:tryton_flutter_client/features/views/screen_widget.dart';

import 'controls_harness.dart';
import 'form_harness.dart';

/// Screenshots of a party-like form (fields, many2one, notebook, x2many)
/// and list on the fake server, with real fonts, to compare the look
/// pixel by pixel (e.g. the control sizes before and after a change):
///
///     SCREENSHOT_DIR=/tmp/shots flutter test test/features/views/controls_screenshots_test.dart
///
/// `SCREENSHOT_SCALE` is the size of the controls (a [UiScale] name, e.g.
/// `large`; default: none, the theme without [TrytonSizes]). Without
/// `SCREENSHOT_DIR` the test does nothing.
void main() {
  final out = Platform.environment['SCREENSHOT_DIR'];
  final scaleName = Platform.environment['SCREENSHOT_SCALE'];
  final scale = UiScale.values.where((s) => s.name == scaleName).firstOrNull;

  final shots = [
    ('party', const ScreenAttributes('test.party', mode: ['form'], resId: 1),
        const Size(1040, 900)),
    ('parties-list',
        const ScreenAttributes('test.party', mode: ['tree', 'form']),
        const Size(1040, 600)),
    ('party-narrow', const ScreenAttributes('test.party', mode: ['form'], resId: 1),
        const Size(420, 1300)),
  ];

  for (final (name, attributes, size) in shots) {
    for (final theme in [AppTheme.polarFox, AppTheme.blueOcean]) {
      testWidgets('screenshot $name ${theme.name}', (tester) async {
        if (out == null) {
          markTestSkipped('SCREENSHOT_DIR not set');
          return;
        }
        await tester.runAsync(_loadFonts);
        final boundary = GlobalKey();
        await pumpApp(
            tester,
            controlsServer(),
            RepaintBoundary(
                key: boundary,
                child: ScreenWidget(attributes: attributes, title: 'Parties')),
            settle: false,
            size: size,
            theme: scale == null
                ? theme.buildThemeData()
                : withTrytonSizes(theme.buildThemeData(), scale));
        await pumpFrames(tester, 40);
        if (name == 'parties-list') {
          // a selected row and a sorted column
          await tester.tap(find.text('Party 2'));
          await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 10));
          await pumpFrames(tester, 10);
        }
        await tester.runAsync(() async {
          final render = boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await render.toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          Directory(out).createSync(recursive: true);
          File('$out/$name-${theme.name}.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        });
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    }
  }
}

/// Real fonts (Roboto, the Material icons of the Flutter SDK, Lato of the
/// app) instead of the test font.
Future<void> _loadFonts() async {
  final sdk = Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final dir = '$sdk/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, Iterable<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File('$dir/$f');
      if (!file.existsSync()) continue;
      loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }

  await load('Roboto', [
    for (final f in Directory(dir).listSync())
      if (f.path.split('/').last.startsWith('Roboto-')) f.path.split('/').last
  ]);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
  final lato = FontLoader('Lato');
  for (final f in Directory('assets/fonts').listSync()) {
    if (f.path.endsWith('.ttf')) {
      lato.addFont(
          Future.value(ByteData.sublistView(File(f.path).readAsBytesSync())));
    }
  }
  await lato.load();
}
