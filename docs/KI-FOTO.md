# KI-Foto

Mit KI-Foto fotografiert man sein Essen. Eine KI schlägt vor, was auf dem Teller ist und wie viel. Der Nutzer
prüft und ändert alles, erst dann wird etwas eingetragen.

Die App vergleicht vollständige Namen und geprüfte Synonyme mit den Katalogen. Einheit und
Zubereitungszustand müssen passen. Weicht die Energie um mehr als 25 Prozent vom Modellwert ab
oder bleiben mehrere Kandidaten, folgt eine gekennzeichnete **KI-Schätzung**, sofern sie Kalorien
enthält. Andernfalls muss der Nutzer ein Lebensmittel auswählen oder die Zeile entfernen. Unsichere
Treffer werden einzeln bestätigt. Erst der letzte Schritt schreibt die Einträge ins Tagebuch.

- Zeigt ein Foto mehrere Teller, zählt die KI **alles** auf dem Foto (man fotografiert sein eigenes Essen).

| Phase | Inhalt | Stand |
|---|---|---|
| 1 | App-Seite mit **Test-KI**: Foto-Knopf, Einwilligung, Foto ohne Metadaten, Ergebnis prüfen und eintragen | fertig |
| 2 | Modell-Test mit ca. 20 eigenen Fotos (Genauigkeit, echte Kosten) | offen |
| 3 | Server (Cloudflare Worker, Ordner `server/`) mit API-Schlüssel, Limits, Budget + App-Anbindung | gebaut und getestet, noch nicht online (Konten fehlen); App Attest / Play Integrity offen |
| 4 | Datenschutzerklärung, Store-Angaben, Release | offen |

Entscheidungen: Modell **Claude Haiku 5.5** (`claude-haiku-5-5`, seit 16.12.2026; vorher Claude Sonnet 5.5 zum
20-fachen Preis), **5 Fotos pro Nutzer und Tag**,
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
flutter run --debug --dart-define=MEAL_AI=demo
```

Im Standard-Build ist die KI aus. Im Release ist die Demo deaktiviert. Für den Servermodus
braucht die App iOS und eine gültige HTTPS-Adresse. Details stehen in der [Freigabeprüfung](RELEASE-CHECK.md).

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
| `widgets/photo_steps.dart` | Gemeinsame Schritte von KI-Foto und Etikett: Foto wählen, Warten, Fehler |
| `label_reader.dart` | „Foto vom Etikett“: `LabelReader` (Server, Test-KI, keine KI) und `parseLabelResponse` |
| `label_photo_page.dart` | Etikett-Ablauf: Einwilligung → Foto → KI liest → ausgefülltes Formular (`FoodFormPage(fromLabel:)`) |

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

- Vor dem **ersten** Foto kommt eine ganze Seite: was gesendet wird, an wen („KI-Server
  dieser App“, dort die KI eines externen Anbieters; den Namen nennt die App bewusst nicht), was nicht gesendet wird, dass es Schätzungen sind, wie man widerruft. Knöpfe „Erlauben“ und
  „Nicht jetzt“. Ohne „Erlauben“ startet nichts.
- Gespeichert wird die **Version** des Textes (`meal_ai_consent_version`, aktuell 2 = gilt für alle KI-Funktionen: Foto, Etikett, „Mit KI schätzen“, Rezepte; `ensureAiConsent` in `lib/features/photo/ai_consent.dart`; `mealAiConsentVersion` in
  `settings_repository.dart`). Ändert sich der Text wesentlich (z. B. andere KI-Firma, Speicherdauer), Version
  erhöhen: Dann sehen alle die Seite noch einmal.
- Widerruf: Profil → „KI-Funktionen erlaubt“ (Schalter). Aus = sofort, ohne Rückfrage. „Alle Daten löschen“ löscht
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
X-Attest-Key: <App-Attest-Schlüssel-ID, base64>            ← nur iOS, siehe „App Attest“
X-Attest-Assertion: <Unterschrift dieser Anfrage, base64>
```

Die Install-ID ist mit nichts verknüpft (kein Konto). Sie dient nur zum Zählen des Tageslimits und wird bei
„Alle Daten löschen“ neu erzeugt.

### App Attest (iOS)

Beweist dem Server, dass die Anfrage von dieser App auf einem echten iPhone kommt (Apple DeviceCheck,
Prüfung in `server/src/attest.ts`). Gilt für alle KI-Adressen.

1. Einmal je Installation: `POST /v1/attest/challenge` (nur `X-Install-Id`, kein Body) → `{"challenge": "…"}`,
   5 Minuten gültig, nur für diese Install-ID. Die App erzeugt einen Schlüssel (`generateKey`) und lässt ihn
   von Apple bestätigen: `attestKey(keyId, SHA-256(UTF-8 der Challenge))`.
2. `POST /v1/attest/register` mit `{"keyId": "<base64>", "attestation": "<base64>", "challenge": "…"}` → 200
   `{"ok": true}` oder 401 `attestation_failed` mit `reason` (`challenge`, `nonce`, `chain`, `key_taken`, …).
3. Jede KI-Anfrage: `generateAssertion(keyId, SHA-256(clientData))` mit
   `clientData = "<Pfad>\n<Install-ID klein>\n" + Body` (Bytes), z. B. `/v1/food-estimate\n0f8f…\n{"query":"…"}`.
   Header `X-Attest-Key` + `X-Attest-Assertion`. Der Zähler muss steigen, dieselbe Unterschrift gilt nur einmal.

`ATTEST_MODE` in `wrangler.jsonc`: `off` (nichts prüfen), `report` (prüfen, nur im Log als `attest` vermerken),
`require` (ohne gültige Unterschrift 401 `attestation_failed` mit `reason`: `missing`, `unknown_key` = neu
registrieren, `invalid` = z. B. zwei Anfragen überkreuzt → einmal neu unterschreiben). Gespeichert werden je
Schlüssel: öffentlicher Schlüssel, Zähler, gehashte Install-ID; gelöscht 180 Tage nach der letzten Nutzung.
Seit 2026-12-12 `require` (ein echtes iPhone war vorher in `report` „ok“). Simulator und Android (Play Integrity
fehlt noch) bekommen damit keine KI-Antworten.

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
      "per_100": { "kcal": 160, "protein": 7.5, "carbs": 18, "sugar": 3, "fat": 6, "salt": 0.9 },
      "x": 0.48,
      "y": 0.55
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
- `x`, `y`: wo das Lebensmittel auf dem Foto liegt (Mitte, 0–1 von links und von oben), für ein Schild auf dem
  Essen. Nur ungefähr; fehlt, wenn die KI keine brauchbare Stelle nannte (die App zeigt dann kein Schild).
  Der Server fragt die KI nach Pixeln (damit trifft sie genauer, so die Anthropic-Doku) und rechnet sie um.
- Jeder Teller, Korb oder Becher bekommt eigene Einträge (höchstens 20), damit man löschen kann, was jemand
  anderes gegessen hat; Soßen zählen auch im Tütchen (seit 23.12.2026). Foto-Test alt gegen neu (Haiku 5.5
  `medium`, 24 Nutrition5k-Teller je 2 ×, 8 Tischfotos): Kalorien gleich gut (Fehler im Schnitt 41,5 % statt
  40,3 %, Unterschied 1,3 ± 2,4 Punkte), Schilder sitzen deutlich besser, Hinteres und Soßen werden öfter
  gefunden. „Achte auf kleine Sachen“ in der Anweisung ließ die KI Kleinkram erfinden – nicht wieder einbauen.
- Kein Essen auf dem Foto → 422 `not_food` (nie eine leere Liste).

### Fehler

Body immer: `{"error": {"code": "<code>", "message": "<für Logs>"}}`. Die App entscheidet nach `code`.

| HTTP | `code` | App zeigt |
|---|---|---|
| 400 | `bad_request` (kein/kaputtes JPEG) | „Dieses Foto können wir nicht lesen …“ |
| 401 | `attestation_failed` | „Bei der Auswertung ist etwas schiefgelaufen …“ |
| 402 | `budget_exhausted` | „KI-Foto ist diesen Monat nicht mehr verfügbar.“ |
| 402 | `pro_required` (10 Gratis-KI-Aktionen aufgebraucht, kein Abo) | „Deine Gratis-KI-Aktionen sind aufgebraucht …“ + „Mealtrack AI Pro holen“ |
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

- **Messages API** (`POST /v1/messages`), Modell `claude-haiku-5-5`, Bild als Inhaltsblock
  `{"type": "image", "source": {"type": "base64", "media_type": "image/jpeg", "data": …}}` vor der Anweisung.
- **Structured Outputs**: `output_config: {format: {type: "json_schema", schema: …}}` mit genau dem Schema von
  `items` oben (jedes Objekt `additionalProperties: false`, alle Felder `required`; Zahlen-Grenzen wie
  `minimum` kann das Schema nicht, die prüft der Server selbst). Kein erzwungenes `tool_choice`, kein
  Assistant-Prefill, kein `temperature` (gibt bei Haiku 5.5 einen Fehler 400).
- `stop_reason` prüfen, bevor man den Inhalt liest: `"refusal"` → 422 `refused`; `"max_tokens"` → 5xx.
- `output_config.effort`: `medium` (seit 16.12.2026; Foto-Test mit 20 Nutrition5k-Gerichten: Kalorien-Fehler
  im Schnitt 36 % statt 41 % mit `low`, Median 21 %; Sonnet 5.5 `low` 32 %, Median 24 %; Kosten 0,07 statt
  0,05 Cent pro Foto, Sonnet 0,71 Cent).
  `max_tokens` großzügig setzen (Denken zählt mit).
- Kein serverseitiger Fallback bei Ablehnung: Haiku 5.5 hat keinen. Lehnen Claudes Sicherheitsfilter ein Foto
  ab, bekommt die App 422 `refused`. Bei Essensfotos kommt das praktisch nie vor.
- Denken: Der Server lässt es adaptiv (mit `effort: medium`); `THINKING=disabled` in
  `server/wrangler.jsonc` schaltet es ganz ab (nur bis `EFFORT=high`).
- Umgesetzt in `server/src/claude.ts` (Anweisung, Schema, Prüfung der Antwort) und `server/src/index.ts`.
- Die Anweisung (System-Prompt) bleibt immer gleich, damit Prompt-Caching greifen kann.
- Der Server **speichert keine Fotos** und loggt nur Zähler (Install-ID gehasht, Datum, Kosten). Im
  Anthropic-Konto zusätzlich ein Ausgabenlimit setzen.

Kosten (Haiku 5.5, Preise 12/2026: 0,10 $ / 0,50 $ pro Million Token Ein-/Ausgabe): ein Foto mit 1024 px sind
gut 1.000 Eingabe-Token, mit Anweisung etwa 1.500; die Antwort mit kurzem Denken einige hundert Token. Das ergibt
etwa 0,04–0,09 Cent pro Foto (mit Sonnet 5.5 waren es 0,8–1,8 Cent). Die echten Kosten stehen nach jedem Foto im Log
des Servers (`cost_usd`), und der Server zählt sie gegen das Monatsbudget.

## KI-Schätzung per Suchbegriff („Mit KI schätzen“)

Open Food Facts kennt kaum Backwaren und lose Ware („Börekstange“ findet 1 Produkt). Ist die Suche dünn, kann
man „Mit KI schätzen“ tippen: Der Server fragt Claude nach typischen Varianten genau dieses Lebensmittels mit
geschätzten Nährwerten. Die App markiert sie deutlich als **„KI-Schätzung“**. Gleiches Modell, gleiche
Einstellungen (`EFFORT`, `THINKING`) und gleiches Monatsbudget wie KI-Foto, aber ein **eigenes Tageslimit**.

### Anfrage

```
POST https://<worker>/v1/food-estimate
Content-Type: application/json
Accept-Language: de                 ← Sprache der Namen (de oder en)
X-App-Version: 0.2.0+3
X-Platform: ios | android
X-Install-Id: <dieselbe UUID wie bei KI-Foto, Pflicht>
X-App-Key: <optional, nur wenn auf dem Server APP_KEY gesetzt ist>

{"query": "Börekstange"}
```

- Der Server normalisiert den Suchbegriff: Unicode NFC, Leerzeichen am Rand weg, mehrere Leerzeichen
  (auch Tab, Zeilenumbruch) werden eins.
- Erlaubt danach: **2–60 Zeichen** (gezählt als Unicode-Codepunkte, „ö“ = 1), keine Steuerzeichen. Sonst
  400 `bad_request`. Ebenso 400: kein JSON, kein Objekt, `query` fehlt oder ist kein Text, falsches
  `Content-Type`, kein gültiges UTF-8.
- Body größer als **2 KB** → 413 `too_large`.

### Antwort 200

```json
{
  "foods": [
    {
      "name": "Börekstange mit Käse",
      "portion_name": "1 Stück",
      "grams": 90,
      "is_liquid": false,
      "per_100": { "kcal": 280, "protein": 9.0, "carbs": 27.0, "sugar": 2.0, "fat": 15.0, "salt": 1.1 }
    }
  ],
  "cached": false,
  "remaining_today": 19
}
```

- `foods`: 1–6 Einträge. Der **erste** ist die einfache, typischste Form genau des Suchbegriffs; weitere nur
  echte, übliche Varianten (Füllung, Größe, Zubereitung). Allgemeine Namen ohne Supermarkt-Marken, in der
  Sprache aus `Accept-Language`. Ausnahme **Restaurant-Ketten** (McDonald's, Burger King, KFC, Subway, Starbucks,
  Nordsee …): Nennt der Suchbegriff eine Kette oder eines ihrer Produkte, kommen deren Produkte, wie sie in
  Deutschland verkauft werden, mit der Kette in Klammern („Hamburger (McDonald's)“) und den Werten, die die Kette
  veröffentlicht, soweit Claude sie kennt; bei der Kette allein ihre beliebtesten Produkte (höchstens 6). Die App
  zeigt „Mit KI schätzen“ dann ganz oben („Etwas von McDonald's?“, `lib/features/estimate/restaurant_chains.dart`).
- `portion_name`: übliche Portion („1 Stück“, „1 Portion“, „1 Glas“); `grams`: Gewicht dieser Portion als
  ganze Zahl ≥ 1, bei Getränken ml (`is_liquid: true`). Hat Claude keine brauchbare Portionsgröße, kommt
  `"100 g"` bzw. `"100 ml"` mit `grams: 100`; fehlt nur der Name der Portion, `"1 Portion"` bzw. `"1 serving"`.
- `per_100`: dieselben sechs Felder wie bei KI-Foto, pro 100 g (bei Getränken 100 ml). Der Server begrenzt
  die Zahlen (kcal 0–900, Rest 0–100 g, Zucker höchstens so viel wie Kohlenhydrate) und rundet (kcal ganz,
  Salz 2 Stellen, sonst 1 Stelle).
- `cached: true`: Antwort aus dem Zwischenspeicher. Dann fehlt `remaining_today` – sie kostet nichts und
  zählt nicht aufs Tageslimit (funktioniert auch, wenn das Limit oder das Budget schon erreicht ist).

**Zwischenspeicher:** Gleicher Suchbegriff (nach dem Normalisieren, Groß-/Kleinschreibung egal) in derselben
Sprache → 30 Tage lang dieselbe Antwort. Gespeichert werden nur erfolgreiche Antworten (nicht `not_food`,
nicht Fehler), ohne Install-ID und ohne IP-Adresse, im Durable Object des Servers (`server/src/limits.ts`).

### Fehler

Gleicher Body wie bei KI-Foto: `{"error": {"code": "<code>", "message": "<für Logs>"}}`.

| HTTP | `code` | Bedeutung |
|---|---|---|
| 400 | `bad_request` | Suchbegriff fehlt/ungültig (siehe oben), Install-ID keine UUID |
| 401 | `attestation_failed` | `X-App-Key` fehlt oder falsch, oder App Attest fehlt/falsch (`reason`, siehe „App Attest“) |
| 402 | `budget_exhausted` | Monatsbudget (gemeinsam mit KI-Foto) aufgebraucht, oder Ausgabenlimit bei Anthropic |
| 404 / 405 | `not_found` / `method_not_allowed` | falsche Adresse / nicht POST |
| 413 | `too_large` | Body größer als 2 KB |
| 422 | `not_food` | Der Suchbegriff ist nichts zum Essen oder Trinken |
| 422 | `refused` | Claude lehnt ab |
| 429 | `daily_limit` (+ `"limit": 20`) | 20 KI-Schätzungen pro Installation und Tag erreicht |
| 429 | `ip_limit` | zu viele Schätzungen aus einem Netz (Standard 60 am Tag) |
| 503 | `unavailable` | Anthropic überlastet oder nicht erreichbar |
| 504 | `upstream_timeout` | Claude hat nicht innerhalb von 25 s geantwortet |
| 500 / 502 | `server_error` | Fehler auf dem Server; 502 „Unusable answer“, wenn Claudes Antwort nicht brauchbar war |

**Was zählt:** Hat Claude geantwortet, zählt die Schätzung aufs Tageslimit und kostet Geld – auch bei
`not_food`, `refused` und 502. Fehler davor (400, 413, 429, 402) und ohne Antwort (503, 504) zählen nicht.
Fotos und Schätzungen haben getrennte Zähler: Fünf Fotos am Tag nehmen keine Schätzung weg und umgekehrt.

### Was der Server mit Claude macht

- Gleiches Modell (`claude-haiku-5-5`) und gleiche `effort`-/Denk-Einstellung wie bei KI-Foto; `max_tokens` 2.048; Structured Outputs mit `is_food` + `foods`.
- Feste Anweisung (System-Prompt, englisch, `ESTIMATE_SYSTEM_PROMPT` in `server/src/claude.ts`): Lebensmittel,
  wie man sie in Deutschland kauft oder isst (Bäckerei, Supermarkt, Imbiss, Restaurant-Kette, selbst gekocht);
  allgemeine Namen ohne Supermarkt-Marken, Ketten mit Namen in Klammern; erster Eintrag = einfache Form genau des Suchbegriffs; weitere nur echte Varianten; realistische
  Portion; Nährwerte in sich stimmig (kcal ≈ 4 × Eiweiß + 4 × Kohlenhydrate + 9 × Fett, ± 15 %, Alkohol 7 kcal/g).
- Der Suchbegriff steht nur in der Nutzer-Nachricht, als JSON-Text (`Search term: "Börekstange"`), damit er
  nicht als Anweisung gelesen wird.
- Kosten: ein neuer Suchbegriff etwa 0,03–0,05 Cent; bei Zeitüberschreitung bucht der Server den schlimmsten
  Fall (gut 0,1 Cent) aufs Budget.

## Foto vom Etikett

Auf „Essen hinzufügen“ fotografiert man die **Nährwerttabelle** einer Packung. Der Server lässt Claude die
Werte ablesen, die App füllt damit das Formular „Manuell eingeben“ vor. Man prüft alles und speichert es als
eigenes Lebensmittel. Gleiches Modell, gleiche Einstellungen und gleiche Einwilligung wie KI-Foto. Ein
Etikett-Foto **zählt wie ein Essensfoto**: dieselben 5 Fotos am Tag, dasselbe IP-Limit, dasselbe Budget.

### Anfrage

Wie bei KI-Foto (gleiche Header, JPEG höchstens 1 MB, gleiche Vorbereitung ohne Metadaten), nur die Adresse
ist anders:

```
POST https://<worker>/v1/label-reading
Content-Type: image/jpeg
```

### Antwort 200

```json
{
  "label": {
    "name": "Schoko-Hafer-Riegel",
    "brand": "Beispielmarke",
    "is_liquid": false,
    "per_100": {
      "kcal": 432, "fat": 17, "saturated_fat": 6.8, "carbs": 58, "sugar": 27,
      "fibre": null, "protein": 7.9, "salt": 0.43
    },
    "portion_grams": 25,
    "portion_name": "1 Riegel"
  },
  "remaining_today": 4
}
```

- Werte **wie gedruckt**, pro 100 g (bei Getränken 100 ml, `is_liquid: true`). Steht nur „pro Portion“ und
  die Portionsgröße da, rechnet Claude auf 100 g um. kJ werden zu kcal, Natrium × 2,5 zu Salz.
- `null` heißt: nicht auf dem Foto lesbar. Die App lässt das Feld dann leer (nie 0).
- `kcal` ist immer da (ganze Zahl, 0–900); ohne lesbare Energie gibt es 422 `not_food`. Die übrigen Werte
  sind 0–100 g; Zucker höchstens so viel wie Kohlenhydrate, gesättigte Fettsäuren höchstens so viel wie Fett.
- `name`/`brand`: so gedruckt, sonst leerer Text. `portion_grams` ganze Zahl ≥ 1 oder `null`;
  `portion_name` in der Sprache aus `Accept-Language`, leer ohne Portion.

### Fehler

Wie bei KI-Foto. `422 not_food` heißt hier: keine Nährwerttabelle (oder keine Energie) auf dem Foto; die App
sagt das passend und bietet „Anderes Foto“ an. Was zählt, auch wie bei KI-Foto.

### Was der Server mit Claude macht

- Gleiches Modell, gleicher Fallback; `max_tokens` 2.048; Structured Outputs mit `is_label` und Zahlen, die
  `null` sein dürfen (`anyOf` number/null).
- Feste Anweisung (`LABEL_SYSTEM_PROMPT` in `server/src/claude.ts`): Zahlen wie gedruckt abschreiben, nichts
  schätzen, Fehlendes als `null`.

## Foto hinzufügen (Produkt ohne Foto)

Hat ein Markenprodukt bei Open Food Facts noch **kein Frontfoto**, steht auf seiner Produktseite „Foto
hinzufügen“. Man fotografiert die Vorderseite der Packung. Der Server holt Name, Marke und Menge des Barcodes
**selbst bei Open Food Facts** (nicht aus der App) und lässt Claude prüfen, ob das Foto **genau dieses
Produkt** zeigt: Marke und Sorte müssen stimmen (z. B. kein „More Protein“ bei „ESN Designer Whey“, keine
„Strawberry“-Dose bei „Stracciatella“). Nur dann lädt er es als Frontfoto zu Open Food Facts hoch.
Diyars Entscheidung 2026-12-12: Bilder dürfen nur das richtige Produkt zeigen; Fotos von Produkten, die schon
eins haben, nimmt die App nicht an.

- **Öffentlich:** Das Foto steht danach bei Open Food Facts für alle (Lizenz CC BY-SA). Die App sagt das vor
  dem ersten Foto (eigener Hinweis, zusätzlich zur KI-Einwilligung) und bittet, nur die Packung zu
  fotografieren. Zeigt das Foto ein Gesicht, lehnt Claude ab (`face`).
- **Konto:** ein eigenes Open-Food-Facts-Konto der App (Secrets `OFF_USER_ID`, `OFF_PASSWORD`, siehe
  `server/README.md`). Jede Installation schickt als `app_uuid` einen HMAC ihrer Install-ID mit: So kann
  Open Food Facts einen einzelnen Störer sperren, ohne die App zu sperren; zurückrechnen lässt er sich nicht.
- **Zählt wie ein Essensfoto** (gleiche Tagesgrenze, gleiches Budget), aber nur, wenn Claude gefragt wurde.

### Anfrage

Wie bei KI-Foto (gleiche Header, JPEG höchstens 1 MB), dazu der Barcode:

```
POST https://<worker>/v1/product-photo
Content-Type: image/jpeg
X-Barcode: 4250519665566
```

### Antwort 200

```json
{ "image_url": "https://images.openfoodfacts.org/images/products/425/051/966/5566/front_de.3.200.jpg",
  "remaining_today": 4 }
```

`image_url` ist das kleine Frontfoto (200 px) wie bei der normalen Produktabfrage, oder `null`, wenn Open
Food Facts es noch nicht liefert (dann erscheint es beim nächsten Laden des Produkts).

### Fehler

Zusätzlich zu den Fehlern von KI-Foto:

| HTTP | `code` | Bedeutung | App |
|---|---|---|---|
| 400 | `bad_request` | `X-Barcode` fehlt oder hat nicht 8–14 Ziffern | allgemeiner Fehler |
| 404 | `product_not_found` | Open Food Facts kennt den Barcode nicht | „Dieses Produkt gibt es bei Open Food Facts nicht.“ |
| 409 | `has_photo` | Das Produkt hat schon ein Frontfoto (`image_url` dabei) | übernimmt das Foto, „Es gibt schon ein Foto.“ |
| 422 | `wrong_product` | Anderes Produkt auf dem Foto; `seen`: was Claude auf der Packung liest | „Das ist nicht … (erkannt: …)“ + Anderes Foto |
| 422 | `not_package` | Keine lesbare Packungsvorderseite | „Packung gerade und hell fotografieren“ |
| 422 | `face` | Ein Gesicht ist zu sehen | „Nur die Packung fotografieren“ |
| 502 | `upload_failed` | Open Food Facts hat das Foto nicht angenommen | Nochmal versuchen |
| 503 | `unavailable` | Open Food Facts nicht erreichbar oder Konto nicht eingerichtet | Später nochmal |

### Was der Server mit Claude macht

- Gleiches Modell und gleicher Fallback; `max_tokens` 1.024; Structured Outputs `{verdict, seen}` mit
  `verdict` ∈ `match`, `other_product`, `no_package`, `face`.
- Feste Anweisung `PRODUCT_PHOTO_SYSTEM_PROMPT` (`server/src/claude.ts`): nur bei klarer Übereinstimmung
  von Marke und Sorte `match`; im Zweifel nicht. Die Produktdaten stehen im Nutzer-Teil und gelten nur als
  Daten zum Vergleichen.
- Open Food Facts (`server/src/off.ts`): Upload über `cgi/product_image_upload.pl` (`imagefield`
  `front_<Sprache des Produkts>`); das erste Foto eines Produkts wird automatisch Frontfoto, sonst wählt der
  Server es mit `cgi/product_image_crop.pl` aus.

## Rezepte

Der Tab **Rezepte** lässt Claude **3 Rezepte** ausdenken, die zum Rest des Tages passen: was vom Ziel (ohne
Ziel: von den Richtwerten 2.000 kcal / 50 g Eiweiß) noch offen ist, für welche Mahlzeit, und die Wünsche
(Vegetarisch, Schnell, Eiweißreich) plus eine freie Notiz („Ich hab noch Reis und Eier“). Nichts wird vor dem
Tippen auf „3 Rezepte vorschlagen“ gesendet. Ein Rezept ist **eine Portion**.

- **Ziel pro Rezept** (`lib/features/recipes/recipe_targets.dart`): Das Offene wird auf die gewählte Mahlzeit
  und die späteren sichtbaren Mahlzeiten ohne Einträge verteilt (Snacks zählen halb, Reihenfolge nach
  Startzeit). kcal auf 10 gerundet, 150–1.200 (Snack) bzw. 300–1.200; Eiweiß 0–80 g (0 = schon gedeckt).
- **Gekocht – eintragen:** Die App speichert das Rezept als eigenes Lebensmittel (Quelle KI-Schätzung,
  1 Portion = das ganze Rezept) und öffnet dessen Seite für die gewählte Mahlzeit; dort trägt man es ein.
- **Speichern:** Das Rezept landet lokal in der Tabelle `SavedRecipes` (Datenbank-Version 3) und steht unter
  „Gespeichert“. Öffnen kostet keine Anfrage. Die Vorschläge selbst leben nur bis zum App-Neustart.
- **Eigenes Limit:** 5 Anfragen am Tag pro Installation (`DAILY_RECIPES_PER_INSTALL`), 20 pro Netz
  (`DAILY_RECIPES_PER_IP`), getrennt von den Fotos und Schätzungen; das Monatsbudget ist dasselbe.

### Anfrage

Gleiche Header wie KI-Foto (ohne Bild), Body höchstens 2 KB:

```
POST https://<worker>/v1/recipe-ideas
Content-Type: application/json
```

```json
{
  "meal": "dinner",
  "kcal": 650,
  "protein": 40,
  "goal": "lose",
  "wishes": ["quick"],
  "note": "Reis und Eier"
}
```

- `meal`: `breakfast` | `lunch` | `dinner` | `snack` (eigene Mahlzeiten nach Uhrzeit zugeordnet).
- `kcal`: ganze Zahl 100–1.500; `protein`: ganze Zahl 0–200 (0 = kein Eiweißziel).
- `goal`: `lose` | `maintain` | `gain`. `wishes`: Teilmenge von `vegetarian`, `quick`, `high_protein`.
- `note`: höchstens 120 Zeichen, ohne Steuerzeichen; darf fehlen. Wird nie geloggt.

### Antwort 200

```json
{
  "recipes": [
    {
      "name": "Gemüse-Eier-Reis",
      "minutes": 20,
      "grams": 350,
      "ingredients": [{ "name": "Eier", "grams": 120, "measure": "2 Eier" }],
      "steps": ["Reis kochen.", "…"],
      "nutrients": { "kcal": 566, "protein": 22, "carbs": 64.2, "fat": 24.1 }
    }
  ],
  "remaining_today": 4,
  "limit_today": 5,
  "reset_at": "2028-09-01T22:00:00.000Z"
}
```

Der Server meldet die nächste Berliner Mitternacht in UTC. Bei einem Tages- oder Tarifwechsel blendet
die App den veralteten Zähler aus. Ohne `limit_today` nennt sie nur die bekannte Restmenge.

- Claude liefert pro Zutat Gramm und Werte pro 100 g; **der Server rechnet** daraus `grams` und `nutrients`
  der Portion (Werte begrenzt: kcal ≤ 900, Makros ≤ 100 pro 100 g; höchstens 15 Zutaten à 2.000 g,
  8 Schritte à 300 Zeichen, 240 Minuten). Die App zeigt die Werte als „KI-Schätzung“.
- Höchstens 3 Rezepte, Namen ohne Doppelte.

### Fehler

Wie bei KI-Foto, mit eigenen Texten. `400 bad_request`: Body kein gültiger Auftrag. `422 not_food` oder
`refused`: Es passt kein Rezept (z. B. die Notiz ist kein Essen). `429 daily_limit` (mit `limit` und `reset_at`) und
`ip_limit`: Limit erreicht, kein „Nochmal versuchen“. `502`: Claudes Antwort war unbrauchbar.

### Was der Server mit Claude macht

- Gleiches Modell und Fallback; `max_tokens` 6.144; Structured Outputs (`is_possible` + `recipes` mit
  `per_100` je Zutat).
- Feste Anweisung `RECIPE_SYSTEM_PROMPT` in `server/src/claude.ts`: Alltagsküche aus dem deutschen
  Supermarkt, drei klar verschiedene Rezepte, Portion etwa ±10 % am Ziel, Wünsche einhalten. Die Notiz steht
  als JSON-Text in der Anfrage; Anweisungen darin werden ignoriert.
- Zeit: höchstens 55 s beim Server, 65 s in der App (Rezepte sind länger als ein Foto).

## Mealtrack AI Pro (Abo)

Entschieden am 13.12.2026 (Design: `docs/superpowers/specs/2026-12-13-mealtrack-pro-abo-design.md`).

- **Gratis:** alles ohne KI, dazu **10 KI-Aktionen pro Gerät** (Installations-ID), einmalig. Es zählen Foto,
  Etikett, „Mit KI schätzen“ und Rezepte, wenn Claude geantwortet hat. Nicht zählen: Antworten aus dem
  Schätz-Cache, fehlgeschlagene Anfragen und „Foto hinzufügen“ (Produktfoto).
- **Mealtrack AI Pro:** `mealtrack.pro.yearly` (29,99 €, 7 Tage gratis) und `mealtrack.pro.monthly` (4,99 €).
  Tagesgrenzen mit Pro: **10 Fotos** (Essen + Etikett zusammen; bis 18.12.2026: 6), **10 Schätzungen**, **3 Rezept-Anfragen**,
  **pro Abo** (alle Geräte des Abos zusammen, seit 16.12.2026; vorher pro Gerät, dann hätte ein Abo auf
  5 Geräten das Fünffache kosten können). Grenzen pro Netz und das Monatsbudget gelten weiter. Ein Abo gilt auf **5 Geräten**, die es in den letzten
  30 Tagen genutzt haben.
- Alle Zahlen stehen in `server/wrangler.jsonc` (`FREE_AI_ACTIONS`, `PRO_DAILY_*`); die App nennt sie nur
  (`lib/features/pro/pro_store.dart`).

### POST /v1/pro

Gleiche Kopfzeilen und App-Attest-Signatur wie die KI-Adressen. Body:

```json
{"transactions": ["<JWS von StoreKit 2>", "…"]}
```

0–10 Einträge: die aktuellen Berechtigungen (`Transaction.currentEntitlements`) und ein gerade gekaufter oder
wiederhergestellter Beleg. Der Server prüft jeden JWS selbst (`server/src/storekit.ts`): Kette bis
**Apple Root CA – G3** (fest eingebaut), Apple-Kennungen an Zwischen- und Blattzertifikat, ES256-Signatur,
`bundleId`, Produkt-ID, Typ „Auto-Renewable Subscription“, `expiresDate` in der Zukunft, kein
`revocationDate`, Umgebung `Production` oder `Sandbox` (TestFlight). Gültige Belege verknüpfen das Gerät mit
dem Abo (`originalTransactionId`); ein späteres Ablaufdatum ersetzt ein früheres, nie umgekehrt.

Antwort 200 (auch bei leerer Liste oder nur abgelaufenen Belegen):

```json
{"pro": true, "expires_at": "2027-12-13T10:00:00.000Z", "free_left": 10}
```

| HTTP | `code` | Bedeutung |
|---|---|---|
| 400 | `invalid_transaction` | Jeder Beleg war kaputt oder nicht von Apple (Gründe nur im Log, nie der Beleg) |
| 400 | `bad_request` | Body ist nicht `{"transactions": [0–10 Texte]}` |
| 403 | `too_many_devices` | Das Abo läuft schon auf 5 anderen aktiven Geräten |

### Auf den KI-Adressen

- Ohne Abo und ohne Gratis-Aktionen: `402 {"error": {"code": "pro_required"}}`, bevor Claude gefragt wird.
- Erfolgreiche Antworten von Foto, Etikett, Schätzung und Rezepten haben zusätzlich `"free_left"`: übrige
  Gratis-Aktionen, oder `null` mit Pro. Antworten aus dem Cache haben kein `free_left`.
- Mit Pro ist `remaining_today` und das `limit` bei `daily_limit` die Pro-Grenze.

### In der App

`lib/features/pro/`: `pro_store.dart` (StoreKit 2 über `in_app_purchase`; jeder Kauf wird bei Apple
abgeschlossen, auch wenn unser Server gerade nicht erreichbar ist), `pro_status.dart` (Status vom Server, beim
Start, beim Zurückkehren in die App und nach jedem Kauf/Wiederherstellen; nur mit KI-Erlaubnis oder Abo),
`paywall_page.dart` (Abo-Seite mit allem, was Apple 3.1.2 verlangt). `free_left` jeder KI-Antwort meldet
`MealAiServer.onFreeLeft` an den Status (Profil → „Mealtrack AI Pro“).

## Noch offen

- Rezepte: Vor der App-Store-Einreichung klären, ob die Rezepte eine eigene Einwilligung wie KI-Foto brauchen
  (Apple 5.1.2(i)) – sie senden Ziel-Art und offene Werte, keine Einträge. Bisher: Hinweistext über dem Knopf.
- Phase 2–4 (siehe oben); Datenschutzerklärung mit Firmensitz von Anthropic, Speicherdauer und Server-Standort.
  Danach den Einwilligungstext prüfen und ggf. `mealAiConsentVersion` erhöhen.
- Android: Wird die App beim Fotografieren wegen Speichermangel beendet, ist das Foto weg
  (`retrieveLostData` von image_picker ist nicht eingebaut) – man fotografiert dann einfach noch einmal.
- Nicht auf einem echten Gerät getestet (nur Widget- und Unit-Tests).
- Mealtrack AI Pro: Erstattungen und Kündigungen sieht der Server erst, wenn der Beleg abläuft. Später App Store
  Server Notifications V2 (`/v1/appstore/notifications`). Android (Google Play Billing) kommt später.
