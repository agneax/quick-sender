import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/pages/troubleshoot_page.dart';
import 'package:quick_sender_app/provider/animation_provider.dart';
import 'package:quick_sender_app/provider/local_ip_provider.dart';
import 'package:quick_sender_app/provider/network/server/server_provider.dart';
import 'package:quick_sender_app/provider/settings_provider.dart';
import 'package:quick_sender_app/util/native/platform_check.dart';
import 'package:quick_sender_app/util/ui/snackbar.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// 30x30 rounded gradient badge with swap arrows, matching `.logo b` in the Quick Sender design.
class QuickSenderLogoBadge extends StatelessWidget {
  final double size;

  const QuickSenderLogoBadge({this.size = 30, super.key});

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: p.gradient,
        borderRadius: BorderRadius.circular(size * 0.33),
        boxShadow: [
          BoxShadow(
            color: p.accentA.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(
        Icons.swap_horiz_rounded,
        color: Colors.white,
        size: size * 0.56,
      ),
    );
  }
}

/// Drifting soft gradient background orbs matching `.bg` in the Quick Sender design.
class QuickSenderBackground extends StatefulWidget {
  final Widget child;

  const QuickSenderBackground({required this.child, super.key});

  @override
  State<QuickSenderBackground> createState() => _QuickSenderBackgroundState();
}

class _QuickSenderBackgroundState extends State<QuickSenderBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    )..repeat(reverse: true); // ignore: discarded_futures
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    final animations = context.watch(animationProvider);
    if (animations && !_controller.isAnimating) {
      _controller.repeat(reverse: true); // ignore: discarded_futures
    } else if (!animations && _controller.isAnimating) {
      _controller.stop();
    }

    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(color: Theme.of(context).scaffoldBackgroundColor),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRect(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = animations ? Curves.easeInOut.transform(_controller.value) : 0.0;
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final maxDim = math.max(constraints.maxWidth, constraints.maxHeight);
                      final orbSize = maxDim * 0.6;
                      final dx = constraints.maxWidth * 0.08 * t;
                      final dy = constraints.maxHeight * 0.06 * t;
                      return Stack(
                        children: [
                          Positioned(
                            top: -orbSize * 0.45 + dy,
                            left: -orbSize * 0.35 + dx,
                            width: orbSize,
                            height: orbSize,
                            child: _Orb(color: p.accentA),
                          ),
                          Positioned(
                            bottom: -orbSize * 0.48 - dy,
                            right: -orbSize * 0.35 - dx,
                            width: orbSize,
                            height: orbSize,
                            child: _Orb(color: p.accentB),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
        Positioned.fill(child: widget.child),
      ],
    );
  }
}

class _Orb extends StatelessWidget {
  final Color color;

  const _Orb({required this.color});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: 0.16),
            color.withValues(alpha: 0.06),
            color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
    );
  }
}

/// Card container matching `.row` / `.chk` in the Quick Sender design.
class QuickSenderCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;
  final VoidCallback? onTap;

  const QuickSenderCard({
    required this.child,
    this.padding,
    this.borderColor,
    this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final box = Container(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor ?? p.line),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : [
                BoxShadow(
                  color: const Color(0xFF14172B).withValues(alpha: 0.05),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: const Color(0xFF14172B).withValues(alpha: 0.06),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );

    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: box,
      ),
    );
  }
}

/// Uppercase section header matching `h2` in the Quick Sender design.
class QuickSenderSectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const QuickSenderSectionHeader({required this.title, this.trailing, super.key});

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, top: 24, bottom: 10),
      child: Row(
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 0.9,
              fontWeight: FontWeight.w700,
              color: p.muted,
            ),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// Segmented pill control matching `.seg` in the Quick Sender design.
class QuickSenderSegmentedControl<T> extends StatelessWidget {
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  const QuickSenderSegmentedControl({
    required this.value,
    required this.options,
    required this.onChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.soft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options.map((opt) {
          final selected = opt.$1 == value;
          return GestureDetector(
            onTap: () => onChanged(opt.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: selected ? p.card : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                opt.$2,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? p.text : p.muted,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Toggle switch matching `.sw` in the Quick Sender design.
class QuickSenderSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const QuickSenderSwitch({
    required this.value,
    required this.onChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    return GestureDetector(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Opacity(
        opacity: onChanged == null ? 0.5 : 1.0,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 50,
          height: 30,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value ? p.accentA : p.line,
            borderRadius: BorderRadius.circular(99),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Primary gradient button matching `.btn` in the Quick Sender design.
class QuickSenderGradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool compact;

  const QuickSenderGradientButton({
    required this.label,
    this.icon,
    this.onPressed,
    this.compact = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(compact ? 10 : 12),
      child: Ink(
        decoration: BoxDecoration(
          gradient: p.gradient,
          borderRadius: BorderRadius.circular(compact ? 10 : 12),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(compact ? 10 : 12),
          onTap: onPressed,
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 36 : 44),
            padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20, vertical: compact ? 6 : 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: Colors.white, size: compact ? 15 : 18),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: compact ? 13 : 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Collapsible connection & server health banner matching `#chk` in the Quick Sender design.
class ConnectionChecksCard extends StatefulWidget {
  const ConnectionChecksCard({super.key});

  @override
  State<ConnectionChecksCard> createState() => _ConnectionChecksCardState();
}

class _ConnectionChecksCardState extends State<ConnectionChecksCard> {
  bool _expanded = false;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    final localIps = context.watch(localIpProvider.select((s) => s.localIps));
    final serverState = context.watch(serverProvider);
    final settings = context.watch(settingsProvider);

    final checks = <_CheckItem>[
      _CheckItem(
        id: 'network',
        title: 'Local Network',
        want: 'ON',
        icon: Icons.wifi_rounded,
        why: 'Both devices must be on the same network',
        actionLabel: 'Recheck',
        ok: localIps.isNotEmpty,
        onFix: () async {
          context.ref.redux(localIpProvider).dispatch(InitLocalIpAction());
        },
      ),
      _CheckItem(
        id: 'server',
        title: 'Port ${settings.port} · ${settings.https ? 'HTTPS' : 'HTTP'}',
        want: 'ON',
        icon: Icons.lan_rounded,
        why: 'Receiver must be listening so nearby devices can reach you',
        actionLabel: 'Start',
        ok: serverState != null,
        onFix: () async {
          await context.ref.notifier(serverProvider).startServerFromSettings();
        },
      ),
      _CheckItem(
        id: 'tls',
        title: 'Encryption (HTTPS)',
        want: 'ON',
        icon: Icons.verified_user_rounded,
        why: 'Keeps transfers encrypted on your local network',
        actionLabel: 'Enable',
        ok: settings.https,
        onFix: () async {
          final ref = context.ref;
          await ref.notifier(settingsProvider).setHttps(true);
          await ref.notifier(serverProvider).restartServerFromSettings();
        },
      ),
    ];

    final bad = checks.where((c) => !c.ok).toList();
    final hasIssues = bad.isNotEmpty;

    Future<void> fixAll() async {
      if (_busy) return;
      setState(() => _busy = true);
      try {
        for (final c in bad) {
          await c.onFix();
        }
      } catch (e) {
        if (context.mounted) {
          context.showSnackBar(_formatFixError(e, settings.port));
        }
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: QuickSenderCard(
        borderColor: hasIssues ? p.warning.withValues(alpha: 0.5) : p.line,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: (hasIssues ? p.warning : p.accentB).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      hasIssues ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
                      color: hasIssues ? p.warning : p.accentB,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hasIssues ? '${bad.length} ${bad.length > 1 ? 'things need fixing' : 'thing needs fixing'}' : 'All set — ready to send',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasIssues
                              ? 'These can stop devices from finding each other'
                              : 'Network, server port ${settings.port} and encryption look good',
                          style: TextStyle(fontSize: 12.5, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  if (hasIssues) ...[
                    const SizedBox(width: 8),
                    QuickSenderGradientButton(
                      label: _busy ? 'Fixing…' : 'Fix all',
                      compact: true,
                      onPressed: _busy ? null : fixAll,
                    ),
                  ],
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(
                      _expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      color: p.muted,
                    ),
                    tooltip: 'Details',
                    onPressed: () => setState(() => _expanded = !_expanded),
                  ),
                ],
              ),
            ),
            if (_expanded)
              ...checks.map((c) {
                return Container(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: p.line)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  child: Row(
                    children: [
                      Icon(c.icon, size: 18, color: p.muted),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    c.title,
                                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: (c.ok ? p.accentB : p.warning).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    c.ok ? c.want : 'Turn ${c.want}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: c.ok ? p.accentB : p.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(c.why, style: TextStyle(fontSize: 12, color: p.muted)),
                          ],
                        ),
                      ),
                      if (!c.ok) ...[
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: p.line),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            minimumSize: const Size(0, 34),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: _busy
                              ? null
                              : () async {
                                  setState(() => _busy = true);
                                  try {
                                    await c.onFix();
                                  } catch (e) {
                                    if (context.mounted) {
                                      context.showSnackBar(_formatFixError(e, settings.port));
                                    }
                                  } finally {
                                    if (mounted) setState(() => _busy = false);
                                  }
                                },
                          child: Text(c.actionLabel, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            if (_expanded && checkPlatformIsDesktop())
              Container(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: p.line)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    Icon(Icons.security_rounded, size: 18, color: p.muted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Firewall (TCP & UDP ${settings.port})',
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'If another device cannot find or send to this computer, allow port ${settings.port} in your firewall',
                            style: TextStyle(fontSize: 12, color: p.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: p.line),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        minimumSize: const Size(0, 34),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () async => context.push(() => const TroubleshootPage()),
                      child: const Text('Troubleshoot', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _formatFixError(Object error, int port) {
  final msg = error.toString().toLowerCase();
  if (msg.contains('address already in use') || msg.contains('os error 98') || msg.contains('os error 10048')) {
    return 'Port $port is already in use by another app or instance. Close it or change the port in Settings.';
  }
  return 'Fix failed: $error';
}

class _CheckItem {
  final String id;
  final String title;
  final String want;
  final IconData icon;
  final String why;
  final String actionLabel;
  final bool ok;
  final Future<void> Function() onFix;

  const _CheckItem({
    required this.id,
    required this.title,
    required this.want,
    required this.icon,
    required this.why,
    required this.actionLabel,
    required this.ok,
    required this.onFix,
  });
}
