import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Builds the camera view; injectable so widget tests can feed codes directly.
typedef ScannerBuilder = Widget Function(BuildContext context, ValueChanged<String> onCode);

Widget cameraScannerBuilder(BuildContext context, ValueChanged<String> onCode) =>
    CameraScanner(onCode: onCode);

/// Continuous QR scanning. Removing the widget stops the camera.
class CameraScanner extends StatefulWidget {
  const CameraScanner({super.key, required this.onCode});
  final ValueChanged<String> onCode;

  @override
  State<CameraScanner> createState() => _CameraScannerState();
}

class _CameraScannerState extends State<CameraScanner> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            for (final b in capture.barcodes) {
              final v = b.rawValue;
              if (v != null && v.isNotEmpty) {
                widget.onCode(v);
                return;
              }
            }
          },
        ),
      );
}
