// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Tryton Flutter Client';

  @override
  String get appSubtitle => 'Tryton ERP-Client';

  @override
  String get username => 'Benutzername';

  @override
  String get password => 'Passwort';

  @override
  String get database => 'Datenbank';

  @override
  String get serverUrl => 'Server-URL';

  @override
  String get required => 'Erforderlich';

  @override
  String get signIn => 'Anmelden';

  @override
  String get signOut => 'Abmelden';

  @override
  String get loadDatabases => 'Datenbanken laden';

  @override
  String get additionalInputRequired => 'Zusätzliche Eingabe erforderlich';

  @override
  String get reloadMenu => 'Menü neu laden';

  @override
  String get noMenuEntriesFound => 'Keine Menüeinträge gefunden.';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String get error => 'Fehler';

  @override
  String get search => 'Suche…';

  @override
  String selected(int count) {
    return '$count ausgewählt';
  }

  @override
  String get deleteRecords => 'Datensätze löschen';

  @override
  String reallyDeleteRecords(int count) {
    return 'Möchten Sie diese $count Datensätze wirklich löschen?';
  }

  @override
  String get noRecordsFound => 'Keine Datensätze gefunden.';

  @override
  String get createNew => 'Neu erstellen';

  @override
  String get attachments => 'Anhänge';

  @override
  String get duplicate => 'Duplizieren';

  @override
  String get openEdit => 'Öffnen / Bearbeiten';

  @override
  String get reload => 'Neu laden';

  @override
  String get delete => 'Löschen';

  @override
  String get moreActions => 'Weitere Aktionen';

  @override
  String get launchActions => 'Aktion ausführen';

  @override
  String get relatedRecords => 'Datensätze einer Beziehung öffnen';

  @override
  String get reports => 'Berichte';

  @override
  String get email => 'E-Mail';

  @override
  String get save => 'Speichern';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get recordCreated => 'Datensatz erstellt.';

  @override
  String get saved => 'Gespeichert.';

  @override
  String get deleteRecord => 'Datensatz löschen';

  @override
  String get reallyDelete => 'Möchten Sie diesen Datensatz wirklich löschen?';

  @override
  String get add => 'Hinzufügen';

  @override
  String get noEntries => 'Keine Einträge.';

  @override
  String get apply => 'Anwenden';

  @override
  String get openRecord => 'Datensatz öffnen';

  @override
  String get clearField => 'Feld löschen';

  @override
  String get searchRecord => 'Datensatz suchen';

  @override
  String entries(int count) {
    return '$count Einträge';
  }

  @override
  String get generatingReport => 'Bericht wird erstellt…';

  @override
  String reportGenerated(String name, String format) {
    return 'Bericht \"$name\" ($format) erstellt.';
  }

  @override
  String actionNotSupported(String name, String type) {
    return '\"$name\" ($type) wird noch nicht unterstützt.';
  }

  @override
  String executingButton(String name) {
    return 'Schaltfläche \"$name\" wird ausgeführt…';
  }

  @override
  String get language => 'Sprache';

  @override
  String get sessionExpired => 'Sitzung abgelaufen';

  @override
  String get preferences => 'Einstellungen';

  @override
  String get help => 'Hilfe';

  @override
  String get collapse => 'Zuklappen';

  @override
  String get expand => 'Aufklappen';

  @override
  String get openInForm => 'Im Formular öffnen';

  @override
  String get undelete => 'Löschung rückgängig machen';

  @override
  String get switchToForm => 'Zum Formular wechseln';

  @override
  String get switchView => 'Ansicht wechseln';

  @override
  String get close => 'Schließen';

  @override
  String get boolYes => 'Ja';

  @override
  String get boolNo => 'Nein';

  @override
  String get clearSearch => 'Leeren';

  @override
  String get previousRecord => 'Vorheriger';

  @override
  String get nextRecord => 'Nächster';

  @override
  String get viewLogs => 'Protokoll anzeigen';

  @override
  String get note => 'Notiz';

  @override
  String get wizard => 'Assistent';

  @override
  String versionMismatch(String server, String client) {
    return 'Inkompatible Serverversion. Server $server, Client $client.';
  }

  @override
  String get recordModified =>
      'Datensatz geändert.\nSoll der Datensatz gespeichert werden?';

  @override
  String get yes => 'Ja';

  @override
  String get no => 'Nein';

  @override
  String get concurrencyWarning => 'Aktualisierungskonflikt';

  @override
  String get concurrencyMessage =>
      'Dieser Datensatz wurde anderweitig geändert, während Sie ihn bearbeitet haben.';

  @override
  String get compare => 'Vergleichen';

  @override
  String get writeAnyway => 'Überschreiben';

  @override
  String get concurrencyException => 'Aktualisierungskonflikt';

  @override
  String compareTabTitle(String name) {
    return 'Vergleichen: $name';
  }

  @override
  String get fieldNotSupported => 'Wird noch nicht unterstützt';

  @override
  String get ok => 'OK';

  @override
  String get alwaysIgnore => 'Immer ignorieren';

  @override
  String get applicationError => 'Anwendungsfehler';

  @override
  String get details => 'Details';

  @override
  String httpError(int code, String text) {
    return 'Fehler: „[$code] $text“. Bitte später erneut versuchen.';
  }

  @override
  String networkError(String details) {
    return 'Server nicht erreichbar. $details';
  }

  @override
  String invalidRequired(String field) {
    return 'In Feld „$field“ ist ein Eintrag erforderlich.';
  }

  @override
  String invalidDomain(String field) {
    return '„$field“ liegt nicht im gültigen Wertebereich (Domain).';
  }

  @override
  String invalidChildren(String field) {
    return 'Die Werte von „$field“ sind ungültig.';
  }

  @override
  String get invalidRecordTitle => 'Datensatz nicht gültig';

  @override
  String get selectAction => 'Aktion wählen';

  @override
  String get noActionDefined => 'Keine Aktion definiert.';

  @override
  String get preValidation => 'Vorvalidierung';

  @override
  String buttonClickedBy(String users) {
    return 'Von: $users';
  }

  @override
  String get discardChanges => 'Änderungen verwerfen';

  @override
  String get saveAndNew => 'Speichern und Neu';

  @override
  String get addAndNew => 'Hinzufügen und Neu';

  @override
  String get applyChanges => 'Änderungen anwenden';

  @override
  String get find => 'Suchen';

  @override
  String get remove => 'Entfernen';

  @override
  String get searchMenu => 'Suche…';

  @override
  String get createMenu => 'Erstellen…';

  @override
  String searchTitle(String title) {
    return 'Suche $title';
  }

  @override
  String createNamed(String name) {
    return 'Erstelle „$name“ …';
  }

  @override
  String get revisions => 'Revisionen…';

  @override
  String get currentRevision => 'Aktuell';

  @override
  String get selectRevision => 'Revision auswählen';

  @override
  String get filters => 'Filter';

  @override
  String get bookmarkFilter => 'Diesen Filter als Lesezeichen hinzufügen';

  @override
  String get removeBookmark => 'Dieses Lesezeichen entfernen';

  @override
  String get bookmarks => 'Lesezeichen';

  @override
  String get bookmarkName => 'Lesezeichenname:';

  @override
  String get showInactive => 'Inaktive Datensätze anzeigen';

  @override
  String get showActive => 'Aktive Datensätze anzeigen';

  @override
  String get fieldId => 'ID';

  @override
  String get createdBy => 'Erstellt von';

  @override
  String get createdAt => 'Erstellt am';

  @override
  String get modifiedBy => 'Zuletzt verändert von';

  @override
  String get modifiedAt => 'Zuletzt verändert am';

  @override
  String get rangeFrom => 'Von';

  @override
  String get rangeTo => 'Bis';

  @override
  String get favorites => 'Favoriten';

  @override
  String get addToFavorites => 'Zu Favoriten hinzufügen';

  @override
  String get removeFromFavorites => 'Aus Favoriten entfernen';

  @override
  String get noFavorites =>
      'Menüeinträge markieren um sie zu den Favoriten hinzuzufügen';

  @override
  String get globalSearch => 'Globale Suche';

  @override
  String get selectMenuEntry => 'Wähle einen Menüeintrag';

  @override
  String get selectColor => 'Eine Farbe auswählen';

  @override
  String get addValue => 'Wert hinzufügen';

  @override
  String get translate => 'Übersetzen';

  @override
  String get saveBeforeTranslate =>
      'Der Datensatz muss gespeichert werden, bevor eine Übersetzung hinzugefügt werden kann.';

  @override
  String get noOtherLanguage => 'Keine weitere Sprache verfügbar.';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get fuzzy => 'Unscharf';

  @override
  String get columns => 'Spalten';

  @override
  String get resetColumnWidths => 'Spaltenbreiten zurücksetzen';

  @override
  String get copySelectedRows => 'Ausgewählte Zeilen kopieren';

  @override
  String get notifications => 'Benachrichtigungen';

  @override
  String get noNotifications => 'Derzeit keine Benachrichtigungen';

  @override
  String get allNotifications => 'Alle Benachrichtigungen …';

  @override
  String get closeAllTabsQuestion =>
      'Für diese Aktion müssen alle Tabs geschlossen werden.\nMöchten Sie fortfahren?';

  @override
  String get editUserPreferences => 'Benutzereinstellungen bearbeiten';

  @override
  String get saveAs => 'Speichern unter …';

  @override
  String get selectFile => 'Auswählen …';

  @override
  String get heicNotConvertible =>
      'Das HEIC-Bild kann auf diesem Gerät nicht in JPEG umgewandelt werden. Bitte wählen Sie ein JPEG- oder PNG-Bild.';

  @override
  String get clear => 'Leeren';

  @override
  String get openFile => 'Öffnen …';

  @override
  String attachmentsOf(Object name) {
    return 'Anhänge ($name)';
  }

  @override
  String notesOf(Object name) {
    return 'Notizen ($name)';
  }

  @override
  String logsOf(Object name) {
    return 'Logs ($name)';
  }

  @override
  String attachmentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Anhänge ($count)',
      one: 'Anhang ($count)',
      zero: 'Anhang ($count)',
    );
    return '$_temp0';
  }

  @override
  String noteCount(int unread, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Notizen ($unread/$total)',
      one: 'Notiz ($unread/$total)',
      zero: 'Notiz ($unread/$total)',
    );
    return '$_temp0';
  }

  @override
  String get addFiles => 'Hinzufügen …';

  @override
  String get manage => 'Verwalten …';

  @override
  String get logModel => 'Modell';

  @override
  String get logModule => 'Modul';

  @override
  String get logXmlId => 'XML-ID';

  @override
  String get logCreatedBy => 'Erstellt von';

  @override
  String get logCreatedAt => 'Erstellt am';

  @override
  String get logModifiedBy => 'Zuletzt verändert von';

  @override
  String get logModifiedAt => 'Zuletzt verändert am';

  @override
  String get exportData => 'Daten exportieren …';

  @override
  String get importData => 'Daten importieren …';

  @override
  String csvExportTitle(Object name) {
    return 'CSV-Export: $name';
  }

  @override
  String csvImportTitle(Object name) {
    return 'CSV-Import: $name';
  }

  @override
  String get csvAllFields => 'Alle Felder';

  @override
  String get csvFieldsSelected => 'Ausgewählte Felder';

  @override
  String get csvRemoveAll => 'Leeren';

  @override
  String get csvParameters => 'CSV-Parameter';

  @override
  String get csvDelimiter => 'Feldtrenner';

  @override
  String get csvQuoteChar => 'Anführungszeichen';

  @override
  String get csvEncoding => 'Zeichenkodierung';

  @override
  String get csvLocaleFormat => 'Lokales Format verwenden';

  @override
  String get csvAddFieldNames => 'Feldnamen hinzufügen';

  @override
  String get csvListedRecords => 'Angezeigte Datensätze';

  @override
  String get csvSelectedRecords => 'Ausgewählte Datensätze';

  @override
  String get csvIgnoreSearchLimit => 'Suchlimit ignorieren';

  @override
  String get csvPredefinedExports => 'Vordefinierte Exporte';

  @override
  String get csvSaveExport => 'Exportkonfiguration speichern';

  @override
  String get csvDeleteExport => 'Exportkonfiguration löschen';

  @override
  String get csvExportName => 'Wie soll der Name des Exports lauten?';

  @override
  String csvOverrideExport(Object name) {
    return 'Definition von „$name“ überschreiben?';
  }

  @override
  String csvRecordsSaved(Object count) {
    return 'Gespeicherte Datensätze: $count';
  }

  @override
  String get csvExportFailed => 'Export fehlgeschlagen';

  @override
  String get csvFileToImport => 'Importdatei';

  @override
  String get csvLinesToSkip => 'Zu überspringende Zeilen';

  @override
  String get csvAutoDetect => 'Automatische Erkennung';

  @override
  String get csvImport => 'Import';

  @override
  String get csvSelectImportFile =>
      'Es muss zuerst eine Importdatei ausgewählt werden.';

  @override
  String csvUnknownHeader(Object name) {
    return 'Unbekannte Spaltenüberschrift „$name“';
  }

  @override
  String get csvDetectionFailed => 'Lesen der Datei fehlgeschlagen';

  @override
  String csvRecordsImported(Object count) {
    return 'Importierte Datensätze: $count';
  }

  @override
  String get csvImportFailed => 'Import fehlgeschlagen';

  @override
  String csvFieldString(Object name) {
    return '$name (Text)';
  }

  @override
  String csvFieldModelName(Object name) {
    return '$name (Bezeichnung des Modells)';
  }

  @override
  String csvFieldRecordName(Object name) {
    return '$name/Bezeichnung des Datensatzes';
  }

  @override
  String get open => 'Öffnen';

  @override
  String get recordMenu => 'Datensatz-Menü';

  @override
  String get menuSwitchView => 'Ansicht wechseln';

  @override
  String get menuPrevious => 'Vorheriger';

  @override
  String get menuNext => 'Nächster';

  @override
  String get menuSearch => 'Suche';

  @override
  String get menuNew => 'Neu';

  @override
  String get menuSave => 'Speichern';

  @override
  String get menuReload => 'Neu laden/Rückgängig';

  @override
  String get menuDuplicate => 'Duplizieren';

  @override
  String get menuDelete => 'Löschen …';

  @override
  String get menuLogs => 'Logs anzeigen …';

  @override
  String get menuRevisions => 'Revisionen anzeigen …';

  @override
  String get menuAttachments => 'Anhänge …';

  @override
  String get menuNotes => 'Notizen …';

  @override
  String get menuActions => 'Aktionen …';

  @override
  String get menuRelate => 'Beziehungen …';

  @override
  String get menuReport => 'Berichte …';

  @override
  String get menuEmail => 'E-Mail …';

  @override
  String get menuCloseTab => 'Tab schließen';

  @override
  String get keyboardShortcuts => 'Tastenkombinationen';

  @override
  String get shortcutsGlobal => 'Global';

  @override
  String get shortcutsForm => 'Formular';

  @override
  String get shortcutsRelation => 'Beziehungsfelder';

  @override
  String get shortcutsList => 'Listenfelder';

  @override
  String get shortcutsDate => 'Datumsfelder';

  @override
  String get shortcutSearchMenu => 'Menü durchsuchen';

  @override
  String get shortcutToggleMenu => 'Menü ein-/ausblenden';

  @override
  String get shortcutPreviousTab => 'Vorheriger Tab';

  @override
  String get shortcutNextTab => 'Nächster Tab';

  @override
  String get shortcutQuit => 'Beenden';

  @override
  String get shortcutRelationNew => 'Neue Beziehung erstellen';

  @override
  String get shortcutRelationOpen => 'Beziehung suchen/öffnen';

  @override
  String get shortcutListSwitch => 'Ansicht wechseln';

  @override
  String get shortcutListNew => 'Neue Zeile erstellen/auswählen';

  @override
  String get shortcutListOpen => 'Beziehung öffnen';

  @override
  String get shortcutListDelete => 'Zeile zum Löschen/Entfernen markieren';

  @override
  String get shortcutListRemove => 'Zeile zum Entfernen markieren';

  @override
  String get shortcutListUndelete => 'Löschmarkierung für Zeile aufheben';

  @override
  String get shortcutDateToday => 'Heute';

  @override
  String get shortcutDateAdd =>
      'Sekunde/Minute/Stunde/Tag/Woche/Monat/Jahr addieren';

  @override
  String get shortcutDateSubtract =>
      'Sekunde/Minute/Stunde/Tag/Woche/Monat/Jahr abziehen';

  @override
  String get keyDelete => 'Entf';

  @override
  String get keyInsert => 'Einfg';

  @override
  String get ctxCopy => 'Kopieren';

  @override
  String get ctxCopyRow => 'Zeile kopieren';

  @override
  String get ctxCopyRows => 'Zeilen kopieren';

  @override
  String get ctxCopyColumn => 'Spalte kopieren';

  @override
  String get ctxPasteRows => 'Zeilen einfügen';

  @override
  String get ctxEdit => 'Bearbeiten …';

  @override
  String get ctxPrint => 'Drucken …';

  @override
  String get x2mCreate => 'Neuen Datensatz erstellen';

  @override
  String get x2mDelete => 'Ausgewählte Datensätze löschen';

  @override
  String get x2mAdd => 'Bestehenden Datensatz hinzufügen';

  @override
  String get x2mRemove => 'Verknüpfung zum ausgewählten Datensatz entfernen';

  @override
  String get x2mRemoveAction => 'Entfernen';

  @override
  String x2mToAdd(String name) {
    return '$name hinzuzufügen';
  }

  @override
  String x2mToRemove(String name) {
    return '$name zu entfernen';
  }

  @override
  String x2mToDelete(String name) {
    return '$name zu löschen';
  }

  @override
  String get x2mUndelete =>
      'Löschung der ausgewählten Datensätze rückgängig machen';

  @override
  String get x2mRestore => 'Ausgewählten Datensatz wiederherstellen';

  @override
  String get x2mSwitch => 'Ansicht wechseln';

  @override
  String get x2mPrevious => 'Vorheriger';

  @override
  String get x2mNext => 'Nächster';

  @override
  String get x2mMore => 'Mehr';

  @override
  String get reportBug => 'Fehler melden';

  @override
  String get selectionTitle => 'Auswahl';

  @override
  String get yourSelection => 'Ihre Auswahl:';

  @override
  String emailTitle(Object name) {
    return 'E-Mail $name';
  }

  @override
  String get emailTo => 'An';

  @override
  String get emailCc => 'Cc';

  @override
  String get emailBcc => 'Bcc';

  @override
  String get emailSubject => 'Betreff';

  @override
  String get emailBody => 'Text';

  @override
  String get emailReports => 'Berichte';

  @override
  String get emailAttachments => 'Anhänge';

  @override
  String get emailFiles => 'Dateien';

  @override
  String get emailAddFile => 'Datei auswählen';

  @override
  String get emailRemoveFile => 'Datei entfernen';

  @override
  String get emailSend => 'Senden';

  @override
  String get emailTemplate => 'Vorlage';

  @override
  String get emailSent => 'E-Mail gesendet.';

  @override
  String get attachmentPreview => 'Anhang-Vorschau';

  @override
  String get noAttachment => 'Kein Anhang.';

  @override
  String get profile => 'Profil';

  @override
  String get editProfiles => 'Profile bearbeiten…';

  @override
  String get profiles => 'Profile';

  @override
  String get profileName => 'Profilname';

  @override
  String get newProfile => 'Neues Profil hinzufügen';

  @override
  String get deleteProfile => 'Profil löschen';

  @override
  String get renameProfile => 'Umbenennen';

  @override
  String get profileNameTaken => 'Dieser Profilname ist schon vergeben.';

  @override
  String get incompatibleServer => 'Inkompatible Serverversion.';

  @override
  String get couldNotConnect => 'Verbindung zum Server nicht möglich.';

  @override
  String get copyUrl => 'URL kopieren';

  @override
  String get urlCopied => 'URL kopiert.';

  @override
  String get openTrytonUrl => 'Tryton-URL öffnen';

  @override
  String urlOtherProfile(Object target, Object profile) {
    return 'Die URL gehört zu $target. Mit Profil „$profile“ anmelden?';
  }

  @override
  String urlNoProfile(Object target) {
    return 'Die URL gehört zu $target; dafür gibt es kein Profil. Abmelden und dort anmelden?';
  }

  @override
  String get chat => 'Chat';

  @override
  String get chatInternal => 'Nur intern versenden';

  @override
  String get chatInternalTag => 'intern';

  @override
  String get chatFollowers => 'Follower anzeigen';

  @override
  String get chatSubscribe => 'Abonnieren';

  @override
  String get chatUnsubscribe => 'Abbestellen';

  @override
  String get chatAddFollower => 'Follower hinzufügen';

  @override
  String chatUnsubscribeQuestion(Object name) {
    return 'Möchten Sie „$name“ wirklich von diesem Channel abbestellen?';
  }

  @override
  String get chatEmpty => 'Noch keine Nachrichten.';

  @override
  String get calendarToday => 'Heute';

  @override
  String get calendarMonth => 'Monat';

  @override
  String get calendarWeek => 'Woche';

  @override
  String get calendarDay => 'Tag';

  @override
  String get scanCode => 'Scannen';

  @override
  String get codeScanner => 'Barcode Scanner';

  @override
  String get scanCodeHint => 'Code';

  @override
  String get scanCodeSound => 'Ton';

  @override
  String get scanCodeCamera => 'Kamera';

  @override
  String get scanCodeNoCamera =>
      'Keine Kamera verfügbar – Code eingeben oder mit dem Hand-Scanner erfassen.';

  @override
  String get allTabs => 'Alle Tabs';

  @override
  String get allPages => 'Alle Reiter';

  @override
  String get connectionSecure => 'Verschlüsselte Verbindung (HTTPS)';

  @override
  String get connectionInsecure =>
      'Unverschlüsselte Verbindung (HTTP) – das Passwort wird im Klartext übertragen';

  @override
  String get documentation => 'Dokumentation…';

  @override
  String get aboutMenu => 'Über…';

  @override
  String get aboutVersion => 'Version';

  @override
  String get aboutBasedOn =>
      'Basiert auf dem Tryton-Desktop-Client und SAO – Copyright (C) 2004-2026 Tryton';

  @override
  String get aboutProjectPage => 'Projektseite';

  @override
  String get aboutCredits => 'Credits';

  @override
  String get aboutLicense => 'Lizenz';

  @override
  String get aboutCopyright => 'Copyright';

  @override
  String get aboutThirdParty => 'Lizenzen von Drittanbietern';

  @override
  String get aboutAuthors => 'Autoren dieses Clients';

  @override
  String get aboutOriginalAuthors => 'Autoren des Tryton-Clients (Original)';

  @override
  String get aboutTranslations => 'Übersetzungen';

  @override
  String get aboutNoWarranty =>
      'Für dieses Programm besteht keinerlei Garantie.';

  @override
  String aboutSeeLicense(String license) {
    return 'Weitere Informationen finden Sie in der $license.';
  }

  @override
  String get aboutGplName =>
      'GNU General Public License, Version 3 oder später';

  @override
  String get appDevelopment => 'Entwicklung';

  @override
  String get appPrerelease => 'Testversion';

  @override
  String get loginFailed => 'Falscher Benutzername oder falsches Passwort.';

  @override
  String get tooManyRequests =>
      'Zu viele Anfragen. Bitte versuchen Sie es später erneut.';

  @override
  String get databaseNotFound => 'Datenbank nicht gefunden.';

  @override
  String get serverForbidden => 'Der Server lässt das nicht zu.';

  @override
  String get resetPassword => 'Passwort zurücksetzen';

  @override
  String get resetPasswordTooltip =>
      'E-Mail zum Zurücksetzen des Passworts senden.';

  @override
  String get resetPasswordSent =>
      'Eine Anfrage zum Zurücksetzen Ihres Passworts wurde gesendet.\nBitte überprüfen Sie Ihr Postfach.';

  @override
  String get resetPasswordNeedsUser =>
      'Bitte zuerst Server, Datenbank und Benutzername angeben.';

  @override
  String get openReport => 'Bericht öffnen';

  @override
  String get printReport => 'Bericht drucken';

  @override
  String get aboutTranslationsTryton =>
      'Viele Texte aus den Übersetzungen des Tryton-Projekts';

  @override
  String get demoPasswordHint => 'Demo-Server: Passwort „demo“';

  @override
  String get serverUnreachable =>
      'Server nicht erreichbar. Bitte Serveradresse und Netzwerkverbindung prüfen.';

  @override
  String get certificateNotTrusted =>
      'Keine sichere Verbindung (HTTPS) zum Server: Sein Zertifikat ist nicht vertrauenswürdig, oder der Server bietet kein HTTPS an. Fügen Sie das Zertifikat der Datei ca_certs im Konfigurationsverzeichnis oder den vertrauenswürdigen Zertifikaten des Systems hinzu.';

  @override
  String get connectionLost =>
      'Die Verbindung wurde während der Verarbeitung unterbrochen. Der Server hat die Aktion möglicherweise ausgeführt – bitte die Daten neu laden, bevor Sie es erneut versuchen.';

  @override
  String get waitAbandoned =>
      'Warten auf den Server beendet. Er verarbeitet die Anfrage möglicherweise noch; das Ergebnis ist unbekannt – bitte die Daten neu laden.';

  @override
  String get serverTimeout =>
      'Der Server hat die Anfrage nicht rechtzeitig abgeschlossen (Zeitüberschreitung). Hat der Server sie abgebrochen, wurde nichts geändert; hinter einem Proxy läuft sie möglicherweise noch – bitte die Daten neu laden, bevor Sie es erneut versuchen.';

  @override
  String waitingForServer(String elapsed) {
    return 'Warten auf den Server … $elapsed';
  }

  @override
  String get stopWaiting => 'Nicht mehr warten';

  @override
  String get appearance => 'Darstellung';

  @override
  String get theme => 'Theme';

  @override
  String get menuSize => 'Menügröße';

  @override
  String get menuSizeAuto => 'Automatisch';

  @override
  String get menuSizeSmall => 'Klein';

  @override
  String get menuSizeNormal => 'Normal';

  @override
  String get menuSizeLarge => 'Groß';

  @override
  String get menuSizeXLarge => 'Sehr groß';

  @override
  String get menuSizeHint =>
      'Automatisch: groß auf Tablets und Telefonen, normal auf dem Desktop.';

  @override
  String get controlsSize => 'Größe der Bedienelemente';

  @override
  String get updates => 'Updates';

  @override
  String get updateCheck => 'Nach Updates suchen';

  @override
  String get updateIncludeBeta => 'Testversionen (Beta) einbeziehen';

  @override
  String get updateCheckNow => 'Jetzt prüfen';

  @override
  String get updateNone => 'Kein Update verfügbar';

  @override
  String updateAvailable(String version) {
    return 'Neue Version $version verfügbar';
  }

  @override
  String get updateDownload => 'Herunterladen';

  @override
  String get updateCheckFailed => 'Die Suche nach Updates ist fehlgeschlagen';

  @override
  String get textMore => 'mehr';

  @override
  String get enlarge => 'Vergrößern';

  @override
  String get shrink => 'Verkleinern';

  @override
  String loginWith(String name) {
    return 'Anmelden mit $name';
  }

  @override
  String get loginServiceWaiting => 'Warten auf die Anmeldung im Browser …';

  @override
  String get couldNotGetSession =>
      'Die Session-Anforderung ist fehlgeschlagen.';

  @override
  String loginServicePortInUse(int port) {
    return 'Port $port für den Login-Dienst wird von einem anderen Programm belegt. Wählen Sie in den Profilen einen anderen Port.';
  }

  @override
  String get loginServiceBrowserFailed =>
      'Der Browser konnte nicht geöffnet werden.';

  @override
  String get loginServicePort => 'Port für die Rückleitung des Login-Dienstes';

  @override
  String get loginServicePortInvalid =>
      'Bitte einen Port zwischen 1 und 65535 eingeben.';

  @override
  String get importConfig => 'Zertifikate oder Profile importieren…';

  @override
  String get exportConfig => 'Exportieren…';

  @override
  String get configImportInvalid =>
      'Die Datei enthält weder Zertifikate noch Verbindungsprofile.';

  @override
  String get configWriteFailed => 'Die Datei konnte nicht geschrieben werden.';

  @override
  String trustCertificates(String file, int count) {
    return 'Den Zertifikaten in „$file“ vertrauen ($count neu)? Die App akzeptiert dann jeden Server, der sich damit ausweist. Importieren Sie nur Dateien aus einer vertrauenswürdigen Quelle.';
  }

  @override
  String certificatesImported(int count) {
    return 'Hinzugefügte Zertifikate: $count';
  }

  @override
  String profilesImported(int count) {
    return 'Hinzugefügte Profile: $count. Sie werden mit OK gespeichert.';
  }

  @override
  String get displayError => 'Dieser Teil konnte nicht angezeigt werden.';

  @override
  String get displayErrorNotice =>
      'Ein Teil der Seite konnte nicht angezeigt werden. Öffnen Sie den Tab erneut, falls etwas fehlt.';
}
