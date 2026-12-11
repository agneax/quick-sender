import 'package:flutter/material.dart';
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/gen/strings.g.dart';
import 'package:quick_sender_app/model/persistence/receive_history_entry.dart';
import 'package:quick_sender_app/pages/receive_history_page.dart';
import 'package:quick_sender_app/pages/web_share_page.dart';
import 'package:quick_sender_app/provider/local_ip_provider.dart';
import 'package:quick_sender_app/provider/network/server/server_provider.dart';
import 'package:quick_sender_app/provider/receive_history_provider.dart';
import 'package:quick_sender_app/provider/settings_provider.dart';
import 'package:quick_sender_app/util/ip_helper.dart';
import 'package:quick_sender_app/util/native/open_file.dart';
import 'package:quick_sender_app/util/ui/snackbar.dart';
import 'package:quick_sender_app/widget/quick_sender_ui.dart';
import 'package:quick_sender_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

enum _QuickSaveMode { off, favorites, on }

class ReceiveTab extends StatelessWidget {
  const ReceiveTab({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    final alias = context.watch(settingsProvider.select((s) => s.alias));
    final quickSave = context.watch(settingsProvider.select((s) => s.quickSave));
    final quickSaveFromFavorites = context.watch(settingsProvider.select((s) => s.quickSaveFromFavorites));
    final serverState = context.watch(serverProvider);
    final localIps = context.watch(localIpProvider.select((s) => s.localIps));
    final history = context.watch(receiveHistoryProvider);

    final quickSaveMode = quickSave ? _QuickSaveMode.on : (quickSaveFromFavorites ? _QuickSaveMode.favorites : _QuickSaveMode.off);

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
                serverState?.alias ?? alias,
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
                    : (localIps.isEmpty ? '#${serverState.port}' : localIps.map((ip) => '$ip (#${ip.visualId})').join(' · ')),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: p.muted),
              ),
              const SizedBox(height: 14),
              Center(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: p.line),
                        backgroundColor: p.card,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      onPressed: () async {
                        await context.push(() => const WebSharePage());
                      },
                      icon: Icon(Icons.language_rounded, size: 18, color: p.accentA),
                      label: Text(
                        t.receiveTab.link,
                        style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
                      ),
                    ),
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
                        final notifier = context.ref.notifier(settingsProvider);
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

              // History section
              QuickSenderSectionHeader(
                title: t.receiveHistoryPage.title,
                trailing: history.isNotEmpty
                    ? TextButton(
                        onPressed: () async => context.push(() => const ReceiveHistoryPage()),
                        child: const Text('View all'),
                      )
                    : null,
              ),
              if (history.isEmpty)
                QuickSenderCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: p.soft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.inbox_rounded, size: 20, color: p.muted),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        t.receiveHistoryPage.empty,
                        style: TextStyle(color: p.muted, fontSize: 13.5),
                      ),
                    ],
                  ),
                )
              else
                Column(
                  children: history.take(10).map((entry) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _HistoryRow(entry: entry),
                    );
                  }).toList(),
                ),

              if (history.isNotEmpty) ...[
                const SizedBox(height: 12),
                Center(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: p.line),
                      backgroundColor: p.card,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(t.dialogs.historyClearDialog.title),
                          content: Text(t.dialogs.historyClearDialog.content),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: Text(t.general.cancel),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: Text(t.general.delete),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true && context.mounted) {
                        await context.ref.redux(receiveHistoryProvider).dispatchAsync(RemoveAllHistoryEntriesAction());
                      }
                    },
                    icon: Icon(Icons.delete_outline_rounded, size: 18, color: p.text),
                    label: Text(
                      t.receiveHistoryPage.deleteHistory,
                      style: TextStyle(color: p.text, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final ReceiveHistoryEntry entry;

  const _HistoryRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    return QuickSenderCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: entry.path != null
          ? () async {
              try {
                await openFile(context, entry.fileType, entry.path!);
              } catch (e) {
                if (context.mounted) {
                  context.showSnackBar('Could not open file: $e');
                }
              }
            }
          : null,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.soft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              entry.isMessage ? Icons.chat_bubble_outline_rounded : Icons.arrow_downward_rounded,
              size: 18,
              color: p.accentA,
            ),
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
        ],
      ),
    );
  }
}
