import 'package:flutter/material.dart';
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/gen/strings.g.dart';
import 'package:quick_sender_app/model/persistence/color_mode.dart';
import 'package:quick_sender_app/pages/about/about_page.dart';
import 'package:quick_sender_app/pages/changelog_page.dart';
import 'package:quick_sender_app/pages/settings/network_interfaces_page.dart';
import 'package:quick_sender_app/pages/tabs/settings_tab_controller.dart';
import 'package:quick_sender_app/provider/network/server/server_provider.dart';
import 'package:quick_sender_app/provider/settings_provider.dart';
import 'package:quick_sender_app/provider/version_provider.dart';
import 'package:quick_sender_app/util/alias_generator.dart';
import 'package:quick_sender_app/util/i18n.dart';
import 'package:quick_sender_app/util/native/pick_directory_path.dart';
import 'package:quick_sender_app/util/native/platform_check.dart';
import 'package:quick_sender_app/util/ui/snackbar.dart';
import 'package:quick_sender_app/widget/custom_dropdown_button.dart';
import 'package:quick_sender_app/widget/dialogs/pin_dialog.dart';
import 'package:quick_sender_app/widget/quick_sender_ui.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxWidth = screenWidth >= 1200 ? 720.0 : 640.0;

    return ViewModelBuilder(
      provider: (ref) => settingsTabControllerProvider,
      builder: (context, vm) {
        final ref = context.ref;
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ConnectionChecksCard(),

                  Text(
                    t.settingsTab.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: p.text,
                    ),
                  ),

                  // Appearance section
                  const QuickSenderSectionHeader(title: 'Appearance'),
                  _SettingsRow(
                    icon: Icons.contrast_rounded,
                    title: t.settingsTab.general.brightness,
                    trailing: QuickSenderSegmentedControl<ThemeMode>(
                      value: vm.settings.theme,
                      options: [
                        (ThemeMode.system, t.settingsTab.general.brightnessOptions.system),
                        (ThemeMode.light, t.settingsTab.general.brightnessOptions.light),
                        (ThemeMode.dark, t.settingsTab.general.brightnessOptions.dark),
                      ],
                      onChanged: (theme) => vm.onChangeTheme(context, theme),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: Icons.auto_awesome_rounded,
                    title: t.settingsTab.general.animations,
                    subtitle: 'Turn off to disable all motion',
                    trailing: QuickSenderSwitch(
                      value: vm.settings.enableAnimations,
                      onChanged: (v) async => ref.notifier(settingsProvider).setEnableAnimations(v),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: Icons.palette_outlined,
                    title: t.settingsTab.general.color,
                    trailing: CustomDropdownButton<ColorMode>(
                      value: vm.settings.colorMode,
                      items: vm.colorModes.map((colorMode) {
                        final label = switch (colorMode) {
                          ColorMode.system => t.settingsTab.general.colorOptions.system,
                          ColorMode.quickSender => 'Quick Sender',
                          ColorMode.oled => t.settingsTab.general.colorOptions.oled,
                          ColorMode.yaru => 'Yaru',
                          ColorMode.custom => t.settingsTab.general.colorOptions.custom,
                        };
                        return DropdownMenuItem(
                          value: colorMode,
                          alignment: Alignment.center,
                          child: Text(label, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (colorMode) => vm.onChangeColorMode(context, colorMode),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: Icons.translate_rounded,
                    title: t.settingsTab.general.language,
                    subtitle: vm.settings.locale?.getLocaleName() ?? t.settingsTab.general.languageOptions.system,
                    onTap: () => vm.onTapLanguage(context),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
                  ),

                  // General section
                  QuickSenderSectionHeader(title: t.settingsTab.general.title),
                  _SettingsRow(
                    icon: Icons.history_rounded,
                    title: t.settingsTab.receive.saveToHistory,
                    trailing: QuickSenderSwitch(
                      value: vm.settings.saveToHistory,
                      onChanged: (v) async => ref.notifier(settingsProvider).setSaveToHistory(v),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: Icons.check_circle_outline_rounded,
                    title: t.settingsTab.receive.autoFinish,
                    subtitle: 'Close the transfer window when done',
                    trailing: QuickSenderSwitch(
                      value: vm.settings.autoFinish,
                      onChanged: (v) async => ref.notifier(settingsProvider).setAutoFinish(v),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: Icons.folder_open_rounded,
                    title: t.settingsTab.receive.destination,
                    subtitle: vm.settings.destination ?? t.settingsTab.receive.downloads,
                    onTap: () async {
                      if (vm.settings.destination != null) {
                        await ref.notifier(settingsProvider).setDestination(null);
                        return;
                      }
                      final directory = await pickDirectoryPath();
                      if (directory != null) {
                        await ref.notifier(settingsProvider).setDestination(directory);
                      }
                    },
                    trailing: Icon(
                      vm.settings.destination != null ? Icons.clear_rounded : Icons.chevron_right_rounded,
                      color: p.muted,
                    ),
                  ),
                  if (checkPlatformIsDesktop()) ...[
                    if (checkPlatformHasTray()) ...[
                      const SizedBox(height: 10),
                      _SettingsRow(
                        icon: Icons.minimize_rounded,
                        title: t.settingsTab.general.minimizeToTray,
                        trailing: QuickSenderSwitch(
                          value: vm.settings.minimizeToTray,
                          onChanged: (v) async => ref.notifier(settingsProvider).setMinimizeToTray(v),
                        ),
                      ),
                    ],
                    if (checkPlatformIsNotWaylandDesktop()) ...[
                      const SizedBox(height: 10),
                      _SettingsRow(
                        icon: Icons.push_pin_outlined,
                        title: t.settingsTab.general.alwaysOnTop,
                        trailing: QuickSenderSwitch(
                          value: vm.settings.alwaysOnTop,
                          onChanged: (v) async => ref.notifier(settingsProvider).setAlwaysOnTop(v),
                        ),
                      ),
                    ],
                  ],

                  // Network section
                  QuickSenderSectionHeader(title: t.settingsTab.network.title),
                  _SettingsRow(
                    icon: Icons.label_outline_rounded,
                    title: t.settingsTab.network.alias,
                    subtitle: vm.settings.alias,
                    onTap: () => _editAliasDialog(context, vm.settings.alias),
                    trailing: Icon(Icons.edit_outlined, size: 18, color: p.muted),
                  ),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: Icons.power_rounded,
                    title: t.settingsTab.network.port,
                    subtitle: '${vm.settings.port} · ${vm.settings.https ? 'HTTPS' : 'HTTP'}',
                    onTap: () => _editPortDialog(context, vm.settings.port),
                    trailing: Icon(Icons.edit_outlined, size: 18, color: p.muted),
                  ),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: Icons.lock_outline_rounded,
                    title: t.settingsTab.network.encryption,
                    subtitle: vm.settings.https ? 'HTTPS enabled' : 'HTTP (unencrypted)',
                    trailing: QuickSenderSwitch(
                      value: vm.settings.https,
                      onChanged: (v) async {
                        await ref.notifier(settingsProvider).setHttps(v);
                        await ref.notifier(serverProvider).restartServerFromSettings();
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: Icons.pin_outlined,
                    title: t.settingsTab.receive.requirePin,
                    subtitle: vm.settings.receivePin != null ? 'PIN set' : t.general.off,
                    onTap: () async {
                      final currentPin = vm.settings.receivePin;
                      if (currentPin != null) {
                        await ref.notifier(settingsProvider).setReceivePin(null);
                      } else {
                        final newPin = await showDialog<String>(
                          context: context,
                          builder: (_) => const PinDialog(obscureText: false),
                        );
                        if (newPin != null && newPin.isNotEmpty) {
                          await ref.notifier(settingsProvider).setReceivePin(newPin);
                        }
                      }
                      await ref.notifier(serverProvider).restartServerFromSettings();
                    },
                    trailing: QuickSenderSwitch(
                      value: vm.settings.receivePin != null,
                      onChanged: null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: Icons.settings_ethernet_rounded,
                    title: t.settingsTab.network.network,
                    subtitle: vm.settings.networkWhitelist == null && vm.settings.networkBlacklist == null
                        ? t.settingsTab.network.networkOptions.all
                        : t.settingsTab.network.networkOptions.filtered,
                    onTap: () async => context.push(() => const NetworkInterfacesPage()),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
                  ),

                  // Other / About
                  QuickSenderSectionHeader(title: t.settingsTab.other.title),
                  _SettingsRow(
                    icon: Icons.info_outline_rounded,
                    title: t.aboutPage.title,
                    subtitle: 'Quick Sender ${ref.watch(versionProvider)}',
                    onTap: () async => context.push(() => const AboutPage()),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
                  ),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: Icons.new_releases_outlined,
                    title: t.changelogPage.title,
                    onTap: () async => context.push(() => const ChangelogPage()),
                    trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _editAliasDialog(BuildContext context, String currentAlias) async {
    final ref = context.ref;
    final controller = TextEditingController(text: currentAlias);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.settingsTab.network.alias),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            suffixIcon: IconButton(
              icon: const Icon(Icons.casino_rounded),
              tooltip: t.settingsTab.network.generateRandomAlias,
              onPressed: () {
                controller.text = generateRandomAlias();
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(t.general.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(t.general.confirm),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      try {
        await ref.notifier(settingsProvider).setAlias(result);
        await ref.notifier(serverProvider).restartServerFromSettings();
      } catch (e) {
        if (context.mounted) {
          context.showSnackBar('Failed to update alias: $e');
        }
      }
    }
  }

  Future<void> _editPortDialog(BuildContext context, int currentPort) async {
    final ref = context.ref;
    final controller = TextEditingController(text: currentPort.toString());
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.settingsTab.network.port),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(t.general.cancel),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              if (parsed != null && parsed >= 1024 && parsed <= 65535) {
                Navigator.of(ctx).pop(parsed);
              }
            },
            child: Text(t.general.confirm),
          ),
        ],
      ),
    );
    if (result != null) {
      try {
        await ref.notifier(settingsProvider).setPort(result);
        await ref.notifier(serverProvider).restartServerFromSettings();
      } catch (e) {
        if (context.mounted) {
          context.showSnackBar('Failed to restart server on port $result: $e');
        }
      }
    }
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    return QuickSenderCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.soft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: p.accentA),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: p.text),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: p.muted),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
  }
}
