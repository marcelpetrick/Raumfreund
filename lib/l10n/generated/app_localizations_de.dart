// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Raumfreund';

  @override
  String get actionSettings => 'Einstellungen';

  @override
  String get actionAbout => 'Über Raumfreund';

  @override
  String get actionShop => 'Sternenladen';

  @override
  String get actionBack => 'Zurück';

  @override
  String get statusIdle => 'Bereit – starte die Messung';

  @override
  String get statusStarting => 'Messung startet …';

  @override
  String get statusStopping => 'Messung wird beendet …';

  @override
  String get statusGreen => 'Alles im grünen Bereich!';

  @override
  String get statusYellow => 'Bitte etwas leiser';

  @override
  String get statusRed => 'Oh weh, das ist zu laut!';

  @override
  String get statusSleeping => 'Mia schläft – Messung pausiert';

  @override
  String get statusWaking => 'Mia wacht auf …';

  @override
  String get sleepingHint =>
      'Im Hintergrund hört Raumfreund nicht zu. Sobald du die App wieder öffnest, wacht Mia auf und misst weiter.';

  @override
  String get statusError => 'Messung nicht möglich';

  @override
  String get zoneGreen => 'Grün – angenehm leise';

  @override
  String get zoneYellow => 'Gelb – etwas laut';

  @override
  String get zoneRed => 'Rot – zu laut';

  @override
  String alarmCountdown(int seconds) {
    return 'Alarm in $seconds s';
  }

  @override
  String alarmCountdownSemantics(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Alarm in $seconds Sekunden',
      one: 'Alarm in 1 Sekunde',
    );
    return '$_temp0';
  }

  @override
  String get alarmImminent => 'Alarm gleich';

  @override
  String get alarmFired => 'Alarm ausgelöst';

  @override
  String get alarmPlaying => 'Alarm läuft – kurze Messpause';

  @override
  String get measureStart => 'Messung starten';

  @override
  String get measureStop => 'Messung stoppen';

  @override
  String get measureBusy => 'Bitte warten …';

  @override
  String gaugeValue(int value) {
    return '$value dB';
  }

  @override
  String get gaugeNoValue => '– dB';

  @override
  String get gaugeEstimated => 'geschätzt';

  @override
  String get gaugeSemanticsLabel => 'Lautstärke, geschätzt';

  @override
  String gaugeSemanticsValue(int value, String zone) {
    return '$value Dezibel, $zone';
  }

  @override
  String get gaugeSemanticsNoValue => 'kein Messwert';

  @override
  String get timelineTitle => 'Verlauf der letzten 10 Minuten';

  @override
  String get timelineMinus10 => '−10 min';

  @override
  String get timelineMinus5 => '−5 min';

  @override
  String get timelineNow => 'jetzt';

  @override
  String timelineSummary(int max, int average, int greenPercent) {
    return 'Diagrammpunkte aus 10-Sekunden-Mittelwerten: höchster $max dB, Durchschnitt $average dB, $greenPercent % der Punkte im grünen Bereich';
  }

  @override
  String get timelineEmpty => 'Noch keine Messwerte';

  @override
  String get alarmOutputFailed =>
      'Der Alarmton konnte nicht wiedergegeben werden. Die Messung läuft weiter.';

  @override
  String get signalThin =>
      'Messung unsicher – zu wenige Messwerte. Das Handy drosselt vielleicht das Mikrofon.';

  @override
  String get kittyIdle => 'Mia sitzt gemütlich da und wartet';

  @override
  String get kittyHappy => 'Mia ist fröhlich und schnurrt';

  @override
  String get kittyUneasy => 'Mia ist unruhig, es wird ihr zu laut';

  @override
  String get kittyScared => 'Mia hat Angst – es ist viel zu laut';

  @override
  String get kittySleeping => 'Mia schläft, bis du zurückkommst';

  @override
  String get kittyAwaySign => 'Zu laut – Mia hat sich versteckt';

  @override
  String kittyWearing(String items) {
    return 'Bei Mia: $items';
  }

  @override
  String get accessoryBow => 'Schleife';

  @override
  String get accessoryScarf => 'Schal';

  @override
  String get accessoryHat => 'Partyhut';

  @override
  String get accessoryCushion => 'Kissen';

  @override
  String get accessoryMouse => 'Spielzeugmaus';

  @override
  String starsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Sterne',
      one: '1 Stern',
      zero: 'Noch kein Stern',
    );
    return '$_temp0 in dieser Messung';
  }

  @override
  String starsWithTotal(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Sterne',
      one: '1 Stern',
      zero: 'Noch kein Stern',
    );
    return '$_temp0 in dieser Messung · $total im Sternenladen';
  }

  @override
  String starsInShop(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Sterne im Sternenladen',
      one: '1 Stern im Sternenladen',
      zero: 'Noch keine Sterne im Sternenladen',
    );
    return '$_temp0';
  }

  @override
  String get starsHint =>
      'Für jede Minute am Stück im grünen Bereich gibt es einen Stern';

  @override
  String get starsHintQuickTest =>
      'Stern-Testmodus: alle 5 Sekunden am Stück im grünen Bereich ein Stern';

  @override
  String starsProgress(int percent) {
    return 'Nächster Stern: $percent % geschafft';
  }

  @override
  String get starsJustEarned => 'Neuer Stern!';

  @override
  String get errorPermissionDeniedTitle => 'Mikrofon nicht erlaubt';

  @override
  String get errorPermissionDeniedBody =>
      'Raumfreund braucht das Mikrofon, um die Lautstärke zu schätzen. Der Ton wird nur kurz ausgewertet – nie gespeichert oder verschickt.';

  @override
  String get errorPermanentlyDeniedTitle => 'Mikrofon dauerhaft gesperrt';

  @override
  String get errorPermanentlyDeniedBody =>
      'Der Mikrofonzugriff wurde dauerhaft abgelehnt. Erlaube ihn in den App-Einstellungen von Android unter „Berechtigungen“.';

  @override
  String get errorMicrophoneBusyTitle => 'Mikrofon belegt';

  @override
  String get errorMicrophoneBusyBody =>
      'Eine andere App benutzt gerade das Mikrofon, z. B. ein Anruf oder eine Sprachaufnahme, oder der Mikrofonzugriff ist in den Android-Schnelleinstellungen ausgeschaltet. Beende die App oder schalte den Zugriff ein und versuche es erneut.';

  @override
  String get errorRecordingAbortedTitle => 'Messung abgebrochen';

  @override
  String get errorRecordingAbortedBody =>
      'Die Messung wurde unerwartet unterbrochen. Starte sie einfach noch einmal.';

  @override
  String get errorUnavailableTitle => 'Kein Mikrofon verfügbar';

  @override
  String get errorUnavailableBody =>
      'Auf diesem Gerät konnte kein nutzbares Mikrofon gefunden werden.';

  @override
  String get errorNoReadingsTitle => 'Keine Messwerte';

  @override
  String get errorNoReadingsBody =>
      'Das Mikrofon liefert gerade keine Werte oder nur völlige Stille, deshalb wurde die Messung beendet. Vielleicht ist der Mikrofonzugriff in den Android-Schnelleinstellungen ausgeschaltet oder das Mikrofon reagiert nicht. Prüfe das und starte die Messung erneut.';

  @override
  String get errorOpenSettings => 'Einstellungen öffnen';

  @override
  String get errorOpenSettingsFailed =>
      'Die Android-Einstellungen ließen sich nicht öffnen. Öffne sie selbst, wähle unter „Apps“ Raumfreund aus und erlaube das Mikrofon.';

  @override
  String get errorRetry => 'Erneut versuchen';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsThresholdsHeading => 'Grenzwerte';

  @override
  String get settingsYellowLabel => 'Gelb ab';

  @override
  String get settingsRedLabel => 'Rot ab';

  @override
  String settingsDbValue(int value) {
    return '$value dB';
  }

  @override
  String settingsDecrease(String name) {
    return '$name: 1 dB weniger';
  }

  @override
  String settingsIncrease(String name) {
    return '$name: 1 dB mehr';
  }

  @override
  String get settingsThresholdsHint =>
      'Gelb liegt immer unter Rot. Schiebst du eine Grenze über die andere, rückt die andere automatisch mit.';

  @override
  String settingsLimitUnreachable(int highest) {
    return 'Mit der eingestellten Korrektur zeigt Raumfreund höchstens $highest dB an. Eine höhere Grenze wird nie erreicht.';
  }

  @override
  String get settingsCalibrationHeading => 'Kalibrierung';

  @override
  String get settingsCalibrationLabel => 'Korrektur';

  @override
  String settingsCalibrationValue(String value) {
    return '$value dB';
  }

  @override
  String get settingsCalibrationExplanation =>
      'Handy-Mikrofone sind unterschiedlich empfindlich. Lege ein Schallpegelmessgerät direkt neben das Handy (wenn möglich mit C- oder Z-Bewertung statt A) und spiele über einen Lautsprecher ein gleichmäßiges Rauschen ab. Starte auf dem Hauptbildschirm eine Messung, lies beide Werte ab und öffne dann wieder die Einstellungen. Rechne Messgerät minus Raumfreund und addiere das Ergebnis zur hier eingestellten Korrektur – Beispiel: Korrektur +5, Messgerät 63 dB, Raumfreund 60 dB, also neue Korrektur +8. Speichere und prüfe erneut. Die Anzeige bleibt trotzdem eine Schätzung.';

  @override
  String get settingsAlarmHeading => 'Alarm';

  @override
  String get settingsAlarmDelayLabel => 'Alarm nach';

  @override
  String settingsSecondsValue(int value) {
    return '$value Sekunden';
  }

  @override
  String get settingsAlarmDelayDecrease =>
      'Alarm-Wartezeit um 1 Sekunde verkürzen';

  @override
  String get settingsAlarmDelayIncrease =>
      'Alarm-Wartezeit um 1 Sekunde verlängern';

  @override
  String settingsAlarmDelayRule(int seconds, int min, int max, int standard) {
    return 'So funktioniert der Alarm: Ist die Ampel insgesamt $seconds Sekunden lang gelb oder rot, kommt der Alarm. Kurze leisere Momente und ein Wechsel zwischen Gelb und Rot unterbrechen die Zeit nicht. Wird die Ampel grün, beginnt die Zeit von vorn – und auch nach jedem Alarm mit Ton oder Vibration: Bleibt es laut, kommt er erneut. Sind Ton und Vibration aus, zeigt Raumfreund den Alarm nur an, einmal pro lauter Phase. Einstellbar sind $min bis $max Sekunden, Standard sind $standard Sekunden.';
  }

  @override
  String get settingsAlarmSound => 'Alarmton';

  @override
  String get settingsAlarmSoundHint =>
      'Ein kurzer Pfiff und ein „Sch-sch-schhh“';

  @override
  String get settingsVibration => 'Vibration';

  @override
  String get settingsVibrationHint => 'Kurze Vibration, sofern vorhanden';

  @override
  String get settingsStarTestHeading => 'Sterne testen';

  @override
  String get settingsStarTestMode => 'Schneller Stern-Testmodus';

  @override
  String get settingsStarTestModeHint =>
      'Nach 5 Sekunden am Stück im grünen Bereich gibt es einen Stern statt nach 60 Sekunden. Auch diese Sterne landen im Sternenladen und erhöhen das gemeinsame Level. Standardmäßig aus; gesammelte Sterne bleiben erhalten.';

  @override
  String get settingsSave => 'Speichern';

  @override
  String get settingsLoadWarning =>
      'Die Einstellungen konnten nicht geladen werden. Bis zur Wiederherstellung gelten die Standardwerte. Öffne die Einstellungen für weitere Hinweise.';

  @override
  String get settingsLoadError =>
      'Gespeicherte Einstellungen sind nicht lesbar oder stammen aus einer neueren App-Version. Deine Daten bleiben erhalten. Versuche es erneut; bei einer neueren Version aktualisiere die App.';

  @override
  String get settingsRetryLoad => 'Erneut laden';

  @override
  String get settingsRetrySave => 'Erneut speichern';

  @override
  String get settingsSaveError =>
      'Speichern fehlgeschlagen. Deine Änderungen sind noch da – versuche es bitte erneut.';

  @override
  String get settingsCancel => 'Abbrechen';

  @override
  String get settingsUnsavedTitle => 'Änderungen speichern?';

  @override
  String get settingsUnsavedBody =>
      'Du hast Einstellungen geändert, aber noch nicht gespeichert.';

  @override
  String get settingsUnsavedDiscard => 'Verwerfen';

  @override
  String get settingsDefaults => 'Standardwerte';

  @override
  String get settingsDefaultsApplied =>
      'Standardwerte eingetragen – zum Übernehmen bitte speichern.';

  @override
  String get aboutTitle => 'Über Raumfreund';

  @override
  String get aboutTagline =>
      'Die freundliche Lautstärkeampel für gemeinsame Räume.';

  @override
  String get aboutVersion => 'Version';

  @override
  String get aboutBuild => 'Build';

  @override
  String aboutBuildValue(int buildNumber, String commit) {
    return '$buildNumber (Commit $commit)';
  }

  @override
  String get aboutAuthor => 'Autor';

  @override
  String get aboutEmail => 'E-Mail';

  @override
  String get aboutProject => 'Projekt';

  @override
  String get aboutLicense => 'Lizenz';

  @override
  String get aboutLicenseValue => 'GNU GPL v3.0 (GPL-3.0-only)';

  @override
  String get aboutPrivacyHeading => 'Datenschutz';

  @override
  String get aboutPrivacyBody =>
      'Raumfreund arbeitet komplett offline. Das Mikrofonsignal wird nur kurz im Arbeitsspeicher zu einer Lautstärkezahl verrechnet und sofort verworfen – kein Ton wird gespeichert oder versendet. Auf dem Gerät bleiben nur Einstellungen und Sterne. Keine Konten, keine Werbung, kein Tracking.';

  @override
  String get aboutMeasurementHeading => 'Hinweis zur Messung';

  @override
  String get aboutMeasurementBody =>
      'Die angezeigten Werte sind Schätzungen aus dem Handy-Mikrofon. Raumfreund ist kein geeichtes Schallpegelmessgerät und nicht für Arbeitsschutz oder Gutachten geeignet.';

  @override
  String get aboutLicensesButton => 'Open-Source-Lizenzen';

  @override
  String get shopTitle => 'Sternenladen';

  @override
  String levelUpMessage(int level) {
    return 'Mia erreicht Level $level!';
  }

  @override
  String shopLevel(int level) {
    return 'Mias Level: $level';
  }

  @override
  String shopLevelProgress(int count, int total) {
    return '$count von $total Sternen bis zum nächsten Level';
  }

  @override
  String get shopDance => 'Mia tanzt!';

  @override
  String get shopDanceLocked => 'Ab Level 2 tanzt Mia für dich.';

  @override
  String get shopDanceReduced => 'Mia tanzt für dich!';

  @override
  String shopBalance(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Du hast $count Sterne',
      one: 'Du hast 1 Stern',
      zero: 'Du hast noch keine Sterne',
    );
    return '$_temp0';
  }

  @override
  String get shopLoading => 'Sterne werden geladen …';

  @override
  String get shopLoadFailed =>
      'Die Sterne können gerade nicht geladen werden. Kaufen und Geben klappen erst wieder, wenn das funktioniert.';

  @override
  String get shopSaveFailed =>
      'Speichern hat nicht geklappt. Deine Sterne bleiben erhalten; es wird beim nächsten Öffnen der App oder des Sternenladens und bei der nächsten Änderung erneut versucht.';

  @override
  String get shopDismiss => 'Ausblenden';

  @override
  String get shopBuy => 'Kaufen';

  @override
  String get shopEquip => 'Geben';

  @override
  String get shopUnequip => 'Wegnehmen';

  @override
  String shopMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Noch $count Sterne',
      one: 'Noch 1 Stern',
    );
    return '$_temp0';
  }

  @override
  String get shopWorn => 'Bei Mia';

  @override
  String get shopOwned => 'Gekauft';

  @override
  String shopPrice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Sterne',
      one: '1 Stern',
    );
    return '$_temp0';
  }

  @override
  String shopConfirmTitle(String item, String price) {
    return '$item für $price kaufen?';
  }

  @override
  String get shopConfirmBuy => 'Kaufen';

  @override
  String get shopConfirmCancel => 'Abbrechen';

  @override
  String get settingsResetHeading => 'Für Lehrkräfte';

  @override
  String get settingsResetBody =>
      'Löscht alle Sterne und gekauften Sachen im Sternenladen und setzt das gemeinsame Level und die Tierauswahl zurück. Das passiert sofort und gehört nicht zu Speichern oder Abbrechen – auch Abbrechen macht es nicht rückgängig.';

  @override
  String get settingsResetButton => 'Sterne zurücksetzen';

  @override
  String get settingsResetConfirmTitle =>
      'Alle Sterne und gekauften Sachen löschen?';

  @override
  String get settingsResetConfirmBody =>
      'Das gemeinsame Level und die Tierauswahl werden ebenfalls zurückgesetzt. Das kann nicht rückgängig gemacht werden.';

  @override
  String get settingsResetConfirm => 'Löschen';

  @override
  String get settingsResetDone =>
      'Alle Sterne und gekauften Sachen wurden gelöscht, das Level und die Tierauswahl zurückgesetzt.';

  @override
  String get settingsResetLoadFailed =>
      'Die Sterne konnten nicht geladen werden. Es wurde nichts gelöscht.';

  @override
  String get settingsResetSaveFailed =>
      'Die Sterne wurden zurückgesetzt, aber das Speichern hat nicht geklappt. Es wird später erneut versucht – bis dahin können die alten Sterne nach einem Neustart der App wieder auftauchen.';

  @override
  String get settingsLanguageHeading => 'Sprache';

  @override
  String get settingsLanguageHint =>
      'Die Sprache wechselt sofort und wird gleich gespeichert – unabhängig von Speichern und Abbrechen.';

  @override
  String get settingsLanguageSaveFailed =>
      'Die Sprache wurde gewechselt, aber nicht gespeichert. Beim nächsten Start der App gilt wieder die vorherige Sprache.';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageCroatian => 'Hrvatski';

  @override
  String get languageChinese => '中文（简体）';

  @override
  String get flockeIdle => 'Flocke sitzt gemütlich da und wartet';

  @override
  String get flockeHappy => 'Flocke ist fröhlich und wedelt';

  @override
  String get flockeUneasy => 'Flocke ist unruhig, es wird zu laut';

  @override
  String get flockeScared => 'Flocke hat Angst – es ist viel zu laut';

  @override
  String get flockeSleeping => 'Flocke schläft, bis du zurückkommst';

  @override
  String get flockeAwaySign => 'Zu laut – Flocke hat sich versteckt';

  @override
  String flockeWearing(String items) {
    return 'Bei Flocke: $items';
  }

  @override
  String get flockeStatusSleeping => 'Flocke schläft – Messung pausiert';

  @override
  String get flockeStatusWaking => 'Flocke wacht auf …';

  @override
  String get flockeSleepingHint =>
      'Im Hintergrund hört Raumfreund nicht zu. Sobald du die App wieder öffnest, wacht Flocke auf und misst weiter.';

  @override
  String flockeLevelUpMessage(int level) {
    return 'Flocke erreicht Level $level!';
  }

  @override
  String flockeShopLevel(int level) {
    return 'Flockes Level: $level';
  }

  @override
  String get flockeDance => 'Flocke tanzt!';

  @override
  String get flockeDanceLocked => 'Ab Level 2 tanzt Flocke für dich.';

  @override
  String get flockeDanceReduced => 'Flocke tanzt für dich!';

  @override
  String get shopPetHeading => 'Dein tierischer Freund';

  @override
  String get shopPetMia => 'Mia, die Katze';

  @override
  String get shopPetFlocke => 'Flocke, der Husky';

  @override
  String get shopPetFlockeLocked => 'Flocke wird ab Level 3 freigeschaltet.';

  @override
  String get flockeShopWorn => 'Bei Flocke';

  @override
  String get flockeShopEquip => 'Für Flocke';

  @override
  String get rudiIdle => 'Rudi steht gemütlich da und wartet';

  @override
  String get rudiHappy => 'Rudi ist fröhlich';

  @override
  String get rudiUneasy => 'Rudi erschrickt, es wird zu laut';

  @override
  String get rudiScared => 'Rudi hat Angst – es ist viel zu laut';

  @override
  String get rudiSleeping => 'Rudi schläft, bis du zurückkommst';

  @override
  String get rudiAwaySign => 'Zu laut – Rudi ist weggelaufen';

  @override
  String rudiWearing(String items) {
    return 'Bei Rudi: $items';
  }

  @override
  String get rudiStatusSleeping => 'Rudi schläft – Messung pausiert';

  @override
  String get rudiStatusWaking => 'Rudi wacht auf …';

  @override
  String get rudiSleepingHint =>
      'Im Hintergrund hört Raumfreund nicht zu. Sobald du die App wieder öffnest, wacht Rudi auf und misst weiter.';

  @override
  String rudiLevelUpMessage(int level) {
    return 'Rudi erreicht Level $level!';
  }

  @override
  String rudiShopLevel(int level) {
    return 'Rudis Level: $level';
  }

  @override
  String get rudiDance => 'Rudi tanzt!';

  @override
  String get rudiDanceLocked => 'Ab Level 2 tanzt Rudi für dich.';

  @override
  String get rudiDanceReduced => 'Rudi tanzt für dich!';

  @override
  String get rudiWorn => 'Bei Rudi';

  @override
  String get rudiEquip => 'Für Rudi';

  @override
  String get shopPetRudi => 'Rudi, das Rentier';

  @override
  String get shopPetRudiHint => 'Zu Besuch im ganzen Dezember';

  @override
  String get winterShopTitle => 'Winterzauber';

  @override
  String get winterShopHint =>
      'Nur im Dezember. Was du kaufst, gehört dir auch im nächsten Jahr.';

  @override
  String get winterNeedsTree => 'Kaufe zuerst den Weihnachtsbaum';

  @override
  String get winterPlaceTree => 'Stelle zuerst den Weihnachtsbaum auf';

  @override
  String winterForPet(String pet) {
    return 'für $pet';
  }

  @override
  String get winterPlace => 'Aufstellen';

  @override
  String get winterPlaced => 'Aufgestellt';

  @override
  String get winterRemove => 'Wegräumen';

  @override
  String winterSceneLabel(String items) {
    return 'Winterszene mit: $items';
  }

  @override
  String get winterSantaHat => 'Weihnachtsmütze';

  @override
  String get winterScarf => 'Winterschal';

  @override
  String get winterSweater => 'Weihnachtspulli';

  @override
  String get winterYarn => 'Weihnachtliches Wollknäuel';

  @override
  String get winterBandana => 'Weihnachtstuch';

  @override
  String get winterBone => 'Festlicher Knochen';

  @override
  String get winterNight => 'Winternacht';

  @override
  String get winterSnow => 'Schneefall';

  @override
  String get winterBethlehemStar => 'Stern von Bethlehem';

  @override
  String get winterNativity => 'Weihnachtskrippe';

  @override
  String get winterCandles => 'Kerzen';

  @override
  String get winterTree => 'Weihnachtsbaum';

  @override
  String get winterTreeCandles => 'Baumkerzen';

  @override
  String get winterTreeLights => 'Lichterkette für den Baum';

  @override
  String get winterTreeTopper => 'Stern für die Baumspitze';

  @override
  String get petNameMia => 'Mia';

  @override
  String get petNameFlocke => 'Flocke';

  @override
  String get petNameRudi => 'Rudi';
}
