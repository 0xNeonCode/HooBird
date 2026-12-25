# Xiaomi-Check

Kurze Liste für ein physisches Xiaomi (arm64). Das ist ein Debug-Stand, kein Store-Build und keine Sicherheitsfreigabe.

**Ist-Stand:** Quelltext auf `local/voice-record` plus die Nachtarbeit auf `cloud/nacht-2026-12-25`. Logo R4, Chat mit Mitscrollen und Live-Lesebestätigungen, Sprache über `record` und `just_audio`, Eltern-Scan mit Kamera. Diese Nacht hat kein APK gebaut. Die Geräteabnahme bleibt lokal und ist hier nicht als erledigt markiert.

## Welche App, welcher Server

Es gibt in dieser Nacht keine neue APK-Datei und keinen neuen Hash. Die älteren Testserver-Dateien von Fassung 7 und davor bleiben die zuletzt gebauten Debug-APKs. Sie enthalten nicht den Scan-Stand nach der Härtung. Fassung 7: `hoobird-arm64-v8a-debug-testserver-7.apk`, SHA-256 `da360da94c5bfa222a8b6f0316637d273c8ba34cdfb33d809ea6fe798898fbf4`, 58569244 Bytes. Die Hashes der früheren Dateien stehen in `docs/android-v1-milestone.md`. Ein späterer Bau braucht die ausdrückliche Founder-Freigabe und davor eine Risikoanalyse.

Ein Testserver-Build, falls er später kommt, ist zur Bauzeit festgelegt auf:

- Homeserver `https://hoobird.0xneoncode.de`
- Policy `https://hoobird.0xneoncode.de/policy`

Die Zuordnung der Pfade steht in `docs/test-server.md`. Klartext zu diesem Namen ist aus. Das Telefon braucht normales WLAN oder Mobilfunk und ein Zertifikat, dem Android vertraut. `adb reverse` ist für eine HTTPS-Fassung nicht nötig. Ein früherer Debug-Stand derselben App (`dev.hoobird.spike.hoobird`) kann eine gespeicherte Loopback-Sitzung haben. Eine Fassung mit anderer Bauzeit-Adresse verwirft eine gespeicherte Adresse, die nicht die Bauzeit-Adresse ist. Trotzdem die alte App vorher deinstallieren, damit keine alte Sitzung im Weg steht.

Konten stehen nicht in dieser Datei und nicht in der APK. Sie werden getrennt ausgehändigt. Keine Passwörter hier eintragen.

Ohne `--dart-define` spricht ein Debug-Bau `http://127.0.0.1:18008` und `http://127.0.0.1:18018` an. Ein Telefon im WLAN erreicht den lokalen Stack so nicht.

## Installieren

1. Eine schon installierte HooBird-Debug-App deinstallieren, wenn das Signierzertifikat wechselt. Fehlen `HOOBIRD_TEST_STORE_FILE` und die anderen drei Variablen, bleibt der normale Debug-Schlüssel. Der Testschlüssel aus `docs/test-signing.md` liegt nicht im Repo. Der Testschlüssel ist kein Release-Schlüssel.
2. Erst nach einem späteren, freigegebenen Bau: unbekannte Quellen erlauben und die dann gebaute arm64-Datei installieren. In dieser Nacht gibt es diese Datei nicht.
3. Startbild mit der Eule R4, Anmeldung mit dem getrennt erhaltenen Konto. Unter „Server anzeigen“ müssen die beiden Adressen der gebauten Fassung stehen. Sie nicht auf eine andere Form ändern.

## Wenn die Anmeldung den Server erreicht

Synthetische Konten, keine echten Personen. Die Konten kommen von außen, nicht aus diesem Dokument.

- Zwei Erwachsenenkonten anlegen oder vorhandene Testkonten nutzen. Direktchat öffnen. Die Zeile muss „Verschlüsselt“ zeigen. „Identität nicht verifiziert“ ist erwartbar. Es gibt keinen QR- oder Bluetooth-Abgleich der Geräte.
- Text senden. Beim Gegenüber muss er ankommen. Die Eingabeleiste hat „Anhängen oder erwähnen“, ein gefülltes Feld und rechts das Mikrofon, solange das Feld leer ist. Bei dir steht neben der Uhrzeit ein grauer Haken, Beschriftung „Gesendet“. Zwei Haken gibt es nicht. Sind Lesebestätigungen an und alle anderen Mitglieder haben gelesen, stehen statt des Hakens zwei kleine lavendelfarbene Augen. Aus ist die Voreinstellung. Ein Fehler ist rot und lässt sich mit „Erneut senden“ wiederholen. In einer Gruppe kommt die Eule nur, wenn alle beigetretenen anderen Mitglieder gelesen haben. Lang drücken, dann „Info“, zeigt wer gelesen hat.
- Neue Nachrichten sollen unten erscheinen, solange der Chat dort steht. Hochscrollen hält die gelesene Stelle. Eine Taste unten rechts führt zu den neuen Nachrichten.
- Bild aus der Galerie oder mit der Kamerataste im Feld, mit kurzer Bildunterschrift. Das Bild soll in der Blase erscheinen. Tippen öffnet es groß. Ziehen, Zwei-Finger-Zoom und Doppeltipp sollen gehen. Speichern und Teilen bleiben aus, solange „Inhalt auf dem Sperrbildschirm verbergen“ an ist.
- Sprachnachricht und Lesebestätigungen stehen unten als eigene Schritte.
- Antwort auf eine ältere Nachricht. Das Zitat soll den Text zeigen, nicht eine Matrix-Nutzerkennung. So viele Zeilen senden, dass die ursprüngliche Nachricht aus dem Bild läuft, dann das Zitat antippen. Die ursprüngliche Nachricht soll ins Bild rutschen.
- Reaktion, Bearbeiten, Löschen. Löschen sagt, dass eine schon gesehene Kopie bleibt.
- Chatliste: Namen suchen, anheften, archivieren, aus dem Archiv holen, stummschalten, Ton wieder an.
- Nachricht lang antippen, „Auswählen“, eine zweite Textnachricht dazu, weiterleiten. Im Zielraum steht „Weitergeleitet:“ und der Text, ohne die Matrix-Antwortzeile. Bild und Ton werden nicht weitergeleitet.
- Gruppe aus zwei Kontakten anlegen, umbenennen, ein Mitglied einladen, Verwaltung geben und entziehen, Mitglied entfernen, erwähnen, selbst verlassen. Ein neu eingeladenes Mitglied sieht die Nachrichten von vor seinem Beitritt nicht.
- Kinderkonto nur, wenn ein Elternkonto es angelegt hat. Eine Gruppe mit dem Kind darf nur entstehen, wenn jeder andere Teilnehmer freigegeben ist. Ein nicht freigegebener Teilnehmer muss scheitern, auch wenn ein anderer Client die Einladung schickt.
- Eltern: Verknüpfungscode zeigen. Es erscheint ein QR und derselbe Text zum Abtippen. Das andere Elternkonto kann „Code scannen“ wählen oder die beiden Felder ausfüllen. Der Scan öffnet die Rückkamera, sonst die erste verfügbare (`camera` und `zxing2`, beide BSD, kein bezahlter Scanner). Ein gültiger HooBird-Code schließt die Seite. Ein fremder QR bleibt auf der Scan-Seite. Fehlt die Kamera, ist der Zugriff verweigert oder lässt sich die Kamera nicht öffnen, steht ein Hinweis und „Abtippen“ bleibt. Der Code beweist keine Sorgeberechtigung. Freigeben, Sperren, die Sperre vom anderen Elternteil nicht aufheben können, Gerätefreigabe mit der angezeigten ed25519-Zeile. In dieser Ansicht stehen keine Nachrichten und keine Schlüssel.
- Nachricht auswählen, „Melden“. Nichts ist angehakt. Nur angehakte Texte sollen mitgehen. Ein Elternkonto sieht diese Meldung nicht.
- Blockieren. Danach soll eine neue gemeinsame Unterhaltung vom Server abgelehnt werden.
- Einstellung „Inhalt auf dem Sperrbildschirm verbergen“ ist an. Eine Push-Zustellung gibt es in dieser Fassung nicht. Es erscheint deshalb keine Vorschau, weder mit noch ohne Text.

## Sprache

Die Aufnahme läuft über `record`, die Wiedergabe über `just_audio`. Ab Android 10 mit Opus-Encoder: Opus in Ogg. Sonst AAC-LC in m4a. Vor dem Senden dekodiert die App die Datei. Unter einer Sekunde, unter 1024 Bytes, ein fehlgeschlagenes Dekodieren oder eine Spitze unter 32 werden nicht gesendet. Die Xiaomi-Hörprobe ist nicht erledigt.

0. Einstellungen, „Mikrofontest“. Drei Sekunden sprechen. Die Leiste muss sich bewegen. Danach stehen Quelle, Abtastrate, Spitze und der Behälter (`ogg` oder `m4a`). Wiedergabe spielt die Datei ab. Nichts wird gesendet. Dann dieselbe Seite mit zugehaltenem Mikrofon: kein Versand. Unter einer Sekunde im Chat: „Zu kurz“.
1. Direktchat öffnen. Mikrofon beim ersten Mal erlauben.
2. Taste gedrückt halten, einen kurzen Satz sprechen, loslassen. Währenddessen: roter Punkt, die Zeit zählt, die Wellenform bewegt sich. Danach eine abspielbare Blase mit Pegelverlauf. Nichts davon darf mit „Mikrofon blockiert“ enden.
3. Nochmal halten, nach oben schieben, loslassen. Die Aufnahme bleibt, Schloss ist zu. „Senden“ schickt sie.
4. Nochmal halten, nach links wischen. Text „Wischen zum Abbrechen“. Es wird nichts gesendet.
5. Ganz kurz antippen, unter einer Sekunde. Hinweis „Zu kurz“. Nichts wird gesendet.
6. Am Rechner, während eine Aufnahme läuft: `adb logcat -s HooBirdVoice:I HooBirdVoice:W`. Erwartet sind Start, Pegel und nach dem Stopp `filePeak` und `decoded=true` bei einer hörbaren Aufnahme. Eine stumme Datei wird nicht gesendet.

## Lesebestätigungen mit dem Bot

Der Gegenpart ist ein matrix-bot-sdk-Bot. Die Eule zählt nur eine öffentliche Quittung vom Typ `m.read`. Der Bot muss genau diese senden:

`POST /_matrix/client/v3/rooms/{roomId}/receipt/m.read/{eventId}` mit Körper `{}`.

`m.read.private` zählt nicht. Die sieht der andere Teilnehmer nicht, und die App wertet sie nicht als Gelesen. Die App selbst sendet bei ausgeschalteten Lesebestätigungen keine `m.read`, aber weiterhin `m.read.private` und die private Lesemarke für die eigenen Geräte. Bei eingeschalteten Lesebestätigungen sendet sie zusätzlich `m.read`. Quittungen sollen ohne neue Timeline-Nachricht sichtbar werden.

1. Einstellung „Lesebestätigungen“ ist aus. Eine Nachricht senden. Der Bot soll sie mit `m.read` quittieren. Bei dir bleibt ein grauer Haken, Beschriftung „Gesendet“. Keine Eule. In den Sync-Anfragen des Bots darf von diesem Konto keine `m.read` stehen.
2. „Lesebestätigungen“ einschalten. Den Chat öffnen, damit die sichtbare Nachricht gelesen wird. Der Bot soll jetzt eine `m.read` von diesem Konto sehen, nicht nur `m.read.private`.
3. Eine neue Nachricht senden. Sobald der Bot `m.read` auf diese Nachricht oder eine neuere Nachricht im geladenen Verlauf setzt, wird aus dem Haken die Eule: zwei kleine lavendelfarbene Augen, einmal kurz beim Wechsel. Beschriftung „Gelesen“.
4. Gruppe mit dem Bot und einem weiteren Konto. Die Eule kommt erst, wenn beide anderen beigetretenen Mitglieder eine solche `m.read` haben. Hat nur der Bot gelesen, bleibt der Haken. Nachricht lang drücken, „Info“: der Bot steht bei „Gelesen“, das andere Konto bei „Noch nicht“. Sind Lesebestätigungen aus, steht dort nur, dass sie aus sind, und keine Namen.
5. Senden ohne Netz erzeugt den roten Punkt, Beschriftung „Senden fehlgeschlagen“. Antippen zeigt „Erneut senden“ und schickt die Nachricht noch einmal, sobald das Netz da ist.

## Bekannte Lücken

- Die Geräteabnahme auf dem Xiaomi und auf einem zweiten Gerät ist offen. Emulator und Widget-Tests ersetzen sie nicht.
- Der Live-Kamerascan ist auf einem echten ausgedruckten Code und auf den Herstellerkameras nicht abgenommen. Die Härtung und der Decoder sind mit Unit- und Widget-Tests geprüft. Siehe `docs/risk-check-qr-scan.md`.
- Keine Push-Zustellung. UnifiedPush/ntfy oder FCM sind nicht eingebaut. Die Entscheidung liegt beim Founder.
- Kein SAS, kein Identitäts-QR, kein Bluetooth.
- Keine Umfragen, keine allgemeinen Dateien, keine verschwindenden Nachrichten, keine Anrufe.
- Der Homeserver-Admin kann weiter ein Login-Token ausstellen. Öffentliche Geräteschlüssel bleiben über Matrix lesbar.
- Kein Audit, kein Store, keine Produktionssignatur.

## Ergebnis zurückmelden

Bitte pro Punkt kurz: gegangen, nicht gegangen, oder nicht geprüft, plus was auf dem Bildschirm stand. Keine Passwörter, keine Sicherungsschlüssel, keine Zugangsdaten und keine Serveradressen aus dem privaten Betrieb in den Bericht schreiben. Ein Screenshot ohne diese Werte reicht.
