import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/gen/strings.g.dart';
import 'package:quick_sender_app/model/state/server/web_share_state.dart';
import 'package:quick_sender_app/provider/local_ip_provider.dart';
import 'package:quick_sender_app/provider/network/server/server_provider.dart';
import 'package:quick_sender_app/provider/settings_provider.dart';
import 'package:quick_sender_app/util/ip_helper.dart';
import 'package:quick_sender_app/util/ui/snackbar.dart';
import 'package:quick_sender_app/widget/dialogs/pin_dialog.dart';
import 'package:quick_sender_app/widget/dialogs/zoom_dialog.dart';
import 'package:quick_sender_app/widget/quick_sender_ui.dart';
import 'package:refena_flutter/refena_flutter.dart';

enum _QuickSaveMode { off, favorites, on }

class ReceiveTab extends StatefulWidget {
  const ReceiveTab({super.key});

  @override
  State<ReceiveTab> createState() => _ReceiveTabState();
}

class _ReceiveTabState extends State<ReceiveTab> with Refena {
  int _selectedIpIndex = 0;
  bool _ensuredWebUpload = false;
  bool _restartingServer = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureWebUploadEnabled();
    });
  }

  Future<void> _ensureWebUploadEnabled() async {
    if (_ensuredWebUpload || !mounted) {
      return;
    }
    final serverState = ref.read(serverProvider);
    if (serverState == null || serverState.web != null) {
      return;
    }
    _ensuredWebUpload = true;
    final settings = ref.read(settingsProvider);
    try {
      await ref
          .notifier(serverProvider)
          .restartServer(
            alias: serverState.alias,
            port: serverState.port,
            https: serverState.https,
            web: WebShareUpload(pin: settings.receivePin),
          );
    } catch (_) {
      // Keep running even if web share restart fails.
    }
  }

  Future<void> _toggleEncryption(bool https) async {
    if (_restartingServer) return;
    setState(() => _restartingServer = true);
    try {
      await ref.notifier(settingsProvider).setHttps(https);
      final serverState = ref.read(serverProvider);
      final settings = ref.read(settingsProvider);
      final currentPin = serverState?.web?.pin ?? settings.receivePin;
      await ref
          .notifier(serverProvider)
          .restartServer(
            alias: settings.alias,
            port: settings.port,
            https: https,
            web: WebShareUpload(pin: currentPin),
          );
    } catch (e) {
      if (mounted) {
        context.showSnackBar('Could not update encryption: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _restartingServer = false);
      }
    }
  }

  Future<void> _togglePin(String? currentPin) async {
    if (_restartingServer) return;
    if (currentPin != null) {
      setState(() => _restartingServer = true);
      try {
        await ref.notifier(serverProvider).setWebPin(null);
      } finally {
        if (mounted) setState(() => _restartingServer = false);
      }
      return;
    }

    final newPin = await showDialog<String>(
      context: context,
      builder: (_) => const PinDialog(
        obscureText: false,
        generateRandom: true,
      ),
    );
    if (newPin == null || newPin.isEmpty || !mounted) {
      return;
    }

    setState(() => _restartingServer = true);
    try {
      final serverState = ref.read(serverProvider);
      if (serverState?.web != null) {
        await ref.notifier(serverProvider).setWebPin(newPin);
      } else {
        final settings = ref.read(settingsProvider);
        await ref
            .notifier(serverProvider)
            .restartServer(
              alias: settings.alias,
              port: settings.port,
              https: settings.https,
              web: WebShareUpload(pin: newPin),
            );
      }
    } finally {
      if (mounted) setState(() => _restartingServer = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    final settings = context.watch(settingsProvider);
    final serverState = context.watch(serverProvider);
    final ips = context.watch(localIpProvider.select((s) => s.localIps));

    final quickSaveMode = settings.quickSave
        ? _QuickSaveMode.on
        : (settings.quickSaveFromFavorites ? _QuickSaveMode.favorites : _QuickSaveMode.off);

    final encrypted = serverState?.https ?? settings.https;
    final port = serverState?.port ?? settings.port;
    final pin = serverState?.web?.pin;
    final safeIndex = ips.isEmpty ? 0 : _selectedIpIndex.clamp(0, ips.length - 1);
    final activeIp = ips.isNotEmpty ? ips[safeIndex] : null;
    final activeUrl = (serverState != null && activeIp != null) ? '${encrypted ? 'https' : 'http'}://$activeIp:$port' : null;
    final activeUrlWithPin = switch ((activeUrl, pin)) {
      (final String u, final String pVal) => '$u/?pin=${Uri.encodeQueryComponent(pVal)}',
      (final String u, null) => u,
      _ => null,
    };

    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxWidth = screenWidth >= 1200 ? 720.0 : 640.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ConnectionChecksCard(),

              // Device alias & IP header
              Text(
                serverState?.alias ?? settings.alias,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                serverState == null
                    ? t.general.offline
                    : (ips.isEmpty ? '#$port' : ips.map((ip) => '$ip (#${ip.visualId})').join(' · ')),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: p.muted),
              ),
              const SizedBox(height: 18),

              // Embedded QR + Link Receive Hero Card
              QuickSenderCard(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: (serverState != null ? p.accentB : p.warning).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: serverState != null ? p.accentB : p.warning,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            serverState != null ? 'Live on port $port · ${encrypted ? 'HTTPS' : 'HTTP'}' : t.general.offline,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: serverState != null ? p.accentB : p.warning,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    Text(
                      'Scan to send files here',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Scan with Quick Sender or open the link in any browser.',
                      style: TextStyle(fontSize: 13, color: p.muted),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),

                    if (activeUrlWithPin != null)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: p.line),
                          boxShadow: [
                            BoxShadow(
                              color: p.accentA.withValues(alpha: 0.12),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: SizedBox(
                          width: 196,
                          height: 196,
                          child: PrettyQrView.data(
                            errorCorrectLevel: QrErrorCorrectLevel.Q,
                            data: activeUrlWithPin,
                            decoration: const PrettyQrDecoration(
                              shape: PrettyQrSmoothSymbol(
                                roundFactor: 0.75,
                                color: Color(0xFF14172B),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: p.soft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.wifi_off_rounded, size: 36, color: p.muted),
                            const SizedBox(height: 8),
                            Text(
                              serverState == null ? 'Server is offline' : 'No local IP found',
                              style: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),

                    if (ips.length > 1) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          for (int i = 0; i < ips.length; i++)
                            ChoiceChip(
                              label: Text(ips[i], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              selected: i == safeIndex,
                              onSelected: (_) => setState(() => _selectedIpIndex = i),
                            ),
                        ],
                      ),
                    ],

                    if (activeUrl != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: p.soft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.line),
                        ),
                        child: SelectableText(
                          activeUrl,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: p.text,
                          ),
                        ),
                      ),
                    ],

                    if (pin != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: p.warning.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.vpn_key_rounded, size: 15, color: p.warning),
                            const SizedBox(width: 6),
                            Text(
                              'PIN: $pin',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.warning),
                            ),
                          ],
                        ),
                      ),
                    ],

                    if (activeUrl != null) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: QuickSenderGradientButton(
                              icon: Icons.content_copy_rounded,
                              label: 'Copy link',
                              onPressed: () async {
                                await Clipboard.setData(ClipboardData(text: activeUrl));
                                if (context.mounted) {
                                  context.showSnackBar(t.general.copiedToClipboard);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: p.line),
                              backgroundColor: p.card,
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () async {
                              await showDialog(
                                context: context,
                                builder: (_) => ZoomDialog(
                                  label: activeUrl,
                                  listenIncomingWebDownloadRequests: false,
                                  pin: pin,
                                ),
                              );
                            },
                            icon: Icon(Icons.tv_rounded, size: 18, color: p.text),
                            label: Text(
                              'Zoom',
                              style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              // Quick Save section
              QuickSenderSectionHeader(title: t.settingsTab.receive.quickSave),
              QuickSenderCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.soft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.bolt_rounded, size: 20, color: p.accentA),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Accept automatically',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: p.text),
                            ),
                            Text(
                              'Skip the request prompt',
                              style: TextStyle(fontSize: 13, color: p.muted),
                            ),
                          ],
                        ),
                      ],
                    ),
                    QuickSenderSegmentedControl<_QuickSaveMode>(
                      value: quickSaveMode,
                      options: [
                        (_QuickSaveMode.off, t.general.off),
                        (_QuickSaveMode.favorites, t.settingsTab.receive.quickSaveFromFavorites),
                        (_QuickSaveMode.on, t.general.on),
                      ],
                      onChanged: (mode) async {
                        final notifier = ref.notifier(settingsProvider);
                        switch (mode) {
                          case _QuickSaveMode.off:
                            await notifier.setQuickSave(false);
                            await notifier.setQuickSaveFromFavorites(false);
                          case _QuickSaveMode.favorites:
                            await notifier.setQuickSave(false);
                            await notifier.setQuickSaveFromFavorites(true);
                          case _QuickSaveMode.on:
                            await notifier.setQuickSaveFromFavorites(false);
                            await notifier.setQuickSave(true);
                        }
                      },
                    ),
                  ],
                ),
              ),

              // Link options
              const QuickSenderSectionHeader(title: 'Link options'),

              QuickSenderCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: p.soft, borderRadius: BorderRadius.circular(12)),
                      child: Icon(Icons.bolt_rounded, size: 20, color: p.accentA),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.webSharePage.autoAccept,
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: p.text),
                          ),
                          Text('Skip approval prompt for browser requests', style: TextStyle(fontSize: 12.5, color: p.muted)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    QuickSenderSwitch(
                      value: settings.receiveViaLinkAutoAccept,
                      onChanged: (v) async => ref.notifier(settingsProvider).setReceiveViaLinkAutoAccept(v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              QuickSenderCard(
                onTap: () => _togglePin(pin),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: p.soft, borderRadius: BorderRadius.circular(12)),
                      child: Icon(Icons.pin_outlined, size: 20, color: p.accentA),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.webSharePage.requirePin,
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: p.text),
                          ),
                          Text(
                            pin != null ? t.webSharePage.pinHint(pin: pin) : 'Protect link with a one-time PIN',
                            style: TextStyle(fontSize: 12.5, color: pin != null ? p.warning : p.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    QuickSenderSwitch(
                      value: pin != null,
                      onChanged: (_) => _togglePin(pin),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              QuickSenderCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: p.soft, borderRadius: BorderRadius.circular(12)),
                      child: Icon(Icons.lock_outline_rounded, size: 20, color: p.accentA),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.webSharePage.encryption,
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: p.text),
                          ),
                          Text(
                            encrypted ? t.webSharePage.encryptionHint : 'Use HTTP for easiest browser compatibility',
                            style: TextStyle(fontSize: 12.5, color: encrypted ? p.warning : p.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    QuickSenderSwitch(
                      value: encrypted,
                      onChanged: _toggleEncryption,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
