import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class AgneaXTheme {
  final bool dark;
  final Color accentA;
  final Color accentB;

  const AgneaXTheme({
    required this.dark,
    required this.accentA,
    required this.accentB,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AgneaXTheme &&
          dark == other.dark &&
          accentA == other.accentA &&
          accentB == other.accentB;

  @override
  int get hashCode => Object.hash(dark, accentA, accentB);
}

class AgneaXThemeWatcher extends ValueNotifier<AgneaXTheme?> {
  AgneaXThemeWatcher._() : super(_readSync()) {
    if (!kIsWeb && Platform.isLinux) {
      _startWatching();
    }
  }

  static final AgneaXThemeWatcher instance = AgneaXThemeWatcher._();

  StreamSubscription<FileSystemEvent>? _dirSub;
  Timer? _fallbackTimer;

  static String? get _confPath {
    if (kIsWeb || !Platform.isLinux) return null;
    final home = Platform.environment['HOME'];
    if (home == null || home.isEmpty) return null;
    return '$home/.config/agneax/theme.conf';
  }

  static AgneaXTheme? _readSync() {
    final path = _confPath;
    if (path == null) return null;
    final file = File(path);
    if (!file.existsSync()) return null;

    try {
      final raw = file.readAsStringSync();
      bool? darkMode;
      bool? isDarkMode;
      int accentIdx = 5; // Default AgneaX Orange

      for (final line in raw.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.startsWith('DarkMode=')) {
          darkMode = trimmed.substring('DarkMode='.length).trim().toLowerCase() == 'true';
        } else if (trimmed.startsWith('isDarkMode=')) {
          isDarkMode = trimmed.substring('isDarkMode='.length).trim().toLowerCase() == 'true';
        } else if (trimmed.startsWith('AccentColor=')) {
          accentIdx = int.tryParse(trimmed.substring('AccentColor='.length).trim()) ?? 5;
        }
      }

      final dark = darkMode ?? isDarkMode ?? true;
      final (accentA, accentB) = _accentPalette(accentIdx);
      return AgneaXTheme(dark: dark, accentA: accentA, accentB: accentB);
    } catch (_) {
      return null;
    }
  }

  static (Color, Color) _accentPalette(int idx) {
    return switch (idx) {
      0 => (const Color(0xFF3385FF), const Color(0xFF5CA3FF)), // Blue
      1 => (const Color(0xFFFF5C6D), const Color(0xFFFF828F)), // Red
      2 => (const Color(0xFF35BF56), const Color(0xFF58D676)), // Green
      3 => (const Color(0xFF8266FF), const Color(0xFFA38EFF)), // Purple
      4 => (const Color(0xFFCA64AC), const Color(0xFFE088C6)), // Pink
      5 => (const Color(0xFFFF7800), const Color(0xFFFF9E33)), // Orange
      6 => (const Color(0xFF4F596B), const Color(0xFF707C91)), // Grey
      _ => (const Color(0xFFFF7800), const Color(0xFFFF9E33)),
    };
  }

  void _reload() {
    final next = _readSync();
    if (next != null && next != value) {
      value = next;
    }
  }

  void _startWatching() {
    final path = _confPath;
    if (path == null) return;
    final dir = File(path).parent;
    try {
      if (dir.existsSync()) {
        _dirSub = dir.watch().listen((event) {
          if (event.path.endsWith('theme.conf')) {
            Future.delayed(const Duration(milliseconds: 20), _reload);
          }
        });
      }
    } catch (_) {}
    _fallbackTimer = Timer.periodic(const Duration(milliseconds: 500), (_) => _reload());
  }

  @override
  void dispose() {
    _dirSub?.cancel();
    _fallbackTimer?.cancel();
    super.dispose();
  }
}
