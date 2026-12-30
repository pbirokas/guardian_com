import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In de, this message translates to:
  /// **'Guardian Com'**
  String get appTitle;

  /// No description provided for @appSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Sichere Kommunikation für Organisationen'**
  String get appSubtitle;

  /// No description provided for @noConnection.
  ///
  /// In de, this message translates to:
  /// **'Keine Verbindung'**
  String get noConnection;

  /// No description provided for @connectionErrorMessage.
  ///
  /// In de, this message translates to:
  /// **'Die App kann den Server nicht erreichen. Sobald wieder eine Verbindung besteht, geht es automatisch weiter.'**
  String get connectionErrorMessage;

  /// No description provided for @connectionRetry.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get connectionRetry;

  /// No description provided for @sharePickerTitle.
  ///
  /// In de, this message translates to:
  /// **'Teilen in Chat'**
  String get sharePickerTitle;

  /// No description provided for @noConversations.
  ///
  /// In de, this message translates to:
  /// **'Keine Chats vorhanden'**
  String get noConversations;

  /// No description provided for @cancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get close;

  /// No description provided for @save.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get edit;

  /// No description provided for @remove.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get remove;

  /// No description provided for @create.
  ///
  /// In de, this message translates to:
  /// **'Erstellen'**
  String get create;

  /// No description provided for @invite.
  ///
  /// In de, this message translates to:
  /// **'Einladen'**
  String get invite;

  /// No description provided for @add.
  ///
  /// In de, this message translates to:
  /// **'Hinzufügen'**
  String get add;

  /// No description provided for @accept.
  ///
  /// In de, this message translates to:
  /// **'Annehmen'**
  String get accept;

  /// No description provided for @reject.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen'**
  String get reject;

  /// No description provided for @transfer.
  ///
  /// In de, this message translates to:
  /// **'Übertragen'**
  String get transfer;

  /// No description provided for @leave.
  ///
  /// In de, this message translates to:
  /// **'Verlassen'**
  String get leave;

  /// No description provided for @archive.
  ///
  /// In de, this message translates to:
  /// **'Archivieren'**
  String get archive;

  /// No description provided for @restore.
  ///
  /// In de, this message translates to:
  /// **'Aus Archiv wiederherstellen'**
  String get restore;

  /// No description provided for @back.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get back;

  /// No description provided for @yes.
  ///
  /// In de, this message translates to:
  /// **'Ja'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In de, this message translates to:
  /// **'Nein'**
  String get no;

  /// No description provided for @errorMessage.
  ///
  /// In de, this message translates to:
  /// **'Fehler: {message}'**
  String errorMessage(String message);

  /// No description provided for @updateAvailableTitle.
  ///
  /// In de, this message translates to:
  /// **'Update verfügbar'**
  String get updateAvailableTitle;

  /// No description provided for @updateRecommendedBody.
  ///
  /// In de, this message translates to:
  /// **'Eine neuere Version von Guardian Com ist verfügbar. Bitte aktualisiere, um von den neuesten Verbesserungen zu profitieren.'**
  String get updateRecommendedBody;

  /// No description provided for @updateRequiredTitle.
  ///
  /// In de, this message translates to:
  /// **'Update erforderlich'**
  String get updateRequiredTitle;

  /// No description provided for @updateRequiredBody.
  ///
  /// In de, this message translates to:
  /// **'Diese Version wird nicht mehr unterstützt. Bitte aktualisiere Guardian Com, um die App weiter zu nutzen.'**
  String get updateRequiredBody;

  /// No description provided for @updateNowButton.
  ///
  /// In de, this message translates to:
  /// **'Jetzt aktualisieren'**
  String get updateNowButton;

  /// No description provided for @updateLaterButton.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get updateLaterButton;

  /// No description provided for @emailAddress.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Adresse'**
  String get emailAddress;

  /// No description provided for @emailHint.
  ///
  /// In de, this message translates to:
  /// **'name@beispiel.de'**
  String get emailHint;

  /// No description provided for @invalidEmailAddress.
  ///
  /// In de, this message translates to:
  /// **'Ungültige E-Mail-Adresse'**
  String get invalidEmailAddress;

  /// No description provided for @sendSignInLink.
  ///
  /// In de, this message translates to:
  /// **'Code senden'**
  String get sendSignInLink;

  /// No description provided for @emailLinkHint.
  ///
  /// In de, this message translates to:
  /// **'Wir senden dir einen 6-stelligen Code per E-Mail.\nKein Passwort nötig.'**
  String get emailLinkHint;

  /// No description provided for @signInFailed.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung fehlgeschlagen: {error}'**
  String signInFailed(String error);

  /// No description provided for @linkSent.
  ///
  /// In de, this message translates to:
  /// **'Code gesendet!'**
  String get linkSent;

  /// No description provided for @linkSentDescription.
  ///
  /// In de, this message translates to:
  /// **'Wir haben einen 6-stelligen Code an\n{email} gesendet.'**
  String linkSentDescription(String email);

  /// No description provided for @verifyCode.
  ///
  /// In de, this message translates to:
  /// **'Bestätigen'**
  String get verifyCode;

  /// No description provided for @desktopLinkInstructions.
  ///
  /// In de, this message translates to:
  /// **'Öffne die E-Mail in deinem Browser, klicke auf den Link\nund kopiere die vollständige URL aus der Adressleiste.'**
  String get desktopLinkInstructions;

  /// No description provided for @pasteLinkLabel.
  ///
  /// In de, this message translates to:
  /// **'Link aus Browser einfügen'**
  String get pasteLinkLabel;

  /// No description provided for @signIn.
  ///
  /// In de, this message translates to:
  /// **'Anmelden'**
  String get signIn;

  /// No description provided for @password.
  ///
  /// In de, this message translates to:
  /// **'Passwort'**
  String get password;

  /// No description provided for @register.
  ///
  /// In de, this message translates to:
  /// **'Registrieren'**
  String get register;

  /// No description provided for @noAccount.
  ///
  /// In de, this message translates to:
  /// **'Noch kein Konto? Registrieren'**
  String get noAccount;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In de, this message translates to:
  /// **'Bereits ein Konto? Anmelden'**
  String get alreadyHaveAccount;

  /// No description provided for @mobileLinkInstructions.
  ///
  /// In de, this message translates to:
  /// **'Öffne die E-Mail und tippe auf den Link um dich anzumelden.'**
  String get mobileLinkInstructions;

  /// No description provided for @resend.
  ///
  /// In de, this message translates to:
  /// **'Erneut senden'**
  String get resend;

  /// No description provided for @useOtherEmail.
  ///
  /// In de, this message translates to:
  /// **'Andere E-Mail verwenden'**
  String get useOtherEmail;

  /// No description provided for @invalidLink.
  ///
  /// In de, this message translates to:
  /// **'Ungültiger Link. Bitte prüfe die URL.'**
  String get invalidLink;

  /// No description provided for @invalidCode.
  ///
  /// In de, this message translates to:
  /// **'Bitte gib den vollständigen 6-stelligen Code ein.'**
  String get invalidCode;

  /// No description provided for @signInWithPassword.
  ///
  /// In de, this message translates to:
  /// **'Mit Passwort anmelden'**
  String get signInWithPassword;

  /// No description provided for @helpProfileTitle.
  ///
  /// In de, this message translates to:
  /// **'Profil – Hilfe'**
  String get helpProfileTitle;

  /// No description provided for @helpProfilePhotoTitle.
  ///
  /// In de, this message translates to:
  /// **'Profilbild ändern'**
  String get helpProfilePhotoTitle;

  /// No description provided for @helpProfilePhotoBody.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf das Kreissymbol mit deinem Avatar, um ein neues Bild aus der Galerie zu wählen. Das Bild wird auf 512 × 512 Pixel verkleinert. Tippe anschliessend oben rechts auf \'Speichern\'.'**
  String get helpProfilePhotoBody;

  /// No description provided for @helpProfileNameTitle.
  ///
  /// In de, this message translates to:
  /// **'Anzeigename'**
  String get helpProfileNameTitle;

  /// No description provided for @helpProfileNameBody.
  ///
  /// In de, this message translates to:
  /// **'Der Anzeigename ist für alle Mitglieder sichtbar, mit denen du in einer Organisation bist. Ändere ihn im Textfeld und speichere mit \'Speichern\'.'**
  String get helpProfileNameBody;

  /// No description provided for @helpProfileAppearanceTitle.
  ///
  /// In de, this message translates to:
  /// **'Design & Sprache'**
  String get helpProfileAppearanceTitle;

  /// No description provided for @helpProfileAppearanceBody.
  ///
  /// In de, this message translates to:
  /// **'Unter \'Erscheinungsbild\' wählst du zwischen Hell, Dunkel und Systemstandard.\n\nUnter \'Sprache\' stellst du die App-Sprache ein (Deutsch oder Englisch). Die Änderung wird sofort übernommen.'**
  String get helpProfileAppearanceBody;

  /// No description provided for @helpProfileRelTitle.
  ///
  /// In de, this message translates to:
  /// **'Verknüpfungen'**
  String get helpProfileRelTitle;

  /// No description provided for @helpProfileRelBody.
  ///
  /// In de, this message translates to:
  /// **'Der Eintrag \'Meine Verknüpfungen\' führt zur Seite, auf der du Eltern-Kind-Verbindungen verwalten kannst.'**
  String get helpProfileRelBody;

  /// No description provided for @editProfile.
  ///
  /// In de, this message translates to:
  /// **'Profil bearbeiten'**
  String get editProfile;

  /// No description provided for @newImageSelected.
  ///
  /// In de, this message translates to:
  /// **'Neues Bild ausgewählt — speichern um zu übernehmen'**
  String get newImageSelected;

  /// No description provided for @displayName.
  ///
  /// In de, this message translates to:
  /// **'Anzeigename'**
  String get displayName;

  /// No description provided for @appearance.
  ///
  /// In de, this message translates to:
  /// **'Erscheinungsbild'**
  String get appearance;

  /// No description provided for @chatFontSize.
  ///
  /// In de, this message translates to:
  /// **'Schriftgrösse im Chat'**
  String get chatFontSize;

  /// No description provided for @fontSizeSmall.
  ///
  /// In de, this message translates to:
  /// **'Klein'**
  String get fontSizeSmall;

  /// No description provided for @fontSizeMedium.
  ///
  /// In de, this message translates to:
  /// **'Mittel'**
  String get fontSizeMedium;

  /// No description provided for @fontSizeLarge.
  ///
  /// In de, this message translates to:
  /// **'Gross'**
  String get fontSizeLarge;

  /// No description provided for @fontSizeXL.
  ///
  /// In de, this message translates to:
  /// **'Sehr gross'**
  String get fontSizeXL;

  /// No description provided for @themeSystem.
  ///
  /// In de, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In de, this message translates to:
  /// **'Hell'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In de, this message translates to:
  /// **'Dunkel'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get language;

  /// No description provided for @languageGerman.
  ///
  /// In de, this message translates to:
  /// **'Deutsch'**
  String get languageGerman;

  /// No description provided for @languageEnglish.
  ///
  /// In de, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @uiScale.
  ///
  /// In de, this message translates to:
  /// **'Skalierung (Desktop)'**
  String get uiScale;

  /// No description provided for @signOut.
  ///
  /// In de, this message translates to:
  /// **'Abmelden'**
  String get signOut;

  /// No description provided for @profileSaved.
  ///
  /// In de, this message translates to:
  /// **'Profil gespeichert.'**
  String get profileSaved;

  /// No description provided for @privacyTitle.
  ///
  /// In de, this message translates to:
  /// **'Datenschutz'**
  String get privacyTitle;

  /// No description provided for @visibility.
  ///
  /// In de, this message translates to:
  /// **'Sichtbarkeit'**
  String get visibility;

  /// No description provided for @showOnlineStatus.
  ///
  /// In de, this message translates to:
  /// **'Online-Status anzeigen'**
  String get showOnlineStatus;

  /// No description provided for @showOnlineStatusSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Andere Mitglieder sehen wann du online bist'**
  String get showOnlineStatusSubtitle;

  /// No description provided for @showLastSeen.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt gesehen'**
  String get showLastSeen;

  /// No description provided for @showLastSeenSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Andere Mitglieder sehen wann du zuletzt aktiv warst'**
  String get showLastSeenSubtitle;

  /// No description provided for @showProfilePhoto.
  ///
  /// In de, this message translates to:
  /// **'Profilbild sichtbar'**
  String get showProfilePhoto;

  /// No description provided for @showProfilePhotoSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder können dein Profilbild sehen'**
  String get showProfilePhotoSubtitle;

  /// No description provided for @legal.
  ///
  /// In de, this message translates to:
  /// **'Rechtliches'**
  String get legal;

  /// No description provided for @privacyPolicy.
  ///
  /// In de, this message translates to:
  /// **'Datenschutzerklärung'**
  String get privacyPolicy;

  /// No description provided for @openInBrowser.
  ///
  /// In de, this message translates to:
  /// **'Im Browser öffnen'**
  String get openInBrowser;

  /// No description provided for @data.
  ///
  /// In de, this message translates to:
  /// **'Daten'**
  String get data;

  /// No description provided for @deleteAccount.
  ///
  /// In de, this message translates to:
  /// **'Konto löschen'**
  String get deleteAccount;

  /// No description provided for @deleteAccountSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Alle Daten werden unwiderruflich gelöscht'**
  String get deleteAccountSubtitle;

  /// No description provided for @deleteAccountConfirmContent.
  ///
  /// In de, this message translates to:
  /// **'Möchtest du dein Konto wirklich löschen? Das kann nicht rückgängig gemacht werden.\n\n• Profil, Mitgliedschaften und Einstellungen werden gelöscht.\n• Deine 1:1-Chats werden komplett gelöscht – auch für dein Gegenüber.\n• In Gruppen bleiben deine Nachrichten als „Nachricht gelöscht“ von „Gelöschter Nutzer“ stehen, ohne Text, Bilder oder Dateien.\n• Organisationen, in denen du allein bist, werden gelöscht.'**
  String get deleteAccountConfirmContent;

  /// No description provided for @deleteAccountBlockedTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto löschen nicht möglich'**
  String get deleteAccountBlockedTitle;

  /// No description provided for @deleteAccountBlockedChild.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto ist mit einem Elternteil verknüpft. Dein Elternteil kann dein Konto unter „Meine Verknüpfungen“ löschen.'**
  String get deleteAccountBlockedChild;

  /// No description provided for @deleteAccountBlockedParent.
  ///
  /// In de, this message translates to:
  /// **'Du hast noch aktive Verknüpfungen mit Kindern. Bitte hebe zuerst alle Verbindungen unter \"Meine Verknüpfungen\" auf.'**
  String get deleteAccountBlockedParent;

  /// No description provided for @deleteAccountBlockedOrgAdmin.
  ///
  /// In de, this message translates to:
  /// **'Du bist Admin von Organisationen mit weiteren Mitgliedern. Übertrage dort zuerst die Admin-Rolle an ein anderes Mitglied oder lösche die Organisation.'**
  String get deleteAccountBlockedOrgAdmin;

  /// No description provided for @deleteAccountBlockedRetry.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto kann gerade nicht gelöscht werden – inzwischen gibt es eine Sperre (z. B. ein neues Mitglied in deiner Organisation). Bitte versuche es erneut.'**
  String get deleteAccountBlockedRetry;

  /// No description provided for @deleteAccountChecking.
  ///
  /// In de, this message translates to:
  /// **'Prüfe…'**
  String get deleteAccountChecking;

  /// No description provided for @deleteAccountInProgressTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto wird gelöscht…'**
  String get deleteAccountInProgressTitle;

  /// No description provided for @deleteAccountInProgress.
  ///
  /// In de, this message translates to:
  /// **'Deine Daten werden gelöscht. Das kann einige Minuten dauern.'**
  String get deleteAccountInProgress;

  /// No description provided for @deleteAccountDoneTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto gelöscht'**
  String get deleteAccountDoneTitle;

  /// No description provided for @deleteAccountDone.
  ///
  /// In de, this message translates to:
  /// **'Dein Konto und deine Daten wurden gelöscht.'**
  String get deleteAccountDone;

  /// No description provided for @deleteAccountBackground.
  ///
  /// In de, this message translates to:
  /// **'Die Löschung läuft auf dem Server weiter und wird automatisch abgeschlossen. Du wirst jetzt abgemeldet.'**
  String get deleteAccountBackground;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In de, this message translates to:
  /// **'Konto konnte nicht gelöscht werden: {message}'**
  String deleteAccountFailed(String message);

  /// No description provided for @childDeleteAccount.
  ///
  /// In de, this message translates to:
  /// **'Konto des Kindes löschen'**
  String get childDeleteAccount;

  /// No description provided for @childDeleteAccountTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto von {name} löschen?'**
  String childDeleteAccountTitle(String name);

  /// No description provided for @childDeleteAccountConfirmContent.
  ///
  /// In de, this message translates to:
  /// **'Das Konto von {name} wird unwiderruflich gelöscht. {name} wird auf allen Geräten abgemeldet.\n\n• Profil, Mitgliedschaften und Einstellungen werden gelöscht.\n• Die 1:1-Chats von {name} werden komplett gelöscht – auch für das Gegenüber (auch dein Chat mit {name}).\n• In Gruppen bleiben die Nachrichten als „Nachricht gelöscht“ von „Gelöschter Nutzer“ stehen, ohne Text, Bilder oder Dateien.\n• Weitere verknüpfte Elternteile werden benachrichtigt.'**
  String childDeleteAccountConfirmContent(String name);

  /// No description provided for @childDeleteAccountInProgressTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto wird gelöscht…'**
  String get childDeleteAccountInProgressTitle;

  /// No description provided for @childDeleteAccountInProgress.
  ///
  /// In de, this message translates to:
  /// **'Die Daten von {name} werden gelöscht. Das kann einige Minuten dauern.'**
  String childDeleteAccountInProgress(String name);

  /// No description provided for @childDeleteAccountDoneTitle.
  ///
  /// In de, this message translates to:
  /// **'Konto gelöscht'**
  String get childDeleteAccountDoneTitle;

  /// No description provided for @childDeleteAccountDone.
  ///
  /// In de, this message translates to:
  /// **'Das Konto von {name} und die zugehörigen Daten wurden gelöscht.'**
  String childDeleteAccountDone(String name);

  /// No description provided for @childDeleteAccountBackground.
  ///
  /// In de, this message translates to:
  /// **'Die Löschung läuft auf dem Server weiter und wird automatisch abgeschlossen.'**
  String get childDeleteAccountBackground;

  /// No description provided for @childDeleteAccountBlocked.
  ///
  /// In de, this message translates to:
  /// **'Das Konto von {name} kann gerade nicht gelöscht werden (z. B. weil die Verknüpfung inzwischen aufgehoben wurde). Bitte versuche es erneut.'**
  String childDeleteAccountBlocked(String name);

  /// No description provided for @childDeleteAccountNotParent.
  ///
  /// In de, this message translates to:
  /// **'Nur ein verknüpfter Elternteil kann dieses Konto löschen.'**
  String get childDeleteAccountNotParent;

  /// No description provided for @childAccountDeleting.
  ///
  /// In de, this message translates to:
  /// **'Konto wird gelöscht…'**
  String get childAccountDeleting;

  /// No description provided for @deletedUser.
  ///
  /// In de, this message translates to:
  /// **'Gelöschter Nutzer'**
  String get deletedUser;

  /// No description provided for @childWithoutGuardian.
  ///
  /// In de, this message translates to:
  /// **'Kein Guardian – Aktion erforderlich'**
  String get childWithoutGuardian;

  /// No description provided for @notificationsTitle.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen'**
  String get notificationsTitle;

  /// No description provided for @notificationsHint.
  ///
  /// In de, this message translates to:
  /// **'Diese Einstellungen gelten als Standard für alle Organisationen. Du kannst sie pro Organisation über das Glocken-Symbol anpassen.'**
  String get notificationsHint;

  /// No description provided for @messages.
  ///
  /// In de, this message translates to:
  /// **'Nachrichten'**
  String get messages;

  /// No description provided for @newMessages.
  ///
  /// In de, this message translates to:
  /// **'Neue Nachrichten'**
  String get newMessages;

  /// No description provided for @chatRequests.
  ///
  /// In de, this message translates to:
  /// **'Chat-Anfragen'**
  String get chatRequests;

  /// No description provided for @chatRequestsSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Wenn jemand einen Chat anfragt'**
  String get chatRequestsSubtitle;

  /// No description provided for @organizations.
  ///
  /// In de, this message translates to:
  /// **'Organisationen'**
  String get organizations;

  /// No description provided for @invitations.
  ///
  /// In de, this message translates to:
  /// **'Einladungen'**
  String get invitations;

  /// No description provided for @invitationsSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Bei Einladungen in Organisationen'**
  String get invitationsSubtitle;

  /// No description provided for @intervalAlways.
  ///
  /// In de, this message translates to:
  /// **'Jede Nachricht'**
  String get intervalAlways;

  /// No description provided for @intervalHourly.
  ///
  /// In de, this message translates to:
  /// **'Max. 1x pro Stunde'**
  String get intervalHourly;

  /// No description provided for @intervalDaily.
  ///
  /// In de, this message translates to:
  /// **'Max. 1x pro Tag'**
  String get intervalDaily;

  /// No description provided for @intervalNever.
  ///
  /// In de, this message translates to:
  /// **'Nie'**
  String get intervalNever;

  /// No description provided for @keywordsTooltip.
  ///
  /// In de, this message translates to:
  /// **'Schlüsselwörter'**
  String get keywordsTooltip;

  /// No description provided for @keywordsImportCsv.
  ///
  /// In de, this message translates to:
  /// **'CSV importieren'**
  String get keywordsImportCsv;

  /// No description provided for @keywordsExportCsv.
  ///
  /// In de, this message translates to:
  /// **'CSV exportieren'**
  String get keywordsExportCsv;

  /// No description provided for @keywordsImported.
  ///
  /// In de, this message translates to:
  /// **'{count} Keywords importiert'**
  String keywordsImported(int count);

  /// No description provided for @keywordsExported.
  ///
  /// In de, this message translates to:
  /// **'Keywords als Datei gespeichert'**
  String get keywordsExported;

  /// No description provided for @keywordsExportFailed.
  ///
  /// In de, this message translates to:
  /// **'Export fehlgeschlagen'**
  String get keywordsExportFailed;

  /// No description provided for @editTooltip.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get editTooltip;

  /// No description provided for @editOrganization.
  ///
  /// In de, this message translates to:
  /// **'Organisation bearbeiten'**
  String get editOrganization;

  /// No description provided for @orgName.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get orgName;

  /// No description provided for @category.
  ///
  /// In de, this message translates to:
  /// **'Kategorie'**
  String get category;

  /// No description provided for @orgTagFamilie.
  ///
  /// In de, this message translates to:
  /// **'Familie'**
  String get orgTagFamilie;

  /// No description provided for @orgTagFreunde.
  ///
  /// In de, this message translates to:
  /// **'Freunde'**
  String get orgTagFreunde;

  /// No description provided for @orgTagSchule.
  ///
  /// In de, this message translates to:
  /// **'Schule'**
  String get orgTagSchule;

  /// No description provided for @orgTagVereine.
  ///
  /// In de, this message translates to:
  /// **'Vereine'**
  String get orgTagVereine;

  /// No description provided for @orgTagSonstiges.
  ///
  /// In de, this message translates to:
  /// **'Sonstiges'**
  String get orgTagSonstiges;

  /// No description provided for @orgRetentionSectionTitle.
  ///
  /// In de, this message translates to:
  /// **'Nachrichtenaufbewahrung'**
  String get orgRetentionSectionTitle;

  /// No description provided for @orgRetentionDays.
  ///
  /// In de, this message translates to:
  /// **'{days} Tage'**
  String orgRetentionDays(int days);

  /// No description provided for @keywordsHelpTitle.
  ///
  /// In de, this message translates to:
  /// **'Schlüsselwörter – Hilfe'**
  String get keywordsHelpTitle;

  /// No description provided for @keywordsHelpBody.
  ///
  /// In de, this message translates to:
  /// **'Wozu dienen Schlüsselwörter?\nAdmins und Moderatoren werden benachrichtigt, sobald eines dieser Wörter in einer Chat-Nachricht erscheint. So lassen sich sensible Themen oder Risikobegriffe frühzeitig erkennen.\n\nWörter hinzufügen\nGib ein Wort in das Textfeld ein und tippe auf \'+\' oder drücke Enter. Gross-/Kleinschreibung wird ignoriert – alles wird in Kleinbuchstaben gespeichert.\n\nWörter entfernen\nTippe auf das \'×\'-Symbol auf einem Chip.\n\nCSV-Import / Export\n• Import (Pfeil nach oben): Lade eine Textdatei mit einem Wort pro Zeile oder kommagetrennt.\n• Export (Pfeil nach unten): Speichere alle Wörter als CSV-Datei.\n\nÄnderungen werden erst nach \'Speichern\' übernommen.'**
  String get keywordsHelpBody;

  /// No description provided for @keywordsTitle.
  ///
  /// In de, this message translates to:
  /// **'Schlüsselwörter'**
  String get keywordsTitle;

  /// No description provided for @keywordsDescription.
  ///
  /// In de, this message translates to:
  /// **'Admins und Moderatoren werden benachrichtigt, wenn eines dieser Wörter in einem Chat auftaucht.'**
  String get keywordsDescription;

  /// No description provided for @addKeywordHint.
  ///
  /// In de, this message translates to:
  /// **'Neues Wort hinzufügen'**
  String get addKeywordHint;

  /// No description provided for @noKeywordsDefined.
  ///
  /// In de, this message translates to:
  /// **'Keine Schlüsselwörter definiert.'**
  String get noKeywordsDefined;

  /// No description provided for @tabMembers.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder'**
  String get tabMembers;

  /// No description provided for @helpDetailTopicMembersTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitgliederliste & Rollen'**
  String get helpDetailTopicMembersTitle;

  /// No description provided for @helpDetailTopicMembersBody.
  ///
  /// In de, this message translates to:
  /// **'Im Tab \'Mitglieder\' siehst du alle aktiven Personen der Organisation mit ihrer Rolle (Admin, Moderator, Mitglied, Kind).\n\nAktionen im 3-Punkte-Menü (Admin):\n• Rolle ändern – Admin, Moderator oder Mitglied (bei Kind-Konten ist die Rolle gesperrt)\n• Guardian zuweisen – verbindet ein Kind mit einem Elternteil\n• Mitglied entfernen\n• Admin-Rolle übertragen\n\nKind-Konten: Konten die global als Kind registriert sind, behalten immer die Rolle \'Kind\' – unabhängig davon, was ein Admin einstellt.\n\nMitglieder können die Org selbst verlassen (ausser Admin).'**
  String get helpDetailTopicMembersBody;

  /// No description provided for @helpDetailTopicMembersInviteTitle.
  ///
  /// In de, this message translates to:
  /// **'Einladen, vorschlagen & importieren'**
  String get helpDetailTopicMembersInviteTitle;

  /// No description provided for @helpDetailTopicMembersInviteBody.
  ///
  /// In de, this message translates to:
  /// **'Admin / Moderator – \'+\'-Schaltfläche unten rechts:\n• Einzeln per E-Mail einladen (Rolle und ggf. Guardian wählbar)\n• Im \'Sheltered\'-Modus: Massenimport per CSV-Datei\n\nEingeladene Kinder: erscheinen als ausstehend, bis der Guardian die Einladung in \'Meine Verknüpfungen\' genehmigt.\n\nReguläres Mitglied – \'Mitglied vorschlagen\':\nSchlage eine Person vor. Admin oder Moderator muss den Vorschlag oben im Tab bestätigen.\n\nKind (Guardian-Modus) – \'Einzel-Chat anfragen\':\nSende eine Anfrage für einen 1:1-Chat. Admin oder Moderator genehmigt oder lehnt ab.'**
  String get helpDetailTopicMembersInviteBody;

  /// No description provided for @helpDetailTopicNotificationsTitle.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen'**
  String get helpDetailTopicNotificationsTitle;

  /// No description provided for @helpDetailTopicNotificationsBody.
  ///
  /// In de, this message translates to:
  /// **'Das Glocken-Symbol (oben rechts) steuert Benachrichtigungen für diese Organisation.\n\nNachrichten-Benachrichtigungen:\n• Jede Nachricht\n• Max. 1x pro Stunde (Standard)\n• Max. 1x pro Tag\n• Nie\n\nKind-Aktivität (Guardian):\nWird benachrichtigt wenn dein Kind eine Nachricht sendet oder empfängt. Intervall ebenfalls einstellbar.'**
  String get helpDetailTopicNotificationsBody;

  /// No description provided for @helpDetailTopicChatsSendTitle.
  ///
  /// In de, this message translates to:
  /// **'Chats – Nachrichten & Medien'**
  String get helpDetailTopicChatsSendTitle;

  /// No description provided for @helpDetailTopicChatsSendBody.
  ///
  /// In de, this message translates to:
  /// **'Chat-Übersicht: Über die Symbole oben wechselst du zwischen Einzelchats, Gruppenchats und – falls vorhanden – überwachten Chats. Die neuesten Chats stehen oben. Eine Zahl oder ein Punkt am Symbol zeigt, dass dort neue Nachrichten warten.\n\nTextnachrichten: Tippe in das Eingabefeld und sende mit dem Pfeil-Symbol.\n\nBilder, Audio & Dateien: \'+\'-Symbol neben dem Textfeld:\n• Bilder aus der Galerie (JPEG, max. 2 MB)\n• Sprachnachricht aufnehmen (Mikrofon-Symbol)\n• Dateien senden (max. 5 MB)\n\nAntworten: Nachricht lang drücken → \'Antworten\'. Die Ursprungsnachricht erscheint als Zitat.\n\nReaktionen: Nachricht lang drücken → Emoji wählen (👍❤️😂😮😢😡👎). Erneut tippen entfernt die eigene Reaktion.\n\nNachrichten planen: \'+\' → Uhr-Symbol → Datum und Uhrzeit wählen.\n\nUmfragen (Sheltered-Gruppen): \'+\' → Umfrage-Symbol → Frage mit Optionen erstellen.\n\nGruppen umbenennen: Admin/Moderator kann den Gruppennamen über das Stift-Symbol oben rechts ändern. Jeder Teilnehmer kann ausserdem einen eigenen Anzeigenamen für einen Direkt-Chat vergeben (Stift-Symbol im Chat oder langer Druck auf den Chat).'**
  String get helpDetailTopicChatsSendBody;

  /// No description provided for @helpDetailTopicChatsModTitle.
  ///
  /// In de, this message translates to:
  /// **'Nachrichten moderieren & melden'**
  String get helpDetailTopicChatsModTitle;

  /// No description provided for @helpDetailTopicChatsModBody.
  ///
  /// In de, this message translates to:
  /// **'Eigene Nachrichten bearbeiten: Nachricht lang drücken → \'Bearbeiten\'. Bearbeitete Nachrichten werden im Moderations-Log archiviert.\n\nAdmin/Moderator – Nachrichten verwalten:\n• Fremde Nachrichten bearbeiten oder löschen\n• Nachricht anpinnen → erscheint als Banner oben im Chat\n\nMelden: Fremde Nachricht lang drücken → \'Melden\'. Admin und Moderatoren werden benachrichtigt und sehen die Meldung über das Fahnen-Symbol oben in der Organisation.'**
  String get helpDetailTopicChatsModBody;

  /// No description provided for @helpDetailTopicPinnwandTitle.
  ///
  /// In de, this message translates to:
  /// **'Pinnwand lesen'**
  String get helpDetailTopicPinnwandTitle;

  /// No description provided for @helpDetailTopicPinnwandBody.
  ///
  /// In de, this message translates to:
  /// **'Die Pinnwand zeigt offizielle Ankündigungen der Organisation – kein Hin-und-Her wie im Chat, sondern gezielte Informationen von Admins und Moderatoren.\n\nBeiträge haben einen Titel, einen Text und optional ein Ablaufdatum. Abgelaufene Ankündigungen verschwinden automatisch.'**
  String get helpDetailTopicPinnwandBody;

  /// No description provided for @helpDetailTopicPinnwandManageTitle.
  ///
  /// In de, this message translates to:
  /// **'Ankündigungen erstellen & verwalten'**
  String get helpDetailTopicPinnwandManageTitle;

  /// No description provided for @helpDetailTopicPinnwandManageBody.
  ///
  /// In de, this message translates to:
  /// **'Neue Ankündigung: Tippe auf das \'+\'-Symbol unten rechts → Titel und Text eingeben.\n\nAblaufdatum: Optional kannst du festlegen, bis wann eine Ankündigung sichtbar ist. Nach diesem Datum wird sie automatisch ausgeblendet.\n\nBearbeiten oder löschen: Tippe auf das Drei-Punkte-Menü einer Ankündigung.'**
  String get helpDetailTopicPinnwandManageBody;

  /// No description provided for @helpDetailTopicReportsTitle.
  ///
  /// In de, this message translates to:
  /// **'Meldungen'**
  String get helpDetailTopicReportsTitle;

  /// No description provided for @helpDetailTopicReportsBody.
  ///
  /// In de, this message translates to:
  /// **'Das Fahnen-Symbol oben neben der Glocke öffnet die Meldungen. Es ist nur für Admins und Moderatoren sichtbar; die Zahl daran zeigt offene Meldungen.\n\nHier werden gemeldete Nachrichten aufgelistet. Du kannst:\n• Zur gemeldeten Nachricht im Chat springen\n• Die Nachricht löschen\n• Die Meldung als geprüft archivieren\n\nArchivierte Meldungen werden ausgeblendet – der Toggle oben zeigt sie wieder an.'**
  String get helpDetailTopicReportsBody;

  /// No description provided for @tabChats.
  ///
  /// In de, this message translates to:
  /// **'Chats'**
  String get tabChats;

  /// No description provided for @tabReports.
  ///
  /// In de, this message translates to:
  /// **'Meldungen'**
  String get tabReports;

  /// No description provided for @childChatRequests.
  ///
  /// In de, this message translates to:
  /// **'Chat-Anfragen deiner Kinder ({count})'**
  String childChatRequests(int count);

  /// No description provided for @pendingRequests.
  ///
  /// In de, this message translates to:
  /// **'Ausstehende Anfragen ({count})'**
  String pendingRequests(int count);

  /// No description provided for @monitoredChats.
  ///
  /// In de, this message translates to:
  /// **'Überwachte Chats ({count})'**
  String monitoredChats(int count);

  /// No description provided for @archivedChats.
  ///
  /// In de, this message translates to:
  /// **'Archiviert ({count})'**
  String archivedChats(int count);

  /// No description provided for @noChatsGuardian.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Chats.\nStelle eine Anfrage um zu starten.'**
  String get noChatsGuardian;

  /// No description provided for @createGroup.
  ///
  /// In de, this message translates to:
  /// **'Gruppe erstellen'**
  String get createGroup;

  /// No description provided for @groupName.
  ///
  /// In de, this message translates to:
  /// **'Gruppenname'**
  String get groupName;

  /// No description provided for @addMembers.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder hinzufügen'**
  String get addMembers;

  /// No description provided for @csvImport.
  ///
  /// In de, this message translates to:
  /// **'CSV importieren'**
  String get csvImport;

  /// No description provided for @inviteMember.
  ///
  /// In de, this message translates to:
  /// **'Mitglied einladen'**
  String get inviteMember;

  /// No description provided for @suggestMember.
  ///
  /// In de, this message translates to:
  /// **'Mitglied vorschlagen'**
  String get suggestMember;

  /// No description provided for @requestChat.
  ///
  /// In de, this message translates to:
  /// **'Einzel-Chat anfragen'**
  String get requestChat;

  /// No description provided for @suggestions.
  ///
  /// In de, this message translates to:
  /// **'Vorschläge ({count})'**
  String suggestions(int count);

  /// No description provided for @pendingChildInvitations.
  ///
  /// In de, this message translates to:
  /// **'Ausstehende Kind-Einladungen ({count})'**
  String pendingChildInvitations(int count);

  /// No description provided for @noMembers.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Mitglieder'**
  String get noMembers;

  /// No description provided for @inviteMemberTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglied einladen'**
  String get inviteMemberTitle;

  /// No description provided for @role.
  ///
  /// In de, this message translates to:
  /// **'Rolle'**
  String get role;

  /// No description provided for @guardians.
  ///
  /// In de, this message translates to:
  /// **'Guardians (Elternteile)'**
  String get guardians;

  /// No description provided for @childGuardianHint.
  ///
  /// In de, this message translates to:
  /// **'Das Kind wird erst hinzugefügt, wenn ein Guardian zustimmt.'**
  String get childGuardianHint;

  /// No description provided for @noGuardiansAvailable.
  ///
  /// In de, this message translates to:
  /// **'Keine Mitglieder als Guardian verfügbar.'**
  String get noGuardiansAvailable;

  /// No description provided for @inviteSentChild.
  ///
  /// In de, this message translates to:
  /// **'Einladung gesendet. Das Kind wird nach Registrierung und Guardian-Zustimmung hinzugefügt.'**
  String get inviteSentChild;

  /// No description provided for @inviteSent.
  ///
  /// In de, this message translates to:
  /// **'Einladung gesendet.'**
  String get inviteSent;

  /// No description provided for @requestChatTitle.
  ///
  /// In de, this message translates to:
  /// **'Einzel-Chat anfragen'**
  String get requestChatTitle;

  /// No description provided for @requestChatSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Mit wem möchtest du chatten?'**
  String get requestChatSubtitle;

  /// No description provided for @requestChatHint.
  ///
  /// In de, this message translates to:
  /// **'Deine Anfrage wird von einem Admin oder Moderator geprüft.'**
  String get requestChatHint;

  /// No description provided for @requestChatButton.
  ///
  /// In de, this message translates to:
  /// **'Anfragen'**
  String get requestChatButton;

  /// No description provided for @chatRequestSent.
  ///
  /// In de, this message translates to:
  /// **'Chat-Anfrage wurde gesendet.'**
  String get chatRequestSent;

  /// No description provided for @suggestMemberTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglied vorschlagen'**
  String get suggestMemberTitle;

  /// No description provided for @guardian.
  ///
  /// In de, this message translates to:
  /// **'Guardian'**
  String get guardian;

  /// No description provided for @suggest.
  ///
  /// In de, this message translates to:
  /// **'Vorschlagen'**
  String get suggest;

  /// No description provided for @suggestionSent.
  ///
  /// In de, this message translates to:
  /// **'Vorschlag wurde eingereicht und wartet auf Genehmigung.'**
  String get suggestionSent;

  /// No description provided for @orgNotificationsTitle.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen dieser Org'**
  String get orgNotificationsTitle;

  /// No description provided for @noMessages.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Nachrichten'**
  String get noMessages;

  /// No description provided for @loadingLabel.
  ///
  /// In de, this message translates to:
  /// **'Wird geladen …'**
  String get loadingLabel;

  /// No description provided for @selectChatHint.
  ///
  /// In de, this message translates to:
  /// **'Wähle links einen Chat aus, um ihn hier zu öffnen.'**
  String get selectChatHint;

  /// No description provided for @hideArchived.
  ///
  /// In de, this message translates to:
  /// **'Archivierte ausblenden'**
  String get hideArchived;

  /// No description provided for @showArchived.
  ///
  /// In de, this message translates to:
  /// **'Archivierte anzeigen ({count})'**
  String showArchived(int count);

  /// No description provided for @noReports.
  ///
  /// In de, this message translates to:
  /// **'Keine Meldungen'**
  String get noReports;

  /// No description provided for @noPendingReports.
  ///
  /// In de, this message translates to:
  /// **'Keine ausstehenden Meldungen'**
  String get noPendingReports;

  /// No description provided for @reportPending.
  ///
  /// In de, this message translates to:
  /// **'Ausstehend'**
  String get reportPending;

  /// No description provided for @reportReviewed.
  ///
  /// In de, this message translates to:
  /// **'Geprüft · Archiviert'**
  String get reportReviewed;

  /// No description provided for @markReviewed.
  ///
  /// In de, this message translates to:
  /// **'Als geprüft markieren'**
  String get markReviewed;

  /// No description provided for @deleteMessage.
  ///
  /// In de, this message translates to:
  /// **'Nachricht löschen'**
  String get deleteMessage;

  /// No description provided for @deleteMessageTitle.
  ///
  /// In de, this message translates to:
  /// **'Nachricht löschen'**
  String get deleteMessageTitle;

  /// No description provided for @deleteMessageContent.
  ///
  /// In de, this message translates to:
  /// **'Diese Nachricht wird dauerhaft gelöscht und der Report als geprüft markiert.'**
  String get deleteMessageContent;

  /// No description provided for @pendingApproval.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf Genehmigung'**
  String get pendingApproval;

  /// No description provided for @approveTooltip.
  ///
  /// In de, this message translates to:
  /// **'Genehmigen'**
  String get approveTooltip;

  /// No description provided for @rejectTooltip.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen'**
  String get rejectTooltip;

  /// No description provided for @roleAdmin.
  ///
  /// In de, this message translates to:
  /// **'Admin'**
  String get roleAdmin;

  /// No description provided for @roleModerator.
  ///
  /// In de, this message translates to:
  /// **'Moderator'**
  String get roleModerator;

  /// No description provided for @roleMember.
  ///
  /// In de, this message translates to:
  /// **'Mitglied'**
  String get roleMember;

  /// No description provided for @roleChild.
  ///
  /// In de, this message translates to:
  /// **'Kind'**
  String get roleChild;

  /// No description provided for @notificationSettings.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungseinstellungen'**
  String get notificationSettings;

  /// No description provided for @leaveOrganization.
  ///
  /// In de, this message translates to:
  /// **'Organisation verlassen'**
  String get leaveOrganization;

  /// No description provided for @changeGuardians.
  ///
  /// In de, this message translates to:
  /// **'Guardians ändern'**
  String get changeGuardians;

  /// No description provided for @startChat.
  ///
  /// In de, this message translates to:
  /// **'Einzel-Chat starten'**
  String get startChat;

  /// No description provided for @changeRole.
  ///
  /// In de, this message translates to:
  /// **'Rolle ändern'**
  String get changeRole;

  /// No description provided for @transferAdmin.
  ///
  /// In de, this message translates to:
  /// **'Admin-Rolle übertragen'**
  String get transferAdmin;

  /// No description provided for @noActionsAvailable.
  ///
  /// In de, this message translates to:
  /// **'Keine Aktionen verfügbar.'**
  String get noActionsAvailable;

  /// No description provided for @guardiansFor.
  ///
  /// In de, this message translates to:
  /// **'Guardians für {name}'**
  String guardiansFor(String name);

  /// No description provided for @roleFor.
  ///
  /// In de, this message translates to:
  /// **'Rolle für {name}'**
  String roleFor(String name);

  /// No description provided for @removeMemberTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglied entfernen'**
  String get removeMemberTitle;

  /// No description provided for @removeMemberContent.
  ///
  /// In de, this message translates to:
  /// **'{name} wirklich entfernen?'**
  String removeMemberContent(String name);

  /// No description provided for @leaveOrgTitle.
  ///
  /// In de, this message translates to:
  /// **'Organisation verlassen'**
  String get leaveOrgTitle;

  /// No description provided for @leaveOrgContent.
  ///
  /// In de, this message translates to:
  /// **'Möchtest du die Organisation \"{name}\" wirklich verlassen?'**
  String leaveOrgContent(String name);

  /// No description provided for @transferAdminTitle.
  ///
  /// In de, this message translates to:
  /// **'Admin-Rolle übertragen'**
  String get transferAdminTitle;

  /// No description provided for @transferAdminContent.
  ///
  /// In de, this message translates to:
  /// **'Möchtest du die Admin-Rolle an {name} übertragen?\n\nDu wirst danach ein normales Mitglied dieser Organisation.'**
  String transferAdminContent(String name);

  /// No description provided for @childActivityNotifications.
  ///
  /// In de, this message translates to:
  /// **'Kind-Aktivität Benachrichtigungen'**
  String get childActivityNotifications;

  /// No description provided for @pendingChildSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf deine Zustimmung'**
  String get pendingChildSubtitle;

  /// No description provided for @pendingChildGuardianSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf Bestätigung durch die Organisation'**
  String get pendingChildGuardianSubtitle;

  /// No description provided for @approveChildTooltip.
  ///
  /// In de, this message translates to:
  /// **'Zustimmen'**
  String get approveChildTooltip;

  /// No description provided for @memberAdded.
  ///
  /// In de, this message translates to:
  /// **'{name} wurde hinzugefügt.'**
  String memberAdded(String name);

  /// No description provided for @withdrawInvitationTitle.
  ///
  /// In de, this message translates to:
  /// **'Einladung zurückziehen'**
  String get withdrawInvitationTitle;

  /// No description provided for @withdrawInvitationContent.
  ///
  /// In de, this message translates to:
  /// **'Einladung für {email} wirklich zurückziehen?'**
  String withdrawInvitationContent(String email);

  /// No description provided for @withdraw.
  ///
  /// In de, this message translates to:
  /// **'Zurückziehen'**
  String get withdraw;

  /// No description provided for @tabPinboard.
  ///
  /// In de, this message translates to:
  /// **'Pinnwand'**
  String get tabPinboard;

  /// No description provided for @announcementExpiresOn.
  ///
  /// In de, this message translates to:
  /// **'Läuft ab: {date}'**
  String announcementExpiresOn(String date);

  /// No description provided for @announcementExpired.
  ///
  /// In de, this message translates to:
  /// **'Abgelaufen'**
  String get announcementExpired;

  /// No description provided for @announcementSetExpiry.
  ///
  /// In de, this message translates to:
  /// **'Ablaufdatum setzen'**
  String get announcementSetExpiry;

  /// No description provided for @announcementNoExpiry.
  ///
  /// In de, this message translates to:
  /// **'Kein Ablaufdatum'**
  String get announcementNoExpiry;

  /// No description provided for @announcementRemoveExpiry.
  ///
  /// In de, this message translates to:
  /// **'Ablaufdatum entfernen'**
  String get announcementRemoveExpiry;

  /// No description provided for @pinnedMessage.
  ///
  /// In de, this message translates to:
  /// **'Angepinnte Nachricht'**
  String get pinnedMessage;

  /// No description provided for @pinMessage.
  ///
  /// In de, this message translates to:
  /// **'Anpinnen'**
  String get pinMessage;

  /// No description provided for @unpinMessage.
  ///
  /// In de, this message translates to:
  /// **'Loslösen'**
  String get unpinMessage;

  /// No description provided for @anonymousPoll.
  ///
  /// In de, this message translates to:
  /// **'Anonym'**
  String get anonymousPoll;

  /// No description provided for @pollVotersTitle.
  ///
  /// In de, this message translates to:
  /// **'Abstimmungsdetails'**
  String get pollVotersTitle;

  /// No description provided for @pollVoteNotifTitle.
  ///
  /// In de, this message translates to:
  /// **'Neue Stimme'**
  String get pollVoteNotifTitle;

  /// No description provided for @pollVoteNotifBody.
  ///
  /// In de, this message translates to:
  /// **'{name} hat an deiner Abstimmung \"{question}\" teilgenommen.'**
  String pollVoteNotifBody(String name, String question);

  /// No description provided for @newAnnouncement.
  ///
  /// In de, this message translates to:
  /// **'Ankündigung erstellen'**
  String get newAnnouncement;

  /// No description provided for @editAnnouncement.
  ///
  /// In de, this message translates to:
  /// **'Ankündigung bearbeiten'**
  String get editAnnouncement;

  /// No description provided for @announcementTitleLabel.
  ///
  /// In de, this message translates to:
  /// **'Titel'**
  String get announcementTitleLabel;

  /// No description provided for @announcementContentLabel.
  ///
  /// In de, this message translates to:
  /// **'Nachricht'**
  String get announcementContentLabel;

  /// No description provided for @noAnnouncements.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Ankündigungen'**
  String get noAnnouncements;

  /// No description provided for @deleteAnnouncementTitle.
  ///
  /// In de, this message translates to:
  /// **'Ankündigung löschen'**
  String get deleteAnnouncementTitle;

  /// No description provided for @deleteAnnouncementContent.
  ///
  /// In de, this message translates to:
  /// **'Diese Ankündigung wirklich löschen?'**
  String get deleteAnnouncementContent;

  /// No description provided for @deleteChatTitle.
  ///
  /// In de, this message translates to:
  /// **'Chat löschen?'**
  String get deleteChatTitle;

  /// No description provided for @deleteChatContent.
  ///
  /// In de, this message translates to:
  /// **'Der Chat und alle Nachrichten werden für alle Teilnehmer endgültig gelöscht. Das lässt sich nicht rückgängig machen.'**
  String get deleteChatContent;

  /// No description provided for @announcementEdited.
  ///
  /// In de, this message translates to:
  /// **'bearbeitet'**
  String get announcementEdited;

  /// No description provided for @announcementBy.
  ///
  /// In de, this message translates to:
  /// **'von {name}'**
  String announcementBy(String name);

  /// No description provided for @pinnwandNewAnnouncement.
  ///
  /// In de, this message translates to:
  /// **'Ankündigung'**
  String get pinnwandNewAnnouncement;

  /// No description provided for @pinnwandNewEvent.
  ///
  /// In de, this message translates to:
  /// **'Termin'**
  String get pinnwandNewEvent;

  /// No description provided for @eventCreate.
  ///
  /// In de, this message translates to:
  /// **'Termin erstellen'**
  String get eventCreate;

  /// No description provided for @eventEdit.
  ///
  /// In de, this message translates to:
  /// **'Termin bearbeiten'**
  String get eventEdit;

  /// No description provided for @eventDelete.
  ///
  /// In de, this message translates to:
  /// **'Termin löschen'**
  String get eventDelete;

  /// No description provided for @eventDeleteConfirm.
  ///
  /// In de, this message translates to:
  /// **'Diesen Termin wirklich löschen?'**
  String get eventDeleteConfirm;

  /// No description provided for @eventDate.
  ///
  /// In de, this message translates to:
  /// **'Datum'**
  String get eventDate;

  /// No description provided for @eventTime.
  ///
  /// In de, this message translates to:
  /// **'Uhrzeit'**
  String get eventTime;

  /// No description provided for @eventIncomplete.
  ///
  /// In de, this message translates to:
  /// **'Bitte Titel, Datum und Uhrzeit angeben.'**
  String get eventIncomplete;

  /// No description provided for @eventEndTime.
  ///
  /// In de, this message translates to:
  /// **'Endzeit (optional)'**
  String get eventEndTime;

  /// No description provided for @eventLocation.
  ///
  /// In de, this message translates to:
  /// **'Ort (optional)'**
  String get eventLocation;

  /// No description provided for @eventDescription.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung (optional)'**
  String get eventDescription;

  /// No description provided for @eventOpenInMaps.
  ///
  /// In de, this message translates to:
  /// **'In Maps öffnen'**
  String get eventOpenInMaps;

  /// No description provided for @eventRsvpYes.
  ///
  /// In de, this message translates to:
  /// **'Zusagen'**
  String get eventRsvpYes;

  /// No description provided for @eventRsvpNo.
  ///
  /// In de, this message translates to:
  /// **'Absagen'**
  String get eventRsvpNo;

  /// No description provided for @eventRsvpMaybe.
  ///
  /// In de, this message translates to:
  /// **'Vorbehalt'**
  String get eventRsvpMaybe;

  /// No description provided for @eventRsvpCount.
  ///
  /// In de, this message translates to:
  /// **'{yes} Zusagen · {no} Absagen · {maybe} Vorbehalt'**
  String eventRsvpCount(int yes, int no, int maybe);

  /// No description provided for @eventAddToCalendar.
  ///
  /// In de, this message translates to:
  /// **'Zum Kalender hinzufügen'**
  String get eventAddToCalendar;

  /// No description provided for @eventCalendarExportSuccess.
  ///
  /// In de, this message translates to:
  /// **'Zum Kalender hinzugefügt'**
  String get eventCalendarExportSuccess;

  /// No description provided for @eventCalendarExportError.
  ///
  /// In de, this message translates to:
  /// **'Kalender konnte nicht geöffnet werden'**
  String get eventCalendarExportError;

  /// No description provided for @eventNoRsvp.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Rückmeldungen'**
  String get eventNoRsvp;

  /// No description provided for @eventPast.
  ///
  /// In de, this message translates to:
  /// **'Vergangener Termin'**
  String get eventPast;

  /// No description provided for @eventRsvpAttendees.
  ///
  /// In de, this message translates to:
  /// **'Rückmeldungen'**
  String get eventRsvpAttendees;

  /// No description provided for @eventRsvpYesLabel.
  ///
  /// In de, this message translates to:
  /// **'Zusagen ({count})'**
  String eventRsvpYesLabel(int count);

  /// No description provided for @eventRsvpNoLabel.
  ///
  /// In de, this message translates to:
  /// **'Absagen ({count})'**
  String eventRsvpNoLabel(int count);

  /// No description provided for @eventRsvpMaybeLabel.
  ///
  /// In de, this message translates to:
  /// **'Vorbehalt ({count})'**
  String eventRsvpMaybeLabel(int count);

  /// No description provided for @eventChildRsvp.
  ///
  /// In de, this message translates to:
  /// **'Antwort deines Kindes'**
  String get eventChildRsvp;

  /// No description provided for @eventRsvpPublic.
  ///
  /// In de, this message translates to:
  /// **'Rückmeldungen für alle sichtbar'**
  String get eventRsvpPublic;

  /// No description provided for @scheduleMessage.
  ///
  /// In de, this message translates to:
  /// **'Nachricht planen'**
  String get scheduleMessage;

  /// No description provided for @reactionsAllCount.
  ///
  /// In de, this message translates to:
  /// **'Alle · {count}'**
  String reactionsAllCount(int count);

  /// No description provided for @unknownUser.
  ///
  /// In de, this message translates to:
  /// **'Unbekannt'**
  String get unknownUser;

  /// No description provided for @scheduledMessages.
  ///
  /// In de, this message translates to:
  /// **'Geplante Nachrichten ({count})'**
  String scheduledMessages(int count);

  /// No description provided for @scheduleFor.
  ///
  /// In de, this message translates to:
  /// **'Senden am'**
  String get scheduleFor;

  /// No description provided for @scheduledAt.
  ///
  /// In de, this message translates to:
  /// **'Geplant für {time}'**
  String scheduledAt(String time);

  /// No description provided for @cancelScheduled.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get cancelScheduled;

  /// No description provided for @scheduleHint.
  ///
  /// In de, this message translates to:
  /// **'Nachrichten werden nur gesendet solange die App geöffnet ist.'**
  String get scheduleHint;

  /// No description provided for @helpChatTitle.
  ///
  /// In de, this message translates to:
  /// **'Chat – Hilfe'**
  String get helpChatTitle;

  /// No description provided for @helpChatWriteTitle.
  ///
  /// In de, this message translates to:
  /// **'Nachrichten schreiben & senden'**
  String get helpChatWriteTitle;

  /// No description provided for @helpChatWriteBody.
  ///
  /// In de, this message translates to:
  /// **'Tippe deine Nachricht in das Textfeld und drücke den Senden-Pfeil. URLs im Text werden automatisch als anklickbare Links erkannt.'**
  String get helpChatWriteBody;

  /// No description provided for @helpChatMediaTitle.
  ///
  /// In de, this message translates to:
  /// **'Bilder, Audio & Dateien'**
  String get helpChatMediaTitle;

  /// No description provided for @helpChatMediaBody.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf das \'+\'-Symbol links neben dem Textfeld, um ein Bild aus der Galerie oder der Kamera zu wählen, eine Sprachaufnahme zu starten oder eine Datei anzuhängen.'**
  String get helpChatMediaBody;

  /// No description provided for @helpChatReactTitle.
  ///
  /// In de, this message translates to:
  /// **'Antworten & Reaktionen'**
  String get helpChatReactTitle;

  /// No description provided for @helpChatReactBody.
  ///
  /// In de, this message translates to:
  /// **'Halte eine Nachricht gedrückt, um ein Kontextmenü zu öffnen. Dort kannst du auf eine Nachricht antworten oder mit einem Emoji reagieren. Eine Antwort erscheint mit Vorschau der Originalnachricht.'**
  String get helpChatReactBody;

  /// No description provided for @helpChatScheduleTitle.
  ///
  /// In de, this message translates to:
  /// **'Planen & Umfragen'**
  String get helpChatScheduleTitle;

  /// No description provided for @helpChatScheduleBody.
  ///
  /// In de, this message translates to:
  /// **'Im \'+\'-Menü kannst du eine Nachricht zeitgesteuert planen. In Gruppen mit \'Betreut\'-Modus ist ausserdem das Erstellen von Umfragen möglich.'**
  String get helpChatScheduleBody;

  /// No description provided for @helpChatModerateTitle.
  ///
  /// In de, this message translates to:
  /// **'Nachrichten moderieren & bearbeiten'**
  String get helpChatModerateTitle;

  /// No description provided for @helpChatModerateBody.
  ///
  /// In de, this message translates to:
  /// **'Du kannst eigene Nachrichten bearbeiten oder löschen. Administratoren und Moderatoren können zusätzlich beliebige Nachrichten löschen, bearbeiten oder anpinnen.'**
  String get helpChatModerateBody;

  /// No description provided for @helpChatReportTitle.
  ///
  /// In de, this message translates to:
  /// **'Melden, Kopieren & Suchen'**
  String get helpChatReportTitle;

  /// No description provided for @helpChatReportBody.
  ///
  /// In de, this message translates to:
  /// **'Halte eine Nachricht gedrückt und wähle \'Melden\', um Missbrauch zu melden, oder \'Kopieren\', um den Text zu kopieren. Mit dem Lupen-Symbol in der Titelleiste durchsuchst du alle Nachrichten.'**
  String get helpChatReportBody;

  /// No description provided for @searchMessages.
  ///
  /// In de, this message translates to:
  /// **'Nachrichten suchen'**
  String get searchMessages;

  /// No description provided for @searchHint.
  ///
  /// In de, this message translates to:
  /// **'Suchen…'**
  String get searchHint;

  /// No description provided for @searchNoResults.
  ///
  /// In de, this message translates to:
  /// **'Keine Treffer'**
  String get searchNoResults;

  /// No description provided for @searchResults.
  ///
  /// In de, this message translates to:
  /// **'{count} Treffer'**
  String searchResults(int count);

  /// No description provided for @reply.
  ///
  /// In de, this message translates to:
  /// **'Antworten'**
  String get reply;

  /// No description provided for @replyingTo.
  ///
  /// In de, this message translates to:
  /// **'Antwortet {name}'**
  String replyingTo(String name);

  /// No description provided for @microphoneDenied.
  ///
  /// In de, this message translates to:
  /// **'Mikrofon-Zugriff wurde verweigert.'**
  String get microphoneDenied;

  /// No description provided for @createPollTitle.
  ///
  /// In de, this message translates to:
  /// **'Umfrage erstellen'**
  String get createPollTitle;

  /// No description provided for @pollQuestion.
  ///
  /// In de, this message translates to:
  /// **'Frage'**
  String get pollQuestion;

  /// No description provided for @pollOptions.
  ///
  /// In de, this message translates to:
  /// **'Antwortmöglichkeiten'**
  String get pollOptions;

  /// No description provided for @addOption.
  ///
  /// In de, this message translates to:
  /// **'Option hinzufügen'**
  String get addOption;

  /// No description provided for @multipleChoice.
  ///
  /// In de, this message translates to:
  /// **'Mehrfachauswahl'**
  String get multipleChoice;

  /// No description provided for @addMemberTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglied hinzufügen'**
  String get addMemberTitle;

  /// No description provided for @allMembersInChat.
  ///
  /// In de, this message translates to:
  /// **'Alle Mitglieder sind bereits im Chat.'**
  String get allMembersInChat;

  /// No description provided for @membersTooltip.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder anzeigen'**
  String get membersTooltip;

  /// No description provided for @archivedReadOnly.
  ///
  /// In de, this message translates to:
  /// **'Archiviert – nur lesen'**
  String get archivedReadOnly;

  /// No description provided for @pendingReadOnly.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf Genehmigung – Schreiben erst danach möglich'**
  String get pendingReadOnly;

  /// No description provided for @sendError.
  ///
  /// In de, this message translates to:
  /// **'Fehler beim Senden: {error}'**
  String sendError(String error);

  /// No description provided for @olderMessages.
  ///
  /// In de, this message translates to:
  /// **'Ältere Nachrichten'**
  String get olderMessages;

  /// No description provided for @copyText.
  ///
  /// In de, this message translates to:
  /// **'Text kopieren'**
  String get copyText;

  /// No description provided for @moderate.
  ///
  /// In de, this message translates to:
  /// **'Moderieren'**
  String get moderate;

  /// No description provided for @reportMessage.
  ///
  /// In de, this message translates to:
  /// **'Nachricht melden'**
  String get reportMessage;

  /// No description provided for @undoDeleteMessage.
  ///
  /// In de, this message translates to:
  /// **'Löschen rückgängig machen'**
  String get undoDeleteMessage;

  /// No description provided for @messageDeleted.
  ///
  /// In de, this message translates to:
  /// **'Diese Nachricht wurde gelöscht.'**
  String get messageDeleted;

  /// No description provided for @deletedBadge.
  ///
  /// In de, this message translates to:
  /// **'Gelöscht'**
  String get deletedBadge;

  /// No description provided for @confirmDeleteMessage.
  ///
  /// In de, this message translates to:
  /// **'Nachricht wirklich löschen?'**
  String get confirmDeleteMessage;

  /// No description provided for @confirmDeleteMessageBody.
  ///
  /// In de, this message translates to:
  /// **'Die Nachricht wird für alle anderen als gelöscht angezeigt. Du kannst das Löschen jederzeit rückgängig machen.'**
  String get confirmDeleteMessageBody;

  /// No description provided for @editedPrefix.
  ///
  /// In de, this message translates to:
  /// **'bearbeitet · '**
  String get editedPrefix;

  /// No description provided for @today.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In de, this message translates to:
  /// **'Gestern'**
  String get yesterday;

  /// No description provided for @sendImage.
  ///
  /// In de, this message translates to:
  /// **'Bild senden'**
  String get sendImage;

  /// No description provided for @sendFile.
  ///
  /// In de, this message translates to:
  /// **'Datei senden (max. 5 MB)'**
  String get sendFile;

  /// No description provided for @voiceRecording.
  ///
  /// In de, this message translates to:
  /// **'Sprachaufnahme'**
  String get voiceRecording;

  /// No description provided for @createPoll.
  ///
  /// In de, this message translates to:
  /// **'Umfrage erstellen'**
  String get createPoll;

  /// No description provided for @messageHint.
  ///
  /// In de, this message translates to:
  /// **'Nachricht schreiben...'**
  String get messageHint;

  /// No description provided for @attachmentTooltip.
  ///
  /// In de, this message translates to:
  /// **'Anhang'**
  String get attachmentTooltip;

  /// No description provided for @voiceTooltip.
  ///
  /// In de, this message translates to:
  /// **'Sprachnachricht'**
  String get voiceTooltip;

  /// No description provided for @recordingIndicator.
  ///
  /// In de, this message translates to:
  /// **'Aufnahme läuft…'**
  String get recordingIndicator;

  /// No description provided for @endPollTitle.
  ///
  /// In de, this message translates to:
  /// **'Umfrage beenden'**
  String get endPollTitle;

  /// No description provided for @endPollContent.
  ///
  /// In de, this message translates to:
  /// **'Die Umfrage beenden? Danach kann nicht mehr abgestimmt werden.'**
  String get endPollContent;

  /// No description provided for @endPoll.
  ///
  /// In de, this message translates to:
  /// **'Beenden'**
  String get endPoll;

  /// No description provided for @pollClosed.
  ///
  /// In de, this message translates to:
  /// **'Abgeschlossen'**
  String get pollClosed;

  /// No description provided for @poll.
  ///
  /// In de, this message translates to:
  /// **'Umfrage'**
  String get poll;

  /// No description provided for @pollExpiresOn.
  ///
  /// In de, this message translates to:
  /// **'Endet am {date}'**
  String pollExpiresOn(String date);

  /// No description provided for @pollExpired.
  ///
  /// In de, this message translates to:
  /// **'Abgelaufen'**
  String get pollExpired;

  /// No description provided for @addExpiry.
  ///
  /// In de, this message translates to:
  /// **'Ablaufdatum hinzufügen'**
  String get addExpiry;

  /// No description provided for @noExpiry.
  ///
  /// In de, this message translates to:
  /// **'Kein Ablaufdatum'**
  String get noExpiry;

  /// No description provided for @votes.
  ///
  /// In de, this message translates to:
  /// **'{count} Stimmen'**
  String votes(int count);

  /// No description provided for @oneVote.
  ///
  /// In de, this message translates to:
  /// **'1 Stimme'**
  String get oneVote;

  /// No description provided for @removeMembersTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder entfernen'**
  String get removeMembersTitle;

  /// No description provided for @removeMemberFromChat.
  ///
  /// In de, this message translates to:
  /// **'{name} aus dem Chat entfernen?'**
  String removeMemberFromChat(String name);

  /// No description provided for @moderatedBy.
  ///
  /// In de, this message translates to:
  /// **'von {name} moderiert'**
  String moderatedBy(String name);

  /// No description provided for @moderatedByModerator.
  ///
  /// In de, this message translates to:
  /// **'von Moderator moderiert'**
  String get moderatedByModerator;

  /// No description provided for @helpImportTitle.
  ///
  /// In de, this message translates to:
  /// **'Massenimport – Hilfe'**
  String get helpImportTitle;

  /// No description provided for @helpImportFormatTitle.
  ///
  /// In de, this message translates to:
  /// **'CSV-Format'**
  String get helpImportFormatTitle;

  /// No description provided for @helpImportFormatBody.
  ///
  /// In de, this message translates to:
  /// **'Die Datei muss die Spalten email, rolle und guardians enthalten (Kopfzeile optional). Als Trennzeichen werden , und ; automatisch erkannt.\n\nBeispiel:\nemail;rolle;guardians\nkind@schule.de;kind;eltern@schule.de\nmitglied@schule.de;mitglied;'**
  String get helpImportFormatBody;

  /// No description provided for @helpImportRolesTitle.
  ///
  /// In de, this message translates to:
  /// **'Gültige Rollen'**
  String get helpImportRolesTitle;

  /// No description provided for @helpImportRolesBody.
  ///
  /// In de, this message translates to:
  /// **'mitglied (oder member) · moderator (oder mod) · kind (oder child)\n\nGross-/Kleinschreibung wird ignoriert.'**
  String get helpImportRolesBody;

  /// No description provided for @helpImportChildrenTitle.
  ///
  /// In de, this message translates to:
  /// **'Kinder importieren'**
  String get helpImportChildrenTitle;

  /// No description provided for @helpImportChildrenBody.
  ///
  /// In de, this message translates to:
  /// **'Für Zeilen mit der Rolle \'kind\' muss die Guardians-Spalte mindestens eine E-Mail-Adresse enthalten. Die genannten Guardians müssen bereits Mitglieder dieser Organisation sein.'**
  String get helpImportChildrenBody;

  /// No description provided for @helpImportPreviewTitle.
  ///
  /// In de, this message translates to:
  /// **'Vorschau & Validierung'**
  String get helpImportPreviewTitle;

  /// No description provided for @helpImportPreviewBody.
  ///
  /// In de, this message translates to:
  /// **'Nach dem Laden der Datei wird jede Zeile geprüft. Ein rotes Symbol zeigt einen Fehler (Zeile wird nicht importiert), ein gelbes Symbol zeigt eine Warnung (Import trotzdem möglich).'**
  String get helpImportPreviewBody;

  /// No description provided for @helpImportRunTitle.
  ///
  /// In de, this message translates to:
  /// **'Import starten'**
  String get helpImportRunTitle;

  /// No description provided for @helpImportRunBody.
  ///
  /// In de, this message translates to:
  /// **'Tippe oben rechts auf \'X importieren\'. Die Schaltfläche erscheint nur, wenn mindestens eine gültige Zeile vorhanden ist. Nach dem Import zeigt ein Log-Protokoll für jede Zeile ob sie erfolgreich war oder fehlgeschlagen ist.'**
  String get helpImportRunBody;

  /// No description provided for @importMembers.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder importieren'**
  String get importMembers;

  /// No description provided for @selectCsvFile.
  ///
  /// In de, this message translates to:
  /// **'CSV-Datei auswählen'**
  String get selectCsvFile;

  /// No description provided for @importCount.
  ///
  /// In de, this message translates to:
  /// **'{count} importieren'**
  String importCount(int count);

  /// No description provided for @csvRowsValid.
  ///
  /// In de, this message translates to:
  /// **'{total} Zeilen · {valid} gültig'**
  String csvRowsValid(int total, int valid);

  /// No description provided for @csvRowsErrors.
  ///
  /// In de, this message translates to:
  /// **'{total} Zeilen · {valid} gültig · {errors} fehlerhaft'**
  String csvRowsErrors(int total, int valid, int errors);

  /// No description provided for @importSuccess.
  ///
  /// In de, this message translates to:
  /// **'{count} eingeladen'**
  String importSuccess(int count);

  /// No description provided for @importSuccessWithErrors.
  ///
  /// In de, this message translates to:
  /// **'{count} eingeladen, {errors} Fehler'**
  String importSuccessWithErrors(int count, int errors);

  /// No description provided for @invalidEmail2.
  ///
  /// In de, this message translates to:
  /// **'Ungültige E-Mail'**
  String get invalidEmail2;

  /// No description provided for @unknownRole.
  ///
  /// In de, this message translates to:
  /// **'Unbekannte Rolle: \"{role}\"'**
  String unknownRole(String role);

  /// No description provided for @guardianMissing.
  ///
  /// In de, this message translates to:
  /// **'Guardian fehlt'**
  String get guardianMissing;

  /// No description provided for @noGuardianInOrg.
  ///
  /// In de, this message translates to:
  /// **'Kein Guardian in dieser Org gefunden'**
  String get noGuardianInOrg;

  /// No description provided for @guardianNotInOrg.
  ///
  /// In de, this message translates to:
  /// **'Guardian nicht in Org: {emails}'**
  String guardianNotInOrg(String emails);

  /// No description provided for @donationTitle.
  ///
  /// In de, this message translates to:
  /// **'Guardian Com unterstützen'**
  String get donationTitle;

  /// No description provided for @donationContent.
  ///
  /// In de, this message translates to:
  /// **'Guardian Com ist kostenlos und werbefrei. Wenn dir die App gefällt, freue ich mich über eine kleine Spende!'**
  String get donationContent;

  /// No description provided for @kofiButton.
  ///
  /// In de, this message translates to:
  /// **'Ko-fi spenden'**
  String get kofiButton;

  /// No description provided for @paypalButton.
  ///
  /// In de, this message translates to:
  /// **'PayPal spenden'**
  String get paypalButton;

  /// No description provided for @maybeLater.
  ///
  /// In de, this message translates to:
  /// **'Vielleicht später'**
  String get maybeLater;

  /// No description provided for @neverShowAgain.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr anzeigen'**
  String get neverShowAgain;

  /// No description provided for @batteryOptTitle.
  ///
  /// In de, this message translates to:
  /// **'Akku-Optimierung deaktivieren'**
  String get batteryOptTitle;

  /// No description provided for @batteryOptContent.
  ///
  /// In de, this message translates to:
  /// **'Für zuverlässige Push-Benachrichtigungen empfiehlt es sich, die Akku-Optimierung für Guardian Com zu deaktivieren. Andernfalls kann Android Benachrichtigungen im Hintergrund verzögern oder blockieren.'**
  String get batteryOptContent;

  /// No description provided for @batteryOptSetup.
  ///
  /// In de, this message translates to:
  /// **'Jetzt einrichten'**
  String get batteryOptSetup;

  /// No description provided for @batteryOptDontAsk.
  ///
  /// In de, this message translates to:
  /// **'Nicht mehr fragen'**
  String get batteryOptDontAsk;

  /// No description provided for @aboutApp.
  ///
  /// In de, this message translates to:
  /// **'Über die App'**
  String get aboutApp;

  /// No description provided for @aboutAppDialogTitle.
  ///
  /// In de, this message translates to:
  /// **'Guardian Com'**
  String get aboutAppDialogTitle;

  /// No description provided for @aboutAppDescription.
  ///
  /// In de, this message translates to:
  /// **'Sichere, beaufsichtigte Kommunikation für Organisationen – kostenlos und werbefrei.'**
  String get aboutAppDescription;

  /// No description provided for @openSourceLicenses.
  ///
  /// In de, this message translates to:
  /// **'Open-Source-Lizenzen'**
  String get openSourceLicenses;

  /// No description provided for @githubRepository.
  ///
  /// In de, this message translates to:
  /// **'GitHub-Repository'**
  String get githubRepository;

  /// No description provided for @typingOne.
  ///
  /// In de, this message translates to:
  /// **'{name} schreibt…'**
  String typingOne(String name);

  /// No description provided for @typingMultiple.
  ///
  /// In de, this message translates to:
  /// **'{names} schreiben…'**
  String typingMultiple(String names);

  /// No description provided for @createOrganization.
  ///
  /// In de, this message translates to:
  /// **'Organisation erstellen'**
  String get createOrganization;

  /// No description provided for @orgNameLabel.
  ///
  /// In de, this message translates to:
  /// **'Name der Organisation'**
  String get orgNameLabel;

  /// No description provided for @myOrganizations.
  ///
  /// In de, this message translates to:
  /// **'Meine Organisationen'**
  String get myOrganizations;

  /// No description provided for @helpLabel.
  ///
  /// In de, this message translates to:
  /// **'Hilfe'**
  String get helpLabel;

  /// No description provided for @helpTourButton.
  ///
  /// In de, this message translates to:
  /// **'Tour starten'**
  String get helpTourButton;

  /// No description provided for @helpOrgTopicOrgsTitle.
  ///
  /// In de, this message translates to:
  /// **'Was sind Organisationen?'**
  String get helpOrgTopicOrgsTitle;

  /// No description provided for @helpOrgTopicOrgsBody.
  ///
  /// In de, this message translates to:
  /// **'Organisationen sind Gruppen für sichere Kommunikation – z. B. Familie, Schule oder Verein. Du kannst selbst Organisationen erstellen oder per Einladung beitreten.'**
  String get helpOrgTopicOrgsBody;

  /// No description provided for @helpOrgTopicRolesTitle.
  ///
  /// In de, this message translates to:
  /// **'Rollen'**
  String get helpOrgTopicRolesTitle;

  /// No description provided for @helpOrgTopicRolesBody.
  ///
  /// In de, this message translates to:
  /// **'Admin – Volle Kontrolle, verwaltet alle Mitglieder und Einstellungen.\nModerator – Kann Chats einsehen und genehmigen.\nMitglied – Kann Chats anfordern und kommunizieren.\nKind – Eingeschränkt, benötigt einen Guardian und Eltern-Zustimmung bei Einladungen.'**
  String get helpOrgTopicRolesBody;

  /// No description provided for @helpOrgTopicInviteTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder einladen'**
  String get helpOrgTopicInviteTitle;

  /// No description provided for @helpOrgTopicInviteBody.
  ///
  /// In de, this message translates to:
  /// **'Öffne eine Organisation → tippe auf das Personen-Symbol → E-Mail eingeben und Rolle wählen. Als Admin kannst du mehrere Mitglieder per CSV-Datei importieren.'**
  String get helpOrgTopicInviteBody;

  /// No description provided for @helpOrgTopicFamilyTitle.
  ///
  /// In de, this message translates to:
  /// **'Eltern-Kind-Verknüpfung'**
  String get helpOrgTopicFamilyTitle;

  /// No description provided for @helpOrgTopicFamilyBody.
  ///
  /// In de, this message translates to:
  /// **'Kind-Konten sind global auf die Rolle \'Kind\' gesperrt. Wird ein Kind in eine Org eingeladen, müssen die Eltern zuerst zustimmen. Der Baum-Button oben öffnet deine Familienübersicht.'**
  String get helpOrgTopicFamilyBody;

  /// No description provided for @tourStepProfileTitle.
  ///
  /// In de, this message translates to:
  /// **'Profil & Einstellungen'**
  String get tourStepProfileTitle;

  /// No description provided for @tourStepProfileDesc.
  ///
  /// In de, this message translates to:
  /// **'Tippe hier um dein Profil zu bearbeiten, Benachrichtigungen anzupassen oder dich abzumelden.'**
  String get tourStepProfileDesc;

  /// No description provided for @tourStepFamilyTitle.
  ///
  /// In de, this message translates to:
  /// **'Familienübersicht'**
  String get tourStepFamilyTitle;

  /// No description provided for @tourStepFamilyDesc.
  ///
  /// In de, this message translates to:
  /// **'Öffnet deine verifizierten Eltern- und Kind-Verbindungen. Das Badge zeigt ausstehende Aktionen.'**
  String get tourStepFamilyDesc;

  /// No description provided for @tourStepOrgCardTitle.
  ///
  /// In de, this message translates to:
  /// **'Deine Organisationen'**
  String get tourStepOrgCardTitle;

  /// No description provided for @tourStepOrgCardDesc.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf eine Karte um die Organisation zu öffnen. Als Admin siehst du oben rechts ein Menü mit weiteren Optionen.'**
  String get tourStepOrgCardDesc;

  /// No description provided for @tourStepFabTitle.
  ///
  /// In de, this message translates to:
  /// **'Organisation erstellen'**
  String get tourStepFabTitle;

  /// No description provided for @tourStepFabDesc.
  ///
  /// In de, this message translates to:
  /// **'Tippe hier um eine neue Organisation zu erstellen und Chat-Modus sowie Kategorie festzulegen.'**
  String get tourStepFabDesc;

  /// No description provided for @tourOrgStartButton.
  ///
  /// In de, this message translates to:
  /// **'Tour starten'**
  String get tourOrgStartButton;

  /// No description provided for @tourOrgTabsTitle.
  ///
  /// In de, this message translates to:
  /// **'Tabs im Überblick'**
  String get tourOrgTabsTitle;

  /// No description provided for @tourOrgTabsDesc.
  ///
  /// In de, this message translates to:
  /// **'Die Tabs oben gliedern die Organisation: Mitglieder, Chats und Pinnwand.'**
  String get tourOrgTabsDesc;

  /// No description provided for @tourOrgMembersTitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder verwalten'**
  String get tourOrgMembersTitle;

  /// No description provided for @tourOrgMembersDesc.
  ///
  /// In de, this message translates to:
  /// **'Hier siehst du alle Mitglieder mit ihrer Rolle. Als Admin kannst du Rollen ändern, neue Mitglieder einladen und Guardians zuweisen.'**
  String get tourOrgMembersDesc;

  /// No description provided for @tourOrgChatTitle.
  ///
  /// In de, this message translates to:
  /// **'Chats'**
  String get tourOrgChatTitle;

  /// No description provided for @tourOrgChatDesc.
  ///
  /// In de, this message translates to:
  /// **'Alle Gespräche dieser Organisation. Im Guardian-Modus müssen Chats zuerst genehmigt werden — ausstehende Anfragen erscheinen oben.'**
  String get tourOrgChatDesc;

  /// No description provided for @tourOrgGuardianChatTitle.
  ///
  /// In de, this message translates to:
  /// **'Kind-Aktivität'**
  String get tourOrgGuardianChatTitle;

  /// No description provided for @tourOrgGuardianChatDesc.
  ///
  /// In de, this message translates to:
  /// **'Hier siehst du die Chat-Anfragen deiner Kinder und alle Gespräche in denen du als Guardian eingetragen bist.'**
  String get tourOrgGuardianChatDesc;

  /// No description provided for @tourOrgPinnwandTitle.
  ///
  /// In de, this message translates to:
  /// **'Pinnwand'**
  String get tourOrgPinnwandTitle;

  /// No description provided for @tourOrgPinnwandDesc.
  ///
  /// In de, this message translates to:
  /// **'Ankündigungen für alle Mitglieder. Admins und Moderatoren können Beiträge erstellen, bearbeiten und löschen.'**
  String get tourOrgPinnwandDesc;

  /// No description provided for @tourOrgReportsTitle.
  ///
  /// In de, this message translates to:
  /// **'Meldungen'**
  String get tourOrgReportsTitle;

  /// No description provided for @tourOrgReportsDesc.
  ///
  /// In de, this message translates to:
  /// **'Gemeldete Nachrichten von Mitgliedern landen hier. Du kannst sie prüfen und gegebenenfalls moderieren.'**
  String get tourOrgReportsDesc;

  /// No description provided for @tourOrgMenuTitle.
  ///
  /// In de, this message translates to:
  /// **'Org-Einstellungen'**
  String get tourOrgMenuTitle;

  /// No description provided for @tourOrgMenuDesc.
  ///
  /// In de, this message translates to:
  /// **'Das Drei-Punkte-Menü gibt dir Zugriff auf Org-Bearbeitung, Schlüsselwörter für die Inhaltsüberwachung und das Änderungsprotokoll.'**
  String get tourOrgMenuDesc;

  /// No description provided for @tourOrgNotifTitle.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen'**
  String get tourOrgNotifTitle;

  /// No description provided for @tourOrgNotifDesc.
  ///
  /// In de, this message translates to:
  /// **'Hier stellst du ein wie oft du Benachrichtigungen für diese Organisation erhältst — von \'Jede Nachricht\' bis \'Stumm\'.'**
  String get tourOrgNotifDesc;

  /// No description provided for @childSummaryTitle.
  ///
  /// In de, this message translates to:
  /// **'Aktivitätszusammenfassung'**
  String get childSummaryTitle;

  /// No description provided for @summaryPeriod24h.
  ///
  /// In de, this message translates to:
  /// **'24 Stunden'**
  String get summaryPeriod24h;

  /// No description provided for @summaryPeriod7d.
  ///
  /// In de, this message translates to:
  /// **'7 Tage'**
  String get summaryPeriod7d;

  /// No description provided for @summaryError.
  ///
  /// In de, this message translates to:
  /// **'Zusammenfassung konnte nicht geladen werden. Bitte versuche es später erneut.'**
  String get summaryError;

  /// No description provided for @summaryNoActivity.
  ///
  /// In de, this message translates to:
  /// **'In diesem Zeitraum gab es keine Aktivität.'**
  String get summaryNoActivity;

  /// No description provided for @summaryGeneratedAt.
  ///
  /// In de, this message translates to:
  /// **'Erstellt am {time}'**
  String summaryGeneratedAt(String time);

  /// No description provided for @summaryLastActive.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt aktiv: {time}'**
  String summaryLastActive(String time);

  /// No description provided for @summarySent.
  ///
  /// In de, this message translates to:
  /// **'{count} gesendet'**
  String summarySent(int count);

  /// No description provided for @summaryReceived.
  ///
  /// In de, this message translates to:
  /// **'{count} empfangen'**
  String summaryReceived(int count);

  /// No description provided for @summaryButtonTooltip.
  ///
  /// In de, this message translates to:
  /// **'Aktivitätszusammenfassung'**
  String get summaryButtonTooltip;

  /// No description provided for @noOrganizations.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Organisationen'**
  String get noOrganizations;

  /// No description provided for @archivedBadge.
  ///
  /// In de, this message translates to:
  /// **'Archiviert'**
  String get archivedBadge;

  /// No description provided for @deleteOrgTitle.
  ///
  /// In de, this message translates to:
  /// **'Organisation löschen?'**
  String get deleteOrgTitle;

  /// No description provided for @deleteOrgContent.
  ///
  /// In de, this message translates to:
  /// **'\"{name}\" und alle Mitgliedschaften werden unwiderruflich gelöscht.'**
  String deleteOrgContent(String name);

  /// No description provided for @open.
  ///
  /// In de, this message translates to:
  /// **'Öffnen'**
  String get open;

  /// No description provided for @unarchive.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen'**
  String get unarchive;

  /// No description provided for @saveImage.
  ///
  /// In de, this message translates to:
  /// **'Bild speichern'**
  String get saveImage;

  /// No description provided for @imageSaved.
  ///
  /// In de, this message translates to:
  /// **'Bild gespeichert'**
  String get imageSaved;

  /// No description provided for @helpRelTitle.
  ///
  /// In de, this message translates to:
  /// **'Verknüpfungen – Hilfe'**
  String get helpRelTitle;

  /// No description provided for @helpRelOverviewTitle.
  ///
  /// In de, this message translates to:
  /// **'Was ist eine Eltern-Kind-Verknüpfung?'**
  String get helpRelOverviewTitle;

  /// No description provided for @helpRelOverviewBody.
  ///
  /// In de, this message translates to:
  /// **'Eine Verknüpfung verbindet ein Elternteil mit einem Kind. Das Kind erhält in allen Organisationen die Rolle \'Kind\' und kann ohne Genehmigung des Elternteils keiner neuen Organisation beitreten.'**
  String get helpRelOverviewBody;

  /// No description provided for @helpRelConnectTitle.
  ///
  /// In de, this message translates to:
  /// **'Kind verbinden'**
  String get helpRelConnectTitle;

  /// No description provided for @helpRelConnectBody.
  ///
  /// In de, this message translates to:
  /// **'Gib die E-Mail-Adresse des Kontos ein, das du als Kind verknüpfen möchtest, und tippe auf \'Anfrage senden\'. Das Kind muss die Anfrage anschliessend in dieser Ansicht bestätigen.'**
  String get helpRelConnectBody;

  /// No description provided for @helpRelIncomingTitle.
  ///
  /// In de, this message translates to:
  /// **'Eingehende Anfragen'**
  String get helpRelIncomingTitle;

  /// No description provided for @helpRelIncomingBody.
  ///
  /// In de, this message translates to:
  /// **'Wenn jemand eine Verknüpfungsanfrage an dich schickt, erscheint sie hier. Du kannst sie bestätigen oder ablehnen. Beim Bestätigen wirst du der Rolle \'Kind\' in allen deinen Organisationen zugewiesen.'**
  String get helpRelIncomingBody;

  /// No description provided for @helpRelConsentsTitle.
  ///
  /// In de, this message translates to:
  /// **'Org-Einladungen genehmigen'**
  String get helpRelConsentsTitle;

  /// No description provided for @helpRelConsentsBody.
  ///
  /// In de, this message translates to:
  /// **'Wenn ein Kind zu einer Organisation eingeladen wird, erscheint die Einladung hier zur Genehmigung. Als Elternteil kannst du die Einladung freigeben oder ablehnen.'**
  String get helpRelConsentsBody;

  /// No description provided for @helpRelRevokeTitle.
  ///
  /// In de, this message translates to:
  /// **'Verbindung trennen'**
  String get helpRelRevokeTitle;

  /// No description provided for @helpRelRevokeBody.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf den Namen einer verknüpften Person und wähle \'Verbindung trennen\'. Kinder können die Verbindung nicht selbst auflösen – das kann nur das Elternteil tun. Über das Menü (⋮) am Kind kannst du auch das Konto deines Kindes löschen.'**
  String get helpRelRevokeBody;

  /// No description provided for @myRelationships.
  ///
  /// In de, this message translates to:
  /// **'Meine Verknüpfungen'**
  String get myRelationships;

  /// No description provided for @myParents.
  ///
  /// In de, this message translates to:
  /// **'Meine Eltern'**
  String get myParents;

  /// No description provided for @myChildren.
  ///
  /// In de, this message translates to:
  /// **'Meine Kinder'**
  String get myChildren;

  /// No description provided for @noParents.
  ///
  /// In de, this message translates to:
  /// **'Keine verifizierten Eltern'**
  String get noParents;

  /// No description provided for @noChildren.
  ///
  /// In de, this message translates to:
  /// **'Keine verifizierten Kinder'**
  String get noChildren;

  /// No description provided for @verifiedParent.
  ///
  /// In de, this message translates to:
  /// **'Verifiziertes Elternteil'**
  String get verifiedParent;

  /// No description provided for @verifiedChild.
  ///
  /// In de, this message translates to:
  /// **'Verifiziertes Kind'**
  String get verifiedChild;

  /// No description provided for @connectChild.
  ///
  /// In de, this message translates to:
  /// **'Kind verknüpfen'**
  String get connectChild;

  /// No description provided for @connectChildHint.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Adresse des Kindes eingeben'**
  String get connectChildHint;

  /// No description provided for @sendClaimRequest.
  ///
  /// In de, this message translates to:
  /// **'Verknüpfungsanfrage senden'**
  String get sendClaimRequest;

  /// No description provided for @claimRequestSent.
  ///
  /// In de, this message translates to:
  /// **'Anfrage gesendet.'**
  String get claimRequestSent;

  /// No description provided for @claimRequestNotFound.
  ///
  /// In de, this message translates to:
  /// **'Kein Benutzer mit dieser E-Mail gefunden.'**
  String get claimRequestNotFound;

  /// No description provided for @claimRequestAlreadyExists.
  ///
  /// In de, this message translates to:
  /// **'Eine Anfrage für diesen Benutzer existiert bereits.'**
  String get claimRequestAlreadyExists;

  /// No description provided for @claimRequestCancelTitle.
  ///
  /// In de, this message translates to:
  /// **'Anfrage zurückziehen'**
  String get claimRequestCancelTitle;

  /// No description provided for @claimRequestCancelContent.
  ///
  /// In de, this message translates to:
  /// **'Verknüpfungsanfrage an {email} wirklich zurückziehen?'**
  String claimRequestCancelContent(String email);

  /// No description provided for @incomingClaimRequests.
  ///
  /// In de, this message translates to:
  /// **'Eingehende Anfragen ({count})'**
  String incomingClaimRequests(int count);

  /// No description provided for @wantsToBeYourParent.
  ///
  /// In de, this message translates to:
  /// **'{name} möchte dein Elternteil sein'**
  String wantsToBeYourParent(String name);

  /// No description provided for @confirmClaim.
  ///
  /// In de, this message translates to:
  /// **'Bestätigen'**
  String get confirmClaim;

  /// No description provided for @rejectClaim.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen'**
  String get rejectClaim;

  /// No description provided for @claimConfirmed.
  ///
  /// In de, this message translates to:
  /// **'Verknüpfung bestätigt.'**
  String get claimConfirmed;

  /// No description provided for @claimRejected.
  ///
  /// In de, this message translates to:
  /// **'Anfrage abgelehnt.'**
  String get claimRejected;

  /// No description provided for @revokeConnection.
  ///
  /// In de, this message translates to:
  /// **'Verknüpfung aufheben'**
  String get revokeConnection;

  /// No description provided for @revokeConnectionTitle.
  ///
  /// In de, this message translates to:
  /// **'Verknüpfung aufheben'**
  String get revokeConnectionTitle;

  /// No description provided for @revokeConnectionContent.
  ///
  /// In de, this message translates to:
  /// **'Verknüpfung mit {name} wirklich aufheben?'**
  String revokeConnectionContent(String name);

  /// No description provided for @roleConflictTitle.
  ///
  /// In de, this message translates to:
  /// **'Rollenkonflikt'**
  String get roleConflictTitle;

  /// No description provided for @roleConflictContent.
  ///
  /// In de, this message translates to:
  /// **'Als Kind-Konto sind andere Rollen nicht erlaubt. Folgende Organisationen sind betroffen:\n\n{orgs}\n\nMöchtest du trotzdem fortfahren? Die Rollen in diesen Organisationen werden auf \'Kind\' geändert.'**
  String roleConflictContent(String orgs);

  /// No description provided for @childAccountLabel.
  ///
  /// In de, this message translates to:
  /// **'Kind-Konto'**
  String get childAccountLabel;

  /// No description provided for @childAccountHint.
  ///
  /// In de, this message translates to:
  /// **'Dieses Konto ist als Kind markiert. Nur die Rolle \'Kind\' ist in Organisationen erlaubt.'**
  String get childAccountHint;

  /// No description provided for @isChildAccount.
  ///
  /// In de, this message translates to:
  /// **'Als Kind markiert'**
  String get isChildAccount;

  /// No description provided for @parentConsentRequired.
  ///
  /// In de, this message translates to:
  /// **'Eltern-Einwilligung erforderlich'**
  String get parentConsentRequired;

  /// No description provided for @parentConsentRequiredContent.
  ///
  /// In de, this message translates to:
  /// **'{name} hat verifizierte Eltern. Die Einladung wird zur Genehmigung weitergeleitet.'**
  String parentConsentRequiredContent(String name);

  /// No description provided for @pendingParentConsents.
  ///
  /// In de, this message translates to:
  /// **'Ausstehende Eltern-Einwilligungen ({count})'**
  String pendingParentConsents(int count);

  /// No description provided for @orgInvitationForChild.
  ///
  /// In de, this message translates to:
  /// **'{orgName} möchte {childName} einladen'**
  String orgInvitationForChild(String orgName, String childName);

  /// No description provided for @orgInvitationInvitedBy.
  ///
  /// In de, this message translates to:
  /// **'Eingeladen von {name}'**
  String orgInvitationInvitedBy(String name);

  /// No description provided for @approveOrgInvitation.
  ///
  /// In de, this message translates to:
  /// **'Genehmigen'**
  String get approveOrgInvitation;

  /// No description provided for @vetoOrgInvitation.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen'**
  String get vetoOrgInvitation;

  /// No description provided for @orgInvitationApproved.
  ///
  /// In de, this message translates to:
  /// **'Einladung genehmigt.'**
  String get orgInvitationApproved;

  /// No description provided for @orgInvitationVetoed.
  ///
  /// In de, this message translates to:
  /// **'Einladung abgelehnt.'**
  String get orgInvitationVetoed;

  /// No description provided for @myFamily.
  ///
  /// In de, this message translates to:
  /// **'Meine Familie'**
  String get myFamily;

  /// No description provided for @familyTreeTooltip.
  ///
  /// In de, this message translates to:
  /// **'Familienübersicht'**
  String get familyTreeTooltip;

  /// No description provided for @coParentsLabel.
  ///
  /// In de, this message translates to:
  /// **'Weitere Eltern'**
  String get coParentsLabel;

  /// No description provided for @onlyParent.
  ///
  /// In de, this message translates to:
  /// **'Einziges Elternteil'**
  String get onlyParent;

  /// No description provided for @pendingFamilyItems.
  ///
  /// In de, this message translates to:
  /// **'Ausstehende Eltern-Kind-Aktionen'**
  String get pendingFamilyItems;

  /// No description provided for @systemMemberAdded.
  ///
  /// In de, this message translates to:
  /// **'{targetName} wurde zum Chat hinzugefügt'**
  String systemMemberAdded(String targetName);

  /// No description provided for @systemMemberRemoved.
  ///
  /// In de, this message translates to:
  /// **'{targetName} wurde aus dem Chat entfernt'**
  String systemMemberRemoved(String targetName);

  /// No description provided for @auditLog.
  ///
  /// In de, this message translates to:
  /// **'Änderungsprotokoll'**
  String get auditLog;

  /// No description provided for @auditNoEntries.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Einträge'**
  String get auditNoEntries;

  /// No description provided for @auditActionInvitationSent.
  ///
  /// In de, this message translates to:
  /// **'Einladung verschickt'**
  String get auditActionInvitationSent;

  /// No description provided for @auditActionMemberConfirmed.
  ///
  /// In de, this message translates to:
  /// **'Mitglied bestätigt'**
  String get auditActionMemberConfirmed;

  /// No description provided for @auditActionMemberRemoved.
  ///
  /// In de, this message translates to:
  /// **'Mitglied entfernt'**
  String get auditActionMemberRemoved;

  /// No description provided for @auditActionSettingsChanged.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen geändert'**
  String get auditActionSettingsChanged;

  /// No description provided for @auditActionRoleChanged.
  ///
  /// In de, this message translates to:
  /// **'Rolle geändert'**
  String get auditActionRoleChanged;

  /// No description provided for @auditActionAdminTransferred.
  ///
  /// In de, this message translates to:
  /// **'Admin-Rolle übertragen'**
  String get auditActionAdminTransferred;

  /// No description provided for @auditActionKeywordsChanged.
  ///
  /// In de, this message translates to:
  /// **'Schlüsselwörter aktualisiert'**
  String get auditActionKeywordsChanged;

  /// No description provided for @auditActionGuardiansChanged.
  ///
  /// In de, this message translates to:
  /// **'Guardian geändert'**
  String get auditActionGuardiansChanged;

  /// No description provided for @auditBy.
  ///
  /// In de, this message translates to:
  /// **'von {name}'**
  String auditBy(String name);

  /// No description provided for @chatInfoTitle.
  ///
  /// In de, this message translates to:
  /// **'Chat-Übersicht'**
  String get chatInfoTitle;

  /// No description provided for @chatParticipants.
  ///
  /// In de, this message translates to:
  /// **'Teilnehmer'**
  String get chatParticipants;

  /// No description provided for @chatSupervisors.
  ///
  /// In de, this message translates to:
  /// **'Überwacher'**
  String get chatSupervisors;

  /// No description provided for @chatSupervisorHint.
  ///
  /// In de, this message translates to:
  /// **'Personen, die diesen Chat nur lesen können'**
  String get chatSupervisorHint;

  /// No description provided for @chatTypeGroup.
  ///
  /// In de, this message translates to:
  /// **'Gruppe'**
  String get chatTypeGroup;

  /// No description provided for @chatTypeDirect.
  ///
  /// In de, this message translates to:
  /// **'Direktnachricht'**
  String get chatTypeDirect;

  /// No description provided for @sectionGroups.
  ///
  /// In de, this message translates to:
  /// **'Gruppenchats'**
  String get sectionGroups;

  /// No description provided for @sectionDirectChats.
  ///
  /// In de, this message translates to:
  /// **'Einzelchats'**
  String get sectionDirectChats;

  /// No description provided for @sectionMonitoredChats.
  ///
  /// In de, this message translates to:
  /// **'Überwachte Chats'**
  String get sectionMonitoredChats;

  /// No description provided for @noDirectChats.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Einzelchats.'**
  String get noDirectChats;

  /// No description provided for @noGroupChats.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Gruppenchats.'**
  String get noGroupChats;

  /// No description provided for @pollDetailsButton.
  ///
  /// In de, this message translates to:
  /// **'Abstimmungs-Details'**
  String get pollDetailsButton;

  /// No description provided for @errorChildAccountRoleLocked.
  ///
  /// In de, this message translates to:
  /// **'Dieses Konto ist als Kind-Konto registriert. Bitte wähle die Rolle \'Kind\' und weise mindestens einen Guardian zu.'**
  String get errorChildAccountRoleLocked;

  /// No description provided for @errorRemoveLastGuardianTitle.
  ///
  /// In de, this message translates to:
  /// **'Entfernen nicht möglich'**
  String get errorRemoveLastGuardianTitle;

  /// No description provided for @errorRemoveLastGuardianContent.
  ///
  /// In de, this message translates to:
  /// **'Dieses Mitglied ist der einzige Guardian eines oder mehrerer Kinder in dieser Organisation. Weise zuerst andere Guardians zu.'**
  String get errorRemoveLastGuardianContent;

  /// No description provided for @editGroup.
  ///
  /// In de, this message translates to:
  /// **'Gruppe bearbeiten'**
  String get editGroup;

  /// No description provided for @groupImage.
  ///
  /// In de, this message translates to:
  /// **'Gruppenbild'**
  String get groupImage;

  /// No description provided for @removeGroupImage.
  ///
  /// In de, this message translates to:
  /// **'Bild entfernen'**
  String get removeGroupImage;

  /// No description provided for @renameGroup.
  ///
  /// In de, this message translates to:
  /// **'Gruppe umbenennen'**
  String get renameGroup;

  /// No description provided for @personalChatName.
  ///
  /// In de, this message translates to:
  /// **'Eigener Chatname'**
  String get personalChatName;

  /// No description provided for @chatNameHint.
  ///
  /// In de, this message translates to:
  /// **'Gruppenname'**
  String get chatNameHint;

  /// No description provided for @personalNameHint.
  ///
  /// In de, this message translates to:
  /// **'Name nur für dich sichtbar'**
  String get personalNameHint;

  /// No description provided for @emailTab.
  ///
  /// In de, this message translates to:
  /// **'Per E-Mail'**
  String get emailTab;

  /// No description provided for @addressBookTab.
  ///
  /// In de, this message translates to:
  /// **'Aus Adressbuch'**
  String get addressBookTab;

  /// No description provided for @addressBookEmpty.
  ///
  /// In de, this message translates to:
  /// **'Keine Kontakte aus anderen Organisationen verfügbar.'**
  String get addressBookEmpty;

  /// No description provided for @emailHidden.
  ///
  /// In de, this message translates to:
  /// **'E-Mail versteckt'**
  String get emailHidden;

  /// No description provided for @inviteErrorNotContact.
  ///
  /// In de, this message translates to:
  /// **'Diese Person gehört nicht zu deinen Kontakten. Lade sie bitte per E-Mail ein.'**
  String get inviteErrorNotContact;

  /// No description provided for @errorChildRoleBlocked.
  ///
  /// In de, this message translates to:
  /// **'Diese Person kann nicht als Kind eingeladen werden. Erwachsene als Kind einladen darf nur der Admin, und auch er nie, wenn die Person eigene Kinder hat, irgendwo Admin oder Moderator ist oder hier Guardian ist.'**
  String get errorChildRoleBlocked;

  /// No description provided for @hideEmail.
  ///
  /// In de, this message translates to:
  /// **'E-Mail-Adresse verstecken'**
  String get hideEmail;

  /// No description provided for @hideEmailSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Deine E-Mail-Adresse wird anderen Mitgliedern nicht angezeigt'**
  String get hideEmailSubtitle;

  /// No description provided for @privacySettings.
  ///
  /// In de, this message translates to:
  /// **'Datenschutz-Einstellungen'**
  String get privacySettings;

  /// No description provided for @webInstallHintTitle.
  ///
  /// In de, this message translates to:
  /// **'Guardian Com als App installieren'**
  String get webInstallHintTitle;

  /// No description provided for @webInstallHintBody.
  ///
  /// In de, this message translates to:
  /// **'Tippe in Safari auf „Teilen“ (Quadrat mit Pfeil) und dann auf „Zum Home-Bildschirm“. Danach startet Guardian Com wie eine App – im Vollbild und mit eigenem Symbol. Nur so sind auf iPhone und iPad auch Benachrichtigungen möglich.'**
  String get webInstallHintBody;

  /// No description provided for @webInstallHintDismiss.
  ///
  /// In de, this message translates to:
  /// **'Verstanden'**
  String get webInstallHintDismiss;

  /// No description provided for @webPushTitle.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen auf diesem Gerät'**
  String get webPushTitle;

  /// No description provided for @webPushOn.
  ///
  /// In de, this message translates to:
  /// **'Eingeschaltet, auch wenn Guardian Com nicht geöffnet ist.'**
  String get webPushOn;

  /// No description provided for @webPushOff.
  ///
  /// In de, this message translates to:
  /// **'Ausgeschaltet. Du siehst Neues erst, wenn du Guardian Com öffnest.'**
  String get webPushOff;

  /// No description provided for @webPushBlocked.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen sind für Guardian Com blockiert. Erlaube sie in den Einstellungen deines Browsers oder Geräts.'**
  String get webPushBlocked;

  /// No description provided for @webPushNeedsInstall.
  ///
  /// In de, this message translates to:
  /// **'Auf iPhone und iPad geht das nur mit der installierten App: Tippe in Safari auf „Teilen“ (Quadrat mit Pfeil), dann auf „Zum Home-Bildschirm“ und starte Guardian Com von dort.'**
  String get webPushNeedsInstall;

  /// No description provided for @webPushUnsupported.
  ///
  /// In de, this message translates to:
  /// **'Dieser Browser kann keine Benachrichtigungen anzeigen. iPhone und iPad brauchen mindestens iOS 16.4.'**
  String get webPushUnsupported;

  /// No description provided for @webPushFailed.
  ///
  /// In de, this message translates to:
  /// **'Benachrichtigungen ließen sich nicht einschalten. Prüfe deine Internetverbindung und versuche es noch einmal. Manche Netze, zum Beispiel in Schulen, sperren sie.'**
  String get webPushFailed;

  /// No description provided for @webPushHintTitle.
  ///
  /// In de, this message translates to:
  /// **'Keine Nachricht verpassen'**
  String get webPushHintTitle;

  /// No description provided for @webPushHintBody.
  ///
  /// In de, this message translates to:
  /// **'Guardian Com kann dich auf diesem Gerät über neue Nachrichten und Anfragen informieren. Den Text einer Nachricht zeigen wir dabei nicht an.'**
  String get webPushHintBody;

  /// No description provided for @webPushHintEnable.
  ///
  /// In de, this message translates to:
  /// **'Einschalten'**
  String get webPushHintEnable;

  /// No description provided for @webPushHintLater.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get webPushHintLater;

  /// No description provided for @signOutEverywhere.
  ///
  /// In de, this message translates to:
  /// **'Auf allen Geräten abmelden'**
  String get signOutEverywhere;

  /// No description provided for @signOutEverywhereSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Zum Beispiel, wenn du ein Gerät verloren hast'**
  String get signOutEverywhereSubtitle;

  /// No description provided for @signOutEverywhereContent.
  ///
  /// In de, this message translates to:
  /// **'Du wirst überall abgemeldet, auch hier. Bis zur nächsten Anmeldung bekommt kein Gerät mehr Benachrichtigungen.'**
  String get signOutEverywhereContent;

  /// No description provided for @webInstallPromptBody.
  ///
  /// In de, this message translates to:
  /// **'Installiere Guardian Com auf diesem Gerät: mit eigenem Symbol, im eigenen Fenster und ohne Browserleiste.'**
  String get webInstallPromptBody;

  /// No description provided for @webInstallPromptInstall.
  ///
  /// In de, this message translates to:
  /// **'Installieren'**
  String get webInstallPromptInstall;

  /// No description provided for @webInstallPromptLater.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get webInstallPromptLater;

  /// No description provided for @parentGuidesTitle.
  ///
  /// In de, this message translates to:
  /// **'Kurzanleitungen für Eltern (PDF)'**
  String get parentGuidesTitle;

  /// No description provided for @parentGuideAndroid.
  ///
  /// In de, this message translates to:
  /// **'Android'**
  String get parentGuideAndroid;

  /// No description provided for @parentGuideApple.
  ///
  /// In de, this message translates to:
  /// **'iPhone und iPad'**
  String get parentGuideApple;

  /// No description provided for @relationsLoadError.
  ///
  /// In de, this message translates to:
  /// **'Konnte nicht geladen werden.'**
  String get relationsLoadError;

  /// No description provided for @relationsRetry.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get relationsRetry;

  /// No description provided for @claimErrorCannotClaimSelf.
  ///
  /// In de, this message translates to:
  /// **'Du kannst dich nicht mit dir selbst oder deinem eigenen Elternteil verknüpfen.'**
  String get claimErrorCannotClaimSelf;

  /// No description provided for @claimErrorChildCannotClaim.
  ///
  /// In de, this message translates to:
  /// **'Kinder-Konten können keine Eltern-Anfragen senden.'**
  String get claimErrorChildCannotClaim;

  /// No description provided for @claimErrorHasSupervisorRole.
  ///
  /// In de, this message translates to:
  /// **'Du bist in einer Organisation Admin oder Moderator und kannst deshalb kein Kind-Konto werden. Gib die Rolle zuerst ab oder lehne die Anfrage ab.'**
  String get claimErrorHasSupervisorRole;

  /// No description provided for @claimErrorIsParent.
  ///
  /// In de, this message translates to:
  /// **'Du bist selbst als Elternteil verknüpft und kannst deshalb kein Kind-Konto werden.'**
  String get claimErrorIsParent;

  /// No description provided for @claimErrorRequesterIsChild.
  ///
  /// In de, this message translates to:
  /// **'Diese Anfrage kommt von einem Kind-Konto und kann nicht bestätigt werden.'**
  String get claimErrorRequesterIsChild;

  /// No description provided for @claimErrorExpired.
  ///
  /// In de, this message translates to:
  /// **'Diese Anfrage ist abgelaufen.'**
  String get claimErrorExpired;

  /// No description provided for @chessTitle.
  ///
  /// In de, this message translates to:
  /// **'Schach'**
  String get chessTitle;

  /// No description provided for @chessEnableTitle.
  ///
  /// In de, this message translates to:
  /// **'Schach'**
  String get chessEnableTitle;

  /// No description provided for @chessEnableSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Mitglieder können Chat-Partner zu einer Partie herausfordern'**
  String get chessEnableSubtitle;

  /// No description provided for @chessChallengeAction.
  ///
  /// In de, this message translates to:
  /// **'♟ Schach herausfordern'**
  String get chessChallengeAction;

  /// No description provided for @chessNeedsChatTitle.
  ///
  /// In de, this message translates to:
  /// **'Erst einen Chat anfragen?'**
  String get chessNeedsChatTitle;

  /// No description provided for @chessNeedsChatBody.
  ///
  /// In de, this message translates to:
  /// **'Schach spielen kannst du mit allen, mit denen du einen freigegebenen Einzel-Chat hast. Mit {name} gibt es noch keinen. Soll eine Chat-Anfrage gesendet werden? Sobald die Organisation sie freigibt, kannst du {name} herausfordern.'**
  String chessNeedsChatBody(String name);

  /// No description provided for @chessNeedsChatButton.
  ///
  /// In de, this message translates to:
  /// **'Chat anfragen'**
  String get chessNeedsChatButton;

  /// No description provided for @chessChatRequested.
  ///
  /// In de, this message translates to:
  /// **'Chat-Anfrage gesendet. Sobald sie freigegeben ist, kannst du {name} herausfordern.'**
  String chessChatRequested(String name);

  /// No description provided for @chessChatPendingTitle.
  ///
  /// In de, this message translates to:
  /// **'Chat wartet auf Freigabe'**
  String get chessChatPendingTitle;

  /// No description provided for @chessChatPendingBody.
  ///
  /// In de, this message translates to:
  /// **'Euer Einzel-Chat ist noch nicht freigegeben. Sobald die Organisation ihn freigibt, kannst du {name} herausfordern.'**
  String chessChatPendingBody(String name);

  /// No description provided for @chessChatNotApproved.
  ///
  /// In de, this message translates to:
  /// **'Der Chat mit {name} ist archiviert oder abgelehnt. Schach geht erst wieder, wenn er freigegeben ist.'**
  String chessChatNotApproved(String name);

  /// No description provided for @chessChallengeTitle.
  ///
  /// In de, this message translates to:
  /// **'Partie gegen {name}'**
  String chessChallengeTitle(String name);

  /// No description provided for @chessChooseColor.
  ///
  /// In de, this message translates to:
  /// **'Mit welcher Farbe möchtest du spielen?'**
  String get chessChooseColor;

  /// No description provided for @chessColorRandom.
  ///
  /// In de, this message translates to:
  /// **'Zufall'**
  String get chessColorRandom;

  /// No description provided for @chessColorWhite.
  ///
  /// In de, this message translates to:
  /// **'Weiß'**
  String get chessColorWhite;

  /// No description provided for @chessColorBlack.
  ///
  /// In de, this message translates to:
  /// **'Schwarz'**
  String get chessColorBlack;

  /// No description provided for @chessChallengeSent.
  ///
  /// In de, this message translates to:
  /// **'Herausforderung gesendet'**
  String get chessChallengeSent;

  /// No description provided for @chessEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Partien. Lade unten jemanden zum Spiel ein.'**
  String get chessEmpty;

  /// No description provided for @chessInviteButton.
  ///
  /// In de, this message translates to:
  /// **'Zum Spiel einladen'**
  String get chessInviteButton;

  /// No description provided for @chessInviteTitle.
  ///
  /// In de, this message translates to:
  /// **'Wen möchtest du zum Schach einladen?'**
  String get chessInviteTitle;

  /// No description provided for @chessInviteNeedsChat.
  ///
  /// In de, this message translates to:
  /// **'Vorher Chat anfragen'**
  String get chessInviteNeedsChat;

  /// No description provided for @chessInviteEmpty.
  ///
  /// In de, this message translates to:
  /// **'In dieser Organisation gibt es noch keine anderen Mitglieder.'**
  String get chessInviteEmpty;

  /// No description provided for @chessSectionChallenges.
  ///
  /// In de, this message translates to:
  /// **'Herausforderungen'**
  String get chessSectionChallenges;

  /// No description provided for @chessSectionSent.
  ///
  /// In de, this message translates to:
  /// **'Gesendete Herausforderungen'**
  String get chessSectionSent;

  /// No description provided for @chessSectionActive.
  ///
  /// In de, this message translates to:
  /// **'Laufende Partien'**
  String get chessSectionActive;

  /// No description provided for @chessSectionFinished.
  ///
  /// In de, this message translates to:
  /// **'Beendet'**
  String get chessSectionFinished;

  /// No description provided for @chessChallengeIncoming.
  ///
  /// In de, this message translates to:
  /// **'Fordert dich heraus – du spielst {color}'**
  String chessChallengeIncoming(String color);

  /// No description provided for @chessChallengeWaiting.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf Antwort'**
  String get chessChallengeWaiting;

  /// No description provided for @chessChallengeWaitingFor.
  ///
  /// In de, this message translates to:
  /// **'Warte darauf, dass {name} die Herausforderung annimmt.'**
  String chessChallengeWaitingFor(String name);

  /// No description provided for @chessAccept.
  ///
  /// In de, this message translates to:
  /// **'Annehmen'**
  String get chessAccept;

  /// No description provided for @chessDecline.
  ///
  /// In de, this message translates to:
  /// **'Ablehnen'**
  String get chessDecline;

  /// No description provided for @chessCancelChallenge.
  ///
  /// In de, this message translates to:
  /// **'Zurückziehen'**
  String get chessCancelChallenge;

  /// No description provided for @chessYourTurn.
  ///
  /// In de, this message translates to:
  /// **'Du bist am Zug'**
  String get chessYourTurn;

  /// No description provided for @chessTheirTurn.
  ///
  /// In de, this message translates to:
  /// **'{name} ist am Zug'**
  String chessTheirTurn(String name);

  /// No description provided for @chessToMove.
  ///
  /// In de, this message translates to:
  /// **'am Zug'**
  String get chessToMove;

  /// No description provided for @chessYou.
  ///
  /// In de, this message translates to:
  /// **'Du'**
  String get chessYou;

  /// No description provided for @chessVs.
  ///
  /// In de, this message translates to:
  /// **'Schach gegen {name}'**
  String chessVs(String name);

  /// No description provided for @chessMoveCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{noch kein Zug} =1{1 Halbzug} other{{count} Halbzüge}}'**
  String chessMoveCount(int count);

  /// No description provided for @chessDrawOfferedToYou.
  ///
  /// In de, this message translates to:
  /// **'Remis angeboten'**
  String get chessDrawOfferedToYou;

  /// No description provided for @chessDrawOfferedBy.
  ///
  /// In de, this message translates to:
  /// **'{name} bietet dir Remis an.'**
  String chessDrawOfferedBy(String name);

  /// No description provided for @chessDrawOfferSent.
  ///
  /// In de, this message translates to:
  /// **'Du hast Remis angeboten. Ein eigener Zug zieht das Angebot zurück.'**
  String get chessDrawOfferSent;

  /// No description provided for @chessOfferDraw.
  ///
  /// In de, this message translates to:
  /// **'Remis anbieten'**
  String get chessOfferDraw;

  /// No description provided for @chessResign.
  ///
  /// In de, this message translates to:
  /// **'Aufgeben'**
  String get chessResign;

  /// No description provided for @chessResignConfirmTitle.
  ///
  /// In de, this message translates to:
  /// **'Partie aufgeben?'**
  String get chessResignConfirmTitle;

  /// No description provided for @chessResignConfirmBody.
  ///
  /// In de, this message translates to:
  /// **'Dein Gegner gewinnt die Partie. Das lässt sich nicht rückgängig machen.'**
  String get chessResignConfirmBody;

  /// No description provided for @chessResultWon.
  ///
  /// In de, this message translates to:
  /// **'Gewonnen'**
  String get chessResultWon;

  /// No description provided for @chessResultLost.
  ///
  /// In de, this message translates to:
  /// **'Verloren'**
  String get chessResultLost;

  /// No description provided for @chessResultDraw.
  ///
  /// In de, this message translates to:
  /// **'Remis'**
  String get chessResultDraw;

  /// No description provided for @chessReasonCheckmate.
  ///
  /// In de, this message translates to:
  /// **'Schachmatt'**
  String get chessReasonCheckmate;

  /// No description provided for @chessReasonStalemate.
  ///
  /// In de, this message translates to:
  /// **'Patt'**
  String get chessReasonStalemate;

  /// No description provided for @chessReasonInsufficient.
  ///
  /// In de, this message translates to:
  /// **'zu wenig Material'**
  String get chessReasonInsufficient;

  /// No description provided for @chessReasonThreefold.
  ///
  /// In de, this message translates to:
  /// **'dreifache Wiederholung'**
  String get chessReasonThreefold;

  /// No description provided for @chessReasonFiftyMoves.
  ///
  /// In de, this message translates to:
  /// **'50-Züge-Regel'**
  String get chessReasonFiftyMoves;

  /// No description provided for @chessReasonResign.
  ///
  /// In de, this message translates to:
  /// **'Aufgabe'**
  String get chessReasonResign;

  /// No description provided for @chessReasonAgreement.
  ///
  /// In de, this message translates to:
  /// **'Einigung'**
  String get chessReasonAgreement;

  /// No description provided for @chessStatusDeclined.
  ///
  /// In de, this message translates to:
  /// **'Die Herausforderung wurde abgelehnt.'**
  String get chessStatusDeclined;

  /// No description provided for @chessStatusCancelled.
  ///
  /// In de, this message translates to:
  /// **'Die Herausforderung wurde zurückgezogen.'**
  String get chessStatusCancelled;

  /// No description provided for @chessPromotionTitle.
  ///
  /// In de, this message translates to:
  /// **'Umwandeln in …'**
  String get chessPromotionTitle;

  /// No description provided for @chessGameUnavailable.
  ///
  /// In de, this message translates to:
  /// **'Diese Partie ist nicht (mehr) verfügbar.'**
  String get chessGameUnavailable;

  /// No description provided for @chessOpenChat.
  ///
  /// In de, this message translates to:
  /// **'Zum Chat'**
  String get chessOpenChat;

  /// No description provided for @chessOpenGame.
  ///
  /// In de, this message translates to:
  /// **'Zur Partie'**
  String get chessOpenGame;

  /// No description provided for @chessChatTitle.
  ///
  /// In de, this message translates to:
  /// **'Chat'**
  String get chessChatTitle;

  /// No description provided for @chessChatHint.
  ///
  /// In de, this message translates to:
  /// **'Nachricht'**
  String get chessChatHint;

  /// No description provided for @chessChatEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Nachrichten'**
  String get chessChatEmpty;

  /// No description provided for @chessChatMedia.
  ///
  /// In de, this message translates to:
  /// **'im Chat ansehen'**
  String get chessChatMedia;

  /// No description provided for @chessChatDeleted.
  ///
  /// In de, this message translates to:
  /// **'Nachricht gelöscht'**
  String get chessChatDeleted;

  /// No description provided for @chessSend.
  ///
  /// In de, this message translates to:
  /// **'Senden'**
  String get chessSend;

  /// No description provided for @chessMovesNotification.
  ///
  /// In de, this message translates to:
  /// **'Gegnerische Züge'**
  String get chessMovesNotification;

  /// No description provided for @chessDesignTitle.
  ///
  /// In de, this message translates to:
  /// **'Schach-Design'**
  String get chessDesignTitle;

  /// No description provided for @chessBoardColors.
  ///
  /// In de, this message translates to:
  /// **'Brettfarbe'**
  String get chessBoardColors;

  /// No description provided for @chessBoardWood.
  ///
  /// In de, this message translates to:
  /// **'Holz'**
  String get chessBoardWood;

  /// No description provided for @chessBoardGreen.
  ///
  /// In de, this message translates to:
  /// **'Grün'**
  String get chessBoardGreen;

  /// No description provided for @chessBoardBlue.
  ///
  /// In de, this message translates to:
  /// **'Blau'**
  String get chessBoardBlue;

  /// No description provided for @chessBoardGrey.
  ///
  /// In de, this message translates to:
  /// **'Grau'**
  String get chessBoardGrey;

  /// No description provided for @chessBoardPurple.
  ///
  /// In de, this message translates to:
  /// **'Lila'**
  String get chessBoardPurple;

  /// No description provided for @chessBoardPink.
  ///
  /// In de, this message translates to:
  /// **'Rosa'**
  String get chessBoardPink;

  /// No description provided for @chessPieceSetTitle.
  ///
  /// In de, this message translates to:
  /// **'Figuren'**
  String get chessPieceSetTitle;

  /// No description provided for @chessPiecesClassic.
  ///
  /// In de, this message translates to:
  /// **'Klassisch'**
  String get chessPiecesClassic;

  /// No description provided for @chessPiecesOutline.
  ///
  /// In de, this message translates to:
  /// **'Umriss'**
  String get chessPiecesOutline;

  /// No description provided for @chessShowCoordinates.
  ///
  /// In de, this message translates to:
  /// **'Koordinaten anzeigen'**
  String get chessShowCoordinates;

  /// No description provided for @chessShowLegalMoves.
  ///
  /// In de, this message translates to:
  /// **'Mögliche Züge anzeigen'**
  String get chessShowLegalMoves;

  /// No description provided for @chessShowLegalMovesSubtitle.
  ///
  /// In de, this message translates to:
  /// **'Punkte auf den Feldern, auf die eine Figur ziehen kann'**
  String get chessShowLegalMovesSubtitle;

  /// No description provided for @chessErrorDisabled.
  ///
  /// In de, this message translates to:
  /// **'Schach ist in dieser Organisation ausgeschaltet.'**
  String get chessErrorDisabled;

  /// No description provided for @chessErrorNotPlayable.
  ///
  /// In de, this message translates to:
  /// **'Diese Partie kann gerade nicht weitergespielt werden (Chat nicht freigegeben oder Mitglied nicht mehr aktiv).'**
  String get chessErrorNotPlayable;

  /// No description provided for @chessErrorNotYourTurn.
  ///
  /// In de, this message translates to:
  /// **'Du bist nicht am Zug.'**
  String get chessErrorNotYourTurn;

  /// No description provided for @chessErrorStale.
  ///
  /// In de, this message translates to:
  /// **'Die Partie hat sich inzwischen geändert – bitte noch einmal ziehen.'**
  String get chessErrorStale;

  /// No description provided for @chessErrorIllegalMove.
  ///
  /// In de, this message translates to:
  /// **'Dieser Zug ist nicht erlaubt.'**
  String get chessErrorIllegalMove;

  /// No description provided for @chessErrorChallengeExpired.
  ///
  /// In de, this message translates to:
  /// **'Diese Herausforderung ist abgelaufen.'**
  String get chessErrorChallengeExpired;

  /// No description provided for @chessErrorTooManyGames.
  ///
  /// In de, this message translates to:
  /// **'Ihr habt schon sehr viele offene Partien. Beendet erst ein paar.'**
  String get chessErrorTooManyGames;

  /// No description provided for @chessFrozenShort.
  ///
  /// In de, this message translates to:
  /// **'Pausiert'**
  String get chessFrozenShort;

  /// No description provided for @chessFrozenLong.
  ///
  /// In de, this message translates to:
  /// **'Diese Partie ist pausiert: Der Chat ist nicht freigegeben, Schach ist ausgeschaltet oder ein Spieler ist nicht mehr Mitglied. Aufgeben, Ablehnen und Zurückziehen gehen weiterhin.'**
  String get chessFrozenLong;

  /// No description provided for @chessChatReadOnly.
  ///
  /// In de, this message translates to:
  /// **'Dieser Chat ist nicht freigegeben – hier kann gerade nicht geschrieben werden.'**
  String get chessChatReadOnly;

  /// No description provided for @chessErrorGameClosed.
  ///
  /// In de, this message translates to:
  /// **'Diese Partie bzw. Herausforderung ist nicht mehr offen.'**
  String get chessErrorGameClosed;

  /// No description provided for @chessErrorDrawAlreadyOffered.
  ///
  /// In de, this message translates to:
  /// **'Es liegt bereits ein Remis-Angebot vor.'**
  String get chessErrorDrawAlreadyOffered;

  /// No description provided for @chessErrorNoDrawOffer.
  ///
  /// In de, this message translates to:
  /// **'Es liegt kein Remis-Angebot mehr vor.'**
  String get chessErrorNoDrawOffer;

  /// No description provided for @chessErrorOpponentNotActive.
  ///
  /// In de, this message translates to:
  /// **'Dein Gegenüber ist kein aktives Mitglied dieser Organisation mehr.'**
  String get chessErrorOpponentNotActive;

  /// No description provided for @chessErrorNotMember.
  ///
  /// In de, this message translates to:
  /// **'Du bist kein aktives Mitglied dieser Organisation mehr.'**
  String get chessErrorNotMember;

  /// No description provided for @chessErrorTooManyMoves.
  ///
  /// In de, this message translates to:
  /// **'Diese Partie hat die maximale Zuganzahl erreicht.'**
  String get chessErrorTooManyMoves;

  /// No description provided for @chessErrorTooManyChallenges.
  ///
  /// In de, this message translates to:
  /// **'Du hast heute schon viele Herausforderungen verschickt. Versuch es morgen wieder.'**
  String get chessErrorTooManyChallenges;

  /// No description provided for @systemChessChallenge.
  ///
  /// In de, this message translates to:
  /// **'♟ {name} fordert zu einer Partie Schach heraus'**
  String systemChessChallenge(String name);

  /// No description provided for @systemChessWon.
  ///
  /// In de, this message translates to:
  /// **'♟ Partie beendet: {name} gewinnt ({reason})'**
  String systemChessWon(String name, String reason);

  /// No description provided for @systemChessDraw.
  ///
  /// In de, this message translates to:
  /// **'♟ Partie beendet: Remis ({reason})'**
  String systemChessDraw(String reason);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
