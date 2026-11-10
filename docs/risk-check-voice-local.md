# Risikoanalyse — Sprachnachrichten: Opus, Dateiprüfung, Pegelverlauf

**Stand:** 2026-11-10, vor dem Build testserver-9 auf `local/voice-record`

## Ursache des stummen Abspielens (testserver-8)

Auf dem Xiaomi 14 war die Aufnahme in Ordnung, die gesendete Datei nicht.

- Zwei empfangene Nachrichten aus dem App-Cache (23:06 und 23:07) dekodierten auf dem Gerät mit dem Android-Decoder zu Spitze 15 von 32767 (−67 dBFS), also praktisch Stille.
- `stripMp4Metadata` hat die 8-Byte-`free`-Box zwischen `ftyp` und `mdat` entfernt, die Chunk-Offsets in `co64` aber nicht angepasst. Jeder Decoder las ab 8 Bytes hinter dem Audiobeginn und gab Stille aus.
- Gegenprobe: In derselben Datei den Offset um 8 zurückgesetzt, dann Sprache mit Spitze 12533 (−8 dBFS) und 9213 (−11 dBFS) über die volle Länge von 5,06 s und 4,81 s.
- Mikrofon direkt per `AudioRecord` auf dem Gerät gemessen: MIC und DEFAULT liefern −8 bis −21 dBFS Raumschall. `VOICE_COMMUNICATION` liefert auf diesem Gerät fast Stille (Spitze um 100). AEC, NS und AGC würgen den Pegel nicht ab. Die AAC-Encoder `c2.android.aac.encoder` und `OMX.google.aac.encoder` geben einen Testton unverändert zurück.
- Der Mikrofontest in den Einstellungen klang richtig, weil er die Rohdatei abspielte, die nie durch den Filter ging.
- Zweiter Fehler: `VoiceIo.play` hat auf `player.play()` gewartet. Diese Future endet bei `just_audio` erst am Ende der Wiedergabe. Die Blase meldete „spielt“ erst danach, und Pause griff nicht.

## Änderung

- **Format:** Opus in Ogg, mono, 48 kHz, 32 kbit/s ab Android 10, wenn `record` den Encoder meldet. Android 7 bis 9: AAC-LC mono in m4a, 64 kbit/s. Opus ist das Sprachformat von Element und anderen Matrix-Clients.
- **Quelle:** `AndroidAudioSource.mic`. `manageBluetooth: false`, damit `record` nicht von sich aus Bluetooth-SCO startet, sobald ein Freisprechgerät gekoppelt ist (hier eine Xiaomi Watch 5 mit HFP).
- **Unterbrechung:** `pauseResume`. Eine kurze Benachrichtigung pausiert die Aufnahme, danach geht sie weiter. Vorher endete eine Aufnahme nach einem Fokusverlust stumm.
- **Metadaten (nur m4a):** Boxen werden an Ort und Stelle zu einer gleich großen `free`-Box mit Null-Inhalt. Kein Byte verschiebt sich.
- **Dateiprüfung vor dem Senden:** `VoiceAnalyzer.kt` dekodiert die fertige Datei mit dem Plattform-Decoder. Das Gate nutzt den dekodierten Spitzenpegel (unter 32, etwa −60 dBFS, wird nicht gesendet), nicht mehr den Live-Pegel.
- **Pegelverlauf:** 64 Werte aus der dekodierten Datei, gesendet als `org.matrix.msc1767.audio.waveform` (0 bis 1024) zusammen mit `duration`, wie bei Element. Die Blase zeigt den Verlauf über die ganze Nachricht. Gespielte Balken in der Akzentfarbe, Balken am Abspielpunkt höher, Antippen oder Ziehen springt.
- **Empfang:** Fehlt die Wellenform (ältere Nachrichten oder andere Clients), wird sie nach dem ersten Laden aus der Datei berechnet. Alte m4a mit verschobenem Offset werden beim Empfang repariert, wenn die Samples `mdat` genau füllen und die Offsets darüber hinauslaufen. Sonst bleibt die Datei unverändert.
- **Wiedergabe:** `play()` wird nicht mehr abgewartet. Position alle 40 bis 100 ms. Status „spielt“ und „fertig“ kommen aus dem Player.

## Risiken

| Risiko | Warum relevant | Vorbeugung | Erkennung / Nachweis |
|---|---|---|---|
| Container wird beim Senden zerstört | Ursache von testserver-8 | Ogg wird unverändert gesendet. m4a wird nur geleert, nicht gekürzt. Gate dekodiert die Datei. | Test „kein Byte verschiebt sich“. Datei-Peak im Log `HooBirdVoice stop … filePeak=`. |
| Opus-Encoder fehlt oder Ogg-Muxer fehlerhaft | Ab Android 10 Pflicht, aber Herstellerbuilds weichen ab | Nur Opus, wenn SDK ≥ 29 und `isEncoderSupported(opus)`. Sonst AAC. Gate lehnt eine nicht dekodierbare oder stumme Datei ab, statt sie zu senden. | Auf dem Xiaomi per Shell geprüft: `c2.android.opus.encoder`, 3 s Ton → 16 241 Bytes, dekodiert Spitze 8193 über 2,99 s. Andere Hersteller nur am Gerät. |
| Empfänger kann Ogg/Opus nicht abspielen | Älteres HooBird (testserver-8) oder fremde Clients | `just_audio` (ExoPlayer) spielt Ogg/Opus ab Android 5. Element spielt Opus nativ. | testserver-8 auf einem zweiten Gerät ist nicht mehr Referenz: beide Geräte auf testserver-9 bringen. |
| Alte Nachrichten bleiben stumm | Vor dem Fix gesendet | Reparatur beim Empfang. Gilt nur für das eindeutige Muster. | Die zwei echten Dateien vom Xiaomi: Reparatur ergibt byte-gleich die Datei, die mit Sprache dekodierte. |
| Gate verwirft leise Sprache | Alte RMS-Schwelle hat das getan | Schwelle ist Spitze 32 aus der Datei. Raumschall am Xiaomi liegt bei Hunderten bis Tausenden. | Test: Spitze 40 wird gesendet, 15 nicht. Leise Probe am Gerät. |
| Bluetooth-Headset | Ohne SCO nimmt das Handy-Mikrofon auf, auch wenn ein Headset verbunden ist | Bewusst: Handy-Mikrofon ist der verlässliche Weg. Wiedergabe folgt der Systemroute. | Mit verbundener Uhr am Xiaomi aufnehmen. Ein Headset-Mikrofon ist nicht zugesichert. |
| Sperrbildschirm | HyperOS stellt hinter der Sperre stumm | Unverändert: Aufnahme an die sichtbare Activity gebunden. Nach dem Entsperren neue Aufnahme. | Testablauf Sperren/Entsperren. Eine stumm gewordene Datei fängt jetzt das Datei-Gate. |
| Fehlende Mikrofonberechtigung | Ohne `RECORD_AUDIO` keine Aufnahme | Unverändert: `granted`, `denied`, `blocked`; nur `granted` startet. | Am Gerät verweigern, es entsteht keine Datei. |
| Anruf während der Aufnahme | System nimmt das Mikrofon | `pauseResume` pausiert bei Fokusverlust und setzt danach fort. Stumme Datei fängt das Gate. | Anruftest nur am Handy. |
| Analyse dauert auf schwachen Geräten | Dekodieren von bis zu 3 min vor dem Senden | Eigener Thread, 15-s-Budget, danach `decoded=false`, also nicht gesendet und sichtbarer Hinweis. Opus mono dekodiert schnell. | Dauer im Log zwischen `stop requested` und `analyze`. Schwaches Gerät nur am Gerät. |
| Samsung | Eigene Audio-Schicht | Nur System-APIs. Opus/AAC per Weiche. Datei-Gate. | Nicht gelaufen. |
| Pixel | AOSP-nah | Wie oben. | Nicht gelaufen. |
| Oppo / OnePlus | ColorOS beschränkt Mikrofon im Hintergrund | Aufnahme nur im Vordergrund. Datei-Gate. | Nicht gelaufen. |
| Motorola | Andere Audio-Route möglich | Quelle fest MIC, kein SCO. | Nicht gelaufen. |
| Huawei ohne Google-Dienste | Keine Play-Dienste | `record`, `just_audio`, `MediaCodec`: keine Play-Dienste. `com.google.android.gms` nicht in der APK. | Manifest und APK geprüft (testserver-8). Nicht auf Huawei gelaufen. |
| Android 7 bis 9 | Kein Opus-Encoder | AAC-Weg mit geleerten Metadaten und Datei-Gate. | Nur am Gerät. Kein Emulator auf dieser VM (`/dev/kvm` fehlt). |
| Android 16 | targetSdk 36 | Keine neuen Berechtigungen. | Xiaomi läuft auf aktuellem HyperOS. |
| Kleine Bildschirme | Blase darf nicht überlaufen | Blase fest 240 dp breit, Nachrichtenblase bis 320 dp. | Widget-Test. Kleines Gerät nur am Gerät. |
| Emulator täuscht Ton vor | ranchu liefert Nullen | Kein Emulator-Beleg. | Nur Gerät zählt. |
| Kosten oder Secrets | | Keine neuen Dienste, kein Keystore im Repo, Testserver unverändert. | Diff ohne Keys und Konten. |

## Prüftabelle

| Prüfung | Wo | Status | Nachweis |
|---|---|---|---|
| Ursache: Offset nach Entfernen der `free`-Box | Xiaomi per adb | belegt | Spitze 15 → nach Offset-Korrektur 12533 und 9213 |
| Mikrofon und AAC-Encoder auf dem Gerät | Xiaomi per adb | belegt | `AudioRecord`-Matrix, Encoder-Roundtrip |
| Opus/Ogg auf dem Gerät | Xiaomi per adb | belegt | 3-s-Ton, Spitze 8193 nach Dekodieren |
| Unit- und Widget-Tests | automatisch | bestanden | `flutter test` audio_prep, voice_meter, voice_hold, widget: 18 grün |
| Analyzer | automatisch | bestanden | `flutter analyze lib test` ohne Befund |
| Reparatur an echten Dateien | automatisch | bestanden | beide Dateien byte-gleich zur dekodierten Handkorrektur |
| Aufnahme über Opus/Ogg, Datei-Gate, Senden | Xiaomi per adb (testserver-9) | belegt | Log: `format record/opus`, `filePeak=340`, `decoded=true`, `take reason=accept`, 12892 Bytes, 2627 ms |
| Alte stumme m4a-Nachricht spielt nach Reparatur beim Empfang | Xiaomi (testserver-9) | belegt | `analyze mime=audio/mp4a-latm … peak=9213`, Blase zeigt Pegel und Fortschritt 0:03 / 0:04 |
| Pegelverlauf beim Abspielen | Xiaomi (testserver-9) | belegt | Screenshot: gespielte Balken eingefärbt, Zeit läuft mit |
| Neue Opus-Nachricht vom Server laden und hören | Xiaomi + zweites Gerät | nur am Handy | Tippen per adb abgebrochen, Gerät wurde parallel bedient |
| Mit echter Sprache hören | beide Geräte | nur am Handy | adb belegt nur Pegel, nicht Hörbarkeit |
| Sperren/Entsperren, Anruf, Berechtigung verweigert | Xiaomi | nur am Handy | |
| Andere Hersteller, Android 7–9, schwaches Gerät | jeweiliges Gerät | nicht gelaufen | |

APK: `hoobird-arm64-v8a-debug-testserver-9.apk`, SHA-256 `817a3fca5b9a0049a3badf056b393bdb8e4102f1d52f411d43ed1c7cc63ddc09`, lokaler Debug-Schlüssel.
