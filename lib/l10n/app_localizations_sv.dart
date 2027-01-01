// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Swedish (`sv`).
class AppLocalizationsSv extends AppLocalizations {
  AppLocalizationsSv([String locale = 'sv']) : super(locale);

  @override
  String get appTitle => 'Tryton Flutter Client';

  @override
  String get appSubtitle => 'Tryton ERP-klient';

  @override
  String get username => 'Användarnamn';

  @override
  String get password => 'Lösenord';

  @override
  String get database => 'Databas';

  @override
  String get serverUrl => 'Server-URL';

  @override
  String get required => 'Obligatoriskt';

  @override
  String get signIn => 'Logga in';

  @override
  String get signOut => 'Logga ut';

  @override
  String get loadDatabases => 'Ladda databaser';

  @override
  String get additionalInputRequired => 'Ytterligare inmatning krävs';

  @override
  String get reloadMenu => 'Ladda om meny';

  @override
  String get noMenuEntriesFound => 'Inga menyposter hittades.';

  @override
  String get retry => 'Försök igen';

  @override
  String get error => 'Fel';

  @override
  String get search => 'Sök…';

  @override
  String selected(int count) {
    return '$count markerade';
  }

  @override
  String get deleteRecords => 'Ta bort poster';

  @override
  String reallyDeleteRecords(int count) {
    return 'Är du säker på att du vill ta bort dessa $count poster?';
  }

  @override
  String get noRecordsFound => 'Inga poster hittades.';

  @override
  String get createNew => 'Skapa ny';

  @override
  String get attachments => 'Bilagor';

  @override
  String get duplicate => 'Duplicera';

  @override
  String get openEdit => 'Öppna / Redigera';

  @override
  String get reload => 'Ladda om';

  @override
  String get delete => 'Ta bort';

  @override
  String get moreActions => 'Fler åtgärder';

  @override
  String get launchActions => 'Starta åtgärder';

  @override
  String get relatedRecords => 'Relaterade poster';

  @override
  String get reports => 'Rapporter';

  @override
  String get email => 'E-post';

  @override
  String get save => 'Spara';

  @override
  String get cancel => 'Avbryt';

  @override
  String get recordCreated => 'Post skapad.';

  @override
  String get saved => 'Sparad.';

  @override
  String get deleteRecord => 'Ta bort post';

  @override
  String get reallyDelete => 'Är du säker på att du vill ta bort denna post?';

  @override
  String get add => 'Lägg till';

  @override
  String get noEntries => 'Inga poster.';

  @override
  String get apply => 'Tillämpa';

  @override
  String get openRecord => 'Öppna post';

  @override
  String get clearField => 'Rensa fält';

  @override
  String get searchRecord => 'Sök post';

  @override
  String entries(int count) {
    return '$count poster';
  }

  @override
  String get generatingReport => 'Genererar rapport…';

  @override
  String reportGenerated(String name, String format) {
    return 'Rapport \"$name\" ($format) genererad.';
  }

  @override
  String actionNotSupported(String name, String type) {
    return '\"$name\" ($type) stöds inte ännu.';
  }

  @override
  String executingButton(String name) {
    return 'Kör knapp \"$name\"…';
  }

  @override
  String get language => 'Språk';

  @override
  String get sessionExpired => 'Sessionen har gått ut';

  @override
  String get preferences => 'Inställningar';

  @override
  String get help => 'Hjälp';

  @override
  String get collapse => 'Fäll ihop';

  @override
  String get expand => 'Expandera';

  @override
  String get openInForm => 'Öppna i formulär';

  @override
  String get undelete => 'Ångra borttagning';

  @override
  String get switchToForm => 'Byt till formulär';

  @override
  String get switchView => 'Byt vy';

  @override
  String get close => 'Stäng';

  @override
  String get boolYes => 'Ja';

  @override
  String get boolNo => 'Nej';

  @override
  String get clearSearch => 'Rensa';

  @override
  String get previousRecord => 'Föregående';

  @override
  String get nextRecord => 'Nästa';

  @override
  String get viewLogs => 'Visa loggar';

  @override
  String get note => 'Anteckning';

  @override
  String get wizard => 'Guide';

  @override
  String versionMismatch(String server, String client) {
    return 'Inkompatibel serverversion. Server $server, klient $client.';
  }

  @override
  String get recordModified => 'Denna post har ändrats.\nVill du spara den?';

  @override
  String get yes => 'Ja';

  @override
  String get no => 'Nej';

  @override
  String get concurrencyWarning => 'Varning för samtidig åtkomst';

  @override
  String get concurrencyMessage =>
      'Denna post har ändrats medan du redigerade den.';

  @override
  String get compare => 'Jämför';

  @override
  String get writeAnyway => 'Skriv ändå';

  @override
  String get concurrencyException => 'Fel vid samtidig åtkomst';

  @override
  String compareTabTitle(String name) {
    return 'Jämför: $name';
  }

  @override
  String get fieldNotSupported => 'Stöds inte ännu';

  @override
  String get ok => 'OK';

  @override
  String get alwaysIgnore => 'Ignorera alltid';

  @override
  String get applicationError => 'Programfel';

  @override
  String get details => 'Detaljer';

  @override
  String httpError(int code, String text) {
    return 'Fel: \"[$code] $text\". Försök igen senare.';
  }

  @override
  String networkError(String details) {
    return 'Kan inte nå servern. $details';
  }

  @override
  String invalidRequired(String field) {
    return '\"$field\" är obligatoriskt.';
  }

  @override
  String invalidDomain(String field) {
    return '\"$field\" är inte giltigt enligt domänen.';
  }

  @override
  String invalidChildren(String field) {
    return 'Värdena i \"$field\" är inte giltiga.';
  }

  @override
  String get invalidRecordTitle => 'Posten är inte giltig';

  @override
  String get selectAction => 'Välj åtgärd';

  @override
  String get noActionDefined => 'Ingen åtgärd definierad.';

  @override
  String get preValidation => 'Förhandsvalidering';

  @override
  String buttonClickedBy(String users) {
    return 'Av: $users';
  }

  @override
  String get discardChanges => 'Ignorera ändringar';

  @override
  String get saveAndNew => 'Spara och ny';

  @override
  String get addAndNew => 'Lägg till och ny';

  @override
  String get applyChanges => 'Verkställ ändringar';

  @override
  String get find => 'Sök';

  @override
  String get remove => 'Ta bort';

  @override
  String get searchMenu => 'Sök…';

  @override
  String get createMenu => 'Skapa…';

  @override
  String searchTitle(String title) {
    return 'Sök $title';
  }

  @override
  String createNamed(String name) {
    return 'Skapa \"$name\"…';
  }

  @override
  String get revisions => 'Revisioner…';

  @override
  String get currentRevision => 'Aktuell';

  @override
  String get selectRevision => 'Välj en revision';

  @override
  String get filters => 'Filter';

  @override
  String get bookmarkFilter => 'Bokmärk detta filter';

  @override
  String get removeBookmark => 'Ta bort bokmärke';

  @override
  String get bookmarks => 'Bokmärken';

  @override
  String get bookmarkName => 'Bokmärkets namn:';

  @override
  String get showInactive => 'Visa inaktiva poster';

  @override
  String get showActive => 'Visa aktiva poster';

  @override
  String get fieldId => 'ID';

  @override
  String get createdBy => 'Skapad av';

  @override
  String get createdAt => 'Skapad';

  @override
  String get modifiedBy => 'Ändrad av';

  @override
  String get modifiedAt => 'Ändrad';

  @override
  String get rangeFrom => 'Från';

  @override
  String get rangeTo => 'Till';

  @override
  String get favorites => 'Favoriter';

  @override
  String get addToFavorites => 'Lägg till i favoriter';

  @override
  String get removeFromFavorites => 'Ta bort från favoriter';

  @override
  String get noFavorites => 'Markera menyposter för att lägga till favoriter';

  @override
  String get globalSearch => 'Global sökning';

  @override
  String get selectMenuEntry => 'Välj en menypost';

  @override
  String get selectColor => 'Välj en färg';

  @override
  String get addValue => 'Lägg till värde';

  @override
  String get translate => 'Översätt';

  @override
  String get saveBeforeTranslate =>
      'Du måste spara posten innan du lägger till översättningar.';

  @override
  String get noOtherLanguage => 'Inget annat språk tillgängligt.';

  @override
  String get edit => 'Redigera';

  @override
  String get fuzzy => 'Osäker';

  @override
  String get columns => 'Kolumner';

  @override
  String get resetColumnWidths => 'Återställ kolumnbredder';

  @override
  String get copySelectedRows => 'Kopiera markerade rader';

  @override
  String get notifications => 'Aviseringar';

  @override
  String get noNotifications => 'Inga aviseringar just nu';

  @override
  String get allNotifications => 'Alla aviseringar …';

  @override
  String get closeAllTabsQuestion =>
      'Åtgärden kräver att alla flikar stängs.\nVill du fortsätta?';

  @override
  String get editUserPreferences => 'Redigera användarinställningar';

  @override
  String get saveAs => 'Spara som …';

  @override
  String get selectFile => 'Välj …';

  @override
  String get heicNotConvertible =>
      'HEIC-bilden kan inte konverteras till JPEG på den här enheten. Välj en JPEG- eller PNG-bild.';

  @override
  String get clear => 'Rensa';

  @override
  String get openFile => 'Öppna …';

  @override
  String attachmentsOf(Object name) {
    return 'Bilagor ($name)';
  }

  @override
  String notesOf(Object name) {
    return 'Anteckningar ($name)';
  }

  @override
  String logsOf(Object name) {
    return 'Loggar ($name)';
  }

  @override
  String attachmentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bilagor ($count)',
      one: 'Bilaga ($count)',
      zero: 'Bilaga ($count)',
    );
    return '$_temp0';
  }

  @override
  String noteCount(int unread, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Anteckningar ($unread/$total)',
      one: 'Anteckning ($unread/$total)',
      zero: 'Anteckning ($unread/$total)',
    );
    return '$_temp0';
  }

  @override
  String get addFiles => 'Lägg till …';

  @override
  String get manage => 'Hantera …';

  @override
  String get logModel => 'Modell';

  @override
  String get logModule => 'Modul';

  @override
  String get logXmlId => 'XML-id';

  @override
  String get logCreatedBy => 'Skapad av';

  @override
  String get logCreatedAt => 'Skapad';

  @override
  String get logModifiedBy => 'Senast ändrad av';

  @override
  String get logModifiedAt => 'Senast ändrad';

  @override
  String get exportData => 'Exportera data…';

  @override
  String get importData => 'Importera data…';

  @override
  String csvExportTitle(Object name) {
    return 'CSV-export: $name';
  }

  @override
  String csvImportTitle(Object name) {
    return 'CSV-import: $name';
  }

  @override
  String get csvAllFields => 'Alla fält';

  @override
  String get csvFieldsSelected => 'Valda fält';

  @override
  String get csvRemoveAll => 'Rensa';

  @override
  String get csvParameters => 'CSV-parametrar';

  @override
  String get csvDelimiter => 'Avgränsare';

  @override
  String get csvQuoteChar => 'Citattecken';

  @override
  String get csvEncoding => 'Teckenkodning';

  @override
  String get csvLocaleFormat => 'Använd lokalt format';

  @override
  String get csvAddFieldNames => 'Lägg till fältnamn';

  @override
  String get csvListedRecords => 'Listade poster';

  @override
  String get csvSelectedRecords => 'Valda poster';

  @override
  String get csvIgnoreSearchLimit => 'Ignorera sökgräns';

  @override
  String get csvPredefinedExports => 'Fördefinierade exporter';

  @override
  String get csvSaveExport => 'Spara export';

  @override
  String get csvDeleteExport => 'Ta bort export';

  @override
  String get csvExportName => 'Vad heter denna export?';

  @override
  String csvOverrideExport(Object name) {
    return 'Skriva över definitionen av \'$name\'?';
  }

  @override
  String csvRecordsSaved(Object count) {
    return 'Sparade poster: $count';
  }

  @override
  String get csvExportFailed => 'Exporten misslyckades';

  @override
  String get csvFileToImport => 'Fil att importera';

  @override
  String get csvLinesToSkip => 'Rader att hoppa över';

  @override
  String get csvAutoDetect => 'Identifiera automatiskt';

  @override
  String get csvImport => 'Importera';

  @override
  String get csvSelectImportFile => 'Du måste först välja en importfil.';

  @override
  String csvUnknownHeader(Object name) {
    return 'Okänd kolumnrubrik \"$name\"';
  }

  @override
  String get csvDetectionFailed => 'Identifieringen misslyckades';

  @override
  String csvRecordsImported(Object count) {
    return 'Importerade poster: $count';
  }

  @override
  String get csvImportFailed => 'Importen misslyckades';

  @override
  String csvFieldString(Object name) {
    return '$name (text)';
  }

  @override
  String csvFieldModelName(Object name) {
    return '$name (modellnamn)';
  }

  @override
  String csvFieldRecordName(Object name) {
    return '$name/Postnamn';
  }

  @override
  String get open => 'Öppna';

  @override
  String get recordMenu => 'Postmeny';

  @override
  String get menuSwitchView => 'Byt vy';

  @override
  String get menuPrevious => 'Föregående';

  @override
  String get menuNext => 'Nästa';

  @override
  String get menuSearch => 'Sök';

  @override
  String get menuNew => 'Ny';

  @override
  String get menuSave => 'Spara';

  @override
  String get menuReload => 'Läs om/Ångra';

  @override
  String get menuDuplicate => 'Duplicera';

  @override
  String get menuDelete => 'Ta bort …';

  @override
  String get menuLogs => 'Visa loggar …';

  @override
  String get menuRevisions => 'Visa revisioner …';

  @override
  String get menuAttachments => 'Bilagor …';

  @override
  String get menuNotes => 'Anteckningar …';

  @override
  String get menuActions => 'Åtgärder …';

  @override
  String get menuRelate => 'Relaterade …';

  @override
  String get menuReport => 'Rapport …';

  @override
  String get menuEmail => 'E-post …';

  @override
  String get menuCloseTab => 'Stäng flik';

  @override
  String get keyboardShortcuts => 'Kortkommandon';

  @override
  String get shortcutsGlobal => 'Allmänt';

  @override
  String get shortcutsForm => 'Formulär';

  @override
  String get shortcutsRelation => 'Relationsfält';

  @override
  String get shortcutsList => 'Listfält';

  @override
  String get shortcutsDate => 'Datumfält';

  @override
  String get shortcutSearchMenu => 'Sök i menyn';

  @override
  String get shortcutToggleMenu => 'Visa/dölj meny';

  @override
  String get shortcutPreviousTab => 'Föregående flik';

  @override
  String get shortcutNextTab => 'Nästa flik';

  @override
  String get shortcutQuit => 'Avsluta';

  @override
  String get shortcutRelationNew => 'Skapa ny relation';

  @override
  String get shortcutRelationOpen => 'Öppna/sök relation';

  @override
  String get shortcutListSwitch => 'Byt vy';

  @override
  String get shortcutListNew => 'Skapa/välj ny rad';

  @override
  String get shortcutListOpen => 'Öppna relation';

  @override
  String get shortcutListDelete => 'Markera rad för borttagning/frikoppling';

  @override
  String get shortcutListRemove => 'Markera rad för frikoppling';

  @override
  String get shortcutListUndelete => 'Ta bort borttagningsmarkering';

  @override
  String get shortcutDateToday => 'Idag';

  @override
  String get shortcutDateAdd =>
      'Lägg till sekund/minut/timme/dag/vecka/månad/år';

  @override
  String get shortcutDateSubtract =>
      'Dra av sekund/minut/timme/dag/vecka/månad/år';

  @override
  String get keyDelete => 'Delete';

  @override
  String get keyInsert => 'Insert';

  @override
  String get ctxCopy => 'Kopiera';

  @override
  String get ctxCopyRow => 'Kopiera rad';

  @override
  String get ctxCopyRows => 'Kopiera rader';

  @override
  String get ctxCopyColumn => 'Kopiera kolumn';

  @override
  String get ctxPasteRows => 'Klistra in rader';

  @override
  String get ctxEdit => 'Redigera …';

  @override
  String get ctxPrint => 'Skriv ut …';

  @override
  String get x2mCreate => 'Skapa en ny post';

  @override
  String get x2mDelete => 'Ta bort vald post';

  @override
  String get x2mAdd => 'Lägg till befintlig post';

  @override
  String get x2mRemove => 'Koppla bort vald post';

  @override
  String get x2mRemoveAction => 'Koppla bort';

  @override
  String x2mToAdd(String name) {
    return '$name att lägga till';
  }

  @override
  String x2mToRemove(String name) {
    return '$name att koppla bort';
  }

  @override
  String x2mToDelete(String name) {
    return '$name att ta bort';
  }

  @override
  String get x2mUndelete => 'Återställ vald post';

  @override
  String get x2mRestore => 'Återställ vald post';

  @override
  String get x2mSwitch => 'Växla';

  @override
  String get x2mPrevious => 'Föregående';

  @override
  String get x2mNext => 'Nästa';

  @override
  String get x2mMore => 'Mer';

  @override
  String get reportBug => 'Rapportera fel';

  @override
  String get selectionTitle => 'Urval';

  @override
  String get yourSelection => 'Ditt val:';

  @override
  String emailTitle(Object name) {
    return 'E-post $name';
  }

  @override
  String get emailTo => 'Till';

  @override
  String get emailCc => 'Kopia';

  @override
  String get emailBcc => 'Hemlig kopia';

  @override
  String get emailSubject => 'Ämne';

  @override
  String get emailBody => 'Meddelande';

  @override
  String get emailReports => 'Rapporter';

  @override
  String get emailAttachments => 'Bilagor';

  @override
  String get emailFiles => 'Filer';

  @override
  String get emailAddFile => 'Välj fil';

  @override
  String get emailRemoveFile => 'Ta bort fil';

  @override
  String get emailSend => 'Skicka';

  @override
  String get emailTemplate => 'Mall';

  @override
  String get emailSent => 'E-post skickad.';

  @override
  String get attachmentPreview => 'Förhandsvisning av bilaga';

  @override
  String get noAttachment => 'Ingen bilaga.';

  @override
  String get profile => 'Profil';

  @override
  String get editProfiles => 'Redigera profiler…';

  @override
  String get profiles => 'Profiler';

  @override
  String get profileName => 'Profilnamn';

  @override
  String get newProfile => 'Ny profil';

  @override
  String get deleteProfile => 'Ta bort profil';

  @override
  String get renameProfile => 'Byt namn';

  @override
  String get profileNameTaken => 'Profilnamnet används redan.';

  @override
  String get incompatibleServer => 'Inkompatibel serverversion.';

  @override
  String get couldNotConnect => 'Kunde inte ansluta till servern.';

  @override
  String get copyUrl => 'Kopiera URL';

  @override
  String get urlCopied => 'URL kopierad.';

  @override
  String get openTrytonUrl => 'Öppna Tryton-URL';

  @override
  String urlOtherProfile(Object target, Object profile) {
    return 'URL:en hör till $target. Logga in med profilen \"$profile\"?';
  }

  @override
  String urlNoProfile(Object target) {
    return 'URL:en hör till $target; det finns ingen profil för den. Logga ut och logga in där?';
  }

  @override
  String get chat => 'Chatt';

  @override
  String get chatInternal => 'Gör detta till ett internt meddelande';

  @override
  String get chatInternalTag => 'intern';

  @override
  String get chatFollowers => 'Visa följare';

  @override
  String get chatSubscribe => 'Prenumerera';

  @override
  String get chatUnsubscribe => 'Avsluta prenumeration';

  @override
  String get chatAddFollower => 'Lägg till följare';

  @override
  String chatUnsubscribeQuestion(Object name) {
    return 'Vill du verkligen avregistrera \"$name\" från den här kanalen?';
  }

  @override
  String get chatEmpty => 'Inga meddelanden än.';

  @override
  String get calendarToday => 'Idag';

  @override
  String get calendarMonth => 'Månad';

  @override
  String get calendarWeek => 'Vecka';

  @override
  String get calendarDay => 'Dag';

  @override
  String get scanCode => 'Skanna';

  @override
  String get codeScanner => 'Kodläsare';

  @override
  String get scanCodeHint => 'Kod';

  @override
  String get scanCodeSound => 'Ljud';

  @override
  String get scanCodeCamera => 'Kamera';

  @override
  String get scanCodeNoCamera =>
      'Ingen kamera tillgänglig – ange koden eller skanna den med en handskanner.';

  @override
  String get allTabs => 'Alla flikar';

  @override
  String get allPages => 'Alla flikar';

  @override
  String get connectionSecure => 'Krypterad anslutning (HTTPS)';

  @override
  String get connectionInsecure =>
      'Okrypterad anslutning (HTTP) – lösenordet skickas i klartext';

  @override
  String get documentation => 'Dokumentation…';

  @override
  String get aboutMenu => 'Om…';

  @override
  String get aboutVersion => 'Version';

  @override
  String get aboutBasedOn =>
      'Baserad på Trytons skrivbordsklient och SAO – Copyright (C) 2004-2026 Tryton';

  @override
  String get aboutProjectPage => 'Projektsida';

  @override
  String get aboutCredits => 'Medverkande';

  @override
  String get aboutLicense => 'Licens';

  @override
  String get aboutCopyright => 'Upphovsrätt';

  @override
  String get aboutThirdParty => 'Licenser från tredje part';

  @override
  String get aboutAuthors => 'Författare till denna klient';

  @override
  String get aboutOriginalAuthors =>
      'Författare till Tryton-klienten (original)';

  @override
  String get aboutTranslations => 'Översättningar';

  @override
  String get aboutNoWarranty =>
      'Detta program levereras utan någon som helst garanti.';

  @override
  String aboutSeeLicense(String license) {
    return 'Se $license för detaljer.';
  }

  @override
  String get aboutGplName =>
      'GNU General Public License, version 3 eller senare';

  @override
  String get appDevelopment => 'utveckling';

  @override
  String get appPrerelease => 'Testversion';

  @override
  String get loginFailed => 'Fel användarnamn eller lösenord.';

  @override
  String get tooManyRequests => 'För många förfrågningar. Försök igen senare.';

  @override
  String get databaseNotFound => 'Databasen hittades inte.';

  @override
  String get serverForbidden => 'Servern tillåter inte detta.';

  @override
  String get resetPassword => 'Återställ glömt lösenord';

  @override
  String get resetPasswordTooltip =>
      'Skicka ett e-postmeddelande för att återställa ditt lösenord.';

  @override
  String get resetPasswordSent =>
      'En begäran om att återställa ditt lösenord har skickats.\nKontrollera din inkorg.';

  @override
  String get resetPasswordNeedsUser =>
      'Ange först server, databas och användarnamn.';

  @override
  String get openReport => 'Öppna rapport';

  @override
  String get printReport => 'Skriv ut rapport';

  @override
  String get aboutTranslationsTryton =>
      'Många texter från Tryton-projektets översättningar';

  @override
  String get demoPasswordHint => 'Demoserver: lösenord ”demo”';

  @override
  String get serverUnreachable =>
      'Det går inte att nå servern. Kontrollera serveradressen och nätverksanslutningen.';

  @override
  String get certificateNotTrusted =>
      'Ingen säker anslutning (HTTPS) till servern: certifikatet är inte betrott eller så erbjuder servern inte HTTPS. Lägg till certifikatet i filen ca_certs i konfigurationskatalogen eller bland systemets betrodda certifikat.';

  @override
  String get connectionLost =>
      'Anslutningen bröts medan servern behandlade begäran. Servern kan ha utfört åtgärden – läs in data igen innan du försöker på nytt.';

  @override
  String get waitAbandoned =>
      'Slutade vänta på servern. Den kan fortfarande behandla begäran; resultatet är okänt – läs in data igen.';

  @override
  String get serverTimeout =>
      'Servern slutförde inte begäran i tid (tidsgräns). Om servern avbröt den ändrades ingenting; bakom en proxy kan den fortfarande pågå – läs in data igen innan du försöker på nytt.';

  @override
  String waitingForServer(String elapsed) {
    return 'Väntar på servern… $elapsed';
  }

  @override
  String get stopWaiting => 'Sluta vänta';

  @override
  String get appearance => 'Utseende';

  @override
  String get theme => 'Tema';

  @override
  String get menuSize => 'Menystorlek';

  @override
  String get menuSizeAuto => 'Automatisk';

  @override
  String get menuSizeSmall => 'Liten';

  @override
  String get menuSizeNormal => 'Normal';

  @override
  String get menuSizeLarge => 'Stor';

  @override
  String get menuSizeXLarge => 'Mycket stor';

  @override
  String get menuSizeHint =>
      'Automatisk: stor på surfplattor och telefoner, normal på datorn.';

  @override
  String get controlsSize => 'Storlek på kontrollerna';

  @override
  String get updates => 'Uppdateringar';

  @override
  String get updateCheck => 'Sök efter uppdateringar';

  @override
  String get updateIncludeBeta => 'Inkludera testversioner (beta)';

  @override
  String get updateCheckNow => 'Sök nu';

  @override
  String get updateNone => 'Ingen uppdatering tillgänglig';

  @override
  String updateAvailable(String version) {
    return 'Ny version $version tillgänglig';
  }

  @override
  String get updateDownload => 'Ladda ner';

  @override
  String get updateCheckFailed => 'Det gick inte att söka efter uppdateringar';

  @override
  String get textMore => 'mer';

  @override
  String get enlarge => 'Förstora';

  @override
  String get shrink => 'Förminska';

  @override
  String loginWith(String name) {
    return 'Logga in med $name';
  }

  @override
  String get loginServiceWaiting => 'Väntar på inloggningen i webbläsaren…';

  @override
  String get couldNotGetSession => 'Kunde inte hämta en session.';

  @override
  String loginServicePortInUse(int port) {
    return 'Port $port för inloggningstjänsten används av ett annat program. Välj en annan port i profilerna.';
  }

  @override
  String get loginServiceBrowserFailed => 'Webbläsaren kunde inte öppnas.';

  @override
  String get loginServicePort => 'Port för inloggningstjänstens omdirigering';

  @override
  String get loginServicePortInvalid => 'Ange en port mellan 1 och 65535.';

  @override
  String get importConfig => 'Importera certifikat eller profiler…';

  @override
  String get exportConfig => 'Exportera…';

  @override
  String get configImportInvalid =>
      'Filen innehåller varken certifikat eller anslutningsprofiler.';

  @override
  String get configWriteFailed => 'Filen kunde inte skrivas.';

  @override
  String trustCertificates(String file, int count) {
    return 'Lita på certifikaten i ”$file” ($count nya)? Appen godtar då varje server som identifierar sig med dem. Importera bara filer från en källa du litar på.';
  }

  @override
  String certificatesImported(int count) {
    return 'Tillagda certifikat: $count';
  }

  @override
  String profilesImported(int count) {
    return 'Tillagda profiler: $count. De sparas med OK.';
  }

  @override
  String get displayError => 'Den här delen kunde inte visas.';

  @override
  String get displayErrorNotice =>
      'En del av sidan kunde inte visas. Öppna fliken igen om något saknas.';
}
