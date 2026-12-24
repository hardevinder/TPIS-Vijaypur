import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../design/components.dart';
import '../design/tokens.dart';

/// Reads one barcode or QR code and returns its text. The text is only used
/// as a search term or field value; nothing is opened from it.
Future<String?> scanCode(BuildContext context) => Navigator.of(context)
    .push<String>(MaterialPageRoute(builder: (_) => const _ScanPage()));

class _ScanPage extends StatefulWidget {
  const _ScanPage();
  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> {
  final _controller =
      MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _found(BarcodeCapture c) {
    final text = c.barcodes.firstOrNull?.rawValue?.trim() ?? '';
    if (_done || text.isEmpty) return;
    _done = true;
    HapticFeedback.mediumImpact();
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scan Code'), actions: [
          IconButton(
              tooltip: 'Torch',
              onPressed: _controller.toggleTorch,
              icon: const Icon(Icons.flashlight_on_rounded)),
        ]),
        body: Column(children: [
          Expanded(
            child: MobileScanner(
              controller: _controller,
              onDetect: _found,
              errorBuilder: (context, error, _) => Center(
                child: EmptyState(
                    icon: Icons.no_photography_rounded,
                    title: 'Camera not available',
                    message: error.errorCode ==
                            MobileScannerErrorCode.permissionDenied
                        ? 'Allow camera access for this app in Android settings, or type the code instead.'
                        : 'Type the code instead.'),
              ),
            ),
          ),
          const SafeArea(
            top: false,
            child: Padding(
                padding: EdgeInsets.all(Space.l),
                child: Text('Point the camera at a barcode or QR code.')),
          ),
        ]),
      );
}
