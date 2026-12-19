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
import 'package:tryton_flutter_client/features/views/wizard_widget.dart';

import 'controls_harness.dart';
import 'form_harness.dart';
import 'text_area_harness.dart';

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
        await _shoot(tester, boundary, '$out/$name-${theme.name}.png');
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    }
  }

  // „Enlarge“ of an x2many table (iPad landscape and portrait)
  for (final (name, size) in [
    ('x2many-enlarged', const Size(1133, 744)),
    ('x2many-enlarged-portrait', const Size(744, 1133)),
  ]) {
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
            const ScreenWidget(
                attributes: ScreenAttributes('test.party',
                    mode: ['form'], resId: 1),
                title: 'Parties'),
            settle: false,
            size: size,
            theme: scale == null
                ? theme.buildThemeData()
                : withTrytonSizes(theme.buildThemeData(), scale),
            boundary: boundary);
        await pumpFrames(tester, 40);
        await _shoot(tester, boundary, '$out/$name-before-${theme.name}.png');
        await tester.tap(find.byKey(const ValueKey('x2m-enlarge')).first);
        await pumpFrames(tester, 20);
        await _shoot(tester, boundary, '$out/$name-${theme.name}.png');
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    }
  }

  // multi-line text fields: the wizard dialog and a form
  for (final theme in [
    AppTheme.polarFox,
    AppTheme.blueOcean,
    AppTheme.blackMamba,
  ]) {
    for (final name in [
      'wizard-text',
      'form-text',
      'form-text-long',
      'form-text-notebook',
      'form-text-enlarged',
    ]) {
      testWidgets('screenshot $name ${theme.name}', (tester) async {
        if (out == null) {
          markTestSkipped('SCREENSHOT_DIR not set');
          return;
        }
        await tester.runAsync(_loadFonts);
        final boundary = GlobalKey();
        final wizard = textWizard();
        // like a payment file: short texts, two long ones in a notebook
        const notebook = '<form col="4">'
            '<label name="name"/><field name="name"/>'
            '<label name="partner"/><field name="partner"/>'
            '<label name="note"/><field name="note" colspan="3" height="60"/>'
            '<notebook colspan="4"><page string="File" id="file">'
            '<label name="name"/><field name="name"/>'
            '<separator string="Payment IDs" colspan="2"/>'
            '<separator string="End to End IDs" colspan="2"/>'
            '<field name="translated" colspan="2" height="80"/>'
            '<field name="comment" colspan="2" height="80"/>'
            '</page></notebook></form>';
        final rpc = name == 'form-text-notebook' ||
                name == 'form-text-enlarged'
            ? textForm(notebook, lines: 40)
            : textForm('<form col="4">'
            '<label name="name"/><field name="name"/>'
            '<label name="partner"/><field name="partner"/>'
            '<label name="comment"/><field name="comment" colspan="3"/>'
            '${name == 'form-text-long' ? '<label name="note"/><field name="note" colspan="3" height="500"/>' : ''}'
            '</form>');
        await pumpApp(
            tester,
            rpc,
            name != 'wizard-text'
                ? const ScreenWidget(
                    attributes: ScreenAttributes('test.form',
                        mode: ['form'], resId: 1),
                    title: 'Form')
                : Builder(
                    builder: (context) => TextButton(
                        onPressed: () => runWizardDialog(context, wizard),
                        child: const Text('Start'))),
            settle: false,
            size: const Size(1000, 700),
            theme: theme.buildThemeData(),
            boundary: boundary);
        if (name == 'wizard-text') await tester.tap(find.text('Start'));
        await pumpFrames(tester, 40);
        if (name == 'form-text-enlarged') {
          await tester.tap(find.byKey(const ValueKey('text-enlarge')).last);
          await pumpFrames(tester, 20);
        }
        await _shoot(tester, boundary, '$out/$name-${theme.name}.png');
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    }
  }
}

Future<void> _shoot(
        WidgetTester tester, GlobalKey boundary, String path) =>
    tester.runAsync(() async {
      final render = boundary.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image = await render.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(path).parent.createSync(recursive: true);
      File(path).writeAsBytesSync(png!.buffer.asUint8List());
    });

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
