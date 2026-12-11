import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:quick_sender_app/model/cross_file.dart';
import 'package:quick_sender_app/model/persistence/favorite_device.dart';
import 'package:quick_sender_app/model/send_mode.dart';
import 'package:quick_sender_app/pages/progress_page.dart';
import 'package:quick_sender_app/pages/send_page.dart';
import 'package:quick_sender_app/pages/tabs/send_tab.dart';
import 'package:quick_sender_app/pages/web_share_page.dart';
import 'package:quick_sender_app/provider/favorites_provider.dart';
import 'package:quick_sender_app/provider/local_ip_provider.dart';
import 'package:quick_sender_app/provider/network/nearby_devices_provider.dart';
import 'package:quick_sender_app/provider/network/scan_facade.dart';
import 'package:quick_sender_app/provider/network/send_provider.dart';
import 'package:quick_sender_app/provider/selection/selected_sending_files_provider.dart';
import 'package:quick_sender_app/provider/settings_provider.dart';
import 'package:quick_sender_app/util/ui/snackbar.dart';
import 'package:quick_sender_app/widget/dialogs/add_file_dialog.dart';
import 'package:quick_sender_app/widget/dialogs/address_input_dialog.dart';
import 'package:quick_sender_app/widget/dialogs/favorite_dialog.dart';
import 'package:quick_sender_isolates/model/device.dart';
import 'package:quick_sender_isolates/model/session_status.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

final _logger = Logger('SendTabVm');

class SendTabVm {
  final SendMode sendMode;
  final List<CrossFile> selectedFiles;
  final List<String> localIps;
  final Iterable<Device> nearbyDevices;
  final List<FavoriteDevice> favoriteDevices;
  final bool isScanning;
  final Future<void> Function(BuildContext context) onTapAddress;
  final Future<void> Function(BuildContext context) onTapFavorite;
  final Future<void> Function(BuildContext context, SendMode mode) onTapSendMode;
  final Future<void> Function(BuildContext context, Device device) onTapDevice;
  final Future<void> Function(BuildContext context, Device device) onTapDeviceMultiSend;

  const SendTabVm({
    required this.sendMode,
    required this.selectedFiles,
    required this.localIps,
    required this.nearbyDevices,
    required this.favoriteDevices,
    required this.isScanning,
    required this.onTapAddress,
    required this.onTapFavorite,
    required this.onTapSendMode,
    required this.onTapDevice,
    required this.onTapDeviceMultiSend,
  });
}

final sendTabVmProvider = ViewProvider((ref) {
  final sendMode = ref.watch(settingsProvider.select((s) => s.sendMode));
  final selectedFiles = ref.watch(selectedSendingFilesProvider);
  final localIps = ref.watch(localIpProvider).localIps;
  final nearbyState = ref.watch(nearbyDevicesProvider);
  final nearbyDevices = nearbyState.allDevices.values;
  final isScanning = nearbyState.runningFavoriteScan || nearbyState.runningIps.isNotEmpty;
  final favoriteDevices = ref.watch(favoritesProvider);

  Future<List<CrossFile>> ensureFilesSelected(BuildContext context) async {
    var files = ref.read(selectedSendingFilesProvider);
    if (files.isEmpty) {
      await AddFileDialog.open(
        context: context,
        options: pickerOptions,
      );
      files = ref.read(selectedSendingFilesProvider);
    }
    return files;
  }

  Future<void> safeStartSession(BuildContext context, Device target, List<CrossFile> files, {required bool background}) async {
    try {
      await ref
          .notifier(sendProvider)
          .startSession(
            target: target,
            files: files,
            background: background,
          );
    } catch (e, st) {
      _logger.warning('Failed to start send session to ${target.alias} (${target.ip})', e, st);
      if (context.mounted) {
        context.showSnackBar('Could not connect to ${target.alias}: $e');
      }
    }
  }

  return SendTabVm(
    sendMode: sendMode,
    selectedFiles: selectedFiles,
    localIps: localIps,
    nearbyDevices: nearbyDevices,
    favoriteDevices: favoriteDevices,
    isScanning: isScanning,
    onTapAddress: (context) async {
      final files = await ensureFilesSelected(context);
      if (files.isEmpty || !context.mounted) {
        return;
      }
      final device = await showDialog<Device?>(
        context: context,
        builder: (_) => const AddressInputDialog(),
      );
      if (device != null && context.mounted) {
        await safeStartSession(context, device, files, background: false);
      }
    },
    onTapFavorite: (context) async {
      final device = await showDialog<Device?>(
        context: context,
        builder: (_) => const FavoritesDialog(),
      );
      if (device != null && context.mounted) {
        final files = await ensureFilesSelected(context);
        if (files.isEmpty || !context.mounted) {
          return;
        }
        await safeStartSession(context, device, files, background: false);
      }
    },
    onTapSendMode: (context, mode) async {
      if (mode == SendMode.link) {
        final files = await ensureFilesSelected(context);
        if (files.isEmpty || !context.mounted) {
          return;
        }
        await context.push(() => WebSharePage(files: files));
        return;
      }

      await ref.notifier(settingsProvider).setSendMode(mode);
      if (mode != SendMode.multiple) {
        ref.notifier(sendProvider).clearAllSessions();
      }
    },
    onTapDevice: (context, device) async {
      final files = await ensureFilesSelected(context);
      if (files.isEmpty || !context.mounted) {
        return;
      }
      await safeStartSession(context, device, files, background: false);
    },
    onTapDeviceMultiSend: (context, device) async {
      final session = ref.read(sendProvider).values.firstWhereOrNull((s) => s.target.ip == device.ip);
      if (session != null) {
        if (session.status == SessionStatus.waiting) {
          ref.notifier(sendProvider).setBackground(session.sessionId, false);
          await context.push(
            () => SendPage(showAppBar: true, closeSessionOnClose: false, sessionId: session.sessionId),
            transition: RouterinoTransition.fade(),
          );
          if (ref.read(sendProvider)[session.sessionId]?.status == SessionStatus.waiting) {
            ref.notifier(sendProvider).setBackground(session.sessionId, true);
          }
          return;
        } else if (session.status == SessionStatus.sending || session.status == SessionStatus.finishedWithErrors) {
          ref.notifier(sendProvider).setBackground(session.sessionId, false);
          await context.push(() => ProgressPage(showAppBar: true, closeSessionOnClose: false, sessionId: session.sessionId));
          ref.notifier(sendProvider).setBackground(session.sessionId, true);
          return;
        }
      }

      final files = await ensureFilesSelected(context);
      if (files.isEmpty || !context.mounted) {
        return;
      }

      if (session != null) {
        ref.notifier(sendProvider).closeSession(session.sessionId);
      }

      await safeStartSession(context, device, files, background: true);
    },
  );
});

class SendTabInitAction extends AsyncGlobalAction {
  final BuildContext context;

  SendTabInitAction(this.context);

  @override
  Future<void> reduce() async {
    try {
      final devices = ref.read(nearbyDevicesProvider).devices;
      if (devices.isEmpty) {
        await dispatchAsync(StartSmartScan());
      }
    } catch (e, st) {
      _logger.warning('Initial scan failed', e, st);
    }
  }
}
