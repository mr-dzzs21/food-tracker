# KI-Foto

Mit KI-Foto fotografiert man sein Essen. Eine KI schlägt vor, was auf dem Teller ist und wie viel. Der Nutzer
prüft und ändert alles, erst dann wird etwas eingetragen.

Woher die Nährwerte kommen („Beides“, entschieden am 01.12.2026):
- **Einzelne Lebensmittel** (Pommes frites, Gewürzgurke, Wasser …) sucht die App in ihren eigenen Listen
  (erst einfache Lebensmittel, dann BLS) und nimmt deren geprüfte Werte.
- **Gerichte**, die keine Liste kennt (z. B. „Chicken-Burger“), kommen als ein Eintrag mit den Nährwerten, die
  die KI schätzt, deutlich markiert als **„KI-Schätzung“**. Kennt die einfache Liste das Gericht, nimmt die App
  deren Werte; auf dem Prüf-Bildschirm kann man dann zur KI-Schätzung wechseln („KI-Schätzung verwenden“).
- Zeigt ein Foto mehrere Teller, zählt die KI **alles** auf dem Foto (man fotografiert sein eigenes Essen).

| Phase | Inhalt | Stand |
|---|---|---|
| 1 | App-Seite mit **Test-KI**: Foto-Knopf, Einwilligung, Foto ohne Metadaten, Ergebnis prüfen und eintragen | fertig |
| 2 | Modell-Test mit ca. 20 eigenen Fotos (Genauigkeit, echte Kosten) | offen |
| 3 | Server (Cloudflare Worker, Ordner `server/`) mit API-Schlüssel, Limits, Budget + App-Anbindung | gebaut und getestet, noch nicht online (Konten fehlen); App Attest / Play Integrity offen |
| 4 | Datenschutzerklärung, Store-Angaben, Release | offen |

Entscheidungen: Modell **Claude Sonnet 5.5** (`claude-sonnet-5-5`), **5 Fotos pro Nutzer und Tag**,
**20 € Budget pro Monat**. Limit und Budget prüft der Server (`server/`, Anleitung in `server/README.md`); die
App zeigt die passenden Meldungen.

## Mit dem echten Server bauen

Sobald der Server läuft (Schritte in `server/README.md`), kennt man seine Adresse, z. B.
`https://food-tracker-meal-ai.<name>.workers.dev`:

```bash
flutter build ios --release \
  --dart-define=MEAL_AI=server \
  --dart-define=MEAL_AI_URL=https://food-tracker-meal-ai.<name>.workers.dev
# optional, wenn auf dem Server APP_KEY gesetzt ist:
#   --dart-define=MEAL_AI_KEY=<derselbe Wert>
```

Ohne gültige `https://`-Adresse hat die App keine KI und zeigt keinen Foto-Knopf.

## Ausprobieren (Test-KI)

Die Test-KI sendet nichts. Sie wartet 1,5 Sekunden und schlägt immer dasselbe vor (Spaghetti Bolognese 350 g,
Parmesan 10 g, Wasser 250 ml). Alle Bildschirme zeigen dann „Test-KI“.

```bash
# iPhone per Kabel anschließen, dann im Projektordner:
flutter run --release --dart-define=MEAL_AI=demo
```

Ohne `--dart-define=MEAL_AI=demo` (also im normalen Build) gibt es **keinen Foto-Knopf**. Warum nicht ein Knopf,
der zu „kommt bald“ führt? Ein Knopf, der nicht funktioniert, wirkt kaputt, und Apple lehnt Apps mit
Platzhalter-Funktionen ab (App Review 2.1 „App Completeness“). Die Seite selbst (nur per direktem Link
erreichbar) sagt in diesem Fall „KI-Foto gibt es in dieser Version noch nicht“. Den Knopf trotzdem zu zeigen
wäre eine Zeile in `add_food_page.dart` (`photoAvailable`).

## So ist die App-Seite gebaut

Alles in `lib/features/photo/`:

| Datei | Aufgabe |
|---|---|
| `meal_recognition.dart` | Ergebnis (`MealRecognition`, `RecognizedFood`) und alle Fehler (`MealPhotoFailure` + deutsche/englische Meldung) |
| `meal_recognizer.dart` | Die Naht: `MealRecognizer` mit `recognize(jpeg, languageCode:)`; `NotConfiguredMealRecognizer` (normaler Build), `DemoMealRecognizer` (Test-KI); `mealRecognizerProvider` |
| `meal_photo.dart` | Foto aufnehmen/auswählen (`MealPhotoPicker`, image_picker) und `prepareMealPhoto` (Metadaten entfernen) |
| `food_choice.dart` | Vorschlag → Lebensmittel der App: erst einfache Lebensmittel, dann BLS (`matchRecognizedFood`) |
| `meal_photo_page.dart` | Der Ablauf: Einwilligung → Foto → Auswertung → Prüfen (oder Fehler) |
| `photo_consent_page.dart` | Einwilligungs-Seite (auch aus dem Profil) |
| `widgets/photo_review.dart` | Prüf-Bildschirm: Zeilen ändern, entfernen, ergänzen, „X Einträge hinzufügen“ |
| `widgets/food_choice_sheet.dart` | Suche für „Anderes Lebensmittel wählen“ (nur auf dem Gerät, ohne Online-Suche) |

Route: `/today/add/:day/:mealId/photo` (`Routes.addFoodPhoto`). Tag und Mahlzeit kommen von der
Hinzufügen-Seite. Nach dem Eintragen geht es zurück zu „Heute“ mit SnackBar.

Der echte Weg ist `server_meal_recognizer.dart` (`ServerMealRecognizer`, HTTP wie unten), gewählt mit
`MEAL_AI=server` in `mealRecognizerProvider`. Die Install-ID (zufällige UUID) erzeugt `MealAiInstallId` beim
ersten KI-Foto. KI-Schätzungen werden als Lebensmittel mit `FoodSource.aiEstimate` gespeichert; die Bewertung
(Ampel) zeigt für sie keine Ampel, weil es nur Schätzungen sind.

## Datenschutz

**Was gesendet wird:** nur das Foto, höchstens 1024 Pixel an der langen Seite, JPEG-Qualität 80, ohne
Metadaten. Keine Tagebuch-Daten, keine Ziele, kein Konto.

**Ortsdaten (GPS) entfernen – geprüft im Quellcode von image_picker (Version 1.2.4):**

- iOS (`image_picker_ios` 0.8.13+16, `ImagePickerPhotoAssetUtil.swift`): Beim Verkleinern werden **alle**
  Metadaten des Originals in die neue Datei kopiert, also auch der GPS-Block.
- Android (`image_picker_android` 0.8.13+25, `ExifDataCopier.java`): kopiert eine Liste von EXIF-Feldern,
  darin **alle GPS-Felder** und die Drehung.

Deshalb dekodiert `prepareMealPhoto` jedes Foto (in einem Hintergrund-Isolate, Paket `image`), dreht es aufrecht
(die Drehung steckt sonst nur in den Metadaten), verkleinert es falls nötig und kodiert es neu – nur aus den
Pixeln. Dabei fällt alles andere weg: EXIF, GPS, XMP, Kommentare, Farbprofil. Der Test
`test/features/photo/meal_photo_test.dart` baut ein Foto mit GPS, Kameramodell und XMP-Block und prüft, dass
danach nur noch der JFIF-Kopf übrig ist. Die Kopie, die image_picker im Temp-Ordner ablegt, wird gelöscht.

**iOS-Berechtigungen (`ios/Runner/Info.plist`):** `NSCameraUsageDescription` nennt jetzt Barcodes *und*
Essensfotos. `NSPhotoLibraryUsageDescription` ist neu: Die App nutzt den Foto-Picker (PHPicker) mit
`requestFullMetadata: false`, dann fragt iOS **nicht** nach Zugriff. Die README von image_picker sagt aber, dass
der Eintrag laut App-Store-Regeln trotzdem nötig ist (das Plugin enthält Fotomediathek-Code).
**Android:** keine neuen Berechtigungen. Kamera über die System-Kamera-App; weil `mobile_scanner` schon
`CAMERA` anmeldet, fragt image_picker selbst nach der Kamera-Erlaubnis. Fotos über den System-Picker.

## Einwilligung (Apple 5.1.2(i))

Seit 13.11.2025 muss eine App offenlegen und um Erlaubnis fragen, bevor sie persönliche Daten an eine
Drittanbieter-KI schickt. Ein Satz in der Datenschutzerklärung reicht nicht.

- Vor dem **ersten** Foto kommt eine ganze Seite: was gesendet wird, an wen (Server der App → Claude von
  Anthropic), was nicht gesendet wird, dass es Schätzungen sind, wie man widerruft. Knöpfe „Erlauben“ und
  „Nicht jetzt“. Ohne „Erlauben“ startet nichts.
- Gespeichert wird die **Version** des Textes (`meal_ai_consent_version`, aktuell 1, `mealAiConsentVersion` in
  `settings_repository.dart`). Ändert sich der Text wesentlich (z. B. andere KI-Firma, Speicherdauer), Version
  erhöhen: Dann sehen alle die Seite noch einmal.
- Widerruf: Profil → „KI-Foto erlaubt“ (Schalter). Aus = sofort, ohne Rückfrage. „Alle Daten löschen“ löscht
  die Erlaubnis auch.

## Server-Vertrag (für Phase 3)

Der API-Schlüssel liegt **nur auf dem Server**, nie in der App.

### Anfrage

```
POST https://<worker>/v1/meal-recognition
Content-Type: image/jpeg            ← Body: das JPEG selbst (max. 1 MB), kein multipart
Accept-Language: de                 ← Sprache der Namen (de oder en)
X-App-Version: 0.2.0+3
X-Platform: ios | android
X-Install-Id: <zufällige UUID, beim ersten KI-Foto erzeugt, nur lokal gespeichert>
X-App-Key: <optional, nur wenn auf dem Server APP_KEY gesetzt ist>
X-Attestation: <Apple App Attest Assertion bzw. Play-Integrity-Token>   ← Platzhalter, noch nicht gebaut
```

Die Install-ID ist mit nichts verknüpft (kein Konto). Sie dient nur zum Zählen des Tageslimits und wird bei
„Alle Daten löschen“ neu erzeugt. App Attest braucht vorher einen Einmal-Wert vom Server
(z. B. `GET /v1/attest/challenge`), das wird in Phase 3 festgelegt.

### Antwort 200

```json
{
  "items": [
    {
      "name": "Spaghetti Bolognese",
      "grams": 350,
      "min_grams": 300,
      "max_grams": 400,
      "confidence": "medium",
      "is_liquid": false,
      "kind": "dish",
      "per_100": { "kcal": 160, "protein": 7.5, "carbs": 18, "sugar": 3, "fat": 6, "salt": 0.9 }
    }
  ],
  "remaining_today": 4
}
```

- `name`: kurz und allgemein, in der Sprache aus `Accept-Language` („Parmesan“, nicht „Parmigiano Reggiano DOP
  gerieben“), damit die App ihn in ihren Listen findet.
- `grams`, `min_grams`, `max_grams`: Zahlen, bei Getränken ml. `confidence`: `low` | `medium` | `high`.
- `kind`: `food` (ein einzelnes Lebensmittel oder Getränk, auch Beilagen wie Pommes) oder `dish` (ein
  zusammengesetztes Gericht, das man als eins einträgt: Burger, Pizza, Lasagne, Döner).
- `per_100`: Schätzung der KI pro 100 g (bei Getränken 100 ml): kcal, Eiweiß, Kohlenhydrate, Zucker, Fett,
  Salz. Immer dabei; die App nutzt sie nur, wenn ihre Listen nichts Passendes haben (siehe oben).
- Kein Essen auf dem Foto → 422 `not_food` (nie eine leere Liste).

### Fehler

Body immer: `{"error": {"code": "<code>", "message": "<für Logs>"}}`. Die App entscheidet nach `code`.

| HTTP | `code` | App zeigt |
|---|---|---|
| 400 | `bad_request` (kein/kaputtes JPEG) | „Dieses Foto können wir nicht lesen …“ |
| 401 | `attestation_failed` | „Bei der Auswertung ist etwas schiefgelaufen …“ |
| 402 | `budget_exhausted` | „KI-Foto ist diesen Monat nicht mehr verfügbar.“ |
| 413 | `too_large` | „Dieses Foto können wir nicht lesen …“ |
| 422 | `not_food` oder `refused` (Claude lehnt ab) | „Auf diesem Foto haben wir kein Essen erkannt …“ |
| 429 | `daily_limit` (+ `"limit": 5`) | „Du hast heute schon 5 Fotos auswerten lassen. Morgen geht's weiter.“ |
| 429 | `ip_limit` (zu viele Fotos aus einem Netz, Standard 30 am Tag) | wie `daily_limit` |
| 503 | `unavailable` (Anthropic überlastet) | „Bei der Auswertung ist etwas schiefgelaufen …“ + Nochmal versuchen |
| 504 | `upstream_timeout` | „Die Auswertung hat zu lange gedauert …“ + Nochmal versuchen |
| sonst 5xx | `server_error` | wie 503 |
| — | kein Netz | „Du bist offline. Für KI-Foto brauchst du Internet.“ |

Fehlgeschlagene Anfragen zählen **nicht** zum Tageslimit.

### Zeiten

- App → Server: 10 s für den Verbindungsaufbau, **30 s** insgesamt, dann „zu lange gedauert“. Kein
  automatischer Neuversuch, nur der Knopf „Nochmal versuchen“.
- Server → Anthropic: höchstens 25 s, höchstens 1 Neuversuch innerhalb dieser Zeit, sonst 504.

### Was der Server mit Claude macht

- **Messages API** (`POST /v1/messages`), Modell `claude-sonnet-5-5`, Bild als Inhaltsblock
  `{"type": "image", "source": {"type": "base64", "media_type": "image/jpeg", "data": …}}` vor der Anweisung.
- **Structured Outputs**: `output_config: {format: {type: "json_schema", schema: …}}` mit genau dem Schema von
  `items` oben (jedes Objekt `additionalProperties: false`, alle Felder `required`; Zahlen-Grenzen wie
  `minimum` kann das Schema nicht, die prüft der Server selbst). **Kein** erzwungenes `tool_choice` (gibt bei
  Sonnet 5.5 einen Fehler 400), kein Assistant-Prefill, kein `temperature`.
- `stop_reason` prüfen, bevor man den Inhalt liest: `"refusal"` → 422 `refused`; `"max_tokens"` → 5xx.
- `output_config.effort` im Modell-Test (Phase 2) messen, mit `low` anfangen (Standard bei Sonnet 5.5 ist
  `high`, das kostet mehr Denk-Token). `max_tokens` großzügig setzen (Denken zählt mit).
- Serverseitiger Fallback bei Ablehnung ist eingebaut (`fallbacks: "default"`, Beta-Header
  `server-side-fallback-2026-07-01`): lehnen Claudes Sicherheitsfilter ein Foto ab, versucht Anthropic es im
  selben Aufruf mit dem empfohlenen Ersatzmodell. Bei Essensfotos kommt das praktisch nie vor.
- Denken: Bei Sonnet 5.5 lässt sich Denken nicht einfach abschalten. Der Server lässt es adaptiv (kurz, mit
  `effort: low`); `THINKING=between_tools` in `server/wrangler.jsonc` schaltet es ganz ab.
- Umgesetzt in `server/src/claude.ts` (Anweisung, Schema, Prüfung der Antwort) und `server/src/index.ts`.
- Die Anweisung (System-Prompt) bleibt immer gleich, damit Prompt-Caching greifen kann.
- Der Server **speichert keine Fotos** und loggt nur Zähler (Install-ID gehasht, Datum, Kosten). Im
  Anthropic-Konto zusätzlich ein Ausgabenlimit setzen.

Kosten (Preise 11/2026: 2 $ / 10 $ pro Million Token Ein-/Ausgabe): ein Foto mit 1024 px sind gut 1.000
Eingabe-Token, mit Anweisung etwa 1.500; die Antwort mit kurzem Denken einige hundert Token. Das ergibt etwa
0,8–1,8 Cent pro Foto, also grob 1.100–2.500 Fotos für 20 €. Die echten Kosten stehen nach jedem Foto im Log
des Servers (`cost_usd`), und der Server zählt sie gegen das Monatsbudget.

## Noch offen

- Phase 2–4 (siehe oben); Datenschutzerklärung mit Firmensitz von Anthropic, Speicherdauer und Server-Standort.
  Danach den Einwilligungstext prüfen und ggf. `mealAiConsentVersion` erhöhen.
- Android: Wird die App beim Fotografieren wegen Speichermangel beendet, ist das Foto weg
  (`retrieveLostData` von image_picker ist nicht eingebaut) – man fotografiert dann einfach noch einmal.
- Nicht auf einem echten Gerät getestet (nur Widget- und Unit-Tests).
