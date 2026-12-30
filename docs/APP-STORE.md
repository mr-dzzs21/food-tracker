# App Store Connect: Mealtrack AI Pro einrichten

Diese Schritte macht Diyar selbst im Browser auf <https://appstoreconnect.apple.com>. Die Namen der Menüs
können sich bei Apple leicht ändern; gemeint ist immer derselbe Bereich.

Stand: 13.12.2026. App-Code und Server sind fertig (siehe `docs/KI-FOTO.md`, Abschnitt „Mealtrack AI Pro“).

## 0. Reihenfolge und eine Warnung

1. Vereinbarung „Paid Apps“ (Schritt 1) – **ohne sie kann man nicht einmal testweise kaufen.**
2. App anlegen (Schritt 2), Abo-Gruppe und zwei Abos (Schritte 3–5).
3. Mit TestFlight testweise kaufen (Schritt 7).
4. **Erst dann** den Server ausrollen (Schritt 8).

**Warnung:** Sobald der neue Server läuft, hat jedes Gerät ohne Abo nur noch **10 KI-Aktionen**. Auch dein
eigenes iPhone. Rollst du den Server aus, bevor du testweise kaufen kannst, hast du nach 10 Fotos/Schätzungen
keine KI mehr. Muss der Server vorher aus anderem Grund neu ausgerollt werden: in `server/wrangler.jsonc`
`"FREE_AI_ACTIONS"` vorübergehend auf `"1000"` setzen und später zurück auf `"10"`.

## 1. Vereinbarung, Bank und Steuer

App Store Connect → **Business** (früher „Verträge, Steuern und Bankwesen“):

- **Paid Apps Agreement** (Vereinbarung für kostenpflichtige Apps) annehmen.
- **Bankkonto** eintragen.
- **Steuerformulare** ausfüllen (für Deutschland u. a. das US-Formular W-8BEN, Apple führt durch die Fragen).

Erst wenn alle drei **„Aktiv“** zeigen, lädt die App die Abos, auch im Test („Sandbox“). Laut Apple
([Testing In-App Purchases with sandbox](https://developer.apple.com/documentation/storekit/testing-in-app-purchases-with-sandbox),
[TN3186](https://developer.apple.com/documentation/technotes/tn3186-troubleshooting-in-app-purchases-availability-in-the-sandbox)).

Getrennt davon fragt Apple für die EU nach dem **Händlerstatus** (Digital Services Act): Als Händler stehen
Adresse, Telefon und E-Mail im App Store. Das passt zu deinem Plan nach der Gewerbe-Anmeldung am 21.01.2027.

## 2. Die App anlegen

**Apps** → **„+“** → **Neue App**:

| Feld | Wert |
|---|---|
| Plattform | iOS |
| Name | Mealtrack AI |
| Primäre Sprache | Deutsch |
| Bundle-ID | `com.diyarkaymaz.foodTracker` |
| SKU | `mealtrack-ai` (frei wählbar, sieht niemand) |
| Benutzerzugriff | Vollzugriff |

Taucht die Bundle-ID nicht in der Liste auf: <https://developer.apple.com/account> → Certificates, Identifiers &
Profiles → Identifiers → „+“ → App IDs → Bundle-ID `com.diyarkaymaz.foodTracker` (explizit) anlegen. In-App
Purchase ist bei jeder App-ID automatisch an.

## 3. Abo-Gruppe „Mealtrack AI Pro“

In der App → **Monetarisierung → Abonnements** → **Abonnementgruppe erstellen**:

- Referenzname: `Mealtrack AI Pro`
- Lokalisierung der Gruppe: Deutsch und Englisch, Anzeigename jeweils **Mealtrack AI Pro**.

## 4. Die zwei Abos

In der Gruppe → **Abonnement erstellen**, zweimal. Die Produkt-IDs müssen **genau so** heißen, sonst findet die
App sie nicht (sie stehen in `lib/features/pro/pro_store.dart` und `server/wrangler.jsonc`).

| | Jahresabo | Monatsabo |
|---|---|---|
| Referenzname | Pro jährlich | Pro monatlich |
| Produkt-ID | `mealtrack.pro.yearly` | `mealtrack.pro.monthly` |
| Dauer | 1 Jahr | 1 Monat |
| Preis (Basisland Deutschland) | 29,99 € | 4,99 € |
| Andere Länder | Apple rechnet automatisch um | wie links |
| Rang in der Gruppe | 1 (oben) | 2 |

Je Abo die **Lokalisierung** (App-Store-Informationen):

| Sprache | Anzeigename | Beschreibung |
|---|---|---|
| Deutsch | Mealtrack AI Pro – Jahr | Alle KI-Funktionen, jeden Tag. |
| Deutsch | Mealtrack AI Pro – Monat | Alle KI-Funktionen, jeden Tag. |
| Englisch | Mealtrack AI Pro – Year | Every AI feature, every day. |
| Englisch | Mealtrack AI Pro – Month | Every AI feature, every day. |

**Prüfinformationen** je Abo:

- Screenshot: `tool/preview/out/pro-1-dunkel.png` (die Abo-Seite, 1170 × 2532). Neu erzeugen mit
  `flutter test tool/preview/paywall_preview_test.dart --update-goldens`.
- Notiz: wie unten in Schritt 6.

## 5. 7 Tage gratis (nur Jahresabo)

Jahresabo → **Abonnementpreise** → **Einführungsangebot erstellen**:

- Länder: alle
- Startdatum: heute, kein Enddatum
- Art: **Kostenlos**, Dauer **1 Woche**

Die App zeigt „7 Tage gratis“ nur, wenn Apple sagt, dass die Apple-ID das Angebot noch nicht genutzt hat. Die
Länge „7 Tage“ steht als Text in der App (`proTrialBadge`, `proStartTrial`, `proTrialTerms` in `lib/l10n/`):
änderst du hier die Dauer, müssen die Texte mit.

## 6. App-Store-Seite und Prüfnotiz (Apple 3.1.2)

- **App-Informationen → Lizenzvereinbarung:** Apples Standard-EULA lassen (nichts eintragen).
- **App-Datenschutz → URL der Datenschutzrichtlinie:** `https://mr-dzzs21.github.io/food-tracker/datenschutz.html`
  (erst nach dem Online-Schalten der Webseite erreichbar).
- **Name, Untertitel, Beschreibung, Schlüsselwörter, Kategorie, Altersfreigabe, Datenschutz-Etikett:** alles zum
  Kopieren in [APP-STORE-SEITE.md](APP-STORE-SEITE.md). Die Beschreibung endet dort mit den Abo-Bedingungen und den
  Links zu Nutzungsbedingungen und Datenschutz (Pflicht nach 3.1.2).

- **Seit der Rückfrage von Apple am 24.12.2026** (2.1 „Information Needed – New App Submission“) gilt der ausführliche Text in
  [apple-antwort.txt](apple-antwort.txt) (unter 4000 Zeichen): als Antwort an Apple **und** ins Feld Notizen, dazu ein
  Bildschirmvideo vom echten iPhone (iOS 26.0.1, Diyar aktualisiert nicht; iOS 27.2 im Simulator geprüft). Der kurze Text hier war die erste Fassung.

- **Hinweise für die Prüfung** (App-Review-Informationen → Notizen, Englisch):

  > Mealtrack AI Pro is an auto-renewable subscription (group "Mealtrack AI Pro": mealtrack.pro.yearly with a 7-day
  > free trial, mealtrack.pro.monthly) that unlocks the AI features (meal photo, nutrition label, AI estimate,
  > recipe ideas). Everything else is free. Every device gets 10 free AI actions; after that the AI screens
  > show "Get Mealtrack AI Pro". The subscription page can be opened at any time from Profile → "Mealtrack AI Pro".
  > It shows price and period of both plans, the trial and the price after it, the auto-renewal terms,
  > "Restore purchase", and links to the Terms of Use (Apple's standard EULA) and our Privacy Policy.
  > The AI features ask for consent first (Profile → "KI-Funktionen erlaubt").

## 7. Testweise kaufen (TestFlight)

- Einen Build über Xcode/`flutter build ipa` hochladen und in **TestFlight** installieren. Käufe in TestFlight
  laufen automatisch in Apples Test-Umgebung: **es wird nichts abgebucht.**
- Im Test verlängert sich ein Abo viel schneller als in echt (Apple kürzt die Zeiträume), damit man
  Verlängerungen sieht.
- Neue oder geänderte Abos brauchen bis zu **1 Stunde**, bis sie im Test erscheinen.
- In der App: Profil → **Mealtrack AI Pro** → „7 Tage gratis testen“. Danach steht im Profil „Pro bis …“.
- Prüfen: „Kauf wiederherstellen“ auf einem zweiten Gerät; Abbrechen des Apple-Fensters lässt die Seite benutzbar.

## 8. Server ausrollen

Erst wenn Schritt 7 klappt:

```bash
cd ~/projects/food_tracker/server && npx wrangler deploy
```

Prüfen: in der App Profil → Mealtrack AI Pro zeigt „Noch … von 10 KI-Aktionen gratis“ bzw. „Pro bis …“.

## 9. Freunde gratis (nach dem Start im App Store)

Eigene Freischalt-Codes in der App erlaubt Apple nicht (Regel 3.1.1), dafür gibt es Apples **Angebotscodes**
([Apple: Angebotscodes einrichten](https://developer.apple.com/help/app-store-connect/manage-subscriptions/set-up-subscription-offer-codes/)):

1. Jahresabo → **Angebotscodes** → neues Angebot „Kostenlos, 3 Monate“: **Kostenlos**, Dauer **3 Monate**
   (Diyars Wahl am 13.12.2026; höchstens 1 Jahr geht), Länder: alle.
2. Darin einen **eigenen Code** anlegen, z. B. `MEALFREUNDE`, mit **Einlösungslimit** = Zahl der Freunde und
   einem Ablaufdatum. (Einmal-Codes gibt es nur ab 500 Stück pro Paket.)
3. Den Code nur deinen Freunden schicken. Sie öffnen in der App Profil → **Mealtrack AI Pro** →
   **„Code einlösen“** und geben ihn in Apples Fenster ein.
4. Beim Anlegen des Angebots den Haken **„Abo nach Ablauf dieses Angebotscodes nicht automatisch verlängern“**
   setzen und bei Einführungsangeboten **„Nein, nur dieser Angebotscode“** wählen: Dann endet das Abo nach den
   3 Monaten, niemand zahlt etwas und die 7 Tage gratis kommen nicht obendrauf.

Die App braucht dafür keine Änderung: Ein eingelöster Code kommt wie ein Kauf an, der Server behandelt ihn wie
die 7 Tage gratis. **Android / Play Store:** Dort gibt es noch kein Abo in der App (Google Play Billing ist ein
eigener späterer Schritt); Google hat dafür später Promo-Codes.

## Später

- Erstattungen und Kündigungen sofort sehen: App Store Server Notifications V2 (eigener Schritt).
- Android: Google Play Billing (eigener Schritt).
