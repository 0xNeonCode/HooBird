# Risikoanalyse — Sprachnachrichten über record und just_audio

**Stand:** 2026-11-10, nach dem Debug-Build auf `local/voice-record`  
**Änderung:** Aufnahme und Wiedergabe folgen dem 0xProximity-Muster. `record` 6 schreibt AAC-LC in eine m4a-Datei (MediaRecorder). `just_audio` spielt diese Datei. Die eigene Kette AudioRecord → MediaCodec → MediaMuxer ist aus dem App-Pfad entfernt.  
**Gerätebeleg:** noch keiner. Diese Datei ist die Analyse vor dem Build, keine Abnahme. Der Emulator auf dieser VM hat kein `/dev/kvm` und ist deshalb kein Beleg.

## Risiken

| Risiko | Warum relevant | Vorbeugung | Erkennung / Nachweis |
|---|---|---|---|
| Eigene Encode/Mux-Kette knackt oder bleibt stumm | Xiaomi 14, APK -7: Pegel da, Wiedergabe nur ein Knacken | Standardweg ist MediaRecorder über `record`, Wiedergabe über `just_audio`. `VoiceCapture.kt` ist entfernt. | Log `HooBirdVoice` mit `source=record/aacLc` und `decoded=true`. Hörprobe einer 10-s-Aufnahme auf dem Xiaomi und einem zweiten Gerät. |
| Zu leise Aufnahme | Dieselbe APK klang sehr leise | Dieselbe `RecordConfig(encoder: aacLc)` wie in 0xProximity. Quelle ist die MediaRecorder-Standardquelle, nicht `VOICE_RECOGNITION`. Kein eigenes Gain. | Pegel im Chat und im Mikrofontest. Hörprobe. |
| Silence-Gate verwirft leise Sprache | Alte RMS-Schwelle 0,01. Der Xiaomi-Take um 19:56 lag bei `pcmRms` 0,011 | Verworfen wird nur fehlendes Dekodieren oder Peak null (MediaRecorder-Stille, etwa −160 dBFS). Ein echter Peak bleibt, auch wenn die Sprache leise ist. | `flutter test test/audio_prep_test.dart`: RMS 0,009 bei Peak 40 wird akzeptiert. Leise Probe auf dem Xiaomi. |
| Xiaomi / HyperOS stellt das Mikrofon stumm | Sessions am 10.11. um 19:23 als `silenced`, sobald die App nicht mehr vorn war | Kein eigener Vordergrunddienst, wie in 0xProximity. `onPause` bricht die Aufnahme nicht mehr selbst ab. Eine neue Aufnahme nach dem Entsperren startet wieder über `record`. | Log `onPause` / `onResume`. Nach Sperren und Entsperren eine neue Aufnahme. Noch nicht auf dem Gerät gelaufen. |
| Sperrbildschirm | HyperOS behandelt eine Aufnahme hinter der Sperre oft nicht mehr als Vordergrund | Die Halt-Geste und der Mikrofontest laufen nur, während die Activity da ist. Nach dem Entsperren ist eine neue Aufnahme ein neuer `start`. Eine Aufnahme, die genau während der Sperre weiterlaufen soll, ist nicht zugesichert. | Testablauf Schritt Sperren/Entsperren. Beleg erst auf dem Xiaomi. |
| Fehlende Mikrofonberechtigung | Ohne `RECORD_AUDIO` darf nichts aufgenommen werden | `VoiceIo.permission` liefert `granted`, `denied` oder `blocked`. Bei allem außer `granted` startet keine Aufnahme. `denied` fragt erneut, `blocked` öffnet die Systemeinstellungen. | Code in `conversation.dart` (`_beginVoice`, `_explainMic`). Am Gerät: Berechtigung verweigern, es darf keine Datei entstehen. |
| Anruf während der Aufnahme | Das System nimmt dem Recorder das Mikrofon | Die App hört den Telefonstatus nicht ab und bricht nicht selbst ab. Wird die Datei dadurch stumm oder unspielbar, greift das Gate (Peak null oder Decode-Fehler). Sprache, die vor dem Anruf schon einen Peak hatte, kann trotzdem gesendet werden. | Noch kein Anruftest. Auf dem Xiaomi: Aufnahme starten, Anruf annehmen, Datei anhören oder ablehnen sehen. Log `HooBirdVoice`. |
| Bluetooth-Headset | Route hängt am System, nicht an der App | Kein eigenes Audio-Routing. MediaRecorder und `just_audio` nehmen die gerade aktive Systemroute. | Nur prüfen, wenn ein Headset da ist. Sonst offen. |
| Samsung | Eigene Berechtigungs- und Akku-Regeln, manchmal ein getrenntes Mikrofon-Schalter | Dieselben System-APIs, keine Samsung-SDK. Eine verweigerte Berechtigung startet keine Aufnahme. | Nicht auf einem Samsung gelaufen. Nur am Gerät prüfbar. |
| Pixel | Nahe am AOSP-Verhalten, guter Vergleich zum Xiaomi | Dieselbe MediaRecorder-Konfiguration, kein Pixel-Sonderweg. | Nicht auf einem Pixel gelaufen. Nur am Gerät prüfbar. |
| Oppo / OnePlus | ColorOS und OxygenOS beschränken Hintergrund und Mikrofon | Aufnahme ist an die sichtbare Activity gebunden. Keine Hersteller-SDK. | Nicht gelaufen. Nur am Gerät prüfbar. |
| Motorola | Nahe an Android, andere Audio-Route möglich | System-APIs, keine Motorola-SDK. | Nicht gelaufen. Nur am Gerät prüfbar. |
| Huawei ohne Google-Dienste | Play-Dienste fehlen. Eine Abhängigkeit davon würde den Start verhindern | `record` und `just_audio` ziehen keine Google-Play-Dienste. `RECORD_AUDIO` ist kein Pflicht-Hardware-Feature. minSdk 24. | Abhängigkeiten und Manifest gelesen. Auf einem Huawei nicht gestartet. |
| Android 7 bis 16 | minSdk 24, compileSdk und targetSdk 36 | MediaRecorder-AAC und die ExoPlayer-Wiedergabe von `just_audio` sind Systembestandteile in diesem Bereich. Kein API-Sonderweg pro Version. | Nicht auf jedem API-Level gelaufen. Diese VM hat keinen brauchbaren Emulator (`/dev/kvm` fehlt). |
| Kleine und große Bildschirme | Die Halt-Geste und die Aufnahmeanzeige müssen sichtbar bleiben | Die bestehende Flutter-Oberfläche ist unverändert. Kein neues festes Pixelmaß. | Nicht auf mehreren Dichten geprüft. Nur am Gerät bzw. mit einem Emulator prüfbar. |
| Schwache Geräte | Kurzer Speicher oder langsame CPU kann den Start oder das Dekodieren verzögern | Split-APKs, eine ABI pro Datei. Die Plugins nehmen die Aufnahme und die Wiedergabe aus dem UI-Thread. Das Gate lehnt eine leere oder unspielbare Datei ab, statt sie zu senden. | Nicht auf einem schwachen Gerät gelaufen. |
| Emulator täuscht Ton vor | ranchu liefert oft nur etwa 0,4 s echten Ton, danach Nullen | Emulator höchstens als Vorprüfung, ob eine Datei entsteht. Abnahme nur auf dem Xiaomi. Auf dieser VM entfällt auch das, weil `/dev/kvm` fehlt. | Eine volle 10-s-Aufnahme nur vom Handy werten. |
| Anderer Signatur-Key | APK -7 ist mit dem Debug-Zertifikat `5c905a33…` signiert | Dieser Build nutzt den lokalen Debug-Schlüssel, keinen Schlüssel aus dem Repo. Vor dem Installieren HooBird auf dem Xiaomi einmal deinstallieren. | `apksigner` zeigt ein anderes Zertifikat als `5c905a33…`. Installation erst nach der Deinstallation. |
| Metadaten-Stripper lehnt eine gültige m4a ab | `stripMp4Metadata` erwartet eine `ftyp`-MP4 | MediaRecorder-AAC ist dieses Format. Ohne `ftyp` wird nicht gesendet. | Sendefehler „kein gültiges AAC“ im Chat. Der MP4-Test in `audio_prep_test` bleibt grün. |
| Kosten oder Secrets | Keystore und Testkonten dürfen nicht ins Repo | Keine neuen Dienste. Testserver bleibt `https://hoobird.0xneoncode.de`. Kein Keystore im Commit. | Diff ohne Keys und ohne Konten. |

## Prüftabelle

| Prüfung | Wo | Status | Nachweis |
|---|---|---|---|
| Gate: zu kurz, leer, Peak null, Decode-Fehler abgelehnt; leise Sprache mit Peak bleibt | automatisch | bestanden, 10.11.2026 | `flutter test` für `audio_prep_test` und `voice_meter_test`, 9 Tests grün |
| Analyzer der geänderten Dart-Dateien | automatisch | bestanden | `flutter analyze` ohne Befund |
| Debug-APK für den Testserver, Split, arm64-v8a | lokal | gebaut, nicht installiert | `app-arm64-v8a-debug.apk`, 60915017 Bytes, SHA-256 `9decdcdd4c46ef7e331519a7a78f78219d764101106c3e45df6f6f69dbc9e272`. Kernel enthält `https://hoobird.0xneoncode.de`. Signer SHA-256 `2b95de4aa12da517ff306c7d4ae5a8d9dcbee4fc7ef4c438b2db75209dceae06`, nicht das Zertifikat von APK -7. |
| Aufnahme, Wiedergabe, Mikrofontest | Emulator | nicht gelaufen | kein `/dev/kvm`. Ein Emulator-Ton wäre ohnehin nur ein schwacher Beleg. |
| 10 s normale Lautstärke, auf beiden Seiten verständlich | nur Xiaomi und zweites Gerät | nur am Handy | |
| Ruhige Sprache wird nicht verworfen | nur Xiaomi | nur am Handy | |
| Wiedergabe ohne Knacken | nur Xiaomi | nur am Handy | |
| Nach Sperren und Entsperren | nur Xiaomi | nur am Handy | |
| Anruf während der Aufnahme | nur Xiaomi | nur am Handy | |
| Mikrofon verweigert oder dauerhaft blockiert | nur Xiaomi | nur am Handy | |
| Bluetooth-Headset | nur am Handy, falls vorhanden | offen | |
| Samsung, Pixel, Oppo/OnePlus, Motorola, Huawei ohne GMS, Android 7 und 16, schwaches Gerät, andere Displaygröße | nur am jeweiligen Gerät | nicht gelaufen | |

## Kurzer Testablauf für das Xiaomi 14

Die APK wird hier nicht installiert. Die arm64-Datei liegt auch unter `~/Downloads/hoobird-arm64-v8a-debug-testserver-8.apk`, SHA-256 `9decdcdd4c46ef7e331519a7a78f78219d764101106c3e45df6f6f69dbc9e272`, 60915017 Bytes.

1. HooBird auf dem Xiaomi deinstallieren. Der neue lokale Debug-Schlüssel ist nicht das Zertifikat von APK -7.
2. Die arm64-Debug-APK installieren und als Testkontakt an `https://hoobird.0xneoncode.de` anmelden. Konten nur aus `~/Downloads/HooBird-TEST-ACCOUNTS.txt`.
3. `~/Android/platform-tools/adb logcat -s HooBirdVoice` starten.
4. Einstellungen → Mikrofontest: aufnehmen und lokal abhören. Erwartet `decision=accept` und `source=record/aacLc`.
5. Im Chat die Mikrofontaste halten, etwa 10 Sekunden in normaler Lautstärke sprechen, loslassen.
6. Beim Absender abspielen und dieselbe Nachricht auf einem zweiten Gerät abspielen. Beide müssen verständlich sein, ohne bloßes Knacken.
7. Gerät sperren und entsperren, danach erneut eine kurze Sprachnachricht aufnehmen und abspielen.
