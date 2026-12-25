import 'app_localizations.dart';

class AppLocalizationsPl extends AppLocalizations {
  AppLocalizationsPl([String locale = 'pl']) : super(locale);

  @override
  String get appTitle => 'Sensor Reader';

  @override
  String get navHome => 'Główna';

  @override
  String get navGateways => 'Bramki';

  @override
  String get navSettings => 'Ustawienia';

  @override
  String get pauseAutoRefresh => 'Wstrzymaj auto-odświeżanie';

  @override
  String get resumeAutoRefresh => 'Wznów auto-odświeżanie';

  @override
  String lastUpdated(String time) => 'Ostatnia aktualizacja: $time';

  @override
  String get noGatewaysConfigured =>
      'Nie skonfigurowano jeszcze żadnych bramek.';

  @override
  String get manageGateways => 'Zarządzaj bramkami';

  @override
  String get noNodesLoaded => 'Nie udało się załadować żadnych węzłów.';

  @override
  String get noNodesReturned => 'Bramki nie zwróciły jeszcze żadnych węzłów.';

  @override
  String get retry => 'Ponów';

  @override
  String gatewayOffline(String name) => '$name • Offline';

  @override
  String get unableToReachGateway => 'Nie można połączyć się z bramką.';

  @override
  String saveHistoryError(String error) =>
      'Nie udało się zapisać odczytów w historii: $error';

  @override
  String loadHistoryError(String error) =>
      'Nie udało się wczytać historii odczytów: $error';

  @override
  String get noPrimaryReadings => 'Brak głównych odczytów.';

  @override
  String ageSeconds(int seconds) => '$seconds s temu';

  @override
  String ageMinutes(int minutes) => '$minutes min temu';

  @override
  String ageMinutesSeconds(int minutes, int seconds) =>
      '$minutes min $seconds s temu';

  @override
  String ageHours(int hours) => '$hours godz. temu';

  @override
  String get staleLabel => 'Nieaktualne';

  @override
  String staleAge(String age) => 'Nieaktualne • $age';

  @override
  String get pinNodeTooltip => 'Przypnij kartę';

  @override
  String get unpinNodeTooltip => 'Odepnij kartę';

  @override
  String get gatewaysTitle => 'Bramki';

  @override
  String get noGatewaysAdded =>
      'Nie dodano jeszcze żadnych bramek. Stuknij +, aby dodać bramkę.';

  @override
  String get editGatewayTooltip => 'Edytuj bramkę';

  @override
  String get deleteGatewayTooltip => 'Usuń bramkę';

  @override
  String get addGatewayTooltip => 'Dodaj bramkę';

  @override
  String get scanNetworkTooltip => 'Skanuj sieć';

  @override
  String get scanNetworkTitle => 'Skanuj sieć lokalną';

  @override
  String get scanDetecting => 'Wykrywanie lokalnej sieci Wi-Fi...';

  @override
  String scanProgress(String subnet, int scanned, int total) =>
      'Skanowanie $subnet.x ($scanned/$total)...';

  @override
  String get scanNoWifi =>
      'Nie wykryto lokalnej sieci Wi-Fi. Połącz się z Wi-Fi i spróbuj ponownie.';

  @override
  String get scanNoGatewaysFound => 'Nie znaleziono bramek w tej sieci.';

  @override
  String get scanCancelled => 'Skanowanie anulowane.';

  @override
  String scanComplete(int count) =>
      'Skanowanie zakończone (znaleziono: $count).';

  @override
  String get rescan => 'Skanuj ponownie';

  @override
  String get close => 'Zamknij';

  @override
  String get add => 'Dodaj';

  @override
  String get alreadySaved => 'Zapisana';

  @override
  String get deleteGatewayTitle => 'Usuń bramkę';

  @override
  String deleteGatewayConfirm(String name, String ip) =>
      'Usunąć „$name” ($ip)?';

  @override
  String get cancel => 'Anuluj';

  @override
  String get delete => 'Usuń';

  @override
  String get save => 'Zapisz';

  @override
  String get clear => 'Wyczyść';

  @override
  String gatewayAdded(String name) => 'Dodano bramkę „$name”.';

  @override
  String gatewayUpdated(String name) => 'Zaktualizowano bramkę „$name”.';

  @override
  String gatewayDeleted(String name) => 'Usunięto bramkę „$name”.';

  @override
  String get addGatewayTitle => 'Dodaj bramkę';

  @override
  String get editGatewayTitle => 'Edytuj bramkę';

  @override
  String get nameLabel => 'Nazwa';

  @override
  String get nameHint => 'np. Bramka domowa';

  @override
  String get nameValidationError => 'Wpisz nazwę bramki.';

  @override
  String get ipLabel => 'Adres IP';

  @override
  String get ipHint => 'np. 192.168.1.50';

  @override
  String get ipValidationError => 'Wpisz poprawny adres IPv4.';

  @override
  String get portLabel => 'Port';

  @override
  String get portValidationError => 'Wpisz port od 1 do 65535.';

  @override
  String get testConnection => 'Testuj połączenie';

  @override
  String get testingConnection => 'Testowanie...';

  @override
  String get editAliasTooltip => 'Edytuj nazwę';

  @override
  String get editNodeNameTitle => 'Edytuj nazwę węzła';

  @override
  String get customAliasLabel => 'Własna nazwa';

  @override
  String nodeIdHelper(String nodeId) =>
      'ID węzła ($nodeId) nigdy się nie zmienia.';

  @override
  String get nodeAndGatewaySection => 'Węzeł i bramka';

  @override
  String get displayNameLabel => 'Wyświetlana nazwa';

  @override
  String get nodeIdLabel => 'ID węzła';

  @override
  String get gatewayLabel => 'Bramka';

  @override
  String get gatewayAddressLabel => 'Adres bramki';

  @override
  String get telemetrySection => 'Telemetria';

  @override
  String get batteryLabel => 'Bateria';

  @override
  String get signalSnrLabel => 'Sygnał (SNR)';

  @override
  String get rssiLabel => 'RSSI';

  @override
  String get lastRefreshLabel => 'Ostatnie odświeżenie';

  @override
  String get sequenceLabel => 'Sekwencja (seq)';

  @override
  String get updatedAtLabel => 'Zaktualizowano';

  @override
  String get signalExcellent => 'Doskonały';

  @override
  String get signalAcceptable => 'Akceptowalny';

  @override
  String get signalPoor => 'Słaby';

  @override
  String get sensorsSection => 'Czujniki';

  @override
  String get technicalDetailsSection => 'Szczegóły techniczne';

  @override
  String sensorIdLabel(String sensorId) => 'ID czujnika: $sensorId';

  @override
  String sensorReadingLine(
    String name,
    int type,
    String value,
    String unit,
    int raw,
  ) =>
      '$name (typ $type): $value $unit (surowy: $raw)';

  @override
  String get noSensorsReported => 'Ten węzeł nie zgłosił żadnych czujników.';

  @override
  String get historySection => 'Historia';

  @override
  String get historyUnavailable => 'Pamięć historii jest niedostępna.';

  @override
  String get exportCsvTooltip => 'Eksportuj CSV';

  @override
  String get noHistoryToExport =>
      'Brak danych historycznych do eksportu w tym zakresie.';

  @override
  String exportCsvError(String error) =>
      'Nie udało się wyeksportować CSV: $error';

  @override
  String get couldNotRefreshNode => 'Nie udało się odświeżyć węzła.';

  @override
  String dayRangeLabel(int days) => '${days}D';

  @override
  String get notEnoughData => 'Za mało danych';

  @override
  String get statMin => 'Min';

  @override
  String get statAvg => 'Śr.';

  @override
  String get statMax => 'Maks';

  @override
  String get settingsTitle => 'Ustawienia';

  @override
  String get appearanceSection => 'Wygląd';

  @override
  String get themeSystem => 'Systemowy';

  @override
  String get themeLight => 'Jasny';

  @override
  String get themeDark => 'Ciemny';

  @override
  String get languageSection => 'Język';

  @override
  String get languageSystem => 'Systemowy';

  @override
  String get languageEnglish => 'English';

  @override
  String get languagePolish => 'Polski';

  @override
  String get refreshAndSyncSection => 'Odświeżanie i synchronizacja';

  @override
  String get autoRefreshTitle => 'Automatyczne odświeżanie';

  @override
  String get autoRefreshSubtitle =>
      'Okresowo pobiera dane z bramek, gdy aplikacja jest otwarta.';

  @override
  String get keepScreenAwakeTitle => 'Nie wygaszaj ekranu';

  @override
  String get keepScreenAwakeSubtitle =>
      'Zapobiega wygaszaniu ekranu, gdy aplikacja jest otwarta.';

  @override
  String get refreshIntervalDescription =>
      'Częstotliwość odświeżania, gdy aplikacja jest otwarta.';

  @override
  String secondsLabel(int seconds) => '$seconds s';

  @override
  String get backgroundSyncTitle => 'Synchronizacja w tle (~15 min)';

  @override
  String get backgroundSyncSubtitle =>
      'Zapisuje odczyty po zamknięciu w sieci lokalnej.';

  @override
  String get backgroundSyncError =>
      'Nie udało się zaktualizować harmonogramu synchronizacji.';

  @override
  String get lastBackgroundSyncNever => 'Ostatnia synchronizacja w tle: Nigdy';

  @override
  String lastBackgroundSyncOk(String time, int count) =>
      'Ostatnia synchronizacja w tle: $time (OK • zapisano: $count)';

  @override
  String lastBackgroundSyncFailed(String time, String error) =>
      'Ostatnia synchronizacja w tle: $time ($error)';

  @override
  String get batteryOptimizationNote =>
      'Wskazówka: W systemie Android wyłącz optymalizację baterii dla Sensor '
      'Reader, jeśli system opóźnia synchronizację w tle.';

  @override
  String get openBatterySettings => 'Otwórz ustawienia baterii';

  @override
  String get openBatterySettingsError =>
      'Nie udało się otworzyć ustawień baterii.';

  @override
  String get dataAndStorageSection => 'Dane i pamięć';

  @override
  String historyDatabaseStats(String size, int count) =>
      'Baza danych: $size • $count odczytów';

  @override
  String get retentionPolicyLabel => 'Przechowywanie historii';

  @override
  String get retentionUnlimited => 'Bez limitu';

  @override
  String retentionDaysOption(int days) => '$days dni';

  @override
  String get clearHistory => 'Wyczyść historię';

  @override
  String get clearHistoryTitle => 'Wyczyść historię';

  @override
  String get clearAllNodes => 'Wszystkie węzły';

  @override
  String get clearAllHistoryConfirm =>
      'Usunąć wszystkie zapisane odczyty dla wszystkich węzłów? Tej operacji nie można cofnąć.';

  @override
  String clearNodeHistoryConfirm(String node) =>
      'Usunąć wszystkie zapisane odczyty dla $node? Tej operacji nie można cofnąć.';

  @override
  String historyCleared(int count) => 'Usunięto odczytów: $count.';

  @override
  String get historyStorageUnavailable => 'Baza historii jest niedostępna.';

  @override
  String get exportBackup => 'Eksportuj kopię';

  @override
  String get importBackup => 'Importuj kopię';

  @override
  String get importBackupTitle => 'Przywróć kopię';

  @override
  String importBackupConfirm(int gateways, int rules) =>
      'Zastąpić obecne ustawienia tą kopią (bramki: $gateways, '
      'reguły alertów: $rules)?';

  @override
  String get restore => 'Przywróć';

  @override
  String get backupRestored => 'Przywrócono kopię zapasową.';

  @override
  String backupExportError(String error) =>
      'Nie udało się wyeksportować kopii: $error';

  @override
  String backupImportError(String error) => 'Nieprawidłowy plik kopii: $error';

  @override
  String get alertsTooltip => 'Alerty';

  @override
  String get alertsTitle => 'Alerty węzła';

  @override
  String get lowBatteryThresholdLabel => 'Alert niskiej baterii (%)';

  @override
  String get lowBatteryValidationError => 'Wpisz wartość od 1 do 100.';

  @override
  String get inactivityThresholdLabel => 'Alert braku aktywności (min)';

  @override
  String get inactivityValidationError =>
      'Wpisz liczbę całkowitą większą od 0.';

  @override
  String alertInactivityTitle(String node) => 'Brak danych: $node';

  @override
  String alertInactivityBody(String actual, String threshold) =>
      'Brak nowego odczytu od $actual min (limit: $threshold min).';

  @override
  String minThresholdLabel(String unit) => 'Min ($unit)';

  @override
  String maxThresholdLabel(String unit) => 'Maks ($unit)';

  @override
  String get invalidNumberError => 'Wpisz poprawną liczbę.';

  @override
  String get minGreaterThanMaxError =>
      'Minimum nie może być większe niż maksimum.';

  @override
  String get clearAll => 'Wyczyść wszystko';

  @override
  String get alertsSaved => 'Zapisano alerty.';

  @override
  String alertLowBatteryTitle(String node) => 'Niska bateria: $node';

  @override
  String alertLowBatteryBody(String value, String threshold) =>
      'Poziom baterii wynosi $value% (poniżej $threshold%).';

  @override
  String alertSensorLowTitle(String node, String sensor) =>
      'Niski odczyt: $node ($sensor)';

  @override
  String alertSensorLowBody(String value, String threshold) =>
      'Wartość $value spadła poniżej $threshold.';

  @override
  String alertSensorHighTitle(String node, String sensor) =>
      'Wysoki odczyt: $node ($sensor)';

  @override
  String alertSensorHighBody(String value, String threshold) =>
      'Wartość $value przekroczyła $threshold.';

  @override
  String get apiGatewayReachable => 'Bramka dostępna.';

  @override
  String get apiInvalidConfig => 'Nieprawidłowy adres IP lub port bramki.';

  @override
  String get apiEmptyNodeId => 'ID węzła nie może być puste.';

  @override
  String apiHttpError(int statusCode) =>
      'Bramka zwróciła kod HTTP $statusCode.';

  @override
  String apiTimeout(String duration) =>
      'Przekroczono limit czasu połączenia ($duration).';

  @override
  String apiUnreachable(String address) =>
      'Nie można połączyć się z bramką $address.';

  @override
  String apiNetworkError(String details) => 'Błąd sieci: $details';

  @override
  String apiInvalidFormat(String details) =>
      'Nieprawidłowy format odpowiedzi: $details';
}
