import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/features/views/record_field_widgets.dart';

void main() {
  List<Object?> sorted(List<Object?> values) =>
      [...values]..sort(compareDictSequence);

  test('numbers sort numerically, null counts as 0', () {
    expect(sorted([10, null, 2]), [null, 2, 10]);
  });

  test('key names (schema without sequence) sort by name', () {
    // account.statement.origin information: get_keys sends the name.
    expect(sorted(['remittance', 'amount', 'date']),
        ['amount', 'date', 'remittance']);
  });

  test('mixed values do not throw, numbers first', () {
    expect(sorted(['b', 3, 'a', 1]), [1, 3, 'a', 'b']);
  });
}
