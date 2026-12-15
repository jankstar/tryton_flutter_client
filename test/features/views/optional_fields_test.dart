import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/core/xml/form_xml_parser.dart';
import 'package:tryton_flutter_client/core/xml/view_definition.dart';
import 'package:tryton_flutter_client/features/views/tree_view.dart';

/// `set_optional` of trytond 8.2 (MIGRATION-8.2 M3, Python 8.2
/// `ViewTree.save_optional`): per field a list with the hidden state of
/// each of its optional columns, in the order of the view.
void main() {
  const fields = {
    'name': {'type': 'char', 'string': 'Name'},
    'date': {'type': 'date', 'string': 'Date'},
    'code': {'type': 'char', 'string': 'Code'},
  };
  List<TreeColumn> columns(String arch) =>
      TreeXmlParser().parse(arch, fields).columns;

  test('one value per optional occurrence, choices by column key', () {
    final cols = columns('<tree>'
        '<field name="name"/>'
        '<field name="date" optional="0"/>'
        '<field name="code" optional="1"/>'
        '<field name="date"/>'
        '<field name="date" optional="1"/>'
        '</tree>');
    expect(optionalFields(cols, const {}), {
      'date': [false, true],
      'code': [true],
    }, reason: 'without a choice the optional of the view');
    expect(optionalFields(cols, const {'date#2': false, 'code#0': false}), {
      'date': [false, false],
      'code': [false],
    }, reason: 'the non-optional date#1 is not counted');
  });

  test('fields without optional and buttons are left out', () {
    final cols = columns('<tree><field name="name"/>'
        '<button name="confirm" string="Confirm"/></tree>');
    expect(optionalFields(cols, const {}), isEmpty);
  });
}
