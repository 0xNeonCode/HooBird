# Risikoprüfung: Eingabeleiste, Mitscrollen, Lesebestätigungen (lokal, testserver-10)

## Befund

- **Eingabefeld zu schmal:** Links standen drei Symbole (Erwähnen, Galerie, Kamera), rechts Mikrofon und Senden. Auf 360-dp-Geräten blieben für Text knapp 120 dp.
- **Kein Mitscrollen:** Die Liste war von alt nach neu sortiert, ohne Umkehrung. Neue Nachrichten landeten unterhalb des sichtbaren Bereichs, und der Chat öffnete oben.
- **Lesebestätigungen kamen verspätet an:** Die Timeline des Matrix-SDK 16.0.1 ruft `onUpdate` nur bei Timeline-Ereignissen auf. Quittungen (`m.receipt`) und Tippen (`m.typing`) sind ephemere Sync-Daten. Haken und „schreibt…“ wurden erst beim nächsten Ereignis neu gezeichnet.
- **Gelesen im Hintergrund:** `_markRead` lief bei jedem Timeline-Update, auch wenn die App im Hintergrund oder das Handy gesperrt war. Die Gegenseite sah dann „gelesen“, ohne dass jemand die Nachricht gesehen hatte.
- **Quittung auf ungesendete Nachricht:** Ziel war die letzte Nachricht, auch wenn sie noch ein lokales Echo mit Transaktions-ID war.
- **Nur der erste Ausschnitt:** Ältere Nachrichten wurden nie nachgeladen.

## Änderung

- **Eingabeleiste:**
  - Ein Anhängen-Knopf öffnet ein Menü mit Galerie, Kamera und Erwähnen.
  - Die Kamera sitzt im leeren Feld.
  - Das Feld hat eine gefüllte Pillenform, Großschreibung am Satzanfang und bis zu 5 Zeilen.
  - Rechts steht das Mikrofon, solange das Feld leer ist, sonst Senden. Beim Bearbeiten steht dort ein Haken.
- **Liste:**
  - Die Liste ist umgekehrt (`reverse: true`) und zeigt die neueste Nachricht unten. Neue Nachrichten erscheinen dort von selbst.
  - Eigene Nachrichten springen immer nach unten.
  - Ist der Chat hochgescrollt, bleibt die gelesene Nachricht an ihrer Stelle. Eine Taste unten rechts mit Zähler führt zu den neuen Nachrichten.
- **Ältere Nachrichten** werden beim Erreichen des oberen Endes nachgeladen (`requestHistory`).
- **Live-Aktualisierung:** Ein Abo auf `client.onSync` für diesen Raum zeichnet Quittungen, Tippen und Mitgliedschaft sofort neu. Das SDK schreibt `receiptState` vor `onSync.add`.
- **Gelesen-Markierung:**
  - Sie wird nur gesetzt, wenn die App im Vordergrund ist (`AppLifecycleState.resumed`), und nachgeholt, sobald die App wieder vorne ist.
  - Ziel ist die neueste Nachricht mit Status `sent` oder `synced`.
  - Schlägt das Setzen fehl, wird es beim nächsten Update erneut versucht.
- Die Logik der Anzeige („alle haben gelesen“, privater oder öffentlicher Quittungstyp) ist unverändert. Sie stimmte bereits.

## Risiken

| Risiko | Wo | Gegenmaßnahme | Prüfung |
|---|---|---|---|
| Umgekehrte Liste springt beim Einfügen | hochgescrollt, neue Nachricht | Ankerposition nach dem Frame korrigiert | Gerät |
| Nachladen in Schleife | kurzer Chat | Nur solange `canRequestHistory`, eine Anfrage gleichzeitig | Gerät, Log |
| Gelesen kommt nicht an | App vorne, aber Lifecycle-Status unbekannt | `null` zählt als vorne (Kaltstart) | Gerät |
| Mikrofon verschwindet | Text im Feld | Bewusst wie bei WhatsApp. Feld leeren zeigt es wieder. Aufnahme läuft unabhängig vom Feld. | Widget-Test für Halten unverändert grün |
| Tastatur verdeckt Liste | kleine Bildschirme | `Scaffold` passt die Höhe an. Die umgekehrte Liste bleibt unten verankert. | Gerät |
| Samsung, Pixel, Oppo/OnePlus, Motorola | Hersteller-UI | Nur Flutter- und SDK-Logik, keine Plattform-APIs neu | Nicht gelaufen |
| Huawei ohne Google-Dienste | | Keine neuen Abhängigkeiten | APK-Abhängigkeiten unverändert |
| Android 7 bis 16 | | Keine neuen Berechtigungen oder APIs | Nur am Gerät |
| Schwache Geräte | Rebuild pro Sync | Nur `setState` für diesen Raum, sonst nichts | Nur am Gerät |
| Kosten oder Secrets | | Keine neuen Dienste, keine Schlüssel | Diff geprüft |

## Tests

| Prüfung | Wo | Status |
|---|---|---|
| `flutter analyze lib test` | automatisch | ohne Befund |
| `flutter test` (außer Live-Test ohne Linux-Bibliothek) | automatisch | 39 grün |
| Neue Nachrichten zählen, unten erkennen | `timeline_follow_test` | grün |
| Leiste, Mitscrollen, Haken live | Xiaomi + zweites Gerät | nur am Handy |
