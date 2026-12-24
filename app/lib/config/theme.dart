import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quick_sender_app/gen/strings.g.dart';
import 'package:quick_sender_app/model/persistence/color_mode.dart';
import 'package:quick_sender_app/provider/device_info_provider.dart';
import 'package:quick_sender_app/util/native/platform_check.dart';
import 'package:quick_sender_app/util/ui/dynamic_colors.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:yaru/yaru.dart' as yaru;

final _borderRadius = BorderRadius.circular(12);

/// Design tokens matching the Quick Sender design system.
class QuickSenderPalette extends ThemeExtension<QuickSenderPalette> {
  final Color bg;
  final Color card;
  final Color text;
  final Color muted;
  final Color accentA;
  final Color accentB;
  final Color line;
  final Color soft;
  final Color warning;

  const QuickSenderPalette({
    required this.bg,
    required this.card,
    required this.text,
    required this.muted,
    required this.accentA,
    required this.accentB,
    required this.line,
    required this.soft,
    required this.warning,
  });

  static const light = QuickSenderPalette(
    bg: Color(0xFFF6F7FB),
    card: Color(0xFFFFFFFF),
    text: Color(0xFF14172B),
    muted: Color(0xFF6B7090),
    accentA: Color(0xFF4F5BFF),
    accentB: Color(0xFF12B8A6),
    line: Color(0x1414172B),
    soft: Color(0x0A14172B),
    warning: Color(0xFFF5A700),
  );

  static const dark = QuickSenderPalette(
    bg: Color(0xFF0D1020),
    card: Color(0xFF161A2F),
    text: Color(0xFFECEEFF),
    muted: Color(0xFF8A90B8),
    accentA: Color(0xFF7480FF),
    accentB: Color(0xFF2AD3BD),
    line: Color(0x17FFFFFF),
    soft: Color(0x0AFFFFFF),
    warning: Color(0xFFF5A700),
  );

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accentA, accentB],
  );

  @override
  QuickSenderPalette copyWith({
    Color? bg,
    Color? card,
    Color? text,
    Color? muted,
    Color? accentA,
    Color? accentB,
    Color? line,
    Color? soft,
    Color? warning,
  }) {
    return QuickSenderPalette(
      bg: bg ?? this.bg,
      card: card ?? this.card,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      accentA: accentA ?? this.accentA,
      accentB: accentB ?? this.accentB,
      line: line ?? this.line,
      soft: soft ?? this.soft,
      warning: warning ?? this.warning,
    );
  }

  @override
  QuickSenderPalette lerp(ThemeExtension<QuickSenderPalette>? other, double t) {
    if (other is! QuickSenderPalette) return this;
    return QuickSenderPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      card: Color.lerp(card, other.card, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accentA: Color.lerp(accentA, other.accentA, t)!,
      accentB: Color.lerp(accentB, other.accentB, t)!,
      line: Color.lerp(line, other.line, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
    );
  }
}

ThemeData getTheme(ColorMode colorMode, Color customColor, Brightness brightness, DynamicColors? dynamicColors, {required bool isTv}) {
  final theme = colorMode == ColorMode.yaru ? _getYaruTheme(brightness) : _getQuickSenderTheme(colorMode, customColor, brightness, dynamicColors);
  return isTv ? _withFocusRing(theme) : theme;
}

ThemeData _getQuickSenderTheme(ColorMode colorMode, Color customColor, Brightness brightness, DynamicColors? dynamicColors) {
  var palette = brightness == Brightness.light ? QuickSenderPalette.light : QuickSenderPalette.dark;
  if (colorMode == ColorMode.custom) {
    palette = palette.copyWith(
      accentA: customColor,
      accentB: Color.lerp(customColor, Colors.white, 0.22) ?? customColor,
    );
  }
  final colorScheme = _determineColorScheme(colorMode, customColor, brightness, dynamicColors, palette);

  final inputBorder = OutlineInputBorder(
    borderSide: BorderSide(color: palette.line),
    borderRadius: _borderRadius,
  );

  final String? fontFamily;
  if (checkPlatform([TargetPlatform.windows])) {
    fontFamily = switch (LocaleSettings.currentLocale) {
      AppLocale.ja => 'Yu Gothic UI',
      AppLocale.ko => 'Malgun Gothic',
      AppLocale.zhCn => 'Microsoft YaHei UI',
      AppLocale.zhHk || AppLocale.zhTw => 'Microsoft JhengHei UI',
      _ => 'Segoe UI Variable Display',
    };
  } else if (checkPlatform([TargetPlatform.linux])) {
    fontFamily = switch (LocaleSettings.currentLocale) {
      AppLocale.ja => 'Noto Sans CJK JP',
      AppLocale.ko => 'Noto Sans CJK KR',
      AppLocale.zhCn => 'Noto Sans CJK SC',
      AppLocale.zhHk || AppLocale.zhTw => 'Noto Sans CJK TC',
      _ => 'Noto Sans',
    };
  } else {
    fontFamily = null;
  }

  return ThemeData(
    colorScheme: colorScheme,
    useMaterial3: true,
    scaffoldBackgroundColor: colorMode == ColorMode.oled && brightness == Brightness.dark ? Colors.black : palette.bg,
    cardColor: palette.card,
    visualDensity: VisualDensity.standard,
    extensions: [palette],
    cardTheme: CardThemeData(
      color: palette.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: palette.line),
      ),
    ),
    navigationBarTheme: colorScheme.brightness == Brightness.dark
        ? NavigationBarThemeData(
            iconTheme: WidgetStateProperty.all(const IconThemeData(color: Colors.white)),
          )
        : null,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.bg,
      border: inputBorder,
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        borderRadius: _borderRadius,
      ),
      enabledBorder: inputBorder,
      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        foregroundColor: colorScheme.brightness == Brightness.dark ? Colors.white : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: _borderRadius),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
    ),
    fontFamily: fontFamily,
  );
}

Future<void> updateSystemOverlayStyle(BuildContext context) async {
  final brightness = Theme.of(context).brightness;
  await updateSystemOverlayStyleWithBrightness(brightness);
}

Future<void> updateSystemOverlayStyleWithBrightness(Brightness brightness) async {
  if (checkPlatform([TargetPlatform.android])) {
    final darkMode = brightness == Brightness.dark;
    final androidSdkInt = RefenaScope.defaultRef.read(deviceInfoProvider).androidSdkInt ?? 0;
    final bool edgeToEdge = androidSdkInt >= 29;

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge); // ignore: unawaited_futures

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: brightness == Brightness.light ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: edgeToEdge ? Colors.transparent : (darkMode ? Colors.black : Colors.white),
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarIconBrightness: darkMode ? Brightness.light : Brightness.dark,
      ),
    );
  } else {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarBrightness: brightness,
        statusBarColor: Colors.transparent,
      ),
    );
  }
}

extension ThemeDataExt on ThemeData {
  Color get cardColorWithElevation {
    return extension<QuickSenderPalette>()?.card ?? ElevationOverlay.applySurfaceTint(cardColor, colorScheme.surfaceTint, 1);
  }

  QuickSenderPalette get qsPalette {
    return extension<QuickSenderPalette>() ?? (brightness == Brightness.dark ? QuickSenderPalette.dark : QuickSenderPalette.light);
  }
}

extension ColorSchemeExt on ColorScheme {
  Color get warning {
    return const Color(0xFFF5A700);
  }

  Color? get secondaryContainerIfDark {
    return brightness == Brightness.dark ? secondaryContainer : null;
  }

  Color? get onSecondaryContainerIfDark {
    return brightness == Brightness.dark ? onSecondaryContainer : null;
  }
}

extension InputDecorationThemeExt on InputDecorationThemeData {
  BorderRadius get borderRadius => _borderRadius;
}

BorderSide tvFocusRing(ColorScheme colorScheme) {
  return BorderSide(color: colorScheme.onSurface, width: 2, strokeAlign: BorderSide.strokeAlignOutside);
}

ThemeData _withFocusRing(ThemeData theme) {
  final ring = tvFocusRing(theme.colorScheme);

  ButtonStyle withRing(ButtonStyle? style) {
    final side = style?.side;
    return (style ?? const ButtonStyle()).copyWith(
      side: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.focused) ? ring : side?.resolve(states)),
    );
  }

  return theme.copyWith(
    elevatedButtonTheme: ElevatedButtonThemeData(style: withRing(theme.elevatedButtonTheme.style)),
    filledButtonTheme: FilledButtonThemeData(style: withRing(theme.filledButtonTheme.style)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: withRing(theme.outlinedButtonTheme.style)),
    textButtonTheme: TextButtonThemeData(style: withRing(theme.textButtonTheme.style)),
    iconButtonTheme: IconButtonThemeData(style: withRing(theme.iconButtonTheme.style)),
  );
}

ColorScheme _determineColorScheme(
  ColorMode mode,
  Color customColor,
  Brightness brightness,
  DynamicColors? dynamicColors,
  QuickSenderPalette palette,
) {
  final defaultColorScheme =
      ColorScheme.fromSeed(
        seedColor: palette.accentA,
        secondary: palette.accentB,
        brightness: brightness,
      ).copyWith(
        primary: palette.accentA,
        secondary: palette.accentB,
        surface: palette.bg,
        surfaceContainer: palette.card,
        surfaceContainerHigh: palette.card,
        onSurface: palette.text,
        onSurfaceVariant: palette.muted,
        outlineVariant: palette.line,
      );

  final colorScheme = switch (mode) {
    ColorMode.system => brightness == Brightness.light ? dynamicColors?.light : dynamicColors?.dark,
    ColorMode.quickSender => defaultColorScheme,
    ColorMode.oled => (dynamicColors?.dark ?? defaultColorScheme).copyWith(
      surface: Colors.black,
    ),
    ColorMode.yaru => throw 'Should reach here',
    ColorMode.custom => ColorScheme.fromSeed(
      seedColor: customColor,
      brightness: brightness,
    ),
  };

  return colorScheme ?? defaultColorScheme;
}

ThemeData _getYaruTheme(Brightness brightness) {
  final baseTheme = brightness == Brightness.light ? yaru.yaruLight : yaru.yaruDark;
  final palette = brightness == Brightness.light ? QuickSenderPalette.light : QuickSenderPalette.dark;
  final colorScheme = baseTheme.colorScheme;

  final inputBorder = OutlineInputBorder(
    borderSide: BorderSide(color: colorScheme.secondaryContainer),
    borderRadius: _borderRadius,
  );

  return baseTheme.copyWith(
    visualDensity: VisualDensity.standard,
    extensions: [palette],
    navigationBarTheme: colorScheme.brightness == Brightness.dark
        ? NavigationBarThemeData(
            iconTheme: WidgetStateProperty.all(const IconThemeData(color: Colors.white)),
          )
        : null,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colorScheme.secondaryContainer,
      border: inputBorder,
      focusedBorder: inputBorder,
      enabledBorder: inputBorder,
      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        foregroundColor: colorScheme.brightness == Brightness.dark ? Colors.white : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
    ),
  );
}
