# HooBird — Cloud-Nachtlauf

**Stand:** 2026-12-25  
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
- Logo R4: Eule, `app/assets/brand/hoobird-mark.png`, Android-Launcher und `OwlMark`
- Lokaler Stack: Synapse `127.0.0.1:18008`, Policy `127.0.0.1:18018`

## Nachtauftrag

Nur Arbeit, die ohne Handy und ohne Founder-Entscheidung fertig werden kann.

1. Branch `cloud/nacht-2026-12-25` von `local/voice-record` anlegen.
2. Logo R4 unverändert lassen, außer ein Test oder Pfad ist kaputt.
3. QR-Scan härten: Fehlerpfade, Abtippen bleibt, Unit-Tests. Live-Kamera auf dem Emulator nicht als Gerätebeleg werten.
4. Automatische Tests grün halten: `flutter analyze`, `flutter test` ohne Live-Recovery, Policy-`pytest` wenn der lokale Stack läuft.
5. Bericht nach `docs/cloud-nacht-bericht.md`: was geändert wurde, welche Tests liefen, was nur am Handy prüfbar bleibt.
6. PR gegen `local/voice-record` öffnen. Nicht mergen.

## Nicht in dieser Nacht

- Push-Zustellung (UnifiedPush/ntfy oder FCM) — Entscheidung liegt beim Founder
- SAS, Identitäts-QR, Bluetooth
- Anrufe, Umfragen, allgemeine Dateien, verschwindende Nachrichten
- Xiaomi-Abnahme, zweites Gerät, Bluetooth-Headset
- Store, Produktionssignatur, Deploy, Merge von PR 2
- Testserver `https://hoobird.0xneoncode.de` umbauen
- Kostenpflichtige Dienste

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
Nachtauftrag: QR-Scan härten, Tests grün, Bericht schreiben, PR gegen local/voice-record.
Kein Push von UnifiedPush/FCM. Kein Deploy. Keine Secrets.
Modell: Grok 4.7, kein Fast Mode.
```

## Was der Founder vor dem Start tun muss

1. Cloud-Agent auf https://cursor.com/agents starten: Repo `0xNeonCode/HooBird`, Branch `local/voice-record`, Modell Grok 4.7, Fast Mode aus.
2. Environment nur für dieses eine Repo. Nicht mit `agent-company` mischen. Beim ersten Start die `.cursor/environment.json` aus dem Repo verwenden.
3. Optional: Test-Signing-Secrets im Cloud-Dashboard, nicht im Repo.
4. Xiaomi-Abnahme bleibt lokal, nach dem Nachtlauf.
