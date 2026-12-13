# Mealtrack Pro – Abo für die KI-Funktionen (Design)

Stand 2026-12-13, mit Diyar abgestimmt („A passt“, „passt, mach mit 7 Tagen gratis“).

## Warum

Die KI-Funktionen (Foto, Etikett, „Mit KI schätzen“, Rezepte) kosten pro Aufruf Geld (Claude Sonnet 5.5:
Foto 0,8–1,8 ct, Schätzung 0,5–1 ct, Rezepte ca. 2–3 ct). Alles andere läuft auf dem Gerät und kostet nichts.
Ein Abo deckt die KI-Kosten und bringt etwas Gewinn (Jahresabo nach Apples 15 %: ca. 2,12 €/Monat,
KI-Kosten eines normalen Nutzers ca. 1–1,50 €/Monat).

## Entscheidungen (von Diyar)

- **Gratis für immer:** Tagebuch, Scannen, Suche, Ampel, alles ohne KI.
- **10 KI-Aktionen gratis** zum Ausprobieren (pro Gerät, einmalig). Treffer aus dem Schätz-Cache zählen nicht.
- **Mealtrack Pro:** 4,99 €/Monat oder 29,99 €/Jahr; **7 Tage gratis testen beim Jahresabo**
  (Einführungsangebot in App Store Connect).
- **Faire Tagesgrenzen für Pro:** 6 Fotos (Essen oder Etikett), 10 KI-Schätzungen, 3 Rezept-Vorschläge.
- **Ein Abo gilt auf bis zu 5 Geräten.**
- **Nicht dabei:** Android (kommt später), Werbung, RevenueCat oder andere Fremddienste, Familienfreigabe.

## Ansätze

1. **StoreKit 2 in der App + unser Server prüft Apples signierten Kaufnachweis (gewählt).** Die App schickt
   den JWS der Transaktion (`serverVerificationData`, bei StoreKit 2 = `jwsRepresentation`, geprüft im
   Paketcode von `in_app_purchase_storekit` 0.4.17) an den Server. Der Server prüft die Zertifikatskette
   bis „Apple Root CA – G3“ (fest eingebaut, wie bei App Attest) und merkt sich das Abo. Keine Schlüssel
   für Diyar, kein Fremddienst, nichts Neues in der Datenschutzerklärung außer dem Abo selbst.
2. RevenueCat: weniger eigener Code, aber ein weiterer Dienst, der Kaufdaten bekommt (Datenschutz), und ab
   einem Umsatz kostenpflichtig. Verworfen.
3. App Store Server API (Server fragt Apple): bekommt auch Erstattungen sofort mit, braucht aber einen
   API-Schlüssel aus App Store Connect als Server-Geheimnis. Später möglich, für den Start nicht nötig.

## Aufbau

**App (Flutter, iOS):**
- Paket `in_app_purchase` (StoreKit 2 ist Standard). Ein Riverpod-Dienst lädt die zwei Produkte, kauft,
  stellt wieder her, hört auf `purchaseStream` und schließt jeden Kauf ab (`completePurchase`).
- Nach Kauf, Wiederherstellen und beim Start (aktuelle Berechtigungen) schickt die App den JWS an den
  Server (`POST /v1/pro`, mit App-Attest-Nachweis wie die KI-Aufrufe). Antwort: Pro ja/nein, läuft bis,
  gratis übrig.
- **Abo-Seite** (Design „Abend“): Vorteile, Jahres- und Monatsabo mit Preis aus dem Store (nie fest
  im Code), Hinweis auf 7 Tage gratis, „Pro holen“, „Kauf wiederherstellen“, Text zur automatischen
  Verlängerung, Links zu Nutzungsbedingungen (Apples Standard-EULA) und Datenschutzerklärung.
- Die Seite erscheint, wenn der Server `pro_required` meldet (10 gratis aufgebraucht), und über
  **Profil → „Mealtrack Pro“** (zeigt auch „noch X von 10 gratis“ bzw. „Pro bis …“).

**Server (Cloudflare Worker):**
- Neuer Endpunkt `POST /v1/pro`: JWS prüfen (x5c-Kette bis Apple Root CA G3, Apple-OIDs an Blatt- und
  Zwischenzertifikat, ES256-Signatur, `bundleId`, Produkt-ID aus der Liste, `expiresDate` in der Zukunft,
  kein `revocationDate`; Umgebung Production und Sandbox, damit TestFlight geht). Speichert je
  `originalTransactionId`: läuft bis, Geräte (höchstens 5); je Gerät: welches Abo.
- KI-Aufrufe: Gerät mit gültigem Abo → Pro-Tagesgrenzen; sonst zählt ein Gratis-Zähler je Gerät bis 10,
  danach `402 pro_required`. Die Grenzen pro IP-Adresse und das Monatsbudget bleiben.
- Später (eigener Schritt): App Store Server Notifications V2 (`/v1/appstore/notifications`) für
  Erstattungen und Verlängerungen.

**Apple-Regeln (3.1.1/3.1.2, Boxing Timer wurde 8× wegen IAP abgelehnt):** Preis und Laufzeit groß,
Testzeitraum und was danach kostet klar, Hinweis auf automatische Verlängerung und Kündigung in den
Einstellungen, Wiederherstellen-Knopf, Links zu Nutzungsbedingungen und Datenschutz in der App und in der
App-Store-Beschreibung, Prüfnotiz für Apple.

**Datenschutzerklärung:** neuer Abschnitt Abo (Apple wickelt die Zahlung ab; unser Server speichert
Transaktions-ID, Ablaufdatum und gehashte Geräte-IDs, bis das Abo abgelaufen ist).

**Diyars Teil (Anleitung kommt):** in App Store Connect die App „Mealtrack AI“ anlegen, Abo-Gruppe
„Mealtrack Pro“ mit `mealtrack.pro.yearly` (29,99 €, 7 Tage gratis) und `mealtrack.pro.monthly` (4,99 €).

## Test

- Server: JWS-Prüfung mit einer im Test erzeugten Zertifikatskette (Wurzel im Test austauschbar),
  abgelehnte Fälle (falsche Wurzel, falsches Bundle, abgelaufen, widerrufen), Zähler und Grenzen.
- App: Dienst mit Fake-Store, Abo-Seite, Profil-Eintrag, Reaktion auf `pro_required`.
- Echter Kauf: Sandbox über TestFlight, sobald die Produkte in App Store Connect angelegt sind.

## Dem Bauenden überlassen

Feldnamen, Tabellen im Durable Object, genaue Texte (Deutsch/Englisch), Aufteilung in Dateien.
