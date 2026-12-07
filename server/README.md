# KI-Foto-Server

Ein kleiner Server (ein [Cloudflare Worker](https://developers.cloudflare.com/workers/)), der zwischen der App
und der KI steht:

1. Die App schickt ihm das Essensfoto (verkleinert, ohne Ortsdaten).
2. Er prüft das Tageslimit (5 Fotos pro Installation) und das Monatsbudget (20 €).
3. Er fragt **Claude Sonnet 5.5** (Anthropic), was auf dem Foto ist und wie viel.
4. Er schickt die Vorschläge an die App zurück. Dort prüft man sie, bevor etwas eingetragen wird.

Warum überhaupt ein Server? Der **API-Schlüssel** von Anthropic darf nie in die App: Jeder könnte ihn aus der
App herausholen und auf deine Kosten Anfragen schicken. Der Schlüssel liegt deshalb nur hier, als geheimer Wert
bei Cloudflare, und nie in einer Datei im Repo.

Der Vertrag zwischen App und Server (Anfrage, Antwort, Fehlercodes) steht in
[`docs/KI-FOTO.md`](../docs/KI-FOTO.md).

## Was er speichert – und was nicht

- **Nie gespeichert oder geloggt:** das Foto und die Antwort der KI.
- **Gezählt** (in einer kleinen SQLite-Datenbank eines Durable Objects): pro Tag, wie viele Fotos eine
  Installation und eine IP-Adresse geschickt haben – nur als Hash, nicht die ID oder Adresse selbst. Die Zahlen
  vom Vortag werden gelöscht. Dazu pro Monat die ausgegebenen Dollar.
- **Log-Zeile pro Anfrage:** Status, Dauer, Token-Anzahl, Kosten. Sonst nichts.

## Kosten

- **Cloudflare:** Der kostenlose Workers-Plan reicht für den Anfang (er enthält Durable Objects mit SQLite).
- **Anthropic:** etwa 1–2 Cent pro Foto (2 $ / 10 $ pro Million Token Ein-/Ausgabe). Der Server zählt nach
  jedem Foto die echten Kosten und nimmt keine Fotos mehr an, wenn im Monat `MONTHLY_BUDGET_USD` erreicht ist
  (Standard 21 $ ≈ 20 €). Ab dem 1. des nächsten Monats geht es weiter.
- **Zweites Sicherheitsnetz:** Im Anthropic-Konto unter
  [platform.claude.com/settings/spend-limits](https://platform.claude.com/settings/spend-limits) ebenfalls ein
  Monatslimit setzen. Wird es erreicht, meldet der Server der App „Budget aufgebraucht“.

## Einstellungen

In [`wrangler.jsonc`](wrangler.jsonc) unter `vars` (nach einer Änderung neu veröffentlichen):

| Name | Standard | Bedeutung |
|---|---|---|
| `DAILY_LIMIT_PER_INSTALL` | `5` | Fotos pro Installation und Tag (Tag nach deutscher Zeit) |
| `DAILY_LIMIT_PER_IP` | `30` | Fotos pro IP-Adresse und Tag, gegen Apps, die ihre ID wechseln (`0` = aus) |
| `MONTHLY_BUDGET_USD` | `21` | Höchstens so viele Dollar pro Monat für alle Nutzer zusammen |
| `EFFORT` | `low` | Wie gründlich die KI nachdenkt: `low`, `medium` oder `high` (höher = teurer, langsamer) |
| `THINKING` | `adaptive` | `adaptive` (die KI darf kurz nachdenken) oder `between_tools` (gar nicht) |

Geheime Werte (nie in eine Datei schreiben):

| Name | Pflicht | Bedeutung |
|---|---|---|
| `ANTHROPIC_API_KEY` | ja | Der API-Schlüssel von Anthropic |
| `APP_KEY` | nein | Wenn gesetzt, muss die App denselben Wert als `X-App-Key` mitschicken |

`APP_KEY` ist nur ein Notbehelf: Wer die App zerlegt, findet ihn. Vor einer Veröffentlichung im App Store
kommt echter Schutz dazu (Apple App Attest / Google Play Integrity, noch nicht gebaut).

## Online stellen (Schritt für Schritt)

Du brauchst dafür ein Anthropic-Konto mit Guthaben und einen API-Schlüssel, und ein kostenloses
Cloudflare-Konto ([dash.cloudflare.com/sign-up](https://dash.cloudflare.com/sign-up)). Alle Befehle im
Terminal, im Ordner dieses Servers:

```bash
cd ~/projects/food_tracker/server
npm ci
```

**1. Bei Cloudflare anmelden.** Es öffnet sich der Browser, dort auf „Allow“ klicken:

```bash
npx wrangler login
```

**2. Den API-Schlüssel hinterlegen.** Den Schlüssel erst jetzt in der Anthropic-Konsole anlegen, kopieren und
**nur hier in deinem eigenen Terminal** einfügen – nie in einen Chat, eine Datei oder eine Nachricht. Beim
Einfügen siehst du keine Zeichen, das ist normal. Danach Enter:

```bash
npx wrangler secret put ANTHROPIC_API_KEY
```

**3. Veröffentlichen:**

```bash
npx wrangler deploy
```

Beim ersten Mal fragt Cloudflare nach einem Namen für deine `workers.dev`-Adresse. Am Ende steht die Adresse
des Servers, etwa `https://food-tracker-meal-ai.<name>.workers.dev`.

**4. Prüfen:** Die Adresse im Browser öffnen. Dort muss „KI-Foto-Server läuft.“ stehen.

**5. Die App mit dieser Adresse bauen** – der Befehl steht in [`docs/KI-FOTO.md`](../docs/KI-FOTO.md)
(Abschnitt „Mit dem echten Server bauen“).

Optional, `APP_KEY` setzen: einen zufälligen Wert erzeugen (`openssl rand -hex 24`), mit
`npx wrangler secret put APP_KEY` hinterlegen und beim Bauen der App als `--dart-define=MEAL_AI_KEY=…`
mitgeben.

## Zuschauen, was passiert

```bash
npx wrangler tail
```

zeigt jede Anfrage live (Status, Dauer, Token, Kosten in `cost_usd`). Beenden mit `Ctrl+C`. Dieselben Zeilen
stehen ein paar Tage lang im Cloudflare-Dashboard unter „Workers & Pages“ → `food-tracker-meal-ai` → „Logs“.

## Entwickeln und testen

```bash
npm test            # alle Tests (Anthropic wird nur nachgeahmt: kein Netz, keine Kosten)
npm run typecheck   # TypeScript prüfen
npx wrangler dev    # Server lokal starten (braucht eine Datei .dev.vars, siehe unten)
```

Für `wrangler dev` eine Datei `.dev.vars` mit `ANTHROPIC_API_KEY=…` anlegen. Sie steht in `.gitignore` und
kommt nie ins Repo. Jede Anfrage an den lokalen Server kostet echtes Geld.

| Datei | Aufgabe |
|---|---|
| `src/index.ts` | Anfrage prüfen (Adresse, App-Key, Header, JPEG ≤ 1 MB), Limits, Fehler → Antwort |
| `src/claude.ts` | Anweisung an Claude, JSON-Schema (Structured Outputs), Antwort prüfen |
| `src/limits.ts` | Tageslimits und Monatsbudget (ein Durable Object mit SQLite) |
| `src/cost.ts` | Kosten einer Antwort aus den Token-Zahlen |
| `test/` | Tests mit nachgeahmtem Anthropic |
