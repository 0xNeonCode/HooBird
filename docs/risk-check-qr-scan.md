# Risikoanalyse QR-Scan

**Stand:** 2026-12-25, nach der Scan-Härtung auf `cloud/nacht-2026-12-25`  
**Gegenstand:** Eltern-Verknüpfung per QR. Zeichnen, scannen (`camera` 0.12.2, `zxing2` 0.2.4), abtippen.  
**Nicht Gegenstand:** SAS, Identitäts-QR, Bluetooth, Push.

Der Scan beweist keine Sorgeberechtigung, kein Alter und keine Nähe. `parseLinkPayload` bleibt die Prüfung. Ein bestandener Unit- oder Widget-Test ist keine Geräteabnahme. Live-Kamera auf einem Emulator zählt nicht als Gerätebeleg. In dieser Nacht lief kein Emulator mit Kamerabild und kein Telefon. `/dev/kvm` fehlte.

minSdk folgt Flutter (`flutter.minSdkVersion`, in diesem Stand Android 7 / API 24). compileSdk und targetSdk sind 36. `CAMERA` steht im Manifest. `android.hardware.camera` ist nicht verlangt, damit ein Gerät ohne Kamera die App weiter installieren und den Code abtippen kann. `camera_android_camerax` braucht keine Google-Play-Dienste.

## Was die Härtung ändert

- Ein fremder QR schließt die Scan-Seite nicht. Nur ein Text, den `parseLinkPayload` annimmt, geht zurück.
- Die Rückkamera hat Vorrang. Fehlt sie, nimmt die App die erste gemeldete Kamera.
- Keine Kamera, verweigerte Berechtigung, Kamera lässt sich nicht öffnen: Hinweis und „Abtippen“.
- Ein Y-Plane mit `rowStride` größer als die Breite überspringt die Füllbytes. Ein zu kurzes Plane wird nicht über den Puffer gelesen.
- Beim Verlassen stoppt die App den Bildstrom und gibt die Kamera frei.

## Risiken

| Risiko | Warum relevant | Vorbeugung | Erkennung | Nur am Handy prüfbar |
|---|---|---|---|---|
| Fremder QR schließt die Seite oder füllt die Felder falsch | Jeder lesbare QR ist zuerst nur Text | `acceptedLinkScan` lässt nur `parseLinkPayload` durch. Die Seite bleibt offen und zeigt den Hinweis. | Widget-Test: fremder gerasterter QR, Seite bleibt, „Abtippen“ schließt ohne Code. | Ob ein echter fremder Ausdruck dasselbe tut. |
| Falscher oder unvollständiger HooBird-Text | Abtippen und Scan können Müll liefern | Dieselbe Prüfung vor dem Einlösen. Leere Kind-ID oder leerer Code fallen durch. | Unit-Test für gültigen dreizeiligen Text und für fremden Text. | Einlösen gegen den lokalen Stack oder den späteren Testserver, nicht in dieser Nacht gegen den Testserver. |
| Rückkamera fehlt oder die Liste beginnt mit der Frontkamera | Selfie-Kamera sieht den Code auf dem anderen Display schlechter | `pickScanCamera` nimmt die erste Rückkamera, sonst die erste Kamera. | Unit-Test mit Front-, Rück- und externer Kamera. | Welche Linse HyperOS, One UI und die anderen wirklich öffnen. |
| Keine Kamera | Tablets, kaputte Module, manche Emulatoren | Manifest verlangt die Kamera nicht. Leere Liste: Hinweis und Abtippen. | Widget-Test ohne Kamera zeigt „Abtippen“. | Gerät ohne Kameramodul oder mit deaktivierter Kamera. |
| Berechtigung verweigert oder dauerhaft verweigert | Ohne `CAMERA` keine Vorschau | `CameraAccessDenied`, `CameraAccessDeniedWithoutPrompt`, `CameraAccessRestricted`: Hinweis und Abtippen. | Unit-Test auf die Hinweistexte. | Systemdialog einmal verweigern, dann in den Einstellungen sperren, App neu öffnen. |
| Kamera lässt sich nicht öffnen | Andere App hält die Kamera, HAL-Fehler, fehlende Berechtigung nach Update | Fangnetz um `availableCameras`, `initialize` und `startImageStream`. Hinweis und Abtippen. | Derselbe Hinweistext im Unit-Test für einen allgemeinen Fehler. | Kamera in einer anderen App öffnen, dann HooBird-Scan starten. |
| `rowStride` größer als die Breite | Android legt oft Füllbytes ans Zeilenende | `yPlaneToArgb` liest nur `width` Werte je Zeile und springt mit `rowStride`. | Unit-Test mit Abstand 4 bei Breite 2. | Ob das Xiaomi und die anderen Geräte wirklich `bytesPerRow` größer als die Breite liefern. |
| `pixelStride` größer als 1 | Manche Y-Planes legen jedes Sample mit Lücke ab | `pixelStride` aus `bytesPerPixel`, sonst 1. | Unit-Test mit Pixelabstand 2. | Ob ein Herstellergerät `bytesPerPixel` ungleich 1 meldet. |
| Zu kurzes Y-Plane | Letzte Zeile ohne Füllbytes, abgeschnittener Puffer | Benötigte Länge wird vorher gerechnet. Zu kurz: leere Liste, kein Wurf, kein Lesen hinter dem Puffer. | Unit-Test mit 3 Bytes für 2×2. | Ob ein Live-Frame auf einem schwachen Gerät abgeschnitten ankommt. |
| Bildstrom läuft nach dem Verlassen weiter | Kamera bleibt belegt, Akku, Datenschutz | `dispose` setzt die Seite auf geschlossen, stoppt den Strom und ruft `dispose` am Controller. Ein später Start räumt den Controller wieder ab. | Im Code. Widget-Tests öffnen keine echte Kamera. | Scan öffnen, zurückgehen, prüfen dass die Kamera-LED ausgeht und eine andere App die Kamera bekommt. |
| Seite verlassen, während die Kamera noch öffnet | Controller ohne Besitzer | Nach jedem `await` prüft die Seite, ob sie noch lebt, und gibt die Kamera sonst frei. | Im Code. | Schnell öffnen und sofort zurück. |
| Dunkles Zimmer, Spiegelung, kleiner Code | zxing braucht Kontrast und Ruhe | Abtippen bleibt immer sichtbar. Der Scan behauptet keine Erkennung, wenn nichts kommt. | Decoder-Test mit selbst gerastertem QR. | Ausdruck und Display des anderen Telefons, klein und groß, hell und dunkel. |
| Samsung One UI | Eigene Kamera-HAL, Berechtigungsdialog | Nur `camera` und `zxing2`, keine Hersteller-API. | Nicht gelaufen. | Scan, Verweigern, Rückkamera, Verlassen. |
| Xiaomi / HyperOS | Berechtigung und Kamera im Hintergrund, Autostart | Scan nur auf der sichtbaren Seite. Verlassen gibt die Kamera frei. | Nicht gelaufen. Die Xiaomi-Abnahme bleibt lokal. | Dieselben Schritte auf dem Xiaomi 14. |
| Pixel | AOSP-nah, Referenz für CameraX | Wie oben. | Nicht gelaufen. | Scan und Berechtigung. |
| Oppo / OnePlus / ColorOS | Kamera im Hintergrund oft tot, eigene Berechtigungsdialoge | Scan nur im Vordergrund. Abtippen bleibt. | Nicht gelaufen. | Scan, Home-Taste, zurück in die App. |
| Motorola | Andere Kamera-Liste, manchmal keine klare Rückkamera | Rückkamera, sonst die erste. | Nicht gelaufen. | Welche Kamera öffnet. |
| Huawei ohne Google-Dienste | Kein Play-Services-Scanner | `camera` und `zxing2`, kein ML Kit, kein `com.google.android.gms` als Scanweg. | Abhängigkeit und Manifest. Kein APK in dieser Nacht. | Installation und Scan auf einem Huawei ohne GMS. |
| Android 7 bis 9 | Ältere Camera2-Pfade, API 24 als Untergrenze | Dieselbe Flutter-Kamera. Abtippen bleibt. | Nicht gelaufen. | Scan auf API 24 bis 28. |
| Android 10 bis 15 | Übliche CameraX-Geräte | Wie oben. | Nicht gelaufen. | Scan auf einem aktuellen Gerät. |
| Android 16 | targetSdk 36 | Keine neue Scan-Berechtigung. | Nicht gelaufen. | Scan auf API 36. |
| Kleiner Bildschirm | Vorschau und „Abtippen“ können sich drängen | Vorschau nimmt den Restplatz, Knopf bleibt unten. | Widget-Test sieht „Abtippen“. | Gerät um 320 dp Breite, große Schrift. |
| Großer Bildschirm, Tablet, Querformat | Vorschau skaliert, Code liegt nicht in der Mitte | Dieselbe Seite. Abtippen bleibt. | Nicht gelaufen. | Tablet und Querformat. |
| Schwaches Gerät | Jeder Frame wird nach ARGB gewandelt und dekodiert | Ein Frame zur Zeit (`_busy`). Fehler im Frame lässt den nächsten zu. | Im Code. | Altes 2-GB-Gerät, Scan über eine Minute, Wärme und Abbruch. |
| Emulator täuscht die Kamera vor | Virtuelle Szene ist kein Ausdruck | Live-Kamera auf dem Emulator zählt nicht als Gerätebeleg. | In dieser Nacht kein Emulatorlauf. | Nur das echte Gerät. |
| Kosten oder Secrets | | Kein bezahlter Scanner, keine neuen Konten, Testserver unangetastet. | Diff ohne Schlüssel. | — |

## Prüftabelle

| Prüfung | Wo | Status | Nachweis |
|---|---|---|---|
| Gültiger gerasterter Code schließt die Seite | Widget-Test | bestanden | `test/link_code_test.dart` |
| Fremder Text und fremder QR bleiben ohne Code | Unit- und Widget-Test | bestanden | dieselbe Datei |
| Zu kurzes Y-Plane | Unit-Test | bestanden | dieselbe Datei |
| Zeilenabstand größer als die Breite | Unit-Test | bestanden | dieselbe Datei |
| Rückkamera vor Frontkamera | Unit-Test | bestanden | dieselbe Datei |
| Abtippen ohne Kamera | Widget-Test | bestanden | dieselbe Datei |
| Verweigerte Berechtigung, Hinweistext | Unit-Test | bestanden | dieselbe Datei |
| Live-Scan eines ausgedruckten Codes | Telefon | nur am Handy | nicht gelaufen |
| LED aus nach Verlassen | Telefon | nur am Handy | nicht gelaufen |
| Samsung, Xiaomi, Pixel, Oppo/OnePlus, Motorola, Huawei ohne GMS | jeweiliges Gerät | nicht gelaufen | |
| Android 7 bis 16, kleiner und großer Schirm, schwaches Gerät | jeweiliges Gerät | nicht gelaufen | |

Kein externes Audit. Kein APK in dieser Nacht.
