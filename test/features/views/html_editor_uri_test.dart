import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/features/views/record_field_widgets.dart';

/// widget="html" (spec 9.2.4): the editor URL like the Python client
/// `form_gtk/url.py` `HTMLButton.uri` – since trytond 8.2 the route is
/// `/<db>/r/base/html/…` (MIGRATION-8.2 M2; `ir/html` answers 405).
void main() {
  test('editor URL of the router base with language and title', () {
    final uri = RecordHtmlButton.htmlEditorUri(
      'http://localhost:8000',
      'tryton',
      'party.party',
      7,
      'description',
      'de',
      'Tryton Flutter Client 8.2',
    );
    expect(
      uri.toString(),
      'http://localhost:8000/tryton/r/base/html/party.party/7/description'
      '?language=de&title=Tryton+Flutter+Client+8.2',
    );
  });

  test('a path of the base (reverse proxy) and the database are kept', () {
    final uri = RecordHtmlButton.htmlEditorUri(
      'https://erp.example.com/t/',
      'my db',
      'm',
      1,
      'f',
      'en',
      'x',
    );
    expect(uri!.path, '/t/my%20db/r/base/html/m/1/f');
    expect(uri.toString(), isNot(contains('/ir/html/')));
  });

  test('no URL for an unsaved record', () {
    expect(
      RecordHtmlButton.htmlEditorUri(
        'http://localhost:8000/',
        'tryton',
        'm',
        -1,
        'f',
        'en',
        'x',
      ),
      isNull,
    );
  });
}
