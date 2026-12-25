# HooBird — Cloud-Nachtlauf

**Stand:** 2026-12-25, erweiterter Nachtauftrag  
**Repo:** https://github.com/0xNeonCode/HooBird (öffentlich)  
**Arbeitsbranch:** `local/voice-record`  
**Nachtbranch:** `cloud/nacht-2026-12-25`  
**Default-Branch auf GitHub:** `main` — nicht der Arbeitsstand.  
**PR 2:** https://github.com/0xNeonCode/HooBird/pull/2 — offen, nicht mergen, nicht verändern.  
**Nicht pushen:** `cursor/android-v1-milestone-1872`

Cloud-Agents klonen GitHub. Uncommitted Dateien auf der lokalen Platte existieren dort nicht.

## Was schon da ist

- Flutter-App unter `app/`, Package `dev.hoobird.spike.hoobird`
- Sprachnachrichten über `record` und `just_audio`, Opus/Ogg bzw. AAC
- Chat-Leiste, Mitscrollen, Live-Lesebestätigungen
- Eltern-QR: zeichnen, scannen (`camera` + `zxing2`), abtippen
- Logo R4: Eule, `app/assets/brand/hoobird-mark.png`, Android-Launcher und `OwlMark`
- Lokaler Stack: Synapse `127.0.0.1:18008`, Policy `127.0.0.1:18018`

## Nachtauftrag

Nur Arbeit, die ohne Handy und ohne Founder-Entscheidung fertig werden kann. Die Punkte in dieser Reihenfolge abarbeiten. Wenn ein Punkt hängt, den nächsten nehmen und den Hänger im Bericht nennen.

1. Branch `cloud/nacht-2026-12-25` von `local/voice-record` anlegen.
2. Logo R4 unverändert lassen, außer ein Test oder Pfad ist kaputt.
3. **QR-Scan härten.** Fremder QR bleibt auf der Scan-Seite und schließt sie nicht. Rückkamera bevorzugen, sonst die erste verfügbare. Berechtigung verweigert, keine Kamera, Kamera lässt sich nicht öffnen: Hinweis und Abtippen. Bildzeilen mit `rowStride` größer als die Breite nicht über den Puffer lesen. Kamera und Bildstrom beim Verlassen stoppen. `parseLinkPayload` bleibt die Prüfung. Unit- und Widget-Tests für gültigen Code, fremden Text, zu kurzes Y-Plane, Abtippen. Live-Kamera auf dem Emulator nicht als Gerätebeleg werten.
4. **Sprachnachrichten absichern.** Tests für Peak-Gate, Halten, Sperren, Abbrechen, Wellenform, soweit ohne Gerät möglich. Die bestehende Aufnahme über `record` und `just_audio` nicht durch eine eigene Encoder-Kette ersetzen. Xiaomi-Hörprobe nicht als erledigt markieren.
5. **Chat-Regression.** Tests für Lesebestätigungen, Mitscrollen, Zustellanzeige und Bildansicht erweitern, wo Lücken sind. Vorhandene Tests in `app/test/` zuerst lesen.
6. **Lokaler Stack.** Docker starten, `./scripts/up.sh` wenn die Skripte das vorsehen, dann Policy-`pytest`. Recovery-Live-Test nur, wenn der Stack wirklich läuft. Den Testserver `https://hoobird.0xneoncode.de` nicht anfassen und keine Zugangsdaten holen.
7. **Doku an diesen Branch ziehen.** `docs/android-v1-milestone.md` und `docs/xiaomi-test-checklist.md` beschreiben noch den alten Stand ohne Kamera-Scan und mit der alten Aufnahme. Den Ist-Stand von `local/voice-record` plus dieser Nacht eintragen. Keine Geräteabnahme erfinden.
8. **Risikoanalyse QR-Scan** nach `docs/risk-check-qr-scan.md`. Mindestens: Samsung, Xiaomi/HyperOS, Pixel, Oppo/OnePlus, Motorola, Huawei ohne Google-Dienste, Android 7 bis 16, kleine und große Bildschirme, schwache Geräte, fehlende Kamera, verweigerte Berechtigung. Zu jedem Risiko: Vorbeugung, Erkennung, was nur am Handy prüfbar ist.
9. Automatische Tests grün halten: `flutter analyze`, `flutter test` ohne Live-Recovery wenn der Stack fehlt, Policy-`pytest` wenn der Stack läuft.
10. Bericht nach `docs/cloud-nacht-bericht.md`: was geändert wurde, welche Tests liefen, was nur am Handy prüfbar bleibt, welche Punkte hängen blieben.
11. PR gegen `local/voice-record` öffnen. Nicht mergen.

## Nicht in dieser Nacht

- Push-Zustellung (UnifiedPush/ntfy oder FCM) — Entscheidung liegt beim Founder
- SAS, Identitäts-QR, Bluetooth
- Anrufe, Umfragen, allgemeine Dateien, verschwindende Nachrichten
- Xiaomi-Abnahme, zweites Gerät, Bluetooth-Headset
- Store, Produktionssignatur, Deploy, Merge von PR 2
- Testserver `https://hoobird.0xneoncode.de` umbauen oder anrufen
- Kostenpflichtige Dienste
- APK-Build, außer der Founder verlangt ihn danach ausdrücklich

## Feste Regeln

- Modell: Grok 4.7, Fast Mode aus. Kein Modellwechsel.
- Vor jedem APK-Build eine Risikoanalyse. In dieser Nacht kein APK, außer der Founder verlangt es.
- Keine Secrets, Passwörter, Testkonten oder Signierschlüssel committen oder ausgeben.
- Testsigning nur, wenn `HOOBIRD_TEST_STORE_FILE` und die anderen drei Variablen in der Cloud-Umgebung liegen. Fehlen sie, Debug-Key verwenden und das im Bericht sagen.
- Nie behaupten, ein externes Audit habe stattgefunden.
- Emulator ist Vorprüfung. Abnahme nur auf dem echten Gerät, lokal.

## Startprompt für den Cloud-Agenten

```
Du arbeitest an HooBird, Repo 0xNeonCode/HooBird.
Lies AGENTS.md und docs/cloud-nachtlauf.md und halte dich daran.
Branch: local/voice-record. Nicht main. Nicht cursor/android-v1-milestone-1872.
PR 2 nicht mergen und nicht verändern.
Lege cloud/nacht-2026-12-25 an und arbeite nur dort.
Nachtauftrag in dieser Reihenfolge:
1. QR-Scan härten
2. Sprachnachrichten-Tests
3. Chat-Regressionstests
4. Lokaler Stack und Policy-pytest
5. Doku an den aktuellen Branch ziehen
6. Risikoanalyse QR-Scan
Danach Tests grün, Bericht schreiben, PR gegen local/voice-record.
Kein Push von UnifiedPush/FCM. Kein Deploy. Keine Secrets. Kein APK.
Modell: Grok 4.7, kein Fast Mode.
```

## Was der Founder vor dem Start tun muss

1. Cloud-Agent auf https://cursor.com/agents starten: Repo `0xNeonCode/HooBird`, Branch `local/voice-record`, Modell Grok 4.7, Fast Mode aus.
2. Environment nur für dieses eine Repo. Nicht mit `agent-company` mischen. Beim ersten Start die `.cursor/environment.json` aus dem Repo verwenden.
3. Den Startprompt oben unverändert einfügen. Der alte Kurzprompt mit nur „QR-Scan härten“ gilt nicht mehr.
4. Optional: Test-Signing-Secrets im Cloud-Dashboard, nicht im Repo.
5. Xiaomi-Abnahme bleibt lokal, nach dem Nachtlauf.
