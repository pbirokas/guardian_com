// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Guardian Com';

  @override
  String get appSubtitle => 'Sichere Kommunikation für Organisationen';

  @override
  String get noConnection => 'Keine Verbindung';

  @override
  String get connectionErrorMessage =>
      'Die App kann den Server nicht erreichen. Sobald wieder eine Verbindung besteht, geht es automatisch weiter.';

  @override
  String get connectionRetry => 'Erneut versuchen';

  @override
  String get sharePickerTitle => 'Teilen in Chat';

  @override
  String get noConversations => 'Keine Chats vorhanden';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get close => 'Schließen';

  @override
  String get save => 'Speichern';

  @override
  String get delete => 'Löschen';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get remove => 'Entfernen';

  @override
  String get create => 'Erstellen';

  @override
  String get invite => 'Einladen';

  @override
  String get add => 'Hinzufügen';

  @override
  String get accept => 'Annehmen';

  @override
  String get reject => 'Ablehnen';

  @override
  String get transfer => 'Übertragen';

  @override
  String get leave => 'Verlassen';

  @override
  String get archive => 'Archivieren';

  @override
  String get restore => 'Aus Archiv wiederherstellen';

  @override
  String get back => 'Zurück';

  @override
  String get yes => 'Ja';

  @override
  String get no => 'Nein';

  @override
  String errorMessage(String message) {
    return 'Fehler: $message';
  }

  @override
  String get updateAvailableTitle => 'Update verfügbar';

  @override
  String get updateRecommendedBody =>
      'Eine neuere Version von Guardian Com ist verfügbar. Bitte aktualisiere, um von den neuesten Verbesserungen zu profitieren.';

  @override
  String get updateRequiredTitle => 'Update erforderlich';

  @override
  String get updateRequiredBody =>
      'Diese Version wird nicht mehr unterstützt. Bitte aktualisiere Guardian Com, um die App weiter zu nutzen.';

  @override
  String get updateNowButton => 'Jetzt aktualisieren';

  @override
  String get updateLaterButton => 'Später';

  @override
  String get emailAddress => 'E-Mail-Adresse';

  @override
  String get emailHint => 'name@beispiel.de';

  @override
  String get invalidEmailAddress => 'Ungültige E-Mail-Adresse';

  @override
  String get sendSignInLink => 'Code senden';

  @override
  String get emailLinkHint =>
      'Wir senden dir einen 6-stelligen Code per E-Mail.\nKein Passwort nötig.';

  @override
  String signInFailed(String error) {
    return 'Anmeldung fehlgeschlagen: $error';
  }

  @override
  String get linkSent => 'Code gesendet!';

  @override
  String linkSentDescription(String email) {
    return 'Wir haben einen 6-stelligen Code an\n$email gesendet.';
  }

  @override
  String get verifyCode => 'Bestätigen';

  @override
  String get desktopLinkInstructions =>
      'Öffne die E-Mail in deinem Browser, klicke auf den Link\nund kopiere die vollständige URL aus der Adressleiste.';

  @override
  String get pasteLinkLabel => 'Link aus Browser einfügen';

  @override
  String get signIn => 'Anmelden';

  @override
  String get password => 'Passwort';

  @override
  String get register => 'Registrieren';

  @override
  String get noAccount => 'Noch kein Konto? Registrieren';

  @override
  String get alreadyHaveAccount => 'Bereits ein Konto? Anmelden';

  @override
  String get mobileLinkInstructions =>
      'Öffne die E-Mail und tippe auf den Link um dich anzumelden.';

  @override
  String get resend => 'Erneut senden';

  @override
  String get useOtherEmail => 'Andere E-Mail verwenden';

  @override
  String get invalidLink => 'Ungültiger Link. Bitte prüfe die URL.';

  @override
  String get invalidCode => 'Bitte gib den vollständigen 6-stelligen Code ein.';

  @override
  String get signInWithPassword => 'Mit Passwort anmelden';

  @override
  String get helpProfileTitle => 'Profil – Hilfe';

  @override
  String get helpProfilePhotoTitle => 'Profilbild ändern';

  @override
  String get helpProfilePhotoBody =>
      'Tippe auf das Kreissymbol mit deinem Avatar, um ein neues Bild aus der Galerie zu wählen. Das Bild wird auf 512 × 512 Pixel verkleinert. Tippe anschliessend oben rechts auf \'Speichern\'.';

  @override
  String get helpProfileNameTitle => 'Anzeigename';

  @override
  String get helpProfileNameBody =>
      'Der Anzeigename ist für alle Mitglieder sichtbar, mit denen du in einer Organisation bist. Ändere ihn im Textfeld und speichere mit \'Speichern\'.';

  @override
  String get helpProfileAppearanceTitle => 'Design & Sprache';

  @override
  String get helpProfileAppearanceBody =>
      'Unter \'Erscheinungsbild\' wählst du zwischen Hell, Dunkel und Systemstandard.\n\nUnter \'Sprache\' stellst du die App-Sprache ein (Deutsch oder Englisch). Die Änderung wird sofort übernommen.';

  @override
  String get helpProfileRelTitle => 'Verknüpfungen';

  @override
  String get helpProfileRelBody =>
      'Der Eintrag \'Meine Verknüpfungen\' führt zur Seite, auf der du Eltern-Kind-Verbindungen verwalten kannst.';

  @override
  String get editProfile => 'Profil bearbeiten';

  @override
  String get newImageSelected =>
      'Neues Bild ausgewählt — speichern um zu übernehmen';

  @override
  String get displayName => 'Anzeigename';

  @override
  String get appearance => 'Erscheinungsbild';

  @override
  String get chatFontSize => 'Schriftgrösse im Chat';

  @override
  String get fontSizeSmall => 'Klein';

  @override
  String get fontSizeMedium => 'Mittel';

  @override
  String get fontSizeLarge => 'Gross';

  @override
  String get fontSizeXL => 'Sehr gross';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get language => 'Sprache';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'English';

  @override
  String get uiScale => 'Skalierung (Desktop)';

  @override
  String get signOut => 'Abmelden';

  @override
  String get profileSaved => 'Profil gespeichert.';

  @override
  String get privacyTitle => 'Datenschutz';

  @override
  String get visibility => 'Sichtbarkeit';

  @override
  String get showOnlineStatus => 'Online-Status anzeigen';

  @override
  String get showOnlineStatusSubtitle =>
      'Andere Mitglieder sehen wann du online bist';

  @override
  String get showLastSeen => 'Zuletzt gesehen';

  @override
  String get showLastSeenSubtitle =>
      'Andere Mitglieder sehen wann du zuletzt aktiv warst';

  @override
  String get showProfilePhoto => 'Profilbild sichtbar';

  @override
  String get showProfilePhotoSubtitle =>
      'Mitglieder können dein Profilbild sehen';

  @override
  String get legal => 'Rechtliches';

  @override
  String get privacyPolicy => 'Datenschutzerklärung';

  @override
  String get openInBrowser => 'Im Browser öffnen';

  @override
  String get data => 'Daten';

  @override
  String get deleteAccount => 'Konto löschen';

  @override
  String get deleteAccountSubtitle =>
      'Alle Daten werden unwiderruflich gelöscht';

  @override
  String get deleteAccountConfirmContent =>
      'Möchtest du dein Konto wirklich löschen? Das kann nicht rückgängig gemacht werden.\n\n• Profil, Mitgliedschaften und Einstellungen werden gelöscht.\n• Deine 1:1-Chats werden komplett gelöscht – auch für dein Gegenüber.\n• In Gruppen bleiben deine Nachrichten als „Nachricht gelöscht“ von „Gelöschter Nutzer“ stehen, ohne Text, Bilder oder Dateien.\n• Organisationen, in denen du allein bist, werden gelöscht.';

  @override
  String get deleteAccountBlockedTitle => 'Konto löschen nicht möglich';

  @override
  String get deleteAccountBlockedChild =>
      'Dein Konto ist mit einem Elternteil verknüpft. Dein Elternteil kann dein Konto unter „Meine Verknüpfungen“ löschen.';

  @override
  String get deleteAccountBlockedParent =>
      'Du hast noch aktive Verknüpfungen mit Kindern. Bitte hebe zuerst alle Verbindungen unter \"Meine Verknüpfungen\" auf.';

  @override
  String get deleteAccountBlockedOrgAdmin =>
      'Du bist Admin von Organisationen mit weiteren Mitgliedern. Übertrage dort zuerst die Admin-Rolle an ein anderes Mitglied oder lösche die Organisation.';

  @override
  String get deleteAccountBlockedRetry =>
      'Dein Konto kann gerade nicht gelöscht werden – inzwischen gibt es eine Sperre (z. B. ein neues Mitglied in deiner Organisation). Bitte versuche es erneut.';

  @override
  String get deleteAccountChecking => 'Prüfe…';

  @override
  String get deleteAccountInProgressTitle => 'Konto wird gelöscht…';

  @override
  String get deleteAccountInProgress =>
      'Deine Daten werden gelöscht. Das kann einige Minuten dauern.';

  @override
  String get deleteAccountDoneTitle => 'Konto gelöscht';

  @override
  String get deleteAccountDone => 'Dein Konto und deine Daten wurden gelöscht.';

  @override
  String get deleteAccountBackground =>
      'Die Löschung läuft auf dem Server weiter und wird automatisch abgeschlossen. Du wirst jetzt abgemeldet.';

  @override
  String deleteAccountFailed(String message) {
    return 'Konto konnte nicht gelöscht werden: $message';
  }

  @override
  String get childDeleteAccount => 'Konto des Kindes löschen';

  @override
  String childDeleteAccountTitle(String name) {
    return 'Konto von $name löschen?';
  }

  @override
  String childDeleteAccountConfirmContent(String name) {
    return 'Das Konto von $name wird unwiderruflich gelöscht. $name wird auf allen Geräten abgemeldet.\n\n• Profil, Mitgliedschaften und Einstellungen werden gelöscht.\n• Die 1:1-Chats von $name werden komplett gelöscht – auch für das Gegenüber (auch dein Chat mit $name).\n• In Gruppen bleiben die Nachrichten als „Nachricht gelöscht“ von „Gelöschter Nutzer“ stehen, ohne Text, Bilder oder Dateien.\n• Weitere verknüpfte Elternteile werden benachrichtigt.';
  }

  @override
  String get childDeleteAccountInProgressTitle => 'Konto wird gelöscht…';

  @override
  String childDeleteAccountInProgress(String name) {
    return 'Die Daten von $name werden gelöscht. Das kann einige Minuten dauern.';
  }

  @override
  String get childDeleteAccountDoneTitle => 'Konto gelöscht';

  @override
  String childDeleteAccountDone(String name) {
    return 'Das Konto von $name und die zugehörigen Daten wurden gelöscht.';
  }

  @override
  String get childDeleteAccountBackground =>
      'Die Löschung läuft auf dem Server weiter und wird automatisch abgeschlossen.';

  @override
  String childDeleteAccountBlocked(String name) {
    return 'Das Konto von $name kann gerade nicht gelöscht werden (z. B. weil die Verknüpfung inzwischen aufgehoben wurde). Bitte versuche es erneut.';
  }

  @override
  String get childDeleteAccountNotParent =>
      'Nur ein verknüpfter Elternteil kann dieses Konto löschen.';

  @override
  String get childAccountDeleting => 'Konto wird gelöscht…';

  @override
  String get deletedUser => 'Gelöschter Nutzer';

  @override
  String get childWithoutGuardian => 'Kein Guardian – Aktion erforderlich';

  @override
  String get notificationsTitle => 'Benachrichtigungen';

  @override
  String get notificationsHint =>
      'Diese Einstellungen gelten als Standard für alle Organisationen. Du kannst sie pro Organisation über das Glocken-Symbol anpassen.';

  @override
  String get messages => 'Nachrichten';

  @override
  String get newMessages => 'Neue Nachrichten';

  @override
  String get chatRequests => 'Chat-Anfragen';

  @override
  String get chatRequestsSubtitle => 'Wenn jemand einen Chat anfragt';

  @override
  String get organizations => 'Organisationen';

  @override
  String get invitations => 'Einladungen';

  @override
  String get invitationsSubtitle => 'Bei Einladungen in Organisationen';

  @override
  String get intervalAlways => 'Jede Nachricht';

  @override
  String get intervalHourly => 'Max. 1x pro Stunde';

  @override
  String get intervalDaily => 'Max. 1x pro Tag';

  @override
  String get intervalNever => 'Nie';

  @override
  String get keywordsTooltip => 'Schlüsselwörter';

  @override
  String get keywordsImportCsv => 'CSV importieren';

  @override
  String get keywordsExportCsv => 'CSV exportieren';

  @override
  String keywordsImported(int count) {
    return '$count Keywords importiert';
  }

  @override
  String get keywordsExported => 'Keywords als Datei gespeichert';

  @override
  String get keywordsExportFailed => 'Export fehlgeschlagen';

  @override
  String get editTooltip => 'Bearbeiten';

  @override
  String get editOrganization => 'Organisation bearbeiten';

  @override
  String get orgName => 'Name';

  @override
  String get category => 'Kategorie';

  @override
  String get orgTagFamilie => 'Familie';

  @override
  String get orgTagFreunde => 'Freunde';

  @override
  String get orgTagSchule => 'Schule';

  @override
  String get orgTagVereine => 'Vereine';

  @override
  String get orgTagSonstiges => 'Sonstiges';

  @override
  String get orgRetentionSectionTitle => 'Nachrichtenaufbewahrung';

  @override
  String orgRetentionDays(int days) {
    return '$days Tage';
  }

  @override
  String get keywordsHelpTitle => 'Schlüsselwörter – Hilfe';

  @override
  String get keywordsHelpBody =>
      'Wozu dienen Schlüsselwörter?\nAdmins und Moderatoren werden benachrichtigt, sobald eines dieser Wörter in einer Chat-Nachricht erscheint. So lassen sich sensible Themen oder Risikobegriffe frühzeitig erkennen.\n\nWörter hinzufügen\nGib ein Wort in das Textfeld ein und tippe auf \'+\' oder drücke Enter. Gross-/Kleinschreibung wird ignoriert – alles wird in Kleinbuchstaben gespeichert.\n\nWörter entfernen\nTippe auf das \'×\'-Symbol auf einem Chip.\n\nCSV-Import / Export\n• Import (Pfeil nach oben): Lade eine Textdatei mit einem Wort pro Zeile oder kommagetrennt.\n• Export (Pfeil nach unten): Speichere alle Wörter als CSV-Datei.\n\nÄnderungen werden erst nach \'Speichern\' übernommen.';

  @override
  String get keywordsTitle => 'Schlüsselwörter';

  @override
  String get keywordsDescription =>
      'Admins und Moderatoren werden benachrichtigt, wenn eines dieser Wörter in einem Chat auftaucht.';

  @override
  String get addKeywordHint => 'Neues Wort hinzufügen';

  @override
  String get noKeywordsDefined => 'Keine Schlüsselwörter definiert.';

  @override
  String get tabMembers => 'Mitglieder';

  @override
  String get helpDetailTopicMembersTitle => 'Mitgliederliste & Rollen';

  @override
  String get helpDetailTopicMembersBody =>
      'Im Tab \'Mitglieder\' siehst du alle aktiven Personen der Organisation mit ihrer Rolle (Admin, Moderator, Mitglied, Kind).\n\nAktionen im 3-Punkte-Menü (Admin):\n• Rolle ändern – Admin, Moderator oder Mitglied (bei Kind-Konten ist die Rolle gesperrt)\n• Guardian zuweisen – verbindet ein Kind mit einem Elternteil\n• Mitglied entfernen\n• Admin-Rolle übertragen\n\nKind-Konten: Konten die global als Kind registriert sind, behalten immer die Rolle \'Kind\' – unabhängig davon, was ein Admin einstellt.\n\nMitglieder können die Org selbst verlassen (ausser Admin).';

  @override
  String get helpDetailTopicMembersInviteTitle =>
      'Einladen, vorschlagen & importieren';

  @override
  String get helpDetailTopicMembersInviteBody =>
      'Admin / Moderator – \'+\'-Schaltfläche unten rechts:\n• Einzeln per E-Mail einladen (Rolle und ggf. Guardian wählbar)\n• Im \'Sheltered\'-Modus: Massenimport per CSV-Datei\n\nEingeladene Kinder: erscheinen als ausstehend, bis der Guardian die Einladung in \'Meine Verknüpfungen\' genehmigt.\n\nReguläres Mitglied – \'Mitglied vorschlagen\':\nSchlage eine Person vor. Admin oder Moderator muss den Vorschlag oben im Tab bestätigen.\n\nKind (Guardian-Modus) – \'Einzel-Chat anfragen\':\nSende eine Anfrage für einen 1:1-Chat. Admin oder Moderator genehmigt oder lehnt ab.';

  @override
  String get helpDetailTopicNotificationsTitle => 'Benachrichtigungen';

  @override
  String get helpDetailTopicNotificationsBody =>
      'Das Glocken-Symbol (oben rechts) steuert Benachrichtigungen für diese Organisation.\n\nNachrichten-Benachrichtigungen:\n• Jede Nachricht\n• Max. 1x pro Stunde (Standard)\n• Max. 1x pro Tag\n• Nie\n\nKind-Aktivität (Guardian):\nWird benachrichtigt wenn dein Kind eine Nachricht sendet oder empfängt. Intervall ebenfalls einstellbar.';

  @override
  String get helpDetailTopicChatsSendTitle => 'Chats – Nachrichten & Medien';

  @override
  String get helpDetailTopicChatsSendBody =>
      'Chat-Übersicht: Über die Symbole oben wechselst du zwischen Einzelchats, Gruppenchats und – falls vorhanden – überwachten Chats. Die neuesten Chats stehen oben. Eine Zahl oder ein Punkt am Symbol zeigt, dass dort neue Nachrichten warten.\n\nTextnachrichten: Tippe in das Eingabefeld und sende mit dem Pfeil-Symbol.\n\nBilder, Audio & Dateien: \'+\'-Symbol neben dem Textfeld:\n• Bilder aus der Galerie (JPEG, max. 2 MB)\n• Sprachnachricht aufnehmen (Mikrofon-Symbol)\n• Dateien senden (max. 5 MB)\n\nAntworten: Nachricht lang drücken → \'Antworten\'. Die Ursprungsnachricht erscheint als Zitat.\n\nReaktionen: Nachricht lang drücken → Emoji wählen (👍❤️😂😮😢😡👎). Erneut tippen entfernt die eigene Reaktion.\n\nNachrichten planen: \'+\' → Uhr-Symbol → Datum und Uhrzeit wählen.\n\nUmfragen (Sheltered-Gruppen): \'+\' → Umfrage-Symbol → Frage mit Optionen erstellen.\n\nGruppen umbenennen: Admin/Moderator kann den Gruppennamen über das Stift-Symbol oben rechts ändern. Jeder Teilnehmer kann ausserdem einen eigenen Anzeigenamen für einen Direkt-Chat vergeben (Stift-Symbol im Chat oder langer Druck auf den Chat).';

  @override
  String get helpDetailTopicChatsModTitle => 'Nachrichten moderieren & melden';

  @override
  String get helpDetailTopicChatsModBody =>
      'Eigene Nachrichten bearbeiten: Nachricht lang drücken → \'Bearbeiten\'. Bearbeitete Nachrichten werden im Moderations-Log archiviert.\n\nAdmin/Moderator – Nachrichten verwalten:\n• Fremde Nachrichten bearbeiten oder löschen\n• Nachricht anpinnen → erscheint als Banner oben im Chat\n\nMelden: Fremde Nachricht lang drücken → \'Melden\'. Admin und Moderatoren werden benachrichtigt und sehen die Meldung über das Fahnen-Symbol oben in der Organisation.';

  @override
  String get helpDetailTopicPinnwandTitle => 'Pinnwand lesen';

  @override
  String get helpDetailTopicPinnwandBody =>
      'Die Pinnwand zeigt offizielle Ankündigungen der Organisation – kein Hin-und-Her wie im Chat, sondern gezielte Informationen von Admins und Moderatoren.\n\nBeiträge haben einen Titel, einen Text und optional ein Ablaufdatum. Abgelaufene Ankündigungen verschwinden automatisch.';

  @override
  String get helpDetailTopicPinnwandManageTitle =>
      'Ankündigungen erstellen & verwalten';

  @override
  String get helpDetailTopicPinnwandManageBody =>
      'Neue Ankündigung: Tippe auf das \'+\'-Symbol unten rechts → Titel und Text eingeben.\n\nAblaufdatum: Optional kannst du festlegen, bis wann eine Ankündigung sichtbar ist. Nach diesem Datum wird sie automatisch ausgeblendet.\n\nBearbeiten oder löschen: Tippe auf das Drei-Punkte-Menü einer Ankündigung.';

  @override
  String get helpDetailTopicReportsTitle => 'Meldungen';

  @override
  String get helpDetailTopicReportsBody =>
      'Das Fahnen-Symbol oben neben der Glocke öffnet die Meldungen. Es ist nur für Admins und Moderatoren sichtbar; die Zahl daran zeigt offene Meldungen.\n\nHier werden gemeldete Nachrichten aufgelistet. Du kannst:\n• Zur gemeldeten Nachricht im Chat springen\n• Die Nachricht löschen\n• Die Meldung als geprüft archivieren\n\nArchivierte Meldungen werden ausgeblendet – der Toggle oben zeigt sie wieder an.';

  @override
  String get tabChats => 'Chats';

  @override
  String get tabReports => 'Meldungen';

  @override
  String childChatRequests(int count) {
    return 'Chat-Anfragen deiner Kinder ($count)';
  }

  @override
  String pendingRequests(int count) {
    return 'Ausstehende Anfragen ($count)';
  }

  @override
  String monitoredChats(int count) {
    return 'Überwachte Chats ($count)';
  }

  @override
  String archivedChats(int count) {
    return 'Archiviert ($count)';
  }

  @override
  String get noChatsGuardian =>
      'Noch keine Chats.\nStelle eine Anfrage um zu starten.';

  @override
  String get createGroup => 'Gruppe erstellen';

  @override
  String get groupName => 'Gruppenname';

  @override
  String get addMembers => 'Mitglieder hinzufügen';

  @override
  String get csvImport => 'CSV importieren';

  @override
  String get inviteMember => 'Mitglied einladen';

  @override
  String get suggestMember => 'Mitglied vorschlagen';

  @override
  String get requestChat => 'Einzel-Chat anfragen';

  @override
  String suggestions(int count) {
    return 'Vorschläge ($count)';
  }

  @override
  String pendingChildInvitations(int count) {
    return 'Ausstehende Kind-Einladungen ($count)';
  }

  @override
  String get noMembers => 'Noch keine Mitglieder';

  @override
  String get inviteMemberTitle => 'Mitglied einladen';

  @override
  String get role => 'Rolle';

  @override
  String get guardians => 'Guardians (Elternteile)';

  @override
  String get childGuardianHint =>
      'Das Kind wird erst hinzugefügt, wenn ein Guardian zustimmt.';

  @override
  String get noGuardiansAvailable => 'Keine Mitglieder als Guardian verfügbar.';

  @override
  String get inviteSentChild =>
      'Einladung gesendet. Das Kind wird nach Registrierung und Guardian-Zustimmung hinzugefügt.';

  @override
  String get inviteSent => 'Einladung gesendet.';

  @override
  String get requestChatTitle => 'Einzel-Chat anfragen';

  @override
  String get requestChatSubtitle => 'Mit wem möchtest du chatten?';

  @override
  String get requestChatHint =>
      'Deine Anfrage wird von einem Admin oder Moderator geprüft.';

  @override
  String get requestChatButton => 'Anfragen';

  @override
  String get chatRequestSent => 'Chat-Anfrage wurde gesendet.';

  @override
  String get suggestMemberTitle => 'Mitglied vorschlagen';

  @override
  String get guardian => 'Guardian';

  @override
  String get suggest => 'Vorschlagen';

  @override
  String get suggestionSent =>
      'Vorschlag wurde eingereicht und wartet auf Genehmigung.';

  @override
  String get orgNotificationsTitle => 'Benachrichtigungen dieser Org';

  @override
  String get noMessages => 'Noch keine Nachrichten';

  @override
  String get loadingLabel => 'Wird geladen …';

  @override
  String get selectChatHint =>
      'Wähle links einen Chat aus, um ihn hier zu öffnen.';

  @override
  String get hideArchived => 'Archivierte ausblenden';

  @override
  String showArchived(int count) {
    return 'Archivierte anzeigen ($count)';
  }

  @override
  String get noReports => 'Keine Meldungen';

  @override
  String get noPendingReports => 'Keine ausstehenden Meldungen';

  @override
  String get reportPending => 'Ausstehend';

  @override
  String get reportReviewed => 'Geprüft · Archiviert';

  @override
  String get markReviewed => 'Als geprüft markieren';

  @override
  String get deleteMessage => 'Nachricht löschen';

  @override
  String get deleteMessageTitle => 'Nachricht löschen';

  @override
  String get deleteMessageContent =>
      'Diese Nachricht wird dauerhaft gelöscht und der Report als geprüft markiert.';

  @override
  String get pendingApproval => 'Wartet auf Genehmigung';

  @override
  String get approveTooltip => 'Genehmigen';

  @override
  String get rejectTooltip => 'Ablehnen';

  @override
  String get roleAdmin => 'Admin';

  @override
  String get roleModerator => 'Moderator';

  @override
  String get roleMember => 'Mitglied';

  @override
  String get roleChild => 'Kind';

  @override
  String get notificationSettings => 'Benachrichtigungseinstellungen';

  @override
  String get leaveOrganization => 'Organisation verlassen';

  @override
  String get changeGuardians => 'Guardians ändern';

  @override
  String get startChat => 'Einzel-Chat starten';

  @override
  String get changeRole => 'Rolle ändern';

  @override
  String get transferAdmin => 'Admin-Rolle übertragen';

  @override
  String get noActionsAvailable => 'Keine Aktionen verfügbar.';

  @override
  String guardiansFor(String name) {
    return 'Guardians für $name';
  }

  @override
  String roleFor(String name) {
    return 'Rolle für $name';
  }

  @override
  String get removeMemberTitle => 'Mitglied entfernen';

  @override
  String removeMemberContent(String name) {
    return '$name wirklich entfernen?';
  }

  @override
  String get leaveOrgTitle => 'Organisation verlassen';

  @override
  String leaveOrgContent(String name) {
    return 'Möchtest du die Organisation \"$name\" wirklich verlassen?';
  }

  @override
  String get transferAdminTitle => 'Admin-Rolle übertragen';

  @override
  String transferAdminContent(String name) {
    return 'Möchtest du die Admin-Rolle an $name übertragen?\n\nDu wirst danach ein normales Mitglied dieser Organisation.';
  }

  @override
  String get childActivityNotifications => 'Kind-Aktivität Benachrichtigungen';

  @override
  String get pendingChildSubtitle => 'Wartet auf deine Zustimmung';

  @override
  String get pendingChildGuardianSubtitle =>
      'Wartet auf Bestätigung durch die Organisation';

  @override
  String get approveChildTooltip => 'Zustimmen';

  @override
  String memberAdded(String name) {
    return '$name wurde hinzugefügt.';
  }

  @override
  String get withdrawInvitationTitle => 'Einladung zurückziehen';

  @override
  String withdrawInvitationContent(String email) {
    return 'Einladung für $email wirklich zurückziehen?';
  }

  @override
  String get withdraw => 'Zurückziehen';

  @override
  String get tabPinboard => 'Pinnwand';

  @override
  String announcementExpiresOn(String date) {
    return 'Läuft ab: $date';
  }

  @override
  String get announcementExpired => 'Abgelaufen';

  @override
  String get announcementSetExpiry => 'Ablaufdatum setzen';

  @override
  String get announcementNoExpiry => 'Kein Ablaufdatum';

  @override
  String get announcementRemoveExpiry => 'Ablaufdatum entfernen';

  @override
  String get pinnedMessage => 'Angepinnte Nachricht';

  @override
  String get pinMessage => 'Anpinnen';

  @override
  String get unpinMessage => 'Loslösen';

  @override
  String get anonymousPoll => 'Anonym';

  @override
  String get pollVotersTitle => 'Abstimmungsdetails';

  @override
  String get pollVoteNotifTitle => 'Neue Stimme';

  @override
  String pollVoteNotifBody(String name, String question) {
    return '$name hat an deiner Abstimmung \"$question\" teilgenommen.';
  }

  @override
  String get newAnnouncement => 'Ankündigung erstellen';

  @override
  String get editAnnouncement => 'Ankündigung bearbeiten';

  @override
  String get announcementTitleLabel => 'Titel';

  @override
  String get announcementContentLabel => 'Nachricht';

  @override
  String get noAnnouncements => 'Noch keine Ankündigungen';

  @override
  String get deleteAnnouncementTitle => 'Ankündigung löschen';

  @override
  String get deleteAnnouncementContent => 'Diese Ankündigung wirklich löschen?';

  @override
  String get deleteChatTitle => 'Chat löschen?';

  @override
  String get deleteChatContent =>
      'Der Chat und alle Nachrichten werden für alle Teilnehmer endgültig gelöscht. Das lässt sich nicht rückgängig machen.';

  @override
  String get announcementEdited => 'bearbeitet';

  @override
  String announcementBy(String name) {
    return 'von $name';
  }

  @override
  String get pinnwandNewAnnouncement => 'Ankündigung';

  @override
  String get pinnwandNewEvent => 'Termin';

  @override
  String get eventCreate => 'Termin erstellen';

  @override
  String get eventEdit => 'Termin bearbeiten';

  @override
  String get eventDelete => 'Termin löschen';

  @override
  String get eventDeleteConfirm => 'Diesen Termin wirklich löschen?';

  @override
  String get eventDate => 'Datum';

  @override
  String get eventTime => 'Uhrzeit';

  @override
  String get eventIncomplete => 'Bitte Titel, Datum und Uhrzeit angeben.';

  @override
  String get eventEndTime => 'Endzeit (optional)';

  @override
  String get eventLocation => 'Ort (optional)';

  @override
  String get eventDescription => 'Beschreibung (optional)';

  @override
  String get eventOpenInMaps => 'In Maps öffnen';

  @override
  String get eventRsvpYes => 'Zusagen';

  @override
  String get eventRsvpNo => 'Absagen';

  @override
  String get eventRsvpMaybe => 'Vorbehalt';

  @override
  String eventRsvpCount(int yes, int no, int maybe) {
    return '$yes Zusagen · $no Absagen · $maybe Vorbehalt';
  }

  @override
  String get eventAddToCalendar => 'Zum Kalender hinzufügen';

  @override
  String get eventCalendarExportSuccess => 'Zum Kalender hinzugefügt';

  @override
  String get eventCalendarExportError =>
      'Kalender konnte nicht geöffnet werden';

  @override
  String get eventNoRsvp => 'Noch keine Rückmeldungen';

  @override
  String get eventPast => 'Vergangener Termin';

  @override
  String get eventRsvpAttendees => 'Rückmeldungen';

  @override
  String eventRsvpYesLabel(int count) {
    return 'Zusagen ($count)';
  }

  @override
  String eventRsvpNoLabel(int count) {
    return 'Absagen ($count)';
  }

  @override
  String eventRsvpMaybeLabel(int count) {
    return 'Vorbehalt ($count)';
  }

  @override
  String get eventChildRsvp => 'Antwort deines Kindes';

  @override
  String get eventRsvpPublic => 'Rückmeldungen für alle sichtbar';

  @override
  String get scheduleMessage => 'Nachricht planen';

  @override
  String reactionsAllCount(int count) {
    return 'Alle · $count';
  }

  @override
  String get unknownUser => 'Unbekannt';

  @override
  String scheduledMessages(int count) {
    return 'Geplante Nachrichten ($count)';
  }

  @override
  String get scheduleFor => 'Senden am';

  @override
  String scheduledAt(String time) {
    return 'Geplant für $time';
  }

  @override
  String get cancelScheduled => 'Abbrechen';

  @override
  String get scheduleHint =>
      'Nachrichten werden nur gesendet solange die App geöffnet ist.';

  @override
  String get helpChatTitle => 'Chat – Hilfe';

  @override
  String get helpChatWriteTitle => 'Nachrichten schreiben & senden';

  @override
  String get helpChatWriteBody =>
      'Tippe deine Nachricht in das Textfeld und drücke den Senden-Pfeil. URLs im Text werden automatisch als anklickbare Links erkannt.';

  @override
  String get helpChatMediaTitle => 'Bilder, Audio & Dateien';

  @override
  String get helpChatMediaBody =>
      'Tippe auf das \'+\'-Symbol links neben dem Textfeld, um ein Bild aus der Galerie oder der Kamera zu wählen, eine Sprachaufnahme zu starten oder eine Datei anzuhängen.';

  @override
  String get helpChatReactTitle => 'Antworten & Reaktionen';

  @override
  String get helpChatReactBody =>
      'Halte eine Nachricht gedrückt, um ein Kontextmenü zu öffnen. Dort kannst du auf eine Nachricht antworten oder mit einem Emoji reagieren. Eine Antwort erscheint mit Vorschau der Originalnachricht.';

  @override
  String get helpChatScheduleTitle => 'Planen & Umfragen';

  @override
  String get helpChatScheduleBody =>
      'Im \'+\'-Menü kannst du eine Nachricht zeitgesteuert planen. In Gruppen mit \'Betreut\'-Modus ist ausserdem das Erstellen von Umfragen möglich.';

  @override
  String get helpChatModerateTitle => 'Nachrichten moderieren & bearbeiten';

  @override
  String get helpChatModerateBody =>
      'Du kannst eigene Nachrichten bearbeiten oder löschen. Administratoren und Moderatoren können zusätzlich beliebige Nachrichten löschen, bearbeiten oder anpinnen.';

  @override
  String get helpChatReportTitle => 'Melden, Kopieren & Suchen';

  @override
  String get helpChatReportBody =>
      'Halte eine Nachricht gedrückt und wähle \'Melden\', um Missbrauch zu melden, oder \'Kopieren\', um den Text zu kopieren. Mit dem Lupen-Symbol in der Titelleiste durchsuchst du alle Nachrichten.';

  @override
  String get searchMessages => 'Nachrichten suchen';

  @override
  String get searchHint => 'Suchen…';

  @override
  String get searchNoResults => 'Keine Treffer';

  @override
  String searchResults(int count) {
    return '$count Treffer';
  }

  @override
  String get reply => 'Antworten';

  @override
  String replyingTo(String name) {
    return 'Antwortet $name';
  }

  @override
  String get microphoneDenied => 'Mikrofon-Zugriff wurde verweigert.';

  @override
  String get createPollTitle => 'Umfrage erstellen';

  @override
  String get pollQuestion => 'Frage';

  @override
  String get pollOptions => 'Antwortmöglichkeiten';

  @override
  String get addOption => 'Option hinzufügen';

  @override
  String get multipleChoice => 'Mehrfachauswahl';

  @override
  String get addMemberTitle => 'Mitglied hinzufügen';

  @override
  String get allMembersInChat => 'Alle Mitglieder sind bereits im Chat.';

  @override
  String get membersTooltip => 'Mitglieder anzeigen';

  @override
  String get archivedReadOnly => 'Archiviert – nur lesen';

  @override
  String get pendingReadOnly =>
      'Wartet auf Genehmigung – Schreiben erst danach möglich';

  @override
  String sendError(String error) {
    return 'Fehler beim Senden: $error';
  }

  @override
  String get olderMessages => 'Ältere Nachrichten';

  @override
  String get copyText => 'Text kopieren';

  @override
  String get moderate => 'Moderieren';

  @override
  String get reportMessage => 'Nachricht melden';

  @override
  String get undoDeleteMessage => 'Löschen rückgängig machen';

  @override
  String get messageDeleted => 'Diese Nachricht wurde gelöscht.';

  @override
  String get deletedBadge => 'Gelöscht';

  @override
  String get confirmDeleteMessage => 'Nachricht wirklich löschen?';

  @override
  String get confirmDeleteMessageBody =>
      'Die Nachricht wird für alle anderen als gelöscht angezeigt. Du kannst das Löschen jederzeit rückgängig machen.';

  @override
  String get editedPrefix => 'bearbeitet · ';

  @override
  String get today => 'Heute';

  @override
  String get yesterday => 'Gestern';

  @override
  String get sendImage => 'Bild senden';

  @override
  String get sendFile => 'Datei senden (max. 5 MB)';

  @override
  String get voiceRecording => 'Sprachaufnahme';

  @override
  String get createPoll => 'Umfrage erstellen';

  @override
  String get messageHint => 'Nachricht schreiben...';

  @override
  String get attachmentTooltip => 'Anhang';

  @override
  String get voiceTooltip => 'Sprachnachricht';

  @override
  String get recordingIndicator => 'Aufnahme läuft…';

  @override
  String get endPollTitle => 'Umfrage beenden';

  @override
  String get endPollContent =>
      'Die Umfrage beenden? Danach kann nicht mehr abgestimmt werden.';

  @override
  String get endPoll => 'Beenden';

  @override
  String get pollClosed => 'Abgeschlossen';

  @override
  String get poll => 'Umfrage';

  @override
  String pollExpiresOn(String date) {
    return 'Endet am $date';
  }

  @override
  String get pollExpired => 'Abgelaufen';

  @override
  String get addExpiry => 'Ablaufdatum hinzufügen';

  @override
  String get noExpiry => 'Kein Ablaufdatum';

  @override
  String votes(int count) {
    return '$count Stimmen';
  }

  @override
  String get oneVote => '1 Stimme';

  @override
  String get removeMembersTitle => 'Mitglieder entfernen';

  @override
  String removeMemberFromChat(String name) {
    return '$name aus dem Chat entfernen?';
  }

  @override
  String moderatedBy(String name) {
    return 'von $name moderiert';
  }

  @override
  String get moderatedByModerator => 'von Moderator moderiert';

  @override
  String get helpImportTitle => 'Massenimport – Hilfe';

  @override
  String get helpImportFormatTitle => 'CSV-Format';

  @override
  String get helpImportFormatBody =>
      'Die Datei muss die Spalten email, rolle und guardians enthalten (Kopfzeile optional). Als Trennzeichen werden , und ; automatisch erkannt.\n\nBeispiel:\nemail;rolle;guardians\nkind@schule.de;kind;eltern@schule.de\nmitglied@schule.de;mitglied;';

  @override
  String get helpImportRolesTitle => 'Gültige Rollen';

  @override
  String get helpImportRolesBody =>
      'mitglied (oder member) · moderator (oder mod) · kind (oder child)\n\nGross-/Kleinschreibung wird ignoriert.';

  @override
  String get helpImportChildrenTitle => 'Kinder importieren';

  @override
  String get helpImportChildrenBody =>
      'Für Zeilen mit der Rolle \'kind\' muss die Guardians-Spalte mindestens eine E-Mail-Adresse enthalten. Die genannten Guardians müssen bereits Mitglieder dieser Organisation sein.';

  @override
  String get helpImportPreviewTitle => 'Vorschau & Validierung';

  @override
  String get helpImportPreviewBody =>
      'Nach dem Laden der Datei wird jede Zeile geprüft. Ein rotes Symbol zeigt einen Fehler (Zeile wird nicht importiert), ein gelbes Symbol zeigt eine Warnung (Import trotzdem möglich).';

  @override
  String get helpImportRunTitle => 'Import starten';

  @override
  String get helpImportRunBody =>
      'Tippe oben rechts auf \'X importieren\'. Die Schaltfläche erscheint nur, wenn mindestens eine gültige Zeile vorhanden ist. Nach dem Import zeigt ein Log-Protokoll für jede Zeile ob sie erfolgreich war oder fehlgeschlagen ist.';

  @override
  String get importMembers => 'Mitglieder importieren';

  @override
  String get selectCsvFile => 'CSV-Datei auswählen';

  @override
  String importCount(int count) {
    return '$count importieren';
  }

  @override
  String csvRowsValid(int total, int valid) {
    return '$total Zeilen · $valid gültig';
  }

  @override
  String csvRowsErrors(int total, int valid, int errors) {
    return '$total Zeilen · $valid gültig · $errors fehlerhaft';
  }

  @override
  String importSuccess(int count) {
    return '$count eingeladen';
  }

  @override
  String importSuccessWithErrors(int count, int errors) {
    return '$count eingeladen, $errors Fehler';
  }

  @override
  String get invalidEmail2 => 'Ungültige E-Mail';

  @override
  String unknownRole(String role) {
    return 'Unbekannte Rolle: \"$role\"';
  }

  @override
  String get guardianMissing => 'Guardian fehlt';

  @override
  String get noGuardianInOrg => 'Kein Guardian in dieser Org gefunden';

  @override
  String guardianNotInOrg(String emails) {
    return 'Guardian nicht in Org: $emails';
  }

  @override
  String get donationTitle => 'Guardian Com unterstützen';

  @override
  String get donationContent =>
      'Guardian Com ist kostenlos und werbefrei. Wenn dir die App gefällt, freue ich mich über eine kleine Spende!';

  @override
  String get kofiButton => 'Ko-fi spenden';

  @override
  String get paypalButton => 'PayPal spenden';

  @override
  String get maybeLater => 'Vielleicht später';

  @override
  String get neverShowAgain => 'Nicht mehr anzeigen';

  @override
  String get batteryOptTitle => 'Akku-Optimierung deaktivieren';

  @override
  String get batteryOptContent =>
      'Für zuverlässige Push-Benachrichtigungen empfiehlt es sich, die Akku-Optimierung für Guardian Com zu deaktivieren. Andernfalls kann Android Benachrichtigungen im Hintergrund verzögern oder blockieren.';

  @override
  String get batteryOptSetup => 'Jetzt einrichten';

  @override
  String get batteryOptDontAsk => 'Nicht mehr fragen';

  @override
  String get aboutApp => 'Über die App';

  @override
  String get aboutAppDialogTitle => 'Guardian Com';

  @override
  String get aboutAppDescription =>
      'Sichere, beaufsichtigte Kommunikation für Organisationen – kostenlos und werbefrei.';

  @override
  String get openSourceLicenses => 'Open-Source-Lizenzen';

  @override
  String get githubRepository => 'GitHub-Repository';

  @override
  String typingOne(String name) {
    return '$name schreibt…';
  }

  @override
  String typingMultiple(String names) {
    return '$names schreiben…';
  }

  @override
  String get createOrganization => 'Organisation erstellen';

  @override
  String get orgNameLabel => 'Name der Organisation';

  @override
  String get myOrganizations => 'Meine Organisationen';

  @override
  String get helpLabel => 'Hilfe';

  @override
  String get helpTourButton => 'Tour starten';

  @override
  String get helpOrgTopicOrgsTitle => 'Was sind Organisationen?';

  @override
  String get helpOrgTopicOrgsBody =>
      'Organisationen sind Gruppen für sichere Kommunikation – z. B. Familie, Schule oder Verein. Du kannst selbst Organisationen erstellen oder per Einladung beitreten.';

  @override
  String get helpOrgTopicRolesTitle => 'Rollen';

  @override
  String get helpOrgTopicRolesBody =>
      'Admin – Volle Kontrolle, verwaltet alle Mitglieder und Einstellungen.\nModerator – Kann Chats einsehen und genehmigen.\nMitglied – Kann Chats anfordern und kommunizieren.\nKind – Eingeschränkt, benötigt einen Guardian und Eltern-Zustimmung bei Einladungen.';

  @override
  String get helpOrgTopicInviteTitle => 'Mitglieder einladen';

  @override
  String get helpOrgTopicInviteBody =>
      'Öffne eine Organisation → tippe auf das Personen-Symbol → E-Mail eingeben und Rolle wählen. Als Admin kannst du mehrere Mitglieder per CSV-Datei importieren.';

  @override
  String get helpOrgTopicFamilyTitle => 'Eltern-Kind-Verknüpfung';

  @override
  String get helpOrgTopicFamilyBody =>
      'Kind-Konten sind global auf die Rolle \'Kind\' gesperrt. Wird ein Kind in eine Org eingeladen, müssen die Eltern zuerst zustimmen. Der Baum-Button oben öffnet deine Familienübersicht.';

  @override
  String get tourStepProfileTitle => 'Profil & Einstellungen';

  @override
  String get tourStepProfileDesc =>
      'Tippe hier um dein Profil zu bearbeiten, Benachrichtigungen anzupassen oder dich abzumelden.';

  @override
  String get tourStepFamilyTitle => 'Familienübersicht';

  @override
  String get tourStepFamilyDesc =>
      'Öffnet deine verifizierten Eltern- und Kind-Verbindungen. Das Badge zeigt ausstehende Aktionen.';

  @override
  String get tourStepOrgCardTitle => 'Deine Organisationen';

  @override
  String get tourStepOrgCardDesc =>
      'Tippe auf eine Karte um die Organisation zu öffnen. Als Admin siehst du oben rechts ein Menü mit weiteren Optionen.';

  @override
  String get tourStepFabTitle => 'Organisation erstellen';

  @override
  String get tourStepFabDesc =>
      'Tippe hier um eine neue Organisation zu erstellen und Chat-Modus sowie Kategorie festzulegen.';

  @override
  String get tourOrgStartButton => 'Tour starten';

  @override
  String get tourOrgTabsTitle => 'Tabs im Überblick';

  @override
  String get tourOrgTabsDesc =>
      'Die Tabs oben gliedern die Organisation: Mitglieder, Chats und Pinnwand.';

  @override
  String get tourOrgMembersTitle => 'Mitglieder verwalten';

  @override
  String get tourOrgMembersDesc =>
      'Hier siehst du alle Mitglieder mit ihrer Rolle. Als Admin kannst du Rollen ändern, neue Mitglieder einladen und Guardians zuweisen.';

  @override
  String get tourOrgChatTitle => 'Chats';

  @override
  String get tourOrgChatDesc =>
      'Alle Gespräche dieser Organisation. Im Guardian-Modus müssen Chats zuerst genehmigt werden — ausstehende Anfragen erscheinen oben.';

  @override
  String get tourOrgGuardianChatTitle => 'Kind-Aktivität';

  @override
  String get tourOrgGuardianChatDesc =>
      'Hier siehst du die Chat-Anfragen deiner Kinder und alle Gespräche in denen du als Guardian eingetragen bist.';

  @override
  String get tourOrgPinnwandTitle => 'Pinnwand';

  @override
  String get tourOrgPinnwandDesc =>
      'Ankündigungen für alle Mitglieder. Admins und Moderatoren können Beiträge erstellen, bearbeiten und löschen.';

  @override
  String get tourOrgReportsTitle => 'Meldungen';

  @override
  String get tourOrgReportsDesc =>
      'Gemeldete Nachrichten von Mitgliedern landen hier. Du kannst sie prüfen und gegebenenfalls moderieren.';

  @override
  String get tourOrgMenuTitle => 'Org-Einstellungen';

  @override
  String get tourOrgMenuDesc =>
      'Das Drei-Punkte-Menü gibt dir Zugriff auf Org-Bearbeitung, Schlüsselwörter für die Inhaltsüberwachung und das Änderungsprotokoll.';

  @override
  String get tourOrgNotifTitle => 'Benachrichtigungen';

  @override
  String get tourOrgNotifDesc =>
      'Hier stellst du ein wie oft du Benachrichtigungen für diese Organisation erhältst — von \'Jede Nachricht\' bis \'Stumm\'.';

  @override
  String get childSummaryTitle => 'Aktivitätszusammenfassung';

  @override
  String get summaryPeriod24h => '24 Stunden';

  @override
  String get summaryPeriod7d => '7 Tage';

  @override
  String get summaryError =>
      'Zusammenfassung konnte nicht geladen werden. Bitte versuche es später erneut.';

  @override
  String get summaryNoActivity => 'In diesem Zeitraum gab es keine Aktivität.';

  @override
  String summaryGeneratedAt(String time) {
    return 'Erstellt am $time';
  }

  @override
  String summaryLastActive(String time) {
    return 'Zuletzt aktiv: $time';
  }

  @override
  String summarySent(int count) {
    return '$count gesendet';
  }

  @override
  String summaryReceived(int count) {
    return '$count empfangen';
  }

  @override
  String get summaryButtonTooltip => 'Aktivitätszusammenfassung';

  @override
  String get noOrganizations => 'Noch keine Organisationen';

  @override
  String get archivedBadge => 'Archiviert';

  @override
  String get deleteOrgTitle => 'Organisation löschen?';

  @override
  String deleteOrgContent(String name) {
    return '\"$name\" und alle Mitgliedschaften werden unwiderruflich gelöscht.';
  }

  @override
  String get open => 'Öffnen';

  @override
  String get unarchive => 'Wiederherstellen';

  @override
  String get saveImage => 'Bild speichern';

  @override
  String get imageSaved => 'Bild gespeichert';

  @override
  String get helpRelTitle => 'Verknüpfungen – Hilfe';

  @override
  String get helpRelOverviewTitle => 'Was ist eine Eltern-Kind-Verknüpfung?';

  @override
  String get helpRelOverviewBody =>
      'Eine Verknüpfung verbindet ein Elternteil mit einem Kind. Das Kind erhält in allen Organisationen die Rolle \'Kind\' und kann ohne Genehmigung des Elternteils keiner neuen Organisation beitreten.';

  @override
  String get helpRelConnectTitle => 'Kind verbinden';

  @override
  String get helpRelConnectBody =>
      'Gib die E-Mail-Adresse des Kontos ein, das du als Kind verknüpfen möchtest, und tippe auf \'Anfrage senden\'. Das Kind muss die Anfrage anschliessend in dieser Ansicht bestätigen.';

  @override
  String get helpRelIncomingTitle => 'Eingehende Anfragen';

  @override
  String get helpRelIncomingBody =>
      'Wenn jemand eine Verknüpfungsanfrage an dich schickt, erscheint sie hier. Du kannst sie bestätigen oder ablehnen. Beim Bestätigen wirst du der Rolle \'Kind\' in allen deinen Organisationen zugewiesen.';

  @override
  String get helpRelConsentsTitle => 'Org-Einladungen genehmigen';

  @override
  String get helpRelConsentsBody =>
      'Wenn ein Kind zu einer Organisation eingeladen wird, erscheint die Einladung hier zur Genehmigung. Als Elternteil kannst du die Einladung freigeben oder ablehnen.';

  @override
  String get helpRelRevokeTitle => 'Verbindung trennen';

  @override
  String get helpRelRevokeBody =>
      'Tippe auf den Namen einer verknüpften Person und wähle \'Verbindung trennen\'. Kinder können die Verbindung nicht selbst auflösen – das kann nur das Elternteil tun. Über das Menü (⋮) am Kind kannst du auch das Konto deines Kindes löschen.';

  @override
  String get myRelationships => 'Meine Verknüpfungen';

  @override
  String get myParents => 'Meine Eltern';

  @override
  String get myChildren => 'Meine Kinder';

  @override
  String get noParents => 'Keine verifizierten Eltern';

  @override
  String get noChildren => 'Keine verifizierten Kinder';

  @override
  String get verifiedParent => 'Verifiziertes Elternteil';

  @override
  String get verifiedChild => 'Verifiziertes Kind';

  @override
  String get connectChild => 'Kind verknüpfen';

  @override
  String get connectChildHint => 'E-Mail-Adresse des Kindes eingeben';

  @override
  String get sendClaimRequest => 'Verknüpfungsanfrage senden';

  @override
  String get claimRequestSent => 'Anfrage gesendet.';

  @override
  String get claimRequestNotFound =>
      'Kein Benutzer mit dieser E-Mail gefunden.';

  @override
  String get claimRequestAlreadyExists =>
      'Eine Anfrage für diesen Benutzer existiert bereits.';

  @override
  String get claimRequestCancelTitle => 'Anfrage zurückziehen';

  @override
  String claimRequestCancelContent(String email) {
    return 'Verknüpfungsanfrage an $email wirklich zurückziehen?';
  }

  @override
  String incomingClaimRequests(int count) {
    return 'Eingehende Anfragen ($count)';
  }

  @override
  String wantsToBeYourParent(String name) {
    return '$name möchte dein Elternteil sein';
  }

  @override
  String get confirmClaim => 'Bestätigen';

  @override
  String get rejectClaim => 'Ablehnen';

  @override
  String get claimConfirmed => 'Verknüpfung bestätigt.';

  @override
  String get claimRejected => 'Anfrage abgelehnt.';

  @override
  String get revokeConnection => 'Verknüpfung aufheben';

  @override
  String get revokeConnectionTitle => 'Verknüpfung aufheben';

  @override
  String revokeConnectionContent(String name) {
    return 'Verknüpfung mit $name wirklich aufheben?';
  }

  @override
  String get roleConflictTitle => 'Rollenkonflikt';

  @override
  String roleConflictContent(String orgs) {
    return 'Als Kind-Konto sind andere Rollen nicht erlaubt. Folgende Organisationen sind betroffen:\n\n$orgs\n\nMöchtest du trotzdem fortfahren? Die Rollen in diesen Organisationen werden auf \'Kind\' geändert.';
  }

  @override
  String get childAccountLabel => 'Kind-Konto';

  @override
  String get childAccountHint =>
      'Dieses Konto ist als Kind markiert. Nur die Rolle \'Kind\' ist in Organisationen erlaubt.';

  @override
  String get isChildAccount => 'Als Kind markiert';

  @override
  String get parentConsentRequired => 'Eltern-Einwilligung erforderlich';

  @override
  String parentConsentRequiredContent(String name) {
    return '$name hat verifizierte Eltern. Die Einladung wird zur Genehmigung weitergeleitet.';
  }

  @override
  String pendingParentConsents(int count) {
    return 'Ausstehende Eltern-Einwilligungen ($count)';
  }

  @override
  String orgInvitationForChild(String orgName, String childName) {
    return '$orgName möchte $childName einladen';
  }

  @override
  String orgInvitationInvitedBy(String name) {
    return 'Eingeladen von $name';
  }

  @override
  String get approveOrgInvitation => 'Genehmigen';

  @override
  String get vetoOrgInvitation => 'Ablehnen';

  @override
  String get orgInvitationApproved => 'Einladung genehmigt.';

  @override
  String get orgInvitationVetoed => 'Einladung abgelehnt.';

  @override
  String get myFamily => 'Meine Familie';

  @override
  String get familyTreeTooltip => 'Familienübersicht';

  @override
  String get coParentsLabel => 'Weitere Eltern';

  @override
  String get onlyParent => 'Einziges Elternteil';

  @override
  String get pendingFamilyItems => 'Ausstehende Eltern-Kind-Aktionen';

  @override
  String systemMemberAdded(String targetName) {
    return '$targetName wurde zum Chat hinzugefügt';
  }

  @override
  String systemMemberRemoved(String targetName) {
    return '$targetName wurde aus dem Chat entfernt';
  }

  @override
  String get auditLog => 'Änderungsprotokoll';

  @override
  String get auditNoEntries => 'Noch keine Einträge';

  @override
  String get auditActionInvitationSent => 'Einladung verschickt';

  @override
  String get auditActionMemberConfirmed => 'Mitglied bestätigt';

  @override
  String get auditActionMemberRemoved => 'Mitglied entfernt';

  @override
  String get auditActionSettingsChanged => 'Einstellungen geändert';

  @override
  String get auditActionRoleChanged => 'Rolle geändert';

  @override
  String get auditActionAdminTransferred => 'Admin-Rolle übertragen';

  @override
  String get auditActionKeywordsChanged => 'Schlüsselwörter aktualisiert';

  @override
  String get auditActionGuardiansChanged => 'Guardian geändert';

  @override
  String auditBy(String name) {
    return 'von $name';
  }

  @override
  String get chatInfoTitle => 'Chat-Übersicht';

  @override
  String get chatParticipants => 'Teilnehmer';

  @override
  String get chatSupervisors => 'Überwacher';

  @override
  String get chatSupervisorHint => 'Personen, die diesen Chat nur lesen können';

  @override
  String get chatTypeGroup => 'Gruppe';

  @override
  String get chatTypeDirect => 'Direktnachricht';

  @override
  String get sectionGroups => 'Gruppenchats';

  @override
  String get sectionDirectChats => 'Einzelchats';

  @override
  String get sectionMonitoredChats => 'Überwachte Chats';

  @override
  String get noDirectChats => 'Noch keine Einzelchats.';

  @override
  String get noGroupChats => 'Noch keine Gruppenchats.';

  @override
  String get pollDetailsButton => 'Abstimmungs-Details';

  @override
  String get errorChildAccountRoleLocked =>
      'Dieses Konto ist als Kind-Konto registriert. Bitte wähle die Rolle \'Kind\' und weise mindestens einen Guardian zu.';

  @override
  String get errorRemoveLastGuardianTitle => 'Entfernen nicht möglich';

  @override
  String get errorRemoveLastGuardianContent =>
      'Dieses Mitglied ist der einzige Guardian eines oder mehrerer Kinder in dieser Organisation. Weise zuerst andere Guardians zu.';

  @override
  String get editGroup => 'Gruppe bearbeiten';

  @override
  String get groupImage => 'Gruppenbild';

  @override
  String get removeGroupImage => 'Bild entfernen';

  @override
  String get renameGroup => 'Gruppe umbenennen';

  @override
  String get personalChatName => 'Eigener Chatname';

  @override
  String get chatNameHint => 'Gruppenname';

  @override
  String get personalNameHint => 'Name nur für dich sichtbar';

  @override
  String get emailTab => 'Per E-Mail';

  @override
  String get addressBookTab => 'Aus Adressbuch';

  @override
  String get addressBookEmpty =>
      'Keine Kontakte aus anderen Organisationen verfügbar.';

  @override
  String get emailHidden => 'E-Mail versteckt';

  @override
  String get inviteErrorNotContact =>
      'Diese Person gehört nicht zu deinen Kontakten. Lade sie bitte per E-Mail ein.';

  @override
  String get errorChildRoleBlocked =>
      'Diese Person kann nicht als Kind eingeladen werden. Erwachsene als Kind einladen darf nur der Admin, und auch er nie, wenn die Person eigene Kinder hat, irgendwo Admin oder Moderator ist oder hier Guardian ist.';

  @override
  String get hideEmail => 'E-Mail-Adresse verstecken';

  @override
  String get hideEmailSubtitle =>
      'Deine E-Mail-Adresse wird anderen Mitgliedern nicht angezeigt';

  @override
  String get privacySettings => 'Datenschutz-Einstellungen';

  @override
  String get webInstallHintTitle => 'Guardian Com als App installieren';

  @override
  String get webInstallHintBody =>
      'Tippe in Safari auf „Teilen“ (Quadrat mit Pfeil) und dann auf „Zum Home-Bildschirm“. Danach startet Guardian Com wie eine App – im Vollbild und mit eigenem Symbol. Nur so sind auf iPhone und iPad auch Benachrichtigungen möglich.';

  @override
  String get webInstallHintDismiss => 'Verstanden';

  @override
  String get webPushTitle => 'Benachrichtigungen auf diesem Gerät';

  @override
  String get webPushOn =>
      'Eingeschaltet, auch wenn Guardian Com nicht geöffnet ist.';

  @override
  String get webPushOff =>
      'Ausgeschaltet. Du siehst Neues erst, wenn du Guardian Com öffnest.';

  @override
  String get webPushBlocked =>
      'Benachrichtigungen sind für Guardian Com blockiert. Erlaube sie in den Einstellungen deines Browsers oder Geräts.';

  @override
  String get webPushNeedsInstall =>
      'Auf iPhone und iPad geht das nur mit der installierten App: Tippe in Safari auf „Teilen“ (Quadrat mit Pfeil), dann auf „Zum Home-Bildschirm“ und starte Guardian Com von dort.';

  @override
  String get webPushUnsupported =>
      'Dieser Browser kann keine Benachrichtigungen anzeigen. iPhone und iPad brauchen mindestens iOS 16.4.';

  @override
  String get webPushFailed =>
      'Benachrichtigungen ließen sich nicht einschalten. Prüfe deine Internetverbindung und versuche es noch einmal. Manche Netze, zum Beispiel in Schulen, sperren sie.';

  @override
  String get webPushHintTitle => 'Keine Nachricht verpassen';

  @override
  String get webPushHintBody =>
      'Guardian Com kann dich auf diesem Gerät über neue Nachrichten und Anfragen informieren. Den Text einer Nachricht zeigen wir dabei nicht an.';

  @override
  String get webPushHintEnable => 'Einschalten';

  @override
  String get webPushHintLater => 'Später';

  @override
  String get signOutEverywhere => 'Auf allen Geräten abmelden';

  @override
  String get signOutEverywhereSubtitle =>
      'Zum Beispiel, wenn du ein Gerät verloren hast';

  @override
  String get signOutEverywhereContent =>
      'Du wirst überall abgemeldet, auch hier. Bis zur nächsten Anmeldung bekommt kein Gerät mehr Benachrichtigungen.';

  @override
  String get webInstallPromptBody =>
      'Installiere Guardian Com auf diesem Gerät: mit eigenem Symbol, im eigenen Fenster und ohne Browserleiste.';

  @override
  String get webInstallPromptInstall => 'Installieren';

  @override
  String get webInstallPromptLater => 'Später';

  @override
  String get parentGuidesTitle => 'Kurzanleitungen für Eltern (PDF)';

  @override
  String get parentGuideAndroid => 'Android';

  @override
  String get parentGuideApple => 'iPhone und iPad';

  @override
  String get relationsLoadError => 'Konnte nicht geladen werden.';

  @override
  String get relationsRetry => 'Erneut versuchen';

  @override
  String get claimErrorCannotClaimSelf =>
      'Du kannst dich nicht mit dir selbst oder deinem eigenen Elternteil verknüpfen.';

  @override
  String get claimErrorChildCannotClaim =>
      'Kinder-Konten können keine Eltern-Anfragen senden.';

  @override
  String get claimErrorHasSupervisorRole =>
      'Du bist in einer Organisation Admin oder Moderator und kannst deshalb kein Kind-Konto werden. Gib die Rolle zuerst ab oder lehne die Anfrage ab.';

  @override
  String get claimErrorIsParent =>
      'Du bist selbst als Elternteil verknüpft und kannst deshalb kein Kind-Konto werden.';

  @override
  String get claimErrorRequesterIsChild =>
      'Diese Anfrage kommt von einem Kind-Konto und kann nicht bestätigt werden.';

  @override
  String get claimErrorExpired => 'Diese Anfrage ist abgelaufen.';

  @override
  String get chessTitle => 'Schach';

  @override
  String get chessEnableTitle => 'Schach';

  @override
  String get chessEnableSubtitle =>
      'Mitglieder können Chat-Partner zu einer Partie herausfordern';

  @override
  String get chessChallengeAction => '♟ Schach herausfordern';

  @override
  String get chessNeedsChatTitle => 'Erst einen Chat anfragen?';

  @override
  String chessNeedsChatBody(String name) {
    return 'Schach spielen kannst du mit allen, mit denen du einen freigegebenen Einzel-Chat hast. Mit $name gibt es noch keinen. Soll eine Chat-Anfrage gesendet werden? Sobald die Organisation sie freigibt, kannst du $name herausfordern.';
  }

  @override
  String get chessNeedsChatButton => 'Chat anfragen';

  @override
  String chessChatRequested(String name) {
    return 'Chat-Anfrage gesendet. Sobald sie freigegeben ist, kannst du $name herausfordern.';
  }

  @override
  String get chessChatPendingTitle => 'Chat wartet auf Freigabe';

  @override
  String chessChatPendingBody(String name) {
    return 'Euer Einzel-Chat ist noch nicht freigegeben. Sobald die Organisation ihn freigibt, kannst du $name herausfordern.';
  }

  @override
  String chessChatNotApproved(String name) {
    return 'Der Chat mit $name ist archiviert oder abgelehnt. Schach geht erst wieder, wenn er freigegeben ist.';
  }

  @override
  String chessChallengeTitle(String name) {
    return 'Partie gegen $name';
  }

  @override
  String get chessChooseColor => 'Mit welcher Farbe möchtest du spielen?';

  @override
  String get chessColorRandom => 'Zufall';

  @override
  String get chessColorWhite => 'Weiß';

  @override
  String get chessColorBlack => 'Schwarz';

  @override
  String get chessChallengeSent => 'Herausforderung gesendet';

  @override
  String get chessEmpty =>
      'Noch keine Partien. Lade unten jemanden zum Spiel ein.';

  @override
  String get chessInviteButton => 'Zum Spiel einladen';

  @override
  String get chessInviteTitle => 'Wen möchtest du zum Schach einladen?';

  @override
  String get chessInviteNeedsChat => 'Vorher Chat anfragen';

  @override
  String get chessInviteEmpty =>
      'In dieser Organisation gibt es noch keine anderen Mitglieder.';

  @override
  String get chessSectionChallenges => 'Herausforderungen';

  @override
  String get chessSectionSent => 'Gesendete Herausforderungen';

  @override
  String get chessSectionActive => 'Laufende Partien';

  @override
  String get chessSectionFinished => 'Beendet';

  @override
  String chessChallengeIncoming(String color) {
    return 'Fordert dich heraus – du spielst $color';
  }

  @override
  String get chessChallengeWaiting => 'Wartet auf Antwort';

  @override
  String chessChallengeWaitingFor(String name) {
    return 'Warte darauf, dass $name die Herausforderung annimmt.';
  }

  @override
  String get chessAccept => 'Annehmen';

  @override
  String get chessDecline => 'Ablehnen';

  @override
  String get chessCancelChallenge => 'Zurückziehen';

  @override
  String get chessYourTurn => 'Du bist am Zug';

  @override
  String chessTheirTurn(String name) {
    return '$name ist am Zug';
  }

  @override
  String get chessToMove => 'am Zug';

  @override
  String get chessYou => 'Du';

  @override
  String chessVs(String name) {
    return 'Schach gegen $name';
  }

  @override
  String chessMoveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Halbzüge',
      one: '1 Halbzug',
      zero: 'noch kein Zug',
    );
    return '$_temp0';
  }

  @override
  String get chessDrawOfferedToYou => 'Remis angeboten';

  @override
  String chessDrawOfferedBy(String name) {
    return '$name bietet dir Remis an.';
  }

  @override
  String get chessDrawOfferSent =>
      'Du hast Remis angeboten. Ein eigener Zug zieht das Angebot zurück.';

  @override
  String get chessOfferDraw => 'Remis anbieten';

  @override
  String get chessResign => 'Aufgeben';

  @override
  String get chessResignConfirmTitle => 'Partie aufgeben?';

  @override
  String get chessResignConfirmBody =>
      'Dein Gegner gewinnt die Partie. Das lässt sich nicht rückgängig machen.';

  @override
  String get chessResultWon => 'Gewonnen';

  @override
  String get chessResultLost => 'Verloren';

  @override
  String get chessResultDraw => 'Remis';

  @override
  String get chessReasonCheckmate => 'Schachmatt';

  @override
  String get chessReasonStalemate => 'Patt';

  @override
  String get chessReasonInsufficient => 'zu wenig Material';

  @override
  String get chessReasonThreefold => 'dreifache Wiederholung';

  @override
  String get chessReasonFiftyMoves => '50-Züge-Regel';

  @override
  String get chessReasonResign => 'Aufgabe';

  @override
  String get chessReasonAgreement => 'Einigung';

  @override
  String get chessStatusDeclined => 'Die Herausforderung wurde abgelehnt.';

  @override
  String get chessStatusCancelled => 'Die Herausforderung wurde zurückgezogen.';

  @override
  String get chessPromotionTitle => 'Umwandeln in …';

  @override
  String get chessGameUnavailable => 'Diese Partie ist nicht (mehr) verfügbar.';

  @override
  String get chessOpenChat => 'Zum Chat';

  @override
  String get chessOpenGame => 'Zur Partie';

  @override
  String get chessChatTitle => 'Chat';

  @override
  String get chessChatHint => 'Nachricht';

  @override
  String get chessChatEmpty => 'Noch keine Nachrichten';

  @override
  String get chessChatMedia => 'im Chat ansehen';

  @override
  String get chessChatDeleted => 'Nachricht gelöscht';

  @override
  String get chessSend => 'Senden';

  @override
  String get chessMovesNotification => 'Gegnerische Züge';

  @override
  String get chessDesignTitle => 'Schach-Design';

  @override
  String get chessBoardColors => 'Brettfarbe';

  @override
  String get chessBoardWood => 'Holz';

  @override
  String get chessBoardGreen => 'Grün';

  @override
  String get chessBoardBlue => 'Blau';

  @override
  String get chessBoardGrey => 'Grau';

  @override
  String get chessBoardPurple => 'Lila';

  @override
  String get chessBoardPink => 'Rosa';

  @override
  String get chessPieceSetTitle => 'Figuren';

  @override
  String get chessPiecesClassic => 'Klassisch';

  @override
  String get chessPiecesOutline => 'Umriss';

  @override
  String get chessShowCoordinates => 'Koordinaten anzeigen';

  @override
  String get chessShowLegalMoves => 'Mögliche Züge anzeigen';

  @override
  String get chessShowLegalMovesSubtitle =>
      'Punkte auf den Feldern, auf die eine Figur ziehen kann';

  @override
  String get chessErrorDisabled =>
      'Schach ist in dieser Organisation ausgeschaltet.';

  @override
  String get chessErrorNotPlayable =>
      'Diese Partie kann gerade nicht weitergespielt werden (Chat nicht freigegeben oder Mitglied nicht mehr aktiv).';

  @override
  String get chessErrorNotYourTurn => 'Du bist nicht am Zug.';

  @override
  String get chessErrorStale =>
      'Die Partie hat sich inzwischen geändert – bitte noch einmal ziehen.';

  @override
  String get chessErrorIllegalMove => 'Dieser Zug ist nicht erlaubt.';

  @override
  String get chessErrorChallengeExpired =>
      'Diese Herausforderung ist abgelaufen.';

  @override
  String get chessErrorTooManyGames =>
      'Ihr habt schon sehr viele offene Partien. Beendet erst ein paar.';

  @override
  String get chessFrozenShort => 'Pausiert';

  @override
  String get chessFrozenLong =>
      'Diese Partie ist pausiert: Der Chat ist nicht freigegeben, Schach ist ausgeschaltet oder ein Spieler ist nicht mehr Mitglied. Aufgeben, Ablehnen und Zurückziehen gehen weiterhin.';

  @override
  String get chessChatReadOnly =>
      'Dieser Chat ist nicht freigegeben – hier kann gerade nicht geschrieben werden.';

  @override
  String get chessErrorGameClosed =>
      'Diese Partie bzw. Herausforderung ist nicht mehr offen.';

  @override
  String get chessErrorDrawAlreadyOffered =>
      'Es liegt bereits ein Remis-Angebot vor.';

  @override
  String get chessErrorNoDrawOffer => 'Es liegt kein Remis-Angebot mehr vor.';

  @override
  String get chessErrorOpponentNotActive =>
      'Dein Gegenüber ist kein aktives Mitglied dieser Organisation mehr.';

  @override
  String get chessErrorNotMember =>
      'Du bist kein aktives Mitglied dieser Organisation mehr.';

  @override
  String get chessErrorTooManyMoves =>
      'Diese Partie hat die maximale Zuganzahl erreicht.';

  @override
  String get chessErrorTooManyChallenges =>
      'Du hast heute schon viele Herausforderungen verschickt. Versuch es morgen wieder.';

  @override
  String systemChessChallenge(String name) {
    return '♟ $name fordert zu einer Partie Schach heraus';
  }

  @override
  String systemChessWon(String name, String reason) {
    return '♟ Partie beendet: $name gewinnt ($reason)';
  }

  @override
  String systemChessDraw(String reason) {
    return '♟ Partie beendet: Remis ($reason)';
  }
}
