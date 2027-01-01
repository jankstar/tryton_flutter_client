// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Tryton Flutter Client';

  @override
  String get appSubtitle => 'Cliente ERP Tryton';

  @override
  String get username => 'Nome de utilizador';

  @override
  String get password => 'Palavra-passe';

  @override
  String get database => 'Banco de Dados';

  @override
  String get serverUrl => 'URL do servidor';

  @override
  String get required => 'Obrigatório';

  @override
  String get signIn => 'Entrar';

  @override
  String get signOut => 'Sair';

  @override
  String get loadDatabases => 'Carregar bases de dados';

  @override
  String get additionalInputRequired => 'Entrada adicional necessária';

  @override
  String get reloadMenu => 'Recarregar menu';

  @override
  String get noMenuEntriesFound => 'Nenhuma entrada de menu encontrada.';

  @override
  String get retry => 'Tentar novamente';

  @override
  String get error => 'Erro';

  @override
  String get search => 'Buscar…';

  @override
  String selected(int count) {
    return '$count selecionado(s)';
  }

  @override
  String get deleteRecords => 'Eliminar registos';

  @override
  String reallyDeleteRecords(int count) {
    return 'Você tem certeza que deseja apagar estes $count registros?';
  }

  @override
  String get noRecordsFound => 'Nenhum registo encontrado.';

  @override
  String get createNew => 'Criar novo';

  @override
  String get attachments => 'Anexos';

  @override
  String get duplicate => 'Duplicar';

  @override
  String get openEdit => 'Abrir / Editar';

  @override
  String get reload => 'Recarregar';

  @override
  String get delete => 'Apagar';

  @override
  String get moreActions => 'Mais ações';

  @override
  String get launchActions => 'Executar ação';

  @override
  String get relatedRecords => 'Abrir registos relacionados';

  @override
  String get reports => 'Relatórios';

  @override
  String get email => 'Email';

  @override
  String get save => 'Salvar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get recordCreated => 'Registo criado.';

  @override
  String get saved => 'Guardado.';

  @override
  String get deleteRecord => 'Eliminar registo';

  @override
  String get reallyDelete =>
      'Você tem certeza que deseja apagar este registro?';

  @override
  String get add => 'Adicionar';

  @override
  String get noEntries => 'Sem entradas.';

  @override
  String get apply => 'Aplicar';

  @override
  String get openRecord => 'Abrir o registro';

  @override
  String get clearField => 'Limpar campo';

  @override
  String get searchRecord => 'Buscar um registro';

  @override
  String entries(int count) {
    return '$count entradas';
  }

  @override
  String get generatingReport => 'A gerar relatório…';

  @override
  String reportGenerated(String name, String format) {
    return 'Relatório \"$name\" ($format) gerado.';
  }

  @override
  String actionNotSupported(String name, String type) {
    return '\"$name\" ($type) ainda não é suportado.';
  }

  @override
  String executingButton(String name) {
    return 'A executar botão \"$name\"…';
  }

  @override
  String get language => 'Idioma';

  @override
  String get sessionExpired => 'Sessão expirada';

  @override
  String get preferences => 'Preferências';

  @override
  String get help => 'Ajuda';

  @override
  String get collapse => 'Recolher';

  @override
  String get expand => 'Expandir';

  @override
  String get openInForm => 'Abrir no formulário';

  @override
  String get undelete => 'Recuperar';

  @override
  String get switchToForm => 'Alternar para formulário';

  @override
  String get switchView => 'Alternar exibição';

  @override
  String get close => 'Fechar';

  @override
  String get boolYes => 'Sim';

  @override
  String get boolNo => 'Não';

  @override
  String get clearSearch => 'Limpar';

  @override
  String get previousRecord => 'Anterior';

  @override
  String get nextRecord => 'Próximo';

  @override
  String get viewLogs => 'Ver registros';

  @override
  String get note => 'Nota';

  @override
  String get wizard => 'Assistente';

  @override
  String versionMismatch(String server, String client) {
    return 'Versão incompatível do servidor. Servidor $server, cliente $client.';
  }

  @override
  String get recordModified =>
      'Este registro foi modificado\nvocê deseja salvá-lo?';

  @override
  String get yes => 'Sim';

  @override
  String get no => 'Não';

  @override
  String get concurrencyWarning => 'Alerta de concorrência';

  @override
  String get concurrencyMessage =>
      'Este registro foi modificado enquanto você o editava.';

  @override
  String get compare => 'Comparar';

  @override
  String get writeAnyway => 'Gravar mesmo assim';

  @override
  String get concurrencyException => 'Exceção de concorrência';

  @override
  String compareTabTitle(String name) {
    return 'Comparar: $name';
  }

  @override
  String get fieldNotSupported => 'Ainda não suportado';

  @override
  String get ok => 'OK';

  @override
  String get alwaysIgnore => 'Ignorar sempre';

  @override
  String get applicationError => 'Erro no programa';

  @override
  String get details => 'Detalhes';

  @override
  String httpError(int code, String text) {
    return 'Erro: \"[$code] $text\". Tente novamente mais tarde.';
  }

  @override
  String networkError(String details) {
    return 'Não é possível contactar o servidor. $details';
  }

  @override
  String invalidRequired(String field) {
    return '\"$field\" é obrigatório.';
  }

  @override
  String invalidDomain(String field) {
    return '\"$field\" não é válido de acordo com seu domínio.';
  }

  @override
  String invalidChildren(String field) {
    return 'Os valores de \"$field\" não são válidos.';
  }

  @override
  String get invalidRecordTitle => 'Registo não válido';

  @override
  String get selectAction => 'Selecione sua ação';

  @override
  String get noActionDefined => 'Nenhuma ação definida.';

  @override
  String get preValidation => 'Pré-validação';

  @override
  String buttonClickedBy(String users) {
    return 'Por: $users';
  }

  @override
  String get discardChanges => 'Descartar mudanças';

  @override
  String get saveAndNew => 'Salvar e Novo';

  @override
  String get addAndNew => 'Adicionar e Novo';

  @override
  String get applyChanges => 'Aplicar mudanças';

  @override
  String get find => 'Localizar';

  @override
  String get remove => 'Remover';

  @override
  String get searchMenu => 'Buscar…';

  @override
  String get createMenu => 'Criar…';

  @override
  String searchTitle(String title) {
    return 'Buscar $title';
  }

  @override
  String createNamed(String name) {
    return 'Crie \"$name\"…';
  }

  @override
  String get revisions => 'Revisões…';

  @override
  String get currentRevision => 'Atual';

  @override
  String get selectRevision => 'Selecione uma revisão';

  @override
  String get filters => 'Filtros';

  @override
  String get bookmarkFilter => 'Marcar este filtro como favorito';

  @override
  String get removeBookmark => 'Remover este favorito';

  @override
  String get bookmarks => 'Favoritos';

  @override
  String get bookmarkName => 'Nome do favorito:';

  @override
  String get showInactive => 'Mostrar registros inativos';

  @override
  String get showActive => 'Mostrar registros ativos';

  @override
  String get fieldId => 'ID';

  @override
  String get createdBy => 'Criado por';

  @override
  String get createdAt => 'Criado em';

  @override
  String get modifiedBy => 'Modificado por';

  @override
  String get modifiedAt => 'Modificado em';

  @override
  String get rangeFrom => 'De';

  @override
  String get rangeTo => 'Até';

  @override
  String get favorites => 'Favoritos';

  @override
  String get addToFavorites => 'Adicionar aos favoritos';

  @override
  String get removeFromFavorites => 'Remover dos favoritos';

  @override
  String get noFavorites => 'Marque entradas do menu para adicionar favoritos';

  @override
  String get globalSearch => 'Pesquisa global';

  @override
  String get selectMenuEntry => 'Escolha uma entrada do menu';

  @override
  String get selectColor => 'Selecione uma cor';

  @override
  String get addValue => 'Adicionar valor';

  @override
  String get translate => 'Traduzir';

  @override
  String get saveBeforeTranslate =>
      'É necessário salvar o registro antes de adicionar traduções.';

  @override
  String get noOtherLanguage => 'Não há outros idiomas disponíveis.';

  @override
  String get edit => 'Editar';

  @override
  String get fuzzy => 'Aproximada';

  @override
  String get columns => 'Colunas';

  @override
  String get resetColumnWidths => 'Redefinir larguras de colunas';

  @override
  String get copySelectedRows => 'Copiar linhas selecionadas';

  @override
  String get notifications => 'Notificações';

  @override
  String get noNotifications => 'Nenhuma notificação no momento';

  @override
  String get allNotifications => 'Todas as notificações…';

  @override
  String get closeAllTabsQuestion =>
      'A ação seguinte requer o fechamento de todas as abas.\nDeseja continuar?';

  @override
  String get editUserPreferences => 'Editar preferências do usuário';

  @override
  String get saveAs => 'Salvar como…';

  @override
  String get selectFile => 'Selecionar…';

  @override
  String get heicNotConvertible =>
      'A imagem HEIC não pode ser convertida em JPEG neste dispositivo. Escolha uma imagem JPEG ou PNG.';

  @override
  String get clear => 'Limpar';

  @override
  String get openFile => 'Abrir…';

  @override
  String attachmentsOf(Object name) {
    return 'Anexos ($name)';
  }

  @override
  String notesOf(Object name) {
    return 'Notas ($name)';
  }

  @override
  String logsOf(Object name) {
    return 'Histórico ($name)';
  }

  @override
  String attachmentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Anexos ($count)',
      one: 'Anexo ($count)',
      zero: 'Anexo ($count)',
    );
    return '$_temp0';
  }

  @override
  String noteCount(int unread, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Notas ($unread/$total)',
      one: 'Nota ($unread/$total)',
      zero: 'Nota ($unread/$total)',
    );
    return '$_temp0';
  }

  @override
  String get addFiles => 'Adicionar…';

  @override
  String get manage => 'Gerenciar…';

  @override
  String get logModel => 'Modelo';

  @override
  String get logModule => 'Módulo';

  @override
  String get logXmlId => 'ID do XML';

  @override
  String get logCreatedBy => 'Criado por';

  @override
  String get logCreatedAt => 'Criado em';

  @override
  String get logModifiedBy => 'Modificado pela Última vez por';

  @override
  String get logModifiedAt => 'Última Modificação em';

  @override
  String get exportData => 'Exportar Dados…';

  @override
  String get importData => 'Importar Dados…';

  @override
  String csvExportTitle(Object name) {
    return 'Exportar CSV: $name';
  }

  @override
  String csvImportTitle(Object name) {
    return 'Importar CSV: $name';
  }

  @override
  String get csvAllFields => 'Todos os Campos';

  @override
  String get csvFieldsSelected => 'Campos Selecionados';

  @override
  String get csvRemoveAll => 'Limpar';

  @override
  String get csvParameters => 'Parâmetros CSV';

  @override
  String get csvDelimiter => 'Delimitador';

  @override
  String get csvQuoteChar => 'Caractere de citação';

  @override
  String get csvEncoding => 'Codificação';

  @override
  String get csvLocaleFormat => 'Usar formato local';

  @override
  String get csvAddFieldNames => 'Adicionar nomes de campos';

  @override
  String get csvListedRecords => 'Registros Listados';

  @override
  String get csvSelectedRecords => 'Registros Selecionados';

  @override
  String get csvIgnoreSearchLimit => 'Ignorar o limite de busca';

  @override
  String get csvPredefinedExports => 'Exportações Pre-definidas';

  @override
  String get csvSaveExport => 'Gravar exportação';

  @override
  String get csvDeleteExport => 'Apagar exportação';

  @override
  String get csvExportName => 'Qual é o nome dessa exportação?';

  @override
  String csvOverrideExport(Object name) {
    return 'Sobrescrever a definição \'$name\'?';
  }

  @override
  String csvRecordsSaved(Object count) {
    return 'Registros salvos: $count';
  }

  @override
  String get csvExportFailed => 'Falha na exportação';

  @override
  String get csvFileToImport => 'Arquivo para importar';

  @override
  String get csvLinesToSkip => 'Linhas a ignorar';

  @override
  String get csvAutoDetect => 'Auto-Detectar';

  @override
  String get csvImport => 'Importar';

  @override
  String get csvSelectImportFile =>
      'Você deve selecionar um arquivo para importar primeiro.';

  @override
  String csvUnknownHeader(Object name) {
    return 'Cabeçalho \"$name\" desconhecido';
  }

  @override
  String get csvDetectionFailed => 'Falha da detecção';

  @override
  String csvRecordsImported(Object count) {
    return 'Registros importados: $count';
  }

  @override
  String get csvImportFailed => 'Falha na importação';

  @override
  String csvFieldString(Object name) {
    return '$name (texto)';
  }

  @override
  String csvFieldModelName(Object name) {
    return '$name (nome do modelo)';
  }

  @override
  String csvFieldRecordName(Object name) {
    return '$name/Nome do registro';
  }

  @override
  String get open => 'Abrir';

  @override
  String get recordMenu => 'Menu do registro';

  @override
  String get menuSwitchView => 'Alternar exibição';

  @override
  String get menuPrevious => 'Anterior';

  @override
  String get menuNext => 'Próximo';

  @override
  String get menuSearch => 'Buscar';

  @override
  String get menuNew => 'Novo';

  @override
  String get menuSave => 'Salvar';

  @override
  String get menuReload => 'Recarregar/Desfazer';

  @override
  String get menuDuplicate => 'Duplicar';

  @override
  String get menuDelete => 'Apagar…';

  @override
  String get menuLogs => 'Ver Logs…';

  @override
  String get menuRevisions => 'Mostrar revisões…';

  @override
  String get menuAttachments => 'Anexos…';

  @override
  String get menuNotes => 'Notas…';

  @override
  String get menuActions => 'Ações…';

  @override
  String get menuRelate => 'Relacionado…';

  @override
  String get menuReport => 'Relatório…';

  @override
  String get menuEmail => 'Email…';

  @override
  String get menuCloseTab => 'Fechar aba';

  @override
  String get keyboardShortcuts => 'Teclas de atalho';

  @override
  String get shortcutsGlobal => 'Globais';

  @override
  String get shortcutsForm => 'Formulário';

  @override
  String get shortcutsRelation => 'Campos de relação';

  @override
  String get shortcutsList => 'Campos em lista';

  @override
  String get shortcutsDate => 'Campos de data';

  @override
  String get shortcutSearchMenu => 'Menu de busca';

  @override
  String get shortcutToggleMenu => 'Mostrar/ocultar menu';

  @override
  String get shortcutPreviousTab => 'Aba anterior';

  @override
  String get shortcutNextTab => 'Próxima aba';

  @override
  String get shortcutQuit => 'Sair';

  @override
  String get shortcutRelationNew => 'Criar nova relação';

  @override
  String get shortcutRelationOpen => 'Abrir/Buscar relação';

  @override
  String get shortcutListSwitch => 'Alternar exibição';

  @override
  String get shortcutListNew => 'Criar/Selecionar nova linha';

  @override
  String get shortcutListOpen => 'Abrir relação';

  @override
  String get shortcutListDelete => 'Marcar linha para deletar/remover';

  @override
  String get shortcutListRemove => 'Marcar linha para remover';

  @override
  String get shortcutListUndelete => 'Desmarcar linha para apagar';

  @override
  String get shortcutDateToday => 'Hoje';

  @override
  String get shortcutDateAdd => 'Somar segundo/minuto/hora/dia/semana/mês/ano';

  @override
  String get shortcutDateSubtract =>
      'Subtrair segundo/minuto/hora/dia/semana/mês/ano';

  @override
  String get keyDelete => 'Delete';

  @override
  String get keyInsert => 'Insert';

  @override
  String get ctxCopy => 'Copiar';

  @override
  String get ctxCopyRow => 'Copiar Linha';

  @override
  String get ctxCopyRows => 'Copiar Linhas';

  @override
  String get ctxCopyColumn => 'Copiar Coluna';

  @override
  String get ctxPasteRows => 'Colar Linhas';

  @override
  String get ctxEdit => 'Editar…';

  @override
  String get ctxPrint => 'Imprimir…';

  @override
  String get x2mCreate => 'Criar novo registro';

  @override
  String get x2mDelete => 'Apagar o registro selecionado';

  @override
  String get x2mAdd => 'Adicionar um registro existente';

  @override
  String get x2mRemove => 'Remover o registro selecionado';

  @override
  String get x2mRemoveAction => 'Remover';

  @override
  String x2mToAdd(String name) {
    return '$name para adicionar';
  }

  @override
  String x2mToRemove(String name) {
    return '$name para remover';
  }

  @override
  String x2mToDelete(String name) {
    return '$name para apagar';
  }

  @override
  String get x2mUndelete => 'Recuperar o registro selecionado';

  @override
  String get x2mRestore => 'Restaurar registro selecionado';

  @override
  String get x2mSwitch => 'Alternar';

  @override
  String get x2mPrevious => 'Anterior';

  @override
  String get x2mNext => 'Próximo';

  @override
  String get x2mMore => 'Mais';

  @override
  String get reportBug => 'Relatar Erro';

  @override
  String get selectionTitle => 'Seleção';

  @override
  String get yourSelection => 'Sua seleção:';

  @override
  String emailTitle(Object name) {
    return 'Email $name';
  }

  @override
  String get emailTo => 'Para';

  @override
  String get emailCc => 'Cc';

  @override
  String get emailBcc => 'Cco';

  @override
  String get emailSubject => 'Assunto';

  @override
  String get emailBody => 'Corpo';

  @override
  String get emailReports => 'Relatórios';

  @override
  String get emailAttachments => 'Anexos';

  @override
  String get emailFiles => 'Arquivos';

  @override
  String get emailAddFile => 'Selecionar Arquivo';

  @override
  String get emailRemoveFile => 'Remover Arquivo';

  @override
  String get emailSend => 'Enviar';

  @override
  String get emailTemplate => 'Modelo';

  @override
  String get emailSent => 'E-mail enviado.';

  @override
  String get attachmentPreview => 'Pré-visualização do anexo';

  @override
  String get noAttachment => 'Nenhum anexo.';

  @override
  String get profile => 'Perfil';

  @override
  String get editProfiles => 'Editar perfis…';

  @override
  String get profiles => 'Perfis';

  @override
  String get profileName => 'Nome do perfil';

  @override
  String get newProfile => 'Adicionar novo perfil';

  @override
  String get deleteProfile => 'Excluir perfil';

  @override
  String get renameProfile => 'Renomear';

  @override
  String get profileNameTaken => 'Este nome de perfil já está em uso.';

  @override
  String get incompatibleServer => 'Versão incompatível do servidor.';

  @override
  String get couldNotConnect => 'Não foi possível conectar-se ao servidor.';

  @override
  String get copyUrl => 'Copiar URL';

  @override
  String get urlCopied => 'URL copiada.';

  @override
  String get openTrytonUrl => 'Abrir URL do Tryton';

  @override
  String urlOtherProfile(Object target, Object profile) {
    return 'A URL pertence a $target. Entrar com o perfil \"$profile\"?';
  }

  @override
  String urlNoProfile(Object target) {
    return 'A URL pertence a $target; não há perfil para ela. Terminar a sessão e entrar lá?';
  }

  @override
  String get chat => 'Bater Papo';

  @override
  String get chatInternal => 'Faça disso uma mensagem interna';

  @override
  String get chatInternalTag => 'interna';

  @override
  String get chatFollowers => 'Mostrar seguidores';

  @override
  String get chatSubscribe => 'Inscrever-se';

  @override
  String get chatUnsubscribe => 'Cancelar inscrição';

  @override
  String get chatAddFollower => 'Adicionar seguidor';

  @override
  String chatUnsubscribeQuestion(Object name) {
    return 'Tem certeza de cancelar a inscrição de \"$name\" neste canal?';
  }

  @override
  String get chatEmpty => 'Ainda não há mensagens.';

  @override
  String get calendarToday => 'Hoje';

  @override
  String get calendarMonth => 'Mês';

  @override
  String get calendarWeek => 'Semana';

  @override
  String get calendarDay => 'Dia';

  @override
  String get scanCode => 'Digitalizar';

  @override
  String get codeScanner => 'Leitor de Código';

  @override
  String get scanCodeHint => 'Código';

  @override
  String get scanCodeSound => 'Som';

  @override
  String get scanCodeCamera => 'Câmera';

  @override
  String get scanCodeNoCamera =>
      'Nenhuma câmera disponível – digite o código ou leia-o com um leitor manual.';

  @override
  String get allTabs => 'Todas as abas';

  @override
  String get allPages => 'Todas as abas';

  @override
  String get connectionSecure => 'Conexão criptografada (HTTPS)';

  @override
  String get connectionInsecure =>
      'Conexão não criptografada (HTTP) – a senha é enviada em texto simples';

  @override
  String get documentation => 'Documentação…';

  @override
  String get aboutMenu => 'Sobre…';

  @override
  String get aboutVersion => 'Versão';

  @override
  String get aboutBasedOn =>
      'Baseado no cliente desktop do Tryton e no SAO – Copyright (C) 2004-2026 Tryton';

  @override
  String get aboutProjectPage => 'Página do projeto';

  @override
  String get aboutCredits => 'Créditos';

  @override
  String get aboutLicense => 'Licença';

  @override
  String get aboutCopyright => 'Direitos autorais';

  @override
  String get aboutThirdParty => 'Licenças de terceiros';

  @override
  String get aboutAuthors => 'Autores deste cliente';

  @override
  String get aboutOriginalAuthors => 'Autores do cliente Tryton (original)';

  @override
  String get aboutTranslations => 'Traduções';

  @override
  String get aboutNoWarranty => 'Este programa não possui nenhuma garantia.';

  @override
  String aboutSeeLicense(String license) {
    return 'Veja a $license para mais detalhes.';
  }

  @override
  String get aboutGplName =>
      'GNU General Public License, versão 3 ou posterior';

  @override
  String get appDevelopment => 'desenvolvimento';

  @override
  String get appPrerelease => 'Versão de teste';

  @override
  String get loginFailed => 'Nome de usuário ou senha incorretos.';

  @override
  String get tooManyRequests => 'Muitas solicitações. Tente novamente depois.';

  @override
  String get databaseNotFound => 'Banco de dados não encontrado.';

  @override
  String get serverForbidden => 'O servidor não permite isso.';

  @override
  String get resetPassword => 'Redefinir senha esquecida';

  @override
  String get resetPasswordTooltip =>
      'Envie um email para redefinir a sua senha.';

  @override
  String get resetPasswordSent =>
      'Foi enviada uma solicitação para redefinir a sua senha.\nVerifique a sua caixa de entrada, por favor.';

  @override
  String get resetPasswordNeedsUser =>
      'Informe primeiro o servidor, o banco de dados e o usuário.';

  @override
  String get openReport => 'Abrir relatório';

  @override
  String get printReport => 'Imprimir relatório';

  @override
  String get aboutTranslationsTryton =>
      'Muitos textos das traduções do projeto Tryton';

  @override
  String get demoPasswordHint => 'Servidor de demonstração: senha “demo”';

  @override
  String get serverUnreachable =>
      'Não é possível contactar o servidor. Verifique o endereço do servidor e a ligação de rede.';

  @override
  String get certificateNotTrusted =>
      'Sem ligação segura (HTTPS) ao servidor: o certificado não é fidedigno ou o servidor não oferece HTTPS. Adicione o certificado ao ficheiro ca_certs no diretório de configuração ou aos certificados fidedignos do sistema.';

  @override
  String get connectionLost =>
      'A ligação foi interrompida enquanto o servidor processava o pedido. O servidor pode ter executado a ação – recarregue os dados antes de tentar novamente.';

  @override
  String get waitAbandoned =>
      'Deixou de esperar pelo servidor. Ele pode ainda estar a processar o pedido; o resultado é desconhecido – recarregue os dados.';

  @override
  String get serverTimeout =>
      'O servidor não concluiu a solicitação a tempo (tempo esgotado). Se o servidor a interrompeu, nada foi alterado; atrás de um proxy ela ainda pode estar em execução – recarregue os dados antes de tentar novamente.';

  @override
  String waitingForServer(String elapsed) {
    return 'A aguardar o servidor… $elapsed';
  }

  @override
  String get stopWaiting => 'Deixar de esperar';

  @override
  String get appearance => 'Aparência';

  @override
  String get theme => 'Tema';

  @override
  String get menuSize => 'Tamanho do menu';

  @override
  String get menuSizeAuto => 'Automático';

  @override
  String get menuSizeSmall => 'Pequeno';

  @override
  String get menuSizeNormal => 'Normal';

  @override
  String get menuSizeLarge => 'Grande';

  @override
  String get menuSizeXLarge => 'Muito grande';

  @override
  String get menuSizeHint =>
      'Automático: grande em tablets e telefones, normal no computador.';

  @override
  String get controlsSize => 'Tamanho dos controles';

  @override
  String get updates => 'Atualizações';

  @override
  String get updateCheck => 'Procurar atualizações';

  @override
  String get updateIncludeBeta => 'Incluir versões de teste (beta)';

  @override
  String get updateCheckNow => 'Verificar agora';

  @override
  String get updateNone => 'Nenhuma atualização disponível';

  @override
  String updateAvailable(String version) {
    return 'Nova versão $version disponível';
  }

  @override
  String get updateDownload => 'Baixar';

  @override
  String get updateCheckFailed => 'Não foi possível procurar atualizações';

  @override
  String get textMore => 'mais';

  @override
  String get enlarge => 'Ampliar';

  @override
  String get shrink => 'Reduzir';

  @override
  String loginWith(String name) {
    return 'Entrar com $name';
  }

  @override
  String get loginServiceWaiting =>
      'A aguardar o início de sessão no navegador…';

  @override
  String get couldNotGetSession => 'Não foi possível iniciar uma sessão.';

  @override
  String loginServicePortInUse(int port) {
    return 'A porta $port do serviço de início de sessão está a ser usada por outro programa. Escolha outra porta nos perfis.';
  }

  @override
  String get loginServiceBrowserFailed => 'Não foi possível abrir o navegador.';

  @override
  String get loginServicePort =>
      'Porta para o redirecionamento do serviço de início de sessão';

  @override
  String get loginServicePortInvalid => 'Introduza uma porta entre 1 e 65535.';

  @override
  String get importConfig => 'Importar certificados ou perfis…';

  @override
  String get exportConfig => 'Exportar…';

  @override
  String get configImportInvalid =>
      'O ficheiro não contém certificados nem perfis de ligação.';

  @override
  String get configWriteFailed => 'Não foi possível escrever o ficheiro.';

  @override
  String trustCertificates(String file, int count) {
    return 'Confiar nos certificados de “$file” ($count novos)? A aplicação aceitará então qualquer servidor que se identifique com eles. Importe apenas ficheiros de uma fonte fidedigna.';
  }

  @override
  String certificatesImported(int count) {
    return 'Certificados adicionados: $count';
  }

  @override
  String profilesImported(int count) {
    return 'Perfis adicionados: $count. São guardados com OK.';
  }

  @override
  String get displayError => 'Não foi possível mostrar esta parte.';

  @override
  String get displayErrorNotice =>
      'Não foi possível mostrar uma parte da página. Abra a aba novamente se faltar algo.';
}
