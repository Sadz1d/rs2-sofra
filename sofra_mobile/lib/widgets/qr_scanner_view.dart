import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme/app_theme.dart';

/// Pregled kamere koji prepoznaje QR kodove i javlja njihov sadrzaj preko [onCode]. Dozvolu kamere trazi sam plugin;
/// ako je odbijena ili uredjaj nema upotrebljivu kameru (npr. emulator), umjesto slike se prikazuje jasno objasnjenje
/// i opcija ponovnog pokusaja - ekran oko njega nudi rucni unos koda kao zamjenu.
class QrScannerView extends StatefulWidget {
  const QrScannerView({super.key, required this.onCode});

  final ValueChanged<String> onCode;

  @override
  State<QrScannerView> createState() => _QrScannerViewState();
}

class _QrScannerViewState extends State<QrScannerView> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        widget.onCode(value);
        return;
      }
    }
  }

  String _explain(MobileScannerException error) => switch (error.errorCode) {
    MobileScannerErrorCode.permissionDenied =>
      'Pristup kameri nije dozvoljen. Dozvolite kameru u postavkama telefona ili unesite kod stola ručno.',
    MobileScannerErrorCode.unsupported =>
      'Ovaj uređaj nema kameru koja se može koristiti za skeniranje. Unesite kod stola ručno.',
    _ => 'Kamera trenutno nije dostupna. Unesite kod stola ručno.',
  };

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: SizedBox(
        height: 260,
        child: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, error) => _CameraProblem(
                message: _explain(error),
                onRetry: () async {
                  await _controller.start();
                },
              ),
              placeholderBuilder: (context) => const ColoredBox(
                color: AppColors.dark,
                child: Center(child: CircularProgressIndicator(color: Colors.white)),
              ),
            ),
            const IgnorePointer(child: Center(child: _Frame())),
          ],
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 170,
      height: 170,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white, width: 3),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
    );
  }
}

class _CameraProblem extends StatelessWidget {
  const _CameraProblem({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.dark,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.videocam_off_outlined, color: Colors.white70, size: 40),
            const SizedBox(height: AppSpacing.gap),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: AppSpacing.gap),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white54),
              ),
              onPressed: onRetry,
              child: const Text('Pokušaj ponovo'),
            ),
          ],
        ),
      ),
    );
  }
}
