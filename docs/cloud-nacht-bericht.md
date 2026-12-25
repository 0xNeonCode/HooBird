# Cloud-Nachtbericht 2026-12-25

**Repo:** `0xNeonCode/HooBird`  
**Basis:** `local/voice-record` (`e6d4138`)  
**Nachtbranch:** `cloud/nacht-2026-12-25`  
**PR-Ziel:** `local/voice-record`. Nicht mergen.  
**Nicht angefasst:** `main`, `cursor/android-v1-milestone-1872`, PR 2, Testserver `https://hoobird.0xneoncode.de`.

HooBird bleibt ein experimenteller Prototyp. Kein Store, kein Deploy, kein APK, keine Secrets in diesem Bericht.

## Auftrag und Ergebnis

| Punkt | Ergebnis |
|---|---|
| 1. QR-Scan härten | erledigt |
| 2. Sprachnachrichten-Tests | erledigt, Aufnahmeweg unverändert |
| 3. Chat-Regressionstests | erledigt |
| 4. Lokaler Stack und Policy-pytest | erledigt |
| 5. Doku an diesen Branch | erledigt |
| 6. Risikoanalyse QR-Scan | `docs/risk-check-qr-scan.md` |
| Logo R4 | unverändert |
| Xiaomi-Hörprobe und Geräteabnahme | nicht erledigt, nur am Handy |
| Nacharbeit: Cloud-Install, Stack-Sperre, restliche Doku, weitere Tests | erledigt |

## Was geändert wurde

### QR-Scan

- Fremder QR bleibt auf der Scan-Seite. Nur ein Text, den `parseLinkPayload` annimmt, schließt die Seite.
- Rückkamera zuerst, sonst die erste gemeldete Kamera.
- Keine Kamera, verweigerte Berechtigung, Kamera lässt sich nicht öffnen: Hinweis und „Abtippen“.
- Y-Plane mit größerem Zeilenabstand liest die Füllbytes nicht als Bild. Ein zu kurzes Plane wird nicht über den Puffer gelesen. `pixelStride` wird mitgenommen, falls die Ebene ihn meldet.
- Beim Verlassen stoppt der Bildstrom, die Kamera wird freigegeben. Ein Start, der die Seite überholt, räumt den Controller ab.

### Tests

- QR: gültiger Code, fremder Text, fremder QR, zu kurzes Y-Plane, Zeilenabstand, Rückkamera, Berechtigungstext, Abtippen.
- Sprache: Peak-Gate an der Schwelle 32 und 31, NaN, Halten vor dem Scharfschalten, Sperren vor Abbrechen, Schloss in der Leiste, Wellenform, ruhende Blase ohne Springen, Pegelkappe.
- Chat: Mitscrollen an der Kante, unveränderte Liste, fehlendes Gruppenmitglied bei der Eule, private Quittung bleibt an, Bildansicht mit Speichern und Teilen, zweiter Doppeltipp setzt den Zoom zurück.

Die Aufnahme bleibt bei `record` und `just_audio`. Keine eigene Encoder-Kette.

### Doku

- `docs/android-v1-milestone.md` und `docs/xiaomi-test-checklist.md` beschreiben den Stand von `local/voice-record` plus dieser Nacht: Kamera-Scan, `record`/`just_audio`, Chat-Leiste, Logo R4. Die historischen Läufe bleiben stehen.
- `docs/risk-check-qr-scan.md` neu.
- Diese Datei.
- Nacharbeit: `docs/local-handoff.md` nennt Scan, `record`/`just_audio`, `pynacl` und die Stack-Sperre. `docs/risk-check-voice-v6.md` bleibt der historische AudioRecord-Check und sagt das oben. Die historischen Läufe im Meilenstein sind als damaliger Stand gekennzeichnet.

### Nacharbeit

- Cloud-Install zieht `postgresql-client`, Linux-Desktop-Pakete, `pynacl` und `signedjson` nach.
- `./scripts/up.sh` macht den lokalen Signierschlüssel für den Test lesbar, ohne den Inhalt auszugeben.
- `pytest` und der Recovery-Test nehmen `runtime/hoobird-stack.lock`.
- Weitere Tests: Scan-Seite verlassen, Abtippen während die Kamera angefragt wird, Bildansicht mit Sperre ohne Teilen.

## Tests in dieser Nacht

Umgebung: Flutter 3.47.9. Lokaler Stack über `./scripts/up.sh` auf `127.0.0.1:18008` und `127.0.0.1:18018`. Testserver nicht angerufen.

| Lauf | Ergebnis |
|---|---|
| `flutter analyze` | ohne Befund |
| `flutter test` ohne Recovery | zuerst 51, nach der Nacharbeit 53 bestanden |
| `flutter test test/recovery_live_test.dart` | zuerst bestanden. Ein späterer Lauf parallel zu `pytest` scheiterte mit `Master or user keys not found`. Danach allein bestanden. Nach der Stack-Sperre erneut bestanden, auch während `pytest` lief. |
| `.venv/bin/pytest -q` | 37 bestanden, auch nach der Nacharbeit |

Für den Recovery-Lauf wurde `flutter build linux` gebraucht, kein APK. Der erste Linux-Bau scheiterte am fehlenden `libstdc++`-Linkerpfad und danach am Installationsziel `/usr/local`. Die Bibliothek lag danach im lokalen Bundle.

`cloud-install.sh` zog zuerst `matrix-nio[e2e]` ohne `pynacl`. Die Nacharbeit trägt `pynacl`, `signedjson` und `psql` in die Install-Skripte ein. Der Schlüsselinhalt steht hier nicht.

## Was nur am Handy prüfbar bleibt

- Live-Scan eines ausgedruckten oder auf dem zweiten Display gezeigten Codes.
- Welche Kamera Samsung, Xiaomi/HyperOS, Pixel, Oppo/OnePlus, Motorola und Huawei ohne Google-Dienste wirklich öffnen.
- Berechtigung einmal verweigern und dauerhaft sperren.
- Kamera-LED aus nach dem Verlassen der Scan-Seite.
- Android 7 bis 16, kleiner und großer Schirm, schwaches Gerät.
- Xiaomi-Hörprobe, Sperren, Anruf, Bluetooth.
- Mitscrollen, Live-Lesebestätigung und Bildansicht auf zwei echten Geräten.

Emulator mit Kamerabild lief in dieser Nacht nicht. `/dev/kvm` fehlte. Live-Kamera auf einem Emulator wäre ohnehin kein Gerätebeleg.

## Was hängen blieb oder bewusst liegen blieb

- Geräteabnahme: Cloud sieht weder Xiaomi noch USB.
- APK: in dieser Nacht untersagt, außer der Founder verlangt ihn danach.
- Recovery-Live-Test war gegen Überlappung mit `pytest` empfindlich. Die Nacharbeit setzt eine gemeinsame Sperrdatei.
- Push (UnifiedPush/ntfy oder FCM): Founder-Entscheidung, nicht gebaut.
- PR 2 unverändert und nicht gemergt.

## Nicht getan

Kein Merge, kein Release, kein Deploy, kein Store, kein APK, kein Anruf an den Testserver, keine UnifiedPush- oder FCM-Zustellung, keine Secrets im Diff.
