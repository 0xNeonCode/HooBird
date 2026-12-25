// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright 2026. Legal name of the copyright holder is not recorded in this repository.

import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../link_code.dart';

/// Prefer the back camera. If none is listed, use the first available camera.
CameraDescription? pickScanCamera(List<CameraDescription> cameras) {
  if (cameras.isEmpty) return null;
  for (final camera in cameras) {
    if (camera.lensDirection == CameraLensDirection.back) return camera;
  }
  return cameras.first;
}

/// Hint when the camera cannot be used. Typing the code stays available.
String cameraProblemFor(Object error) {
  if (error is CameraException) {
    switch (error.code) {
      case 'CameraAccessDenied':
      case 'CameraAccessDeniedWithoutPrompt':
      case 'CameraAccessRestricted':
        return 'Kamerazugriff verweigert. Der Code kann abgetippt werden.';
    }
  }
  return 'Die Kamera lässt sich nicht öffnen. Der Code kann abgetippt werden.';
}

/// A decoded picture closes the scan page only when [parseLinkPayload] accepts it.
String? acceptedLinkScan(String? text) {
  if (text == null || parseLinkPayload(text) == null) return null;
  return text;
}

/// Camera scan of a parent-link QR. Typing the code stays available when the
/// camera is missing or the picture is not a code. `camera` and `zxing2` are
/// BSD-licensed. This screen does not use a paid scanner.
class LinkScanPage extends StatefulWidget {
  const LinkScanPage({super.key, this.useCamera = true, this.debugPixels});

  final bool useCamera;

  /// When set, the page decodes this picture instead of opening a camera.
  final ({int width, int height, Int32List argb})? debugPixels;

  @override
  State<LinkScanPage> createState() => _LinkScanPageState();
}

class _LinkScanPageState extends State<LinkScanPage> {
  CameraController? _camera;
  var _busy = false;
  var _closed = false;
  String? _problem;
  String? _scanHint;

  @override
  void initState() {
    super.initState();
    final pixels = widget.debugPixels;
    if (pixels != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _closed) return;
        final text = decodeQrPixels(width: pixels.width, height: pixels.height, argb: pixels.argb);
        _acceptDecoded(text);
      });
      return;
    }
    if (widget.useCamera) unawaited(_openCamera());
  }

  Future<void> _openCamera() async {
    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (_closed || !mounted) return;
      final chosen = pickScanCamera(cameras);
      if (chosen == null) {
        setState(() => _problem = 'Keine Kamera. Der Code kann abgetippt werden.');
        return;
      }
      controller = CameraController(chosen, ResolutionPreset.medium, enableAudio: false);
      await controller.initialize();
      if (_closed || !mounted) {
        await _releaseCamera(controller);
        return;
      }
      await controller.startImageStream(_onFrame);
      if (_closed || !mounted) {
        await _releaseCamera(controller);
        return;
      }
      setState(() => _camera = controller);
    } catch (error) {
      await _releaseCamera(controller);
      if (_closed || !mounted) return;
      setState(() => _problem = cameraProblemFor(error));
    }
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_busy || _closed || !mounted) return;
    _busy = true;
    try {
      if (image.planes.isEmpty) return;
      final plane = image.planes.first;
      final argb = yPlaneToArgb(
        plane.bytes,
        width: image.width,
        height: image.height,
        rowStride: plane.bytesPerRow,
        pixelStride: plane.bytesPerPixel ?? 1,
      );
      if (argb.isEmpty) return;
      final text = decodeQrPixels(width: image.width, height: image.height, argb: argb);
      _acceptDecoded(text);
    } catch (_) {
      // The next frame can still be a code.
    } finally {
      _busy = false;
    }
  }

  void _acceptDecoded(String? text) {
    if (!mounted || _closed) return;
    final accepted = acceptedLinkScan(text);
    if (accepted == null) {
      if (text != null) {
        setState(() {
          _scanHint =
              'Das ist kein HooBird-Verknüpfungscode. Die Seite bleibt offen. Der Code kann abgetippt werden.';
        });
      }
      return;
    }
    Navigator.pop(context, accepted);
  }

  Future<void> _releaseCamera(CameraController? camera) async {
    if (camera == null) return;
    try {
      if (camera.value.isStreamingImages) {
        await camera.stopImageStream();
      }
    } catch (_) {}
    try {
      await camera.dispose();
    } catch (_) {}
  }

  @override
  void dispose() {
    _closed = true;
    final camera = _camera;
    _camera = null;
    unawaited(_releaseCamera(camera));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final preview = camera != null && camera.value.isInitialized;
    return Scaffold(
      appBar: AppBar(title: const Text('Code scannen')),
      body: Column(
        children: [
          Expanded(
            child: preview
                ? CameraPreview(camera)
                : Center(
                    child: Text(
                      _problem ?? (widget.debugPixels != null ? 'Bild wird gelesen.' : 'Kamera wird geöffnet.'),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_scanHint != null) ...[
                  Text(_scanHint!),
                  const SizedBox(height: 8),
                ],
                const Text('Wenn die Kamera nichts erkennt, den Code abtippen. Der Scan beweist keine Sorgeberechtigung.'),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Abtippen'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
