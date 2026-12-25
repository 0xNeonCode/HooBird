// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright 2026. Legal name of the copyright holder is not recorded in this repository.

import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoobird/link_code.dart';
import 'package:hoobird/ui/link_scan.dart';

void main() {
  test('Der dreizeilige Text und ein gerasterter QR ergeben denselben Code', () {
    const code = LinkCode(childId: '@jonas:hoobird.local', code: 'abc123');
    expect(parseLinkPayload(code.payload)?.childId, '@jonas:hoobird.local');
    expect(parseLinkPayload(code.payload)?.code, 'abc123');
    expect(parseLinkPayload('nur text'), isNull);
    expect(parseLinkPayload('hoobird-link:v1\n\nabc'), isNull);

    final pixels = rasterizeLinkQr(code.payload);
    final side = _side(pixels.length);
    final text = decodeQrPixels(width: side, height: side, argb: pixels);
    expect(parseLinkPayload(text ?? ''), code.payload.isEmpty ? isNull : isNotNull);
    expect(text, code.payload);

    final gray = Uint8List.fromList(List<int>.filled(4, 200));
    final argb = yPlaneToArgb(gray, width: 2, height: 2, rowStride: 2);
    expect(argb.length, 4);
    expect(argb.first & 0xFF, 200);
  });

  test('Ein fremder QR-Text bleibt ohne Verknüpfungscode', () {
    expect(acceptedLinkScan('https://example.invalid/not-a-link'), isNull);
    expect(acceptedLinkScan('nur text'), isNull);
    expect(acceptedLinkScan(null), isNull);
    const code = LinkCode(childId: '@kind:hoobird.local', code: 'zzz');
    expect(acceptedLinkScan(code.payload), code.payload);
  });

  test('Die Rückkamera hat Vorrang, sonst die erste verfügbare', () {
    const front = CameraDescription(
      name: 'front',
      lensDirection: CameraLensDirection.front,
      sensorOrientation: 270,
    );
    const back = CameraDescription(
      name: 'back',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    );
    const external = CameraDescription(
      name: 'ext',
      lensDirection: CameraLensDirection.external,
      sensorOrientation: 0,
    );
    expect(pickScanCamera(const [front, back])?.name, 'back');
    expect(pickScanCamera(const [front, external])?.name, 'front');
    expect(pickScanCamera(const []), isNull);
  });

  test('Verweigerte Kameraberechtigung nennt das Abtippen', () {
    expect(
      cameraProblemFor(CameraException('CameraAccessDenied', 'denied')),
      contains('abgetippt'),
    );
    expect(
      cameraProblemFor(CameraException('CameraAccessDeniedWithoutPrompt', 'denied')),
      contains('verweigert'),
    );
    expect(
      cameraProblemFor(Exception('kaputt')),
      contains('nicht öffnen'),
    );
  });

  test('Ein zu kurzes Y-Plane wird nicht über den Puffer gelesen', () {
    final short = Uint8List.fromList([1, 2, 3]);
    expect(yPlaneToArgb(short, width: 2, height: 2, rowStride: 2), isEmpty);
    expect(yPlaneNeededBytes(width: 2, height: 2, rowStride: 2), 4);
    expect(yPlaneToArgb(Uint8List(0), width: 2, height: 2, rowStride: 4), isEmpty);
  });

  test('Zeilen mit größerem Abstand als die Breite überspringen die Füllbytes', () {
    final plane = Uint8List.fromList([10, 20, 99, 99, 30, 40]);
    final argb = yPlaneToArgb(plane, width: 2, height: 2, rowStride: 4);
    expect(argb.map((pixel) => pixel & 0xFF), [10, 20, 30, 40]);
    expect(yPlaneNeededBytes(width: 2, height: 2, rowStride: 4), 6);

    final strided = Uint8List.fromList([11, 0, 22, 0, 33, 0, 44]);
    final sampled = yPlaneToArgb(strided, width: 2, height: 2, rowStride: 4, pixelStride: 2);
    expect(sampled.map((pixel) => pixel & 0xFF), [11, 22, 33, 44]);
  });

  testWidgets('Ohne Kamera bleibt das Abtippen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LinkScanPage(useCamera: false)));
    expect(find.text('Abtippen'), findsOneWidget);
    await tester.tap(find.text('Abtippen'));
    await tester.pump();
  });

  testWidgets('Mit Kamera bleibt Abtippen sichtbar', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LinkScanPage()));
    expect(find.text('Abtippen'), findsOneWidget);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.textContaining('abgetippt').evaluate().isNotEmpty) break;
    }
    expect(find.text('Abtippen'), findsOneWidget);
    expect(find.text('Code scannen'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Die Scan-Seite lässt sich wieder verlassen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              Navigator.push<void>(
                context,
                MaterialPageRoute(builder: (_) => const LinkScanPage(useCamera: false)),
              );
            },
            child: const Text('öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();
    expect(find.text('Code scannen'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('öffnen'), findsOneWidget);
    expect(find.text('Code scannen'), findsNothing);
  });

  testWidgets('Ein gerastertes Bild wird als Code zurückgegeben', (tester) async {
    const code = LinkCode(childId: '@kind:hoobird.local', code: 'zzz');
    final pixels = rasterizeLinkQr(code.payload);
    final side = _side(pixels.length);
    String? scanned;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              scanned = await Navigator.push<String>(
                context,
                MaterialPageRoute(
                  builder: (_) => LinkScanPage(
                    useCamera: false,
                    debugPixels: (width: side, height: side, argb: pixels),
                  ),
                ),
              );
            },
            child: const Text('öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();
    expect(scanned, code.payload);
  });

  testWidgets('Ein fremder QR schließt die Scan-Seite nicht', (tester) async {
    final pixels = rasterizeLinkQr('https://example.invalid/fremd');
    final side = _side(pixels.length);
    String? scanned = 'noch-offen';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              scanned = await Navigator.push<String>(
                context,
                MaterialPageRoute(
                  builder: (_) => LinkScanPage(
                    useCamera: false,
                    debugPixels: (width: side, height: side, argb: pixels),
                  ),
                ),
              );
            },
            child: const Text('öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();
    expect(find.text('Code scannen'), findsOneWidget);
    expect(find.textContaining('kein HooBird-Verknüpfungscode'), findsOneWidget);
    expect(find.text('Abtippen'), findsOneWidget);
    expect(scanned, 'noch-offen');
    await tester.tap(find.text('Abtippen'));
    await tester.pumpAndSettle();
    expect(scanned, isNull);
    expect(find.text('öffnen'), findsOneWidget);
  });
}

int _side(int length) {
  var side = 1;
  while (side * side < length) {
    side++;
  }
  return side;
}
