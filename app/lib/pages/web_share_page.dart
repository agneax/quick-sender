import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/gen/strings.g.dart';
import 'package:quick_sender_app/model/cross_file.dart';
import 'package:quick_sender_app/model/state/send/web/web_download_state.dart';
import 'package:quick_sender_app/model/state/server/server_state.dart';
import 'package:quick_sender_app/model/state/server/web_share_state.dart';
import 'package:quick_sender_app/provider/local_ip_provider.dart';
import 'package:quick_sender_app/provider/network/server/server_provider.dart';
import 'package:quick_sender_app/provider/settings_provider.dart';
import 'package:quick_sender_app/util/ui/snackbar.dart';
import 'package:quick_sender_app/widget/dialogs/pin_dialog.dart';
import 'package:quick_sender_app/widget/dialogs/zoom_dialog.dart';
import 'package:quick_sender_app/widget/quick_sender_ui.dart';
import 'package:quick_sender_isolates/util/sleep.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

final _logger = Logger('WebSharePage');

enum _ServerState { initializing, running, error, stopping }

/// Shares a link with web browsers, in one of two modes:
/// - send: offers [WebSharePage.files] for download.
/// - receive: serves the upload page so browsers can upload files to this device.
class WebSharePage extends StatefulWidget {
  /// The files offered for download (share via link).
  /// `null` serves the upload page instead (receive via link).
  final List<CrossFile>? files;

  const WebSharePage({this.files, super.key});

  @override
  State<WebSharePage> createState() => _WebSharePageState();
}

class _WebSharePageState extends State<WebSharePage> with Refena {
  _ServerState _stateEnum = _ServerState.initializing;
  bool _encrypted = false;
  String? _initializedError;
  int _selectedIpIndex = 0;

  bool get _sendMode => widget.files != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _init(encrypted: false);
    });
  }

  void _init({required bool encrypted}) async {
    final settings = ref.read(settingsProvider);
    setState(() {
      _stateEnum = _ServerState.initializing;
      _encrypted = encrypted;
      _initializedError = null;
    });
    await sleepAsync(500);
    try {
      final files = widget.files;
      final previousWeb = ref.read(serverProvider)?.web;
      final webPin = previousWeb != null ? previousWeb.pin : (files == null ? settings.receivePin : null);

      if (files != null) {
        await ref
            .notifier(serverProvider)
            .restartServerWithWebDownload(
              alias: settings.alias,
              port: settings.port,
              https: _encrypted,
              files: files,
              pin: webPin,
            );
      } else {
        await ref
            .notifier(serverProvider)
            .restartServer(
              alias: settings.alias,
              port: settings.port,
              https: _encrypted,
              web: WebShareUpload(pin: webPin),
            );
      }
      if (mounted) {
        setState(() {
          _stateEnum = _ServerState.running;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _stateEnum = _ServerState.error;
          _initializedError = e.toString();
        });
      }
    }
  }

  Future<void> _revertServerState() async {
    await ref.notifier(serverProvider).restartServerFromSettings();
  }

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;

    return PopScope(
      onPopInvokedWithResult: (_, _) async {
        if (_stateEnum == _ServerState.initializing || _stateEnum == _ServerState.stopping) {
          return;
        }

        setState(() {
          _stateEnum = _ServerState.stopping;
        });
        await sleepAsync(250);
        try {
          await _revertServerState();
        } catch (e) {
          _logger.warning('Failed to restore the server', e);
        }
        await sleepAsync(250);

        if (context.mounted) {
          context.pop();
        }
      },
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            _sendMode ? t.webSharePage.title : t.webReceivePage.title,
            style: TextStyle(fontWeight: FontWeight.w800, color: p.text),
          ),
        ),
        body: QuickSenderBackground(
          child: Builder(
            builder: (context) {
              if (_stateEnum != _ServerState.running) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_stateEnum == _ServerState.initializing || _stateEnum == _ServerState.stopping) ...[
                          const CircularProgressIndicator(),
                          const SizedBox(height: 18),
                          Text(
                            _stateEnum == _ServerState.initializing ? t.webSharePage.loading : t.webSharePage.stopping,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text),
                            textAlign: TextAlign.center,
                          ),
                        ] else if (_initializedError != null) ...[
                          Icon(Icons.error_outline_rounded, size: 48, color: Theme.of(context).colorScheme.error),
                          const SizedBox(height: 12),
                          Text(
                            t.webSharePage.error,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text),
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            _initializedError!,
                            style: TextStyle(color: p.muted),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }

              final serverState = context.watch(serverProvider);
              final webDownloadState = serverState?.webDownloadState;
              if (serverState == null || (_sendMode && webDownloadState == null)) {
                return const Center(child: CircularProgressIndicator());
              }

              final networkState = context.watch(localIpProvider);
              final settings = context.watch(settingsProvider);
              final pin = serverState.web?.pin;
              final ips = networkState.localIps;
              final safeIndex = ips.isEmpty ? 0 : _selectedIpIndex.clamp(0, ips.length - 1);
              final activeIp = ips.isNotEmpty ? ips[safeIndex] : null;
              final activeUrl = activeIp != null ? '${_encrypted ? 'https' : 'http'}://$activeIp:${serverState.port}' : null;
              final activeUrlWithPin = switch ((activeUrl, pin)) {
                (final String u, final String pVal) => '$u/?pin=${Uri.encodeQueryComponent(pVal)}',
                (final String u, null) => u,
                _ => null,
              };

              final qrCard = _QrHeroCard(
                sendMode: _sendMode,
                ips: ips,
                selectedIpIndex: safeIndex,
                onSelectIp: (idx) => setState(() => _selectedIpIndex = idx),
                url: activeUrl,
                urlWithPin: activeUrlWithPin,
                port: serverState.port,
                pin: pin,
                encrypted: _encrypted,
              );

              final controlsColumn = _ControlsColumn(
                sendMode: _sendMode,
                serverState: serverState,
                webDownloadState: webDownloadState,
                encrypted: _encrypted,
                autoAccept: webDownloadState != null ? webDownloadState.autoAccept : settings.receiveViaLinkAutoAccept,
                pin: pin,
                onToggleEncryption: (v) => _init(encrypted: v),
                onToggleAutoAccept: (v) async {
                  if (webDownloadState != null) {
                    ref.notifier(serverProvider).setWebDownloadAutoAccept(v);
                  } else {
                    await ref.notifier(settingsProvider).setReceiveViaLinkAutoAccept(v);
                  }
                },
                onTogglePin: () async {
                  if (pin != null) {
                    await ref.notifier(serverProvider).setWebPin(null);
                  } else {
                    final newPin = await showDialog<String>(
                      context: context,
                      builder: (_) => const PinDialog(
                        obscureText: false,
                        generateRandom: true,
                      ),
                    );
                    if (newPin != null && newPin.isNotEmpty) {
                      await ref.notifier(serverProvider).setWebPin(newPin);
                    }
                  }
                },
              );

              return LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 860;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: isWide ? 940 : 560),
                        child: isWide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 5, child: qrCard),
                                  const SizedBox(width: 24),
                                  Expanded(flex: 6, child: controlsColumn),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  qrCard,
                                  const SizedBox(height: 18),
                                  controlsColumn,
                                ],
                              ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _QrHeroCard extends StatelessWidget {
  final bool sendMode;
  final List<String> ips;
  final int selectedIpIndex;
  final ValueChanged<int> onSelectIp;
  final String? url;
  final String? urlWithPin;
  final int port;
  final String? pin;
  final bool encrypted;

  const _QrHeroCard({
    required this.sendMode,
    required this.ips,
    required this.selectedIpIndex,
    required this.onSelectIp,
    required this.url,
    required this.urlWithPin,
    required this.port,
    required this.pin,
    required this.encrypted,
  });

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;

    return QuickSenderCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          // Live status pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: p.accentB.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: p.accentB, shape: BoxShape.circle),
                ),
                const SizedBox(width: 7),
                Text(
                  'Live on port $port · ${encrypted ? 'HTTPS' : 'HTTP'}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.accentB),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Text(
            sendMode ? 'Scan to download' : 'Scan to send files here',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            sendMode ? 'Open this QR or link in any browser to download.' : 'Point any phone camera or open the link in a browser.',
            style: TextStyle(fontSize: 13, color: p.muted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),

          // Auto-shown high-contrast QR code
          if (urlWithPin != null)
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
                  data: urlWithPin!,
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
                    'No local IP found',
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
                    selected: i == selectedIpIndex,
                    onSelected: (_) => onSelectIp(i),
                  ),
              ],
            ),
          ],

          if (url != null) ...[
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
                url!,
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

          if (url != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: QuickSenderGradientButton(
                    icon: Icons.content_copy_rounded,
                    label: 'Copy link',
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: url!));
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
                        label: url!,
                        listenIncomingWebDownloadRequests: sendMode,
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
    );
  }
}

class _ControlsColumn extends StatelessWidget {
  final bool sendMode;
  final ServerState serverState;
  final WebDownloadState? webDownloadState;
  final bool encrypted;
  final bool autoAccept;
  final String? pin;
  final ValueChanged<bool> onToggleEncryption;
  final ValueChanged<bool> onToggleAutoAccept;
  final VoidCallback onTogglePin;

  const _ControlsColumn({
    required this.sendMode,
    required this.serverState,
    required this.webDownloadState,
    required this.encrypted,
    required this.autoAccept,
    required this.pin,
    required this.onToggleEncryption,
    required this.onToggleAutoAccept,
    required this.onTogglePin,
  });

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (webDownloadState != null) ...[
          QuickSenderSectionHeader(title: t.webSharePage.requests),
          if (webDownloadState!.sessions.isEmpty)
            QuickSenderCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: p.soft, borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.hourglass_empty_rounded, size: 19, color: p.muted),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(t.webSharePage.noRequests, style: TextStyle(color: p.muted, fontSize: 13.5)),
                  ),
                ],
              ),
            )
          else
            ...webDownloadState!.sessions.entries.map((entry) {
              final session = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: QuickSenderCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: p.soft, borderRadius: BorderRadius.circular(12)),
                        child: Icon(Icons.public_rounded, size: 19, color: p.accentA),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              session.deviceInfo,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: session.pending ? p.warning : p.text,
                              ),
                            ),
                            Text(session.ip, style: TextStyle(fontSize: 12.5, color: p.muted)),
                          ],
                        ),
                      ),
                      if (session.pending) ...[
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: p.muted),
                          onPressed: () => context.ref.notifier(serverProvider).declineWebDownloadRequest(session.sessionId),
                        ),
                        IconButton(
                          icon: Icon(Icons.check_circle_rounded, color: p.accentB),
                          onPressed: () => context.ref.notifier(serverProvider).acceptWebDownloadRequest(session.sessionId),
                        ),
                      ] else
                        Text(
                          t.general.accepted,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.accentB),
                        ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 6),
        ],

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
              QuickSenderSwitch(value: autoAccept, onChanged: onToggleAutoAccept),
            ],
          ),
        ),
        const SizedBox(height: 10),

        QuickSenderCard(
          onTap: onTogglePin,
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
                      pin != null ? t.webSharePage.pinHint(pin: pin!) : 'Protect link with a one-time PIN',
                      style: TextStyle(fontSize: 12.5, color: pin != null ? p.warning : p.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              QuickSenderSwitch(value: pin != null, onChanged: (_) => onTogglePin()),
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
              QuickSenderSwitch(value: encrypted, onChanged: onToggleEncryption),
            ],
          ),
        ),
      ],
    );
  }
}
