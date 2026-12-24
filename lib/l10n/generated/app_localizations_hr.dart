// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Croatian (`hr`).
class AppLocalizationsHr extends AppLocalizations {
  AppLocalizationsHr([String locale = 'hr']) : super(locale);

  @override
  String get appTitle => 'Raumfreund';

  @override
  String get actionSettings => 'Postavke';

  @override
  String get actionAbout => 'O aplikaciji Raumfreund';

  @override
  String get actionShop => 'Trgovina zvjezdica';

  @override
  String get actionBack => 'Natrag';

  @override
  String get statusIdle => 'Spremno – pokreni mjerenje';

  @override
  String get statusStarting => 'Mjerenje se pokreće …';

  @override
  String get statusStopping => 'Mjerenje se zaustavlja …';

  @override
  String get statusGreen => 'Sve je u redu, lijepo je tiho!';

  @override
  String get statusYellow => 'Malo tiše, molim';

  @override
  String get statusRed => 'Joj, ovo je preglasno!';

  @override
  String get statusSleeping => 'Mia spava – mjerenje je pauzirano';

  @override
  String get statusWaking => 'Mia se budi …';

  @override
  String get sleepingHint =>
      'Dok je aplikacija u pozadini, Raumfreund ne sluša. Čim ponovno otvoriš aplikaciju, Mia se probudi i nastavi mjeriti.';

  @override
  String get statusError => 'Mjerenje nije moguće';

  @override
  String get zoneGreen => 'Zeleno – ugodno tiho';

  @override
  String get zoneYellow => 'Žuto – malo glasno';

  @override
  String get zoneRed => 'Crveno – preglasno';

  @override
  String alarmCountdown(int seconds) {
    return 'Alarm za $seconds s';
  }

  @override
  String alarmCountdownSemantics(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Alarm za $seconds sekundi',
      few: 'Alarm za $seconds sekunde',
      one: 'Alarm za $seconds sekundu',
    );
    return '$_temp0';
  }

  @override
  String get alarmImminent => 'Alarm samo što nije';

  @override
  String get alarmFired => 'Alarm se oglasio';

  @override
  String get alarmPlaying => 'Alarm se oglašava – kratka stanka u mjerenju';

  @override
  String get measureStart => 'Pokreni mjerenje';

  @override
  String get measureStop => 'Zaustavi mjerenje';

  @override
  String get measureBusy => 'Pričekaj …';

  @override
  String gaugeValue(int value) {
    return '$value dB';
  }

  @override
  String get gaugeNoValue => '– dB';

  @override
  String get gaugeEstimated => 'procjena';

  @override
  String get gaugeSemanticsLabel => 'Glasnoća, procjena';

  @override
  String gaugeSemanticsValue(int value, String zone) {
    String _temp0 = intl.Intl.pluralLogic(
      value,
      locale: localeName,
      other: '$value decibela',
      few: '$value decibela',
      one: '$value decibel',
    );
    return '$_temp0, $zone';
  }

  @override
  String get gaugeSemanticsNoValue => 'nema izmjerene vrijednosti';

  @override
  String get timelineTitle => 'Zadnjih 10 minuta';

  @override
  String get timelineMinus10 => '−10 min';

  @override
  String get timelineMinus5 => '−5 min';

  @override
  String get timelineNow => 'sada';

  @override
  String timelineSummary(int max, int average, int greenPercent) {
    return 'Točke grafikona iz 10-sekundnih prosjeka: najviše $max dB, prosjek $average dB, $greenPercent % točaka u zelenom području';
  }

  @override
  String get timelineEmpty => 'Još nema izmjerenih vrijednosti';

  @override
  String get alarmOutputFailed =>
      'Zvuk alarma nije se mogao reproducirati. Mjerenje se nastavlja.';

  @override
  String get signalThin =>
      'Mjerenje je nepouzdano – premalo izmjerenih vrijednosti. Možda mobitel ograničava mikrofon.';

  @override
  String get kittyIdle => 'Mia udobno sjedi i čeka';

  @override
  String get kittyHappy => 'Mia je vesela i prede';

  @override
  String get kittyUneasy => 'Mia je nemirna, postaje joj preglasno';

  @override
  String get kittyScared => 'Mia se boji – previše je glasno';

  @override
  String get kittySleeping => 'Mia spava dok se ne vratiš';

  @override
  String get kittyAwaySign => 'Preglasno – Mia se sakrila';

  @override
  String kittyWearing(String items) {
    return 'Mia ima: $items';
  }

  @override
  String get accessoryBow => 'Mašnica';

  @override
  String get accessoryScarf => 'Šal';

  @override
  String get accessoryHat => 'Rođendanska kapica';

  @override
  String get accessoryCushion => 'Jastuk';

  @override
  String get accessoryMouse => 'Miš igračka';

  @override
  String starsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count zvjezdica',
      few: '$count zvjezdice',
      one: '$count zvjezdica',
      zero: 'Još nema zvjezdica',
    );
    return '$_temp0 u ovom mjerenju';
  }

  @override
  String starsWithTotal(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count zvjezdica',
      few: '$count zvjezdice',
      one: '$count zvjezdica',
      zero: 'Još nema zvjezdica',
    );
    return '$_temp0 u ovom mjerenju · $total u trgovini zvjezdica';
  }

  @override
  String starsInShop(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count zvjezdica u trgovini zvjezdica',
      few: '$count zvjezdice u trgovini zvjezdica',
      one: '$count zvjezdica u trgovini zvjezdica',
      zero: 'U trgovini zvjezdica još nema zvjezdica',
    );
    return '$_temp0';
  }

  @override
  String get starsHint =>
      'Za svaku minutu zaredom u zelenom dobiva se zvjezdica';

  @override
  String get starsHintQuickTest =>
      'Testni način: zvjezdica za svakih 5 sekundi zaredom u zelenom';

  @override
  String starsProgress(int percent) {
    return 'Sljedeća zvjezdica: $percent % gotovo';
  }

  @override
  String get starsJustEarned => 'Nova zvjezdica!';

  @override
  String get errorPermissionDeniedTitle => 'Pristup mikrofonu nije dopušten';

  @override
  String get errorPermissionDeniedBody =>
      'Raumfreund treba mikrofon kako bi procijenio glasnoću. Zvuk se samo nakratko analizira – nikad se ne sprema niti šalje.';

  @override
  String get errorPermanentlyDeniedTitle => 'Mikrofon je trajno blokiran';

  @override
  String get errorPermanentlyDeniedBody =>
      'Pristup mikrofonu trajno je odbijen. Dopusti ga u Androidovim postavkama aplikacije pod „Dopuštenja”.';

  @override
  String get errorMicrophoneBusyTitle => 'Mikrofon je zauzet';

  @override
  String get errorMicrophoneBusyBody =>
      'Druga aplikacija upravo koristi mikrofon, npr. poziv ili snimanje glasa, ili je pristup mikrofonu isključen u Androidovim brzim postavkama. Zatvori tu aplikaciju ili uključi pristup pa pokušaj ponovno.';

  @override
  String get errorRecordingAbortedTitle => 'Mjerenje je prekinuto';

  @override
  String get errorRecordingAbortedBody =>
      'Mjerenje se neočekivano prekinulo. Jednostavno ga ponovno pokreni.';

  @override
  String get errorUnavailableTitle => 'Nema dostupnog mikrofona';

  @override
  String get errorUnavailableBody =>
      'Na ovom uređaju nije pronađen upotrebljiv mikrofon.';

  @override
  String get errorNoReadingsTitle => 'Nema izmjerenih vrijednosti';

  @override
  String get errorNoReadingsBody =>
      'Mikrofon trenutačno ne daje vrijednosti ili daje samo potpunu tišinu, pa je mjerenje zaustavljeno. Možda je pristup mikrofonu isključen u Androidovim brzim postavkama ili mikrofon ne reagira. Provjeri to i ponovno pokreni mjerenje.';

  @override
  String get errorOpenSettings => 'Otvori postavke';

  @override
  String get errorOpenSettingsFailed =>
      'Androidove postavke nisu se mogle otvoriti. Otvori ih ručno, pod „Aplikacije” odaberi Raumfreund i dopusti mikrofon.';

  @override
  String get errorRetry => 'Pokušaj ponovno';

  @override
  String get settingsTitle => 'Postavke';

  @override
  String get settingsThresholdsHeading => 'Granice';

  @override
  String get settingsYellowLabel => 'Žuto od';

  @override
  String get settingsRedLabel => 'Crveno od';

  @override
  String settingsDbValue(int value) {
    return '$value dB';
  }

  @override
  String settingsDecrease(String name) {
    return '$name: 1 dB manje';
  }

  @override
  String settingsIncrease(String name) {
    return '$name: 1 dB više';
  }

  @override
  String get settingsThresholdsHint =>
      'Žuto je uvijek ispod crvenog. Ako jednu granicu pomakneš preko druge, druga se automatski pomakne s njom.';

  @override
  String settingsLimitUnreachable(int highest) {
    return 'Uz trenutačnu korekciju Raumfreund prikazuje najviše $highest dB. Viša granica nikada se neće dosegnuti.';
  }

  @override
  String get settingsCalibrationHeading => 'Kalibracija';

  @override
  String get settingsCalibrationLabel => 'Korekcija';

  @override
  String settingsCalibrationValue(String value) {
    return '$value dB';
  }

  @override
  String get settingsCalibrationExplanation =>
      'Mikrofoni mobitela nisu jednako osjetljivi. Stavi mjerač razine zvuka odmah uz mobitel (ako može, s vrednovanjem C ili Z umjesto A) i preko zvučnika pusti ravnomjeran šum. Pokreni mjerenje na glavnom zaslonu, očitaj obje vrijednosti i zatim ponovno otvori postavke. Od vrijednosti mjerača oduzmi vrijednost Raumfreunda i rezultat dodaj trenutačnoj korekciji ovdje – primjer: korekcija +5, mjerač 63 dB, Raumfreund 60 dB, dakle nova korekcija +8. Spremi i ponovno provjeri. Prikaz i dalje ostaje procjena.';

  @override
  String get settingsAlarmHeading => 'Alarm';

  @override
  String get settingsAlarmDelayLabel => 'Alarm nakon';

  @override
  String settingsSecondsValue(int value) {
    String _temp0 = intl.Intl.pluralLogic(
      value,
      locale: localeName,
      other: '$value sekundi',
      few: '$value sekunde',
      one: '$value sekunde',
    );
    return '$_temp0';
  }

  @override
  String get settingsAlarmDelayDecrease => 'Skrati čekanje alarma za 1 sekundu';

  @override
  String get settingsAlarmDelayIncrease =>
      'Produlji čekanje alarma za 1 sekundu';

  @override
  String settingsAlarmDelayRule(int seconds, int min, int max, int standard) {
    return 'Ovako radi alarm: ako semafor ukupno $seconds s ostane žut ili crven, oglasi se alarm. Kratki tiši trenuci i prijelaz između žutog i crvenog ne prekidaju vrijeme. Ako semafor postane zelen, vrijeme kreće ispočetka – kao i nakon svakog alarma sa zvukom ili vibracijom: ako i dalje bude glasno, alarm se ponovno oglasi. Ako su zvuk i vibracija isključeni, Raumfreund alarm samo prikazuje, jednom po glasnoj fazi. Može se namjestiti od $min do $max s, zadano je $standard s.';
  }

  @override
  String get settingsAlarmSound => 'Zvuk alarma';

  @override
  String get settingsAlarmSoundHint => 'Kratak zvižduk i „š-š-ššš”';

  @override
  String get settingsVibration => 'Vibracija';

  @override
  String get settingsVibrationHint => 'Kratka vibracija, ako je uređaj ima';

  @override
  String get settingsStarTestHeading => 'Testiranje zvjezdica';

  @override
  String get settingsStarTestMode => 'Brzi testni način za zvjezdice';

  @override
  String get settingsStarTestModeHint =>
      'Zvjezdica se dobiva nakon 5 sekundi zaredom u zelenom području umjesto nakon 60 sekundi. I te zvjezdice idu u trgovinu i povećavaju zajedničku razinu. Zadano je isključeno; skupljene zvjezdice ostaju sačuvane.';

  @override
  String get settingsSave => 'Spremi';

  @override
  String get settingsLoadWarning =>
      'Postavke se nisu mogle učitati. Do oporavka se koriste zadane vrijednosti. Otvori Postavke za više informacija.';

  @override
  String get settingsLoadError =>
      'Spremljene postavke nije moguće pročitati ili su spremljene u novijoj verziji aplikacije. Tvoji podaci ostaju sačuvani. Pokušaj ponovno ili ažuriraj aplikaciju.';

  @override
  String get settingsRetryLoad => 'Pokušaj ponovno učitati';

  @override
  String get settingsRetrySave => 'Ponovno spremi';

  @override
  String get settingsSaveError =>
      'Spremanje nije uspjelo. Tvoje promjene su još tu – pokušaj ponovno.';

  @override
  String get settingsCancel => 'Odustani';

  @override
  String get settingsUnsavedTitle => 'Spremiti promjene?';

  @override
  String get settingsUnsavedBody =>
      'Postavke su promijenjene, ali još nisu spremljene.';

  @override
  String get settingsUnsavedDiscard => 'Odbaci';

  @override
  String get settingsDefaults => 'Zadane vrijednosti';

  @override
  String get settingsDefaultsApplied =>
      'Zadane vrijednosti su unesene – spremi da se primijene.';

  @override
  String get aboutTitle => 'O aplikaciji Raumfreund';

  @override
  String get aboutTagline =>
      'Prijateljski semafor glasnoće za zajedničke prostorije.';

  @override
  String get aboutVersion => 'Verzija';

  @override
  String get aboutBuild => 'Build';

  @override
  String aboutBuildValue(int buildNumber, String commit) {
    return '$buildNumber (commit $commit)';
  }

  @override
  String get aboutAuthor => 'Autor';

  @override
  String get aboutEmail => 'E-pošta';

  @override
  String get aboutProject => 'Projekt';

  @override
  String get aboutLicense => 'Licenca';

  @override
  String get aboutLicenseValue => 'GNU GPL v3.0 (GPL-3.0-only)';

  @override
  String get aboutPrivacyHeading => 'Privatnost';

  @override
  String get aboutPrivacyBody =>
      'Raumfreund radi potpuno bez interneta. Signal mikrofona samo se nakratko u radnoj memoriji pretvori u broj glasnoće i odmah odbaci – nikakav zvuk se ne sprema niti šalje. Na uređaju ostaju samo postavke i zvjezdice. Bez korisničkih računa, bez oglasa, bez praćenja.';

  @override
  String get aboutMeasurementHeading => 'Napomena o mjerenju';

  @override
  String get aboutMeasurementBody =>
      'Prikazane vrijednosti su procjene na temelju mikrofona mobitela. Raumfreund nije ovjereni (baždareni) mjerač razine zvuka i nije prikladan za zaštitu na radu ni za vještačenja.';

  @override
  String get aboutLicensesButton => 'Licence otvorenog koda';

  @override
  String get shopTitle => 'Trgovina zvjezdica';

  @override
  String levelUpMessage(int level) {
    return 'Mia je dosegla $level. razinu!';
  }

  @override
  String shopLevel(int level) {
    return 'Mijina razina: $level';
  }

  @override
  String shopLevelProgress(int count, int total) {
    return '$count od $total zvjezdica do sljedeće razine';
  }

  @override
  String get shopDance => 'Mia, zapleši!';

  @override
  String get shopDanceLocked => 'Mia će zaplesati za tebe na 2. razini.';

  @override
  String get shopDanceReduced => 'Mia pleše za tebe!';

  @override
  String shopBalance(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imaš $count zvjezdica',
      few: 'Imaš $count zvjezdice',
      one: 'Imaš $count zvjezdicu',
      zero: 'Još nemaš zvjezdica',
    );
    return '$_temp0';
  }

  @override
  String get shopLoading => 'Učitavanje zvjezdica …';

  @override
  String get shopLoadFailed =>
      'Zvjezdice se trenutačno ne mogu učitati. Kupnja i davanje dodataka opet će raditi kad to uspije.';

  @override
  String get shopSaveFailed =>
      'Spremanje nije uspjelo. Tvoje zvjezdice ostaju sačuvane; pokušat će se ponovno pri sljedećem otvaranju aplikacije ili trgovine zvjezdica te pri sljedećoj promjeni.';

  @override
  String get shopDismiss => 'Sakrij';

  @override
  String get shopBuy => 'Kupi';

  @override
  String get shopEquip => 'Daj Miji';

  @override
  String get shopUnequip => 'Uzmi natrag';

  @override
  String shopMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Još $count zvjezdica',
      few: 'Još $count zvjezdice',
      one: 'Još $count zvjezdica',
    );
    return '$_temp0';
  }

  @override
  String get shopWorn => 'Kod Mije';

  @override
  String get shopOwned => 'Kupljeno';

  @override
  String shopPrice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count zvjezdica',
      few: '$count zvjezdice',
      one: '$count zvjezdica',
    );
    return '$_temp0';
  }

  @override
  String shopConfirmTitle(String item, String price) {
    return 'Kupiti „$item” za $price?';
  }

  @override
  String get shopConfirmBuy => 'Kupi';

  @override
  String get shopConfirmCancel => 'Odustani';

  @override
  String get settingsResetHeading => 'Za učitelje i učiteljice';

  @override
  String get settingsResetBody =>
      'Briše sve zvjezdice i kupljene stvari te vraća zajedničku razinu i odabir ljubimca na početak. To se događa odmah i radnja Odustani to ne poništava.';

  @override
  String get settingsResetButton => 'Izbriši zvjezdice';

  @override
  String get settingsResetConfirmTitle =>
      'Izbrisati sve zvjezdice i kupljene stvari?';

  @override
  String get settingsResetConfirmBody =>
      'Zajednička razina i odabir ljubimca također će se vratiti na početak. Ovo se ne može poništiti.';

  @override
  String get settingsResetConfirm => 'Izbriši';

  @override
  String get settingsResetDone =>
      'Sve zvjezdice i kupljene stvari su izbrisane, a razina i odabir ljubimca vraćeni na početak.';

  @override
  String get settingsResetLoadFailed =>
      'Zvjezdice se nisu mogle učitati. Ništa nije izbrisano.';

  @override
  String get settingsResetSaveFailed =>
      'Zvjezdice su izbrisane, ali spremanje nije uspjelo. Pokušat će se ponovno kasnije – do tada se stare zvjezdice nakon ponovnog pokretanja aplikacije mogu vratiti.';

  @override
  String get settingsLanguageHeading => 'Jezik';

  @override
  String get settingsLanguageHint =>
      'Jezik se mijenja odmah i odmah se sprema, neovisno o tipkama Spremi i Odustani.';

  @override
  String get settingsLanguageSaveFailed =>
      'Jezik je promijenjen, ali nije spremljen. Pri sljedećem pokretanju aplikacije koristit će se prethodni jezik.';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageCroatian => 'Hrvatski';

  @override
  String get languageChinese => '中文（简体）';

  @override
  String get flockeIdle => 'Flocke mirno sjedi i čeka';

  @override
  String get flockeHappy => 'Flocke je veseo i maše repom';

  @override
  String get flockeUneasy => 'Flocke je nemiran jer postaje glasno';

  @override
  String get flockeScared => 'Flocke se boji – preglasno je';

  @override
  String get flockeSleeping => 'Flocke spava dok se ne vratiš';

  @override
  String get flockeAwaySign => 'Preglasno je – Flocke se sakrio';

  @override
  String flockeWearing(String items) {
    return 'Kod Flockea: $items';
  }

  @override
  String get flockeStatusSleeping => 'Flocke spava – mjerenje je pauzirano';

  @override
  String get flockeStatusWaking => 'Flocke se budi …';

  @override
  String get flockeSleepingHint =>
      'Raumfreund ne sluša u pozadini. Kad se vratiš, Flocke se budi i nastavlja mjeriti.';

  @override
  String flockeLevelUpMessage(int level) {
    return 'Flocke doseže razinu $level!';
  }

  @override
  String flockeShopLevel(int level) {
    return 'Flockeova razina: $level';
  }

  @override
  String get flockeDance => 'Flocke, zapleši!';

  @override
  String get flockeDanceLocked => 'Od razine 2 Flocke pleše za tebe.';

  @override
  String get flockeDanceReduced => 'Flocke pleše za tebe!';

  @override
  String get shopPetHeading => 'Tvoj životinjski prijatelj';

  @override
  String get shopPetMia => 'Mia, mačka';

  @override
  String get shopPetFlocke => 'Flocke, haski';

  @override
  String get shopPetFlockeLocked => 'Flocke se otključava na razini 3.';

  @override
  String get flockeShopWorn => 'Kod Flockea';

  @override
  String get flockeShopEquip => 'Daj Flockeu';

  @override
  String get rudiIdle => 'Rudi mirno čeka';

  @override
  String get rudiHappy => 'Rudi je veseo';

  @override
  String get rudiUneasy => 'Rudi se trgnuo jer postaje glasno';

  @override
  String get rudiScared => 'Rudi se boji – preglasno je';

  @override
  String get rudiSleeping => 'Rudi spava dok se ne vratiš';

  @override
  String get rudiAwaySign => 'Preglasno je – Rudi je pobjegao';

  @override
  String rudiWearing(String items) {
    return 'Kod Rudija: $items';
  }

  @override
  String get rudiStatusSleeping => 'Rudi spava – mjerenje je pauzirano';

  @override
  String get rudiStatusWaking => 'Rudi se budi …';

  @override
  String get rudiSleepingHint =>
      'Raumfreund ne sluša u pozadini. Kad se vratiš, Rudi se budi i nastavlja mjeriti.';

  @override
  String rudiLevelUpMessage(int level) {
    return 'Rudi doseže razinu $level!';
  }

  @override
  String rudiShopLevel(int level) {
    return 'Rudijeva razina: $level';
  }

  @override
  String get rudiDance => 'Rudi, zapleši!';

  @override
  String get rudiDanceLocked => 'Od razine 2 Rudi pleše za tebe.';

  @override
  String get rudiDanceReduced => 'Rudi pleše za tebe!';

  @override
  String get rudiWorn => 'Kod Rudija';

  @override
  String get rudiEquip => 'Daj Rudiju';

  @override
  String get shopPetRudi => 'Rudi, sob';

  @override
  String get shopPetRudiHint => 'U posjetu cijeli prosinac';

  @override
  String get winterShopTitle => 'Zimska čarolija';

  @override
  String get winterShopHint =>
      'Samo u prosincu. Što kupiš, tvoje je i sljedeće godine.';

  @override
  String get winterNeedsTree => 'Najprije kupi božićno drvce';

  @override
  String get winterPlaceTree => 'Najprije postavi božićno drvce';

  @override
  String winterForPet(String pet) {
    return 'za: $pet';
  }

  @override
  String get winterPlace => 'Postavi';

  @override
  String get winterPlaced => 'Postavljeno';

  @override
  String get winterRemove => 'Ukloni';

  @override
  String winterSceneLabel(String items) {
    return 'Zimski prizor: $items';
  }

  @override
  String get winterSantaHat => 'Božićna kapa';

  @override
  String get winterScarf => 'Zimski šal';

  @override
  String get winterSweater => 'Božićni džemper';

  @override
  String get winterYarn => 'Božićno klupko';

  @override
  String get winterBandana => 'Božićna marama';

  @override
  String get winterBone => 'Blagdanska kost';

  @override
  String get winterNight => 'Zimska noć';

  @override
  String get winterSnow => 'Snijeg';

  @override
  String get winterBethlehemStar => 'Betlehemska zvijezda';

  @override
  String get winterNativity => 'Jaslice';

  @override
  String get winterCandles => 'Svijeće';

  @override
  String get winterTree => 'Božićno drvce';

  @override
  String get winterTreeCandles => 'Svijeće za drvce';

  @override
  String get winterTreeLights => 'Lampice za drvce';

  @override
  String get winterTreeTopper => 'Zvijezda za vrh drvca';

  @override
  String get petNameMia => 'Mia';

  @override
  String get petNameFlocke => 'Flocke';

  @override
  String get petNameRudi => 'Rudi';
}
