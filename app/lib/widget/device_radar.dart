import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/util/device_type_ext.dart';
import 'package:quick_sender_isolates/model/device.dart';

class RadarDeviceEntry {
  final Device device;
  final bool isFavorite;
  final String? nameOverride;
  final bool isSending;

  const RadarDeviceEntry({
    required this.device,
    required this.isFavorite,
    this.nameOverride,
    this.isSending = false,
  });
}

/// Animated nearby device radar matching `.radar` in the Quick Sender HTML design.
class DeviceRadar extends StatefulWidget {
  final List<RadarDeviceEntry> devices;
  final bool animations;
  final bool isScanning;
  final VoidCallback onScan;
  final ValueChanged<Device> onTapDevice;
  final ValueChanged<Device> onToggleFavorite;
  final ValueChanged<Device> onDetailsTap;

  const DeviceRadar({
    required this.devices,
    required this.animations,
    this.isScanning = false,
    required this.onScan,
    required this.onTapDevice,
    required this.onToggleFavorite,
    required this.onDetailsTap,
    super.key,
  });

  @override
  State<DeviceRadar> createState() => _DeviceRadarState();
}

class _DeviceRadarState extends State<DeviceRadar> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    if (widget.animations) {
      _controller.repeat(); // ignore: discarded_futures
    }
  }

  @override
  void didUpdateWidget(covariant DeviceRadar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animations && !_controller.isAnimating) {
      _controller.repeat(); // ignore: discarded_futures
    } else if (!widget.animations && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0;
        final size = math.max(250.0, math.min(maxW, 380.0));
        final dw = size < 300 ? 66.0 : (size < 360 ? 72.0 : 80.0);
        final di = size < 300 ? 42.0 : (size < 360 ? 48.0 : 54.0);
        final radius = size / 2 - dw / 2 + 2;

        return Center(
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 3 pulsing concentric rings + rotating sweep
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final v = widget.animations ? _controller.value : 0.0;
                    return CustomPaint(
                      size: Size(size, size),
                      painter: _RadarPainter(
                        progress: v,
                        accentColor: p.accentA,
                        animate: widget.animations,
                      ),
                    );
                  },
                ),

                // Central scan core button
                Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: widget.onScan,
                    child: Ink(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: p.gradient,
                        boxShadow: [
                          BoxShadow(
                            color: p.accentA.withValues(alpha: widget.isScanning ? 0.55 : 0.4),
                            blurRadius: widget.isScanning ? 28 : 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: widget.isScanning && widget.animations
                          ? AnimatedBuilder(
                              animation: _controller,
                              builder: (_, child) => Transform.rotate(
                                angle: _controller.value * 2 * math.pi,
                                child: child,
                              ),
                              child: const Icon(Icons.sync_rounded, color: Colors.white, size: 26),
                            )
                          : Icon(
                              widget.isScanning ? Icons.sync_rounded : Icons.refresh_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                    ),
                  ),
                ),

                if (widget.devices.isEmpty)
                  Positioned(
                    bottom: 18,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: p.card.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: p.line),
                      ),
                      child: Text(
                        widget.isScanning ? 'Searching nearby devices…' : 'Tap center to scan nearby',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.muted),
                      ),
                    ),
                  ),

                // Radially placed discovered devices
                for (int i = 0; i < widget.devices.length; i++)
                  _buildDeviceNode(
                    context: context,
                    entry: widget.devices[i],
                    index: i,
                    total: widget.devices.length,
                    size: size,
                    dw: dw,
                    di: di,
                    radius: radius,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDeviceNode({
    required BuildContext context,
    required RadarDeviceEntry entry,
    required int index,
    required int total,
    required double size,
    required double dw,
    required double di,
    required double radius,
  }) {
    final p = Theme.of(context).qsPalette;
    final angle = (index / total) * math.pi * 2 - math.pi / 2 + 0.3;
    final dx = math.cos(angle) * radius;
    final dy = math.sin(angle) * radius;
    final label = entry.nameOverride ?? entry.device.alias;

    return Positioned(
      left: size / 2 + dx - dw / 2,
      top: size / 2 + dy - (di + 24) / 2,
      width: dw,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final floatOffset = widget.animations ? math.sin((_controller.value * 2 * math.pi) + index * 1.1) * 3.5 : 0.0;
          return Transform.translate(
            offset: Offset(0, floatOffset),
            child: child,
          );
        },
        child: GestureDetector(
          onTap: () => widget.onTapDevice(entry.device),
          onLongPress: () => widget.onDetailsTap(entry.device),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: di,
                    height: di,
                    decoration: BoxDecoration(
                      color: entry.isSending ? null : p.card,
                      gradient: entry.isSending ? p.gradient : null,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: entry.isSending ? Colors.transparent : p.line),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Icon(
                      entry.device.deviceType.icon,
                      size: di * 0.44,
                      color: entry.isSending ? Colors.white : p.accentA,
                    ),
                  ),
                  Positioned(
                    top: -6,
                    right: -6,
                    child: GestureDetector(
                      onTap: () => widget.onToggleFavorite(entry.device),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: p.card,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.line),
                        ),
                        child: Icon(
                          Icons.star_rounded,
                          size: 13,
                          color: entry.isFavorite ? p.warning : p.muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final double progress;
  final Color accentColor;
  final bool animate;

  const _RadarPainter({
    required this.progress,
    required this.accentColor,
    required this.animate,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2;

    // 3 pulsing concentric rings
    for (int i = 0; i < 3; i++) {
      final t = animate ? ((progress + i / 3) % 1.0) : (0.3 + i * 0.3);
      final r = maxR * (0.2 + 0.8 * t);
      final alpha = animate ? (0.5 * (1.0 - t)) : 0.18;
      final paint = Paint()
        ..color = accentColor.withValues(alpha: alpha.clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(center, r, paint);
    }

    // Rotating conic sweep
    if (animate) {
      final sweepRect = Rect.fromCircle(center: center, radius: maxR * 0.94);
      final innerR = maxR * 0.16;
      canvas.save();
      final path = Path()
        ..addOval(sweepRect)
        ..addOval(Rect.fromCircle(center: center, radius: innerR))
        ..fillType = PathFillType.evenOdd;
      canvas.clipPath(path);

      final sweepPaint = Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: math.pi * 2,
          colors: [
            Colors.transparent,
            Colors.transparent,
            accentColor.withValues(alpha: 0.24),
          ],
          stops: const [0.0, 0.78, 1.0],
          transform: GradientRotation(progress * math.pi * 2),
        ).createShader(sweepRect);
      canvas.drawCircle(center, maxR * 0.94, sweepPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.accentColor != accentColor || oldDelegate.animate != animate;
  }
}
