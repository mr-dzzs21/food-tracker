# Mealtrack vor einer Freigabe

Stand der lokalen Vorbereitung für 1.0.0+2. Es gibt keine Freigabe zur Veröffentlichung. Die Betreiberanschrift fehlt im deutschen Impressum und in beiden Datenschutzhinweisen. Für das Kontaktformular fehlt noch der Auftragsverarbeitungsvertrag mit Formspree. Die fünf HTML-Dateien in `website/` können lokal geprüft werden. Der manuelle Pages-Workflow muss bei Platzhaltern abbrechen.

## Lokal prüfen

Im Projektordner mit Flutter 3.47.0 und den aufgelösten Abhängigkeiten aus den Lockdateien ausführen.

```sh
flutter pub get
dart run build_runner build
flutter gen-l10n
dart format --output=none --set-exit-if-changed lib test integration_test test_driver
flutter analyze
flutter test --coverage --timeout 120s
(cd server && npm ci && npm run typecheck && npm test)
python3 tool/check_release.py --platform android --draft
python3 tool/check_release.py --platform ios --draft
flutter build apk --debug
flutter devices
```

Auf einem dafür angelegten Simulator oder Emulator die Geräte-ID einsetzen. Die Datensätze, Bilderkennung und Käufe in den Tests sind simuliert. Die Standardläufe decken die deutsche und englische Oberfläche sowie den Dunkelmodus ab. Der längere, separate Durchgang ist über `--dart-define=LIGHT_REVIEW=true` wählbar. Für dessen Scanner-Ansicht auf dem eigenen iOS-Testsimulator vor dem Lauf `xcrun simctl privacy "$DEVICE_ID" grant camera com.diyarkaymaz.foodTracker` ausführen. Ein offener Systemdialog kann die Aufnahmen verdecken. Den echten Berechtigungsdialog separat auf einem physischen Gerät prüfen.

```sh
MEALTRACK_SCREENSHOTS="$(mktemp -d)" flutter drive -d "$DEVICE_ID" \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/app_screenshots_test.dart
```

Die CI prüft die Entwürfe und führt einen iOS-Lauf auf einem iPhone SE aus. Der zusätzliche manuelle CI-Schalter `store_check` ist für die spätere Abnahme bestimmt. Er verwendet die Repository-Variable `MEAL_AI_URL` und vergleicht den veröffentlichten Inhalt aller fünf Seiten mit den lokalen Dateien. Er stellt keine Seiten bereit.

## Änderungen prüfen

1. Nach Änderungen an den HTML-Texten `python3 tool/check_release.py --platform ios --draft --refresh-notices` ausführen und die erzeugte Datei mitprüfen. Im Flugmodus beide Sprachfassungen in der App öffnen. Vor der Freigabe müssen Entwurfsmarkierungen und Platzhalter entfernt sein. Kein Aufruf dieses Befehls veröffentlicht etwas.
2. Die alten Datenbanken auf Schema 8 aktualisieren. Bei einer leeren Mahlzeit einen anderen Tag der letzten 30 Tage auswählen. Eine Zutat abwählen, eine Menge ändern und den Eintrag rückgängig machen. Ursprüngliche Tage müssen unverändert bleiben. Die letzten Mengen nach Einheitenwechsel und Bearbeitung prüfen.
3. Bei der Wiederherstellung zuerst den Vergleich lesen. Abbrechen, eine eigene Sicherung speichern und die Datei erneut prüfen. Ein erneuter Import darf keine Einträge verdoppeln. Ändert sich der Datenbestand nach der Vorschau, muss die App den Import abbrechen. Das Passwort kann nicht zurückgesetzt werden.
4. Eine frische Installation darf auf dem Sperrbildschirm keine Kalorien oder Fastenzeiten zeigen. Die Live-Aktivität bewusst ein- und ausschalten. Nach „Alle Daten löschen“ muss sie ausgeschaltet bleiben.
5. Die KI-Freigabe in Version 4 erneut abfragen. Bei bekanntem Alter unter 16 bleibt die KI gesperrt. Die Altersbestätigung ist eine Selbstauskunft. Bei großer Schrift und quer gehaltenem Gerät müssen beide Entscheidungen erreichbar sein.

## Konfiguration

- Ohne Parameter läuft das lokale Tagebuch. `MEAL_AI=demo` ist für Debug-Tests vorgesehen. Ein Release ignoriert die Demo.
- Für die geplante iOS-Version die HTTPS-Basisadresse ohne Pfad in `MEAL_AI_URL` setzen und `MEAL_AI=server` wählen. Vor dem Build mit denselben Werten in der Umgebung `python3 tool/check_release.py --platform ios` ausführen. Beide Werte beim Flutter-Build explizit mit `--dart-define` übergeben. Anbieterzugänge gehören ausschließlich auf den Server.
- Android benötigt mindestens API 26. Der vorgesehene Android-Build läuft ohne Server-KI oder Play-Käufe. Die Android-Prüfung lässt nur `MEAL_AI=off` zu. Die Release-Signatur erfordert die ignorierte Datei `android/key.properties` mit `storeFile`, `storePassword`, `keyAlias` und `keyPassword`. Relative Schlüsselpfade beziehen sich auf `android/`. Schlüssel und Passwörter bleiben außerhalb der Versionsverwaltung.
- Erst nach Freigabe der Betreiberangaben und Veröffentlichung der geprüften Texte den zusätzlichen Schalter `--live` verwenden. Impressum, Kontakt und beide Sprachfassungen auch aus dem installierten Build öffnen.

## Abnahme auf echten Geräten

1. Auf einem kleinen iPhone, mit großer Schrift und VoiceOver starten. Das Tagebuch ohne Ziel nutzen. Bei ausgelassenen Angaben dürfen keine Beispielwerte im Profil stehen. Erwachsene und minderjährige Testprofile getrennt prüfen. Den Tagesbogen und den Energiebalken von neuen Testpersonen erklären lassen.
2. Frühstück mit selbst angelegtem Produkt, Barcode, Favorit und geänderter Portion erfassen. Am Folgetag übernehmen, anpassen und rückgängig machen. Im Flugmodus lokal suchen, danach bewusst die Online-Suche auslösen.
3. Kamera und Galerie in beiden Sprachen erlauben und ablehnen. Der KI-Einwilligung widersprechen und später widerrufen. Kein Bild, Suchbegriff oder Rezeptwunsch darf ohne Zustimmung zum KI-Dienst gehen. Öffentliche Produktfotos und bestehende Kaufbelege getrennt prüfen. Bei mehreren Treffern die Mengen, Einheiten und den Kalorienwert mit dem gespeicherten Eintrag vergleichen.
4. Eine Sicherung auf einer frischen Installation einlesen. Vor der Bestätigung den Umfang prüfen. Dieselbe Datei erneut einspielen, einen falschen Schlüssel und eine beschädigte Kopie ausprobieren. Tagebuch, eigene Produkte, Nährwertkopien und Messwerte vergleichen. Das Wiederherstellen ersetzt den aktuellen Bestand. Einstellungen, Zielgewicht, laufende Timer, Zustimmungen und Kaufdaten werden nicht übertragen. Der Speicherort kann ein synchronisierter Ordner sein. Sicherungen separat löschen.
5. [HealthKit](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data) und App Attest im Apple-Profil überprüfen. Auf Android die [Health-Connect-Berechtigungen](https://developer.android.com/health-and-fitness/health-connect/get-started) prüfen. Einzelne Leserechte zulassen und wieder entziehen. Nur der bewusste Abruf darf die heutigen Messwerte laden. Es gibt keinen Schreibzugriff und keine Veränderung des Tagesziels.
6. Erinnerungen, App-Neustart, Tageswechsel, Live-Aktivität und vollständiges Löschen bei laufender Suche prüfen. Alle Tabs erneut öffnen. Keine alten Antworten oder Notizen dürfen auftauchen.
7. App Attest im vorgesehenen TestFlight-Build mit einem echten iPhone prüfen. In der Store-Testumgebung Kauf, ausstehenden Kauf, Ablehnung, spätes Freischalten, Wiederherstellen, Ablauf, Erstattung und Gerätewechsel testen. Vor einer Einreichung die Angaben zur Datennutzung, Altersfreigabe und den Leistungsumfang prüfen.

## Betrieb und Kosten der KI

Die lokale Worker-Konfiguration setzt 21 USD im Berliner Kalendermonat an. Pro Abonnement sind täglich zehn Foto- bzw. Etikettanfragen, zehn Schätzungen und drei Rezeptanfragen konfiguriert. Gratis gibt es einmalig zehn Aktionen pro Installation. Das Rezeptlimit ohne Abo beträgt höchstens fünf Anfragen pro Tag. Netzwerkgrenzen und das gemeinsame Budget gelten zusätzlich.

- Vor dem Aufruf reserviert der Worker den geschätzten Betrag für einen Timeout und gleicht ihn nach der Antwort mit dem Verbrauch ab. Die Schätzung kann vom tatsächlichen Rechnungsbetrag abweichen. Ein endgültig abgebrochener Worker kann eine Reservierung bis zum Monatswechsel stehen lassen.
- Bei 75 Prozent gibt der Worker eine Warnung im Protokoll aus. Vor einem Abo-Start die Benachrichtigung für den Betrieb einrichten, laufende Kosten mit der Anbieterabrechnung vergleichen und das Budget gegen die erwartete Nutzung kalkulieren.
- Ab 80 Prozent des gemeinsamen Budgets werden neue Anfragen ohne Pro abgewiesen. Damit bleiben beim aktuellen Ansatz bis zu 4,20 USD für Pro reserviert. Diese Aufteilung ist eine lokale Voreinstellung. Sie garantiert keine Verfügbarkeit für beliebig viele Abos.
- Bei Erschöpfung liefert der Server `budget_exhausted`. Ausgaben und offene Reservierungen prüfen, den Status kommunizieren und vor weiteren Verkäufen die Tragfähigkeit der Limits prüfen. Eine Budgeterhöhung erfordert eine bewusste Kostenentscheidung. Die lokale Tagebuchfunktion bleibt verfügbar.
