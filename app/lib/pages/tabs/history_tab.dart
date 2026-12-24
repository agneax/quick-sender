import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/gen/strings.g.dart';
import 'package:quick_sender_app/model/persistence/receive_history_entry.dart';
import 'package:quick_sender_app/pages/receive_page.dart';
import 'package:quick_sender_app/provider/receive_history_provider.dart';
import 'package:quick_sender_app/provider/settings_provider.dart';
import 'package:quick_sender_app/util/native/directories.dart';
import 'package:quick_sender_app/util/native/open_file.dart';
import 'package:quick_sender_app/util/native/open_folder.dart';
import 'package:quick_sender_app/util/native/platform_check.dart';
import 'package:quick_sender_app/util/ui/snackbar.dart';
import 'package:quick_sender_app/widget/dialogs/file_info_dialog.dart';
import 'package:quick_sender_app/widget/dialogs/history_clear_dialog.dart';
import 'package:quick_sender_app/widget/file_thumbnail.dart';
import 'package:quick_sender_app/widget/quick_sender_ui.dart';
import 'package:quick_sender_isolates/model/device.dart';
import 'package:quick_sender_isolates/model/session_status.dart';
import 'package:quick_sender_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

enum _HistoryAction {
  open,
  showInFolder,
  info,
  delete
  ;

  String get label {
    return switch (this) {
      _HistoryAction.open => t.receiveHistoryPage.entryActions.open,
      _HistoryAction.showInFolder => t.receiveHistoryPage.entryActions.showInFolder,
      _HistoryAction.info => t.receiveHistoryPage.entryActions.info,
      _HistoryAction.delete => t.receiveHistoryPage.entryActions.deleteFromHistory,
    };
  }
}

class HistoryTab extends StatelessWidget {
  const HistoryTab({super.key});

  Future<void> _openEntry(BuildContext context, ReceiveHistoryEntry entry) async {
    if (entry.isMessage) {
      final vm = ViewProvider((ref) {
        return ReceivePageVm(
          status: SessionStatus.waiting,
          sender: Device(
            signalingId: null,
            ip: '0.0.0.0',
            version: '1.0.0',
            port: 8080,
            https: false,
            fingerprint: 'fingerprint',
            alias: entry.senderAlias,
            deviceModel: 'deviceModel',
            deviceType: DeviceType.web,
            download: true,
            channels: const [],
          ),
          showSenderInfo: false,
          files: [],
          message: entry.fileName,
          onAccept: () {},
          onDecline: () {},
          onClose: () {},
        );
      });
      await context.push(() => ReceivePage(vm));
      return;
    }

    if (entry.path != null) {
      try {
        await openFile(
          context,
          entry.fileType,
          entry.path!,
          onDeleteTap: () => context.redux(receiveHistoryProvider).dispatchAsync(RemoveHistoryEntryAction(entry.id)),
        );
      } catch (e) {
        if (context.mounted) {
          context.showSnackBar('Could not open file: $e');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    final entries = context.watch(receiveHistoryProvider);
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
              Text(
                t.receiveHistoryPage.title,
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
                'Files and messages received on this device.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: p.muted),
              ),
              const SizedBox(height: 18),

              Center(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    if (!checkPlatform([TargetPlatform.iOS]))
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: p.line),
                          backgroundColor: p.card,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        ),
                        onPressed: () async {
                          final destination = context.read(settingsProvider).destination ?? await getDefaultDestinationDirectory();
                          await openFolder(folderPath: destination);
                        },
                        icon: Icon(Icons.folder_open_rounded, size: 18, color: p.accentA),
                        label: Text(
                          t.receiveHistoryPage.openFolder,
                          style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
                        ),
                      ),
                    if (entries.isNotEmpty)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: p.line),
                          backgroundColor: p.card,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        ),
                        onPressed: () async {
                          final result = await showDialog(
                            context: context,
                            builder: (_) => const HistoryClearDialog(),
                          );
                          if (context.mounted && result == true) {
                            await context.redux(receiveHistoryProvider).dispatchAsync(RemoveAllHistoryEntriesAction());
                          }
                        },
                        icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.text),
                        label: Text(
                          t.receiveHistoryPage.deleteHistory,
                          style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (entries.isEmpty)
                QuickSenderCard(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: p.soft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.inbox_rounded, size: 24, color: p.muted),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t.receiveHistoryPage.empty,
                        style: TextStyle(color: p.muted, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                )
              else
                ...entries.map((entry) {
                  final options = entry.path != null ? _HistoryAction.values : [_HistoryAction.info, _HistoryAction.delete];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: QuickSenderCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      onTap: entry.path != null || entry.isMessage ? () => _openEntry(context, entry) : null,
                      child: Row(
                        children: [
                          FilePathThumbnail(
                            path: entry.path,
                            fileType: entry.fileType,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.fileName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: p.text),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'from ${entry.senderAlias} · ${entry.fileSize.asReadableFileSize} · ${entry.timestampString(context)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5, color: p.muted),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<_HistoryAction>(
                            onSelected: (item) async {
                              switch (item) {
                                case _HistoryAction.open:
                                  await _openEntry(context, entry);
                                case _HistoryAction.showInFolder:
                                  if (entry.path != null) {
                                    await openFolder(
                                      folderPath: File(entry.path!).parent.path,
                                      fileName: path.basename(entry.path!),
                                    );
                                  }
                                case _HistoryAction.info:
                                  await showDialog(
                                    context: context,
                                    builder: (_) => FileInfoDialog(entry: entry),
                                  );
                                case _HistoryAction.delete:
                                  await context.redux(receiveHistoryProvider).dispatchAsync(RemoveHistoryEntryAction(entry.id));
                              }
                            },
                            itemBuilder: (_) => options.map((e) {
                              return PopupMenuItem<_HistoryAction>(
                                value: e,
                                child: Text(e.label),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
