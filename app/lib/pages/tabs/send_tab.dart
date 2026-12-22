import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/gen/strings.g.dart';
import 'package:quick_sender_app/model/persistence/favorite_device.dart';
import 'package:quick_sender_app/model/send_mode.dart';
import 'package:quick_sender_app/pages/device_details_page.dart';
import 'package:quick_sender_app/pages/selected_files_page.dart';
import 'package:quick_sender_app/pages/tabs/send_tab_vm.dart';
import 'package:quick_sender_app/pages/troubleshoot_page.dart';
import 'package:quick_sender_app/provider/animation_provider.dart';
import 'package:quick_sender_app/provider/favorites_provider.dart';
import 'package:quick_sender_app/provider/network/nearby_devices_provider.dart';
import 'package:quick_sender_app/provider/network/scan_facade.dart';
import 'package:quick_sender_app/provider/network/send_provider.dart';
import 'package:quick_sender_app/provider/selection/selected_sending_files_provider.dart';
import 'package:quick_sender_app/util/favorites.dart';
import 'package:quick_sender_app/util/native/file_picker.dart';
import 'package:quick_sender_app/util/native/platform_check.dart';
import 'package:quick_sender_app/util/ui/snackbar.dart';
import 'package:quick_sender_app/widget/device_radar.dart';
import 'package:quick_sender_app/widget/quick_sender_ui.dart';
import 'package:quick_sender_isolates/model/session_status.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

final pickerOptions = FilePickerOption.getOptionsForPlatform();

class SendTab extends StatelessWidget {
  const SendTab({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    final animations = context.watch(animationProvider);
    final sendState = context.watch(sendProvider);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxWidth = screenWidth >= 1200 ? 720.0 : 640.0;

    return ViewModelBuilder(
      provider: (ref) => sendTabVmProvider,
      init: (context) async => context.global.dispatchAsync(SendTabInitAction(context)), // ignore: discarded_futures
      builder: (context, vm) {
        final ref = context.ref;
        final radarEntries = vm.nearbyDevices.map((device) {
          final fav = vm.favoriteDevices.findDevice(device);
          final session = sendState.values.firstWhereOrNull((s) => s.target.ip == device.ip);
          return RadarDeviceEntry(
            device: device,
            isFavorite: fav != null,
            nameOverride: fav?.alias,
            isSending: session != null && session.status == SessionStatus.sending,
          );
        }).toList();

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
                    t.sendTab.title,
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
                    'Choose what to send, then tap a nearby device.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: p.muted),
                  ),
                  const SizedBox(height: 20),

                  // Picker grid (.pick)
                  Row(
                    children: [
                      for (int i = 0; i < pickerOptions.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _PickerButton(
                            option: pickerOptions[i],
                            onTap: () async {
                              try {
                                await ref.global.dispatchAsync(
                                  PickFileAction(
                                    option: pickerOptions[i],
                                    context: context,
                                  ),
                                );
                              } catch (e) {
                                if (context.mounted) {
                                  context.showSnackBar('Could not pick item: $e');
                                }
                              }
                            },
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Selected files chips (.files -> .chip)
                  if (vm.selectedFiles.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (int i = 0; i < vm.selectedFiles.length; i++)
                          _FileChip(
                            label: vm.selectedFiles[i].name,
                            onRemove: () => ref.redux(selectedSendingFilesProvider).dispatch(RemoveSelectedFileAction(i)),
                          ),
                        ActionChip(
                          avatar: Icon(Icons.edit_rounded, size: 15, color: p.accentA),
                          label: Text(
                            t.general.edit,
                            style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 12.5),
                          ),
                          backgroundColor: p.card,
                          side: BorderSide(color: p.line),
                          shape: const StadiumBorder(),
                          onPressed: () async => context.push(() => const SelectedFilesPage()),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 18),

                  // Nearby Device Radar (.radar)
                  DeviceRadar(
                    devices: radarEntries,
                    animations: animations,
                    isScanning: vm.isScanning,
                    onScan: () async {
                      try {
                        ref.redux(nearbyDevicesProvider).dispatch(ClearFoundDevicesAction());
                        await context.global.dispatchAsync(StartSmartScan());
                      } catch (e) {
                        if (context.mounted) {
                          context.showSnackBar('Scan failed: $e');
                        }
                      }
                    },
                    onTapDevice: (device) async {
                      if (vm.sendMode == SendMode.multiple) {
                        await vm.onTapDeviceMultiSend(context, device);
                      } else {
                        await vm.onTapDevice(context, device);
                      }
                    },
                    onToggleFavorite: (device) async {
                      final existing = vm.favoriteDevices.findDevice(device);
                      final isFav = existing != null;
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('${isFav ? 'Remove' : 'Add'} ${existing?.alias ?? device.alias}?'),
                          content: Text(
                            isFav ? 'Remove ${existing.alias} from favorites?' : 'Add ${device.alias} to favorites?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: Text(t.general.cancel),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: Text(isFav ? t.general.delete : t.general.add),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true || !context.mounted) return;
                      if (isFav) {
                        await ref.redux(favoritesProvider).dispatchAsync(RemoveFavoriteAction(deviceFingerprint: existing.fingerprint));
                      } else {
                        await ref
                            .redux(favoritesProvider)
                            .dispatchAsync(
                              AddFavoriteAction(
                                FavoriteDevice.fromValues(
                                  fingerprint: device.fingerprint,
                                  ip: device.ip ?? '',
                                  port: device.port,
                                  alias: device.alias,
                                ),
                              ),
                            );
                      }
                    },
                    onDetailsTap: (device) async {
                      await context.push(() => DeviceDetailsPage(device: device));
                    },
                  ),

                  const SizedBox(height: 14),

                  // Manual input (IP address) + utility actions
                  Center(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: p.line),
                            backgroundColor: p.card,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          ),
                          onPressed: () async => vm.onTapAddress(context),
                          icon: Icon(Icons.keyboard_rounded, size: 18, color: p.text),
                          label: Text(
                            'Manual input (IP address)',
                            style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: p.line),
                            backgroundColor: p.card,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          ),
                          onPressed: () async => vm.onTapQrScan(context),
                          icon: Icon(Icons.qr_code_scanner_rounded, size: 18, color: p.accentA),
                          label: Text(
                            'Scan QR',
                            style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: p.line),
                            backgroundColor: p.card,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          onPressed: () async => vm.onTapFavorite(context),
                          icon: Icon(Icons.star_rounded, size: 18, color: p.warning),
                          label: Text(
                            t.dialogs.favoriteDialog.title,
                            style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
                          ),
                        ),
                        PopupMenuButton<SendMode>(
                          tooltip: t.sendTab.sendMode,
                          onSelected: (mode) async => vm.onTapSendMode(context, mode),
                          itemBuilder: (_) => [
                            PopupMenuItem(value: SendMode.single, child: Text(t.sendTab.sendModes.single)),
                            PopupMenuItem(value: SendMode.multiple, child: Text(t.sendTab.sendModes.multiple)),
                            PopupMenuItem(value: SendMode.link, child: Text(t.sendTab.sendModes.link)),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            decoration: BoxDecoration(
                              color: p.card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: p.line),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.tune_rounded, size: 18, color: p.accentA),
                                const SizedBox(width: 6),
                                Text(
                                  t.sendTab.sendMode,
                                  style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 13.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),
                  Center(
                    child: TextButton(
                      onPressed: () async => context.push(() => const TroubleshootPage()),
                      child: Text(t.troubleshootPage.title),
                    ),
                  ),
                  if (checkPlatformCanReceiveShareIntent()) ...[
                    const SizedBox(height: 4),
                    Text(
                      t.sendTab.shareIntentInfo,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: p.muted),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PickerButton extends StatelessWidget {
  final FilePickerOption option;
  final VoidCallback onTap;

  const _PickerButton({required this.option, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    return QuickSenderCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(option.icon, size: 20, color: p.accentA),
          const SizedBox(height: 6),
          Text(
            option.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: p.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _FileChip extends StatelessWidget {
  final String label;
  final VoidCallback onRemove;

  const _FileChip({required this.label, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onRemove,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: p.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: p.text),
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.close_rounded, size: 14, color: p.muted),
          ],
        ),
      ),
    );
  }
}
