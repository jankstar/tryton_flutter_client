// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryton_flutter_client/l10n/app_localizations.dart';

/// M14: singular and plural of the resource counters like Python 8.2
/// `ngettext(..., max(count, 1))` – 0 takes the singular.
void main() {
  test('attachments and notes: singular for 0 and 1, plural above', () {
    final en = lookupAppLocalizations(const Locale('en'));
    expect(en.attachmentCount(0), 'Attachment (0)');
    expect(en.attachmentCount(1), 'Attachment (1)');
    expect(en.attachmentCount(3), 'Attachments (3)');
    expect(en.noteCount(0, 0), 'Note (0/0)');
    expect(en.noteCount(1, 1), 'Note (1/1)');
    expect(en.noteCount(1, 4), 'Notes (1/4)');
    final de = lookupAppLocalizations(const Locale('de'));
    expect(de.attachmentCount(1), 'Anhang (1)');
    expect(de.attachmentCount(2), 'Anhänge (2)');
    expect(de.noteCount(0, 2), 'Notizen (0/2)');
  });

  test('Polish and Russian: few and many', () {
    final ru = lookupAppLocalizations(const Locale('ru'));
    expect(ru.attachmentCount(0), 'Вложение (0)');
    expect(ru.attachmentCount(1), 'Вложение (1)');
    expect(ru.attachmentCount(3), 'Вложения (3)');
    expect(ru.attachmentCount(5), 'Вложений (5)');
    expect(ru.attachmentCount(21), 'Вложение (21)');
    final pl = lookupAppLocalizations(const Locale('pl'));
    expect(pl.noteCount(0, 1), 'Notatka (0/1)');
    expect(pl.noteCount(0, 2), 'Notatki (0/2)');
    expect(pl.noteCount(0, 5), 'Notatek (0/5)');
  });
}
