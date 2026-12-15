import 'dart:typed_data';

import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/screen/screen.dart';
import 'package:tryton_flutter_client/core/serialization/tryton_serializer.dart';
import 'package:tryton_flutter_client/shared/utils/file_actions.dart';

import 'form_harness.dart';

/// File actions without dialogs: saved/opened files are recorded, [picks]
/// are „chosen“.
class _FakeFiles extends FileActions {
  List<PickedFile> picks = const [];
  final saved = <(String, Uint8List)>[];
  final written = <(String, List<int>)>[];
  final opened = <String>[];

  /// The `filters` of each pick.
  final filters = <String?>[];

  @override
  Future<List<PickedFile>> pick({
    bool multiple = false,
    bool images = false,
    String? filters,
  }) async {
    this.filters.add(filters);
    return picks;
  }

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    saved.add((name, bytes));
    return true;
  }

  @override
  Future<String> writeTemp(String name, List<int> bytes) async {
    written.add((name, bytes));
    return '/tmp/$name';
  }

  @override
  Future<void> open(String path) async => opened.add(path);
}

/// Binary columns of lists (Python list_gtk `Binary`, e.g. the SEPA
/// messages): the size like `common.humanize`, Open/Save As/Select icons.
void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);
  late _FakeFiles files;
  setUp(() => FileActions.instance = files = _FakeFiles());
  tearDown(() => FileActions.instance = FileActions());

  // 4: an empty file (trytond 8.2: size 0; null = no file)
  const sizes = {1: 23900, 2: null, 3: 500, 4: 0};
  const names = {1: 'msg1.xml', 2: null, 3: null, 4: 'empty.txt'};

  FakeFormRpc server({bool editable = false, bool hidden = false}) {
    late final FakeFormRpc rpc;
    return rpc = FakeFormRpc({
      'model.ir.model.list_models': (_) => ['test.msg'],
      'model.ir.model.access.get_access': (p) => {
        for (final m in p[0] as List)
          m: {'read': 1, 'write': 1, 'create': 1, 'delete': 1},
      },
      'model.test.msg.fields_view_get': (p) => p[1] == 'tree'
          ? {
              'type': 'tree',
              'view_id': 10,
              'arch':
                  '<tree${editable ? ' editable="1"' : ''}>'
                  '<field name="name"/>'
                  '<field name="message" filters=".xml,application/pdf"/>'
                  '<field name="doc"/></tree>',
              'fields': {
                'name': {'type': 'char', 'string': 'Name'},
                'message': {
                  'type': 'binary',
                  'string': 'Message',
                  'filename': 'filename',
                  if (hidden)
                    'states':
                        '{"invisible": {"__class__": "Equal", '
                        '"s1": {"__class__": "Eval", "v": "name", "d": ""}, '
                        '"s2": "Msg 1"}}',
                },
                'filename': {'type': 'char', 'string': 'File Name'},
                'doc': {'type': 'binary', 'string': 'Document'},
              },
            }
          : formView('<form><field name="name"/></form>', {
              'name': {'type': 'char', 'string': 'Name'},
            }),
      'model.test.msg.search': (_) => sizes.keys.toList(),
      'model.test.msg.search_count': (_) => sizes.length,
      'model.test.msg.read': (p) {
        final ids = p[0] as List;
        final fields = (p[1] as List).cast<String>();
        final content =
            fields.length == 1 &&
            (fields.single == 'message' || fields.single == 'doc') &&
            rpc.calls.last.context['test.msg.${fields.single}'] != 'size';
        return [
          for (final id in ids)
            {
              'id': id,
              for (final f in fields)
                f: switch (f) {
                  'name' => 'Msg $id',
                  'message' || 'doc' =>
                    content
                        ? TrytonBytes(Uint8List.fromList([id as int, 2, 3]))
                        : sizes[id],
                  'filename' => names[id],
                  '_timestamp' => '1',
                  _ => null,
                },
            },
        ];
      },
      'model.test.msg.write': (_) => null,
      'model.ir.model.search_read': (_) => <dynamic>[],
      'model.ir.model.get_notification': (_) => <String, dynamic>{},
    });
  }

  Finder key(String k) => find.byKey(ValueKey(k));

  Future<FakeFormRpc> pumpList(
    WidgetTester tester, {
    bool editable = false,
    bool hidden = false,
  }) async {
    final rpc = server(editable: editable, hidden: hidden);
    await pumpScreen(
      tester,
      rpc,
      const ScreenAttributes('test.msg', mode: ['tree', 'form']),
      metadata: true,
      preferences: {
        'locale': {
          'decimal_point': ',',
          'thousands_sep': '.',
          'grouping': [3, 0],
        },
      },
    );
    await pumpFrames(tester, 10);
    return rpc;
  }

  bool selected(WidgetTester tester, int row) {
    final material = find
        .ancestor(
          of: find.text('Msg ${row + 1}'),
          matching: find.byType(Material),
        )
        .first;
    return tester
            .widget<Checkbox>(
              find.descendant(of: material, matching: find.byType(Checkbox)),
            )
            .value ==
        true;
  }

  testWidgets('the size like common.humanize, empty without a file', (
    tester,
  ) async {
    await pumpList(tester);
    String size(int id, String col) =>
        tester.widget<Text>(key('binary-size-$id-$col#0')).data!;
    expect(
      size(1, 'message'),
      '23,9kB',
      reason: 'decimal point of the language',
    );
    expect(size(2, 'message'), '');
    expect(size(3, 'message'), '500B');
    expect(find.text('23900'), findsNothing);
    // M9: an empty file is a file (Python 8.2 `size is not None`)
    expect(size(4, 'message'), '0B');
    expect(key('binary-open-4-message#0'), findsOneWidget);
    expect(key('binary-save-4-message#0'), findsOneWidget);
  }, variant: desktop);

  testWidgets('Open only with a filename attribute and a file name; Save As '
      'only with a file; no Select in a non-editable list', (tester) async {
    await pumpList(tester);
    expect(key('binary-open-1-message#0'), findsOneWidget);
    expect(key('binary-open-2-message#0'), findsNothing, reason: 'no file');
    expect(
      key('binary-open-3-message#0'),
      findsNothing,
      reason: 'no file name',
    );
    expect(
      key('binary-open-1-doc#0'),
      findsNothing,
      reason: 'no filename attribute',
    );
    expect(key('binary-save-1-message#0'), findsOneWidget);
    expect(key('binary-save-3-message#0'), findsOneWidget);
    expect(key('binary-save-2-message#0'), findsNothing);
    expect(
      find.byKey(const ValueKey('binary-select-2-message#0')),
      findsNothing,
    );
  }, variant: desktop);

  testWidgets('Save As: the file name of the filename field; only the clicked '
      'record is read; the row is not selected', (tester) async {
    final rpc = await pumpList(tester);
    final before = rpc.named('model.test.msg.read').length;
    await tester.tap(key('binary-save-1-message#0'));
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await pumpFrames(tester, 5);
    expect(files.saved, hasLength(1));
    expect(files.saved.single.$1, 'msg1.xml');
    expect(files.saved.single.$2, [1, 2, 3]);
    final reads = rpc.named('model.test.msg.read').skip(before).toList();
    expect(reads, hasLength(1));
    expect(reads.single.params[0], [1], reason: 'only the clicked record');
    expect(reads.single.params[1], ['message']);
    expect(selected(tester, 0), isFalse);

    // without a filename field value: the column label
    await tester.tap(key('binary-save-3-message#0'));
    await pumpFrames(tester, 5);
    expect(files.saved.last.$1, 'Message');
  }, variant: desktop);

  testWidgets('Open writes a temporary file with the name and opens it; '
      'the row is neither selected nor opened', (tester) async {
    await pumpList(tester);
    await tester.tap(key('binary-open-1-message#0'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(key('binary-open-1-message#0'));
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await pumpFrames(tester, 5);
    expect(files.written.first.$1, 'msg1.xml');
    expect(files.opened.first, '/tmp/msg1.xml');
    expect(selected(tester, 0), isFalse);
    expect(find.text('File Name'), findsNothing, reason: 'no form opened');
  }, variant: desktop);

  testWidgets('Select only in editable lists and without a file', (
    tester,
  ) async {
    await pumpList(tester, editable: true);
    expect(key('binary-select-2-message#0'), findsOneWidget);
    expect(
      key('binary-select-1-message#0'),
      findsNothing,
      reason: 'has a file',
    );
    expect(key('binary-select-4-message#0'), findsNothing,
        reason: 'M9: an empty file is a file');
    files.picks = [
      (name: 'new.xml', bytes: Uint8List.fromList([9, 9, 9, 9])),
    ];
    await tester.tap(key('binary-select-2-message#0'));
    await pumpFrames(tester, 5);
    expect(files.filters.single, '.xml,application/pdf',
        reason: 'M8: the column\'s filters (Python 8.2 _BinarySelect)');
    expect(tester.widget<Text>(key('binary-size-2-message#0')).data, '4B');
    expect(key('binary-save-2-message#0'), findsOneWidget);
    expect(
      key('binary-open-2-message#0'),
      findsOneWidget,
      reason: 'the file name was set',
    );
  }, variant: desktop);

  testWidgets('invisible state hides the cell', (tester) async {
    await pumpList(tester, hidden: true);
    expect(key('binary-size-1-message#0'), findsNothing);
    expect(key('binary-save-1-message#0'), findsNothing);
    expect(key('binary-size-3-message#0'), findsOneWidget);
  }, variant: desktop);
}
