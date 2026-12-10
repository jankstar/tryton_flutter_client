// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'form_harness.dart';
import 'text_area_harness.dart';

/// A label and a text in a horizontal box (`col="-1"`).
void main() {
  for (final (name, arch) in [
    ('label and text', '<form><group id="g" col="-1" colspan="4">'
        '<label name="comment"/><field name="comment"/></group></form>'),
    ('label and text, half width', '<form><group id="g" col="-1" colspan="2">'
        '<label name="comment"/><field name="comment"/></group>'
        '<label name="name"/><field name="name"/></form>'),
    ('text and char', '<form><group id="g" col="-1" colspan="4">'
        '<label name="name"/><field name="name"/>'
        '<field name="comment"/><label name="note"/><field name="note"/>'
        '</group></form>'),
    ('rich text', '<form><group id="g" col="-1" colspan="4">'
        '<label name="rich"/><field name="rich" widget="richtext"/>'
        '</group></form>'),
    ('text alone', '<form><group id="g" col="-1" colspan="4">'
        '<field name="comment"/></group></form>'),
    ('translated', '<form><group id="g" col="-1" colspan="4">'
        '<label name="translated"/><field name="translated"/></group></form>'),
    ('nested, titled', '<form><group id="o" col="2" colspan="4" string="T">'
        '<group id="g" col="-1" colspan="2"><label name="comment"/>'
        '<field name="comment"/></group></group></form>'),
    ('as root', '<form col="-1"><label name="comment"/>'
        '<field name="comment"/></form>'),
    ('page', '<form><notebook><page string="P" id="p" col="-1">'
        '<label name="comment"/><field name="comment"/></page></notebook>'
        '</form>'),
  ]) {
    testWidgets(name, (tester) async {
      await pumpForm(tester, textForm(arch), model: 'test.form', recordId: 1);
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  }

  testWidgets('the text takes the rest of the line beside its label',
      (tester) async {
    await pumpForm(
        tester,
        textForm('<form><group id="g" col="-1" colspan="4">'
            '<label name="comment"/><field name="comment"/></group></form>',
            lines: 2),
        model: 'test.form',
        recordId: 1);
    final label = tester.getRect(find.text('Comment:'));
    final field = tester.getRect(find.byType(TextField));
    expect(field.left - label.right, inInclusiveRange(0, 20));
    expect(field.right, greaterThan(1300));
    expect(field.height, 100);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('no overflow at any width', (tester) async {
    await pumpForm(
        tester,
        textForm('<form><group id="g" col="-1" colspan="2">'
            '<label name="comment"/><field name="comment"/></group>'
            '<group id="h" col="-1" colspan="2"><label name="name"/>'
            '<field name="name"/><label name="rich"/>'
            '<field name="rich" widget="richtext"/>'
            '<label name="translated"/><field name="translated"/></group>'
            '</form>'),
        model: 'test.form',
        recordId: 1);
    for (var width = 1400.0; width >= 320; width -= 20) {
      tester.view.physicalSize = Size(width, 800);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'width $width');
    }
    await tester.pumpAndSettle();
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
