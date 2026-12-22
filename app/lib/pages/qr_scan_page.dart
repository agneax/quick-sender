import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/util/native/platform_check.dart';
import 'package:quick_sender_app/widget/quick_sender_ui.dart';

/// Scans a receiver QR code (camera on Android/iOS/macOS, or link paste on desktop)
/// and pops with the scanned string.
class QrScanPage extends StatefulWidget {
  const QrScanPage({super.key});

  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  final TextEditingController _linkController = TextEditingController();
  MobileScannerController? _scannerController;
  bool _handled = false;

  bool get _supportsCamera => checkPlatform([TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS]);

  @override
  void initState() {
    super.initState();
    if (_supportsCamera) {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  @override
  void dispose() {
    _scannerController?.dispose();
    _linkController.dispose();
    super.dispose();
  }

  void _complete(String raw) {
    final trimmed = raw.trim();
    if (_handled || trimmed.isEmpty || !mounted) {
      return;
    }
    _handled = true;
    Navigator.of(context).pop(trimmed);
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty && mounted) {
      _linkController.text = text;
    }
  }

  Future<void> _openPasteDialog() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter or paste link'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'http://192.168.1.10:53317',
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              final text = data?.text?.trim();
              if (text != null && text.isNotEmpty) {
                controller.text = text;
              }
            },
            child: const Text('Paste'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Connect'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && result.isNotEmpty) {
      _complete(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;

    if (!_supportsCamera || _scannerController == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Scan QR')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: QuickSenderCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.qr_code_scanner_rounded, size: 44, color: p.accentA),
                    const SizedBox(height: 12),
                    Text(
                      'Paste receiver QR link or IP',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Camera QR scanning is available on Android, iOS, and macOS. On desktop, paste the receiver link or IP below.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: p.muted),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _linkController,
                      decoration: const InputDecoration(
                        hintText: 'http://192.168.1.10:53317',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: _complete,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pasteFromClipboard,
                            icon: const Icon(Icons.content_paste_rounded, size: 18),
                            label: const Text('Paste'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _complete(_linkController.text),
                            icon: const Icon(Icons.send_rounded, size: 18),
                            label: const Text('Connect'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR'),
        actions: [
          IconButton(
            tooltip: 'Toggle flash',
            icon: const Icon(Icons.flash_on_rounded),
            onPressed: () => _scannerController?.toggleTorch(),
          ),
          IconButton(
            tooltip: 'Switch camera',
            icon: const Icon(Icons.cameraswitch_rounded),
            onPressed: () => _scannerController?.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _scannerController!,
            onDetect: (capture) {
              for (final barcode in capture.barcodes) {
                final value = barcode.rawValue ?? barcode.displayValue;
                if (value != null && value.trim().isNotEmpty) {
                  _complete(value);
                  break;
                }
              }
            },
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 2.5),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Text(
                        'Point camera at the receiver QR code',
                        style: TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: _openPasteDialog,
                      icon: const Icon(Icons.link_rounded, size: 18),
                      label: const Text('Paste / Enter Link'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
