import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:quick_sender_app/config/init.dart';
import 'package:quick_sender_app/config/theme.dart';
import 'package:quick_sender_app/gen/strings.g.dart';
import 'package:quick_sender_app/pages/home_page_controller.dart';
import 'package:quick_sender_app/pages/tabs/history_tab.dart';
import 'package:quick_sender_app/pages/tabs/receive_tab.dart';
import 'package:quick_sender_app/pages/tabs/send_tab.dart';
import 'package:quick_sender_app/pages/tabs/settings_tab.dart';
import 'package:quick_sender_app/provider/selection/selected_sending_files_provider.dart';
import 'package:quick_sender_app/provider/tv_provider.dart';
import 'package:quick_sender_app/util/native/cross_file_converters.dart';
import 'package:quick_sender_app/widget/quick_sender_ui.dart';
import 'package:quick_sender_app/widget/responsive_builder.dart';
import 'package:quick_sender_app/widget/tv_focus_ring.dart';
import 'package:quick_sender_app/widget/tv_side_menu_focus.dart';
import 'package:refena_flutter/refena_flutter.dart';

enum HomeTab {
  receive(Icons.download_rounded),
  send(Icons.send_rounded),
  history(Icons.history_rounded),
  settings(Icons.settings_rounded)
  ;

  const HomeTab(this.icon);

  final IconData icon;

  String get label {
    switch (this) {
      case HomeTab.receive:
        return t.receiveTab.title;
      case HomeTab.send:
        return t.sendTab.title;
      case HomeTab.history:
        return t.receiveHistoryPage.title;
      case HomeTab.settings:
        return t.settingsTab.title;
    }
  }
}

class HomePage extends StatefulWidget {
  final HomeTab initialTab;

  /// It is important for the initializing step
  /// because the first init clears the cache
  final bool appStart;

  const HomePage({
    required this.initialTab,
    required this.appStart,
    super.key,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with Refena {
  bool _dragAndDropIndicator = false;

  @override
  void initState() {
    super.initState();

    ensureRef((ref) async {
      ref.redux(homePageControllerProvider).dispatch(ChangeTabAction(widget.initialTab));
      await postInit(context, ref, widget.appStart);
    });
  }

  @override
  Widget build(BuildContext context) {
    Translations.of(context); // rebuild on locale change
    final vm = context.watch(homePageControllerProvider);
    final p = Theme.of(context).qsPalette;
    final screenWidth = MediaQuery.sizeOf(context).width;

    return DropTarget(
      onDragEntered: (_) {
        setState(() {
          _dragAndDropIndicator = true;
        });
      },
      onDragExited: (_) {
        setState(() {
          _dragAndDropIndicator = false;
        });
      },
      onDragDone: (event) async {
        final droppedDirectories = event.files.where((file) => Directory(file.path).existsSync()).toList();
        final droppedFiles = event.files.where((file) => !Directory(file.path).existsSync()).toList();

        for (final directory in droppedDirectories) {
          await ref.redux(selectedSendingFilesProvider).dispatchAsync(AddDirectoryAction(directory.path));
        }

        if (droppedFiles.isNotEmpty) {
          await ref
              .redux(selectedSendingFilesProvider)
              .dispatchAsync(
                AddFilesAction(
                  files: droppedFiles,
                  converter: CrossFileConverters.convertXFile,
                ),
              );
        }
        vm.changeTab(HomeTab.send);
      },
      child: ResponsiveBuilder(
        builder: (sizingInformation) {
          final isMobile = screenWidth <= 760 || sizingInformation.isMobile;
          final isExtendedSidebar = screenWidth >= 1000;
          final sidebarWidth = screenWidth >= 1200 ? 272.0 : (isExtendedSidebar ? 248.0 : 76.0);

          return Scaffold(
            body: QuickSenderBackground(
              child: TvSideMenuFocus(
                selectedIndex: vm.currentTab.index,
                menu: isMobile
                    ? null
                    : Container(
                        width: sidebarWidth,
                        decoration: BoxDecoration(
                          color: p.card,
                          border: Border(right: BorderSide(color: p.line)),
                        ),
                        padding: EdgeInsets.symmetric(
                          vertical: 24,
                          horizontal: isExtendedSidebar ? 14 : 10,
                        ),
                        child: Column(
                          crossAxisAlignment: isExtendedSidebar ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(
                                left: isExtendedSidebar ? 10 : 0,
                                right: isExtendedSidebar ? 10 : 0,
                                bottom: 22,
                              ),
                              child: Row(
                                mainAxisAlignment: isExtendedSidebar ? MainAxisAlignment.start : MainAxisAlignment.center,
                                children: [
                                  const QuickSenderLogoBadge(size: 30),
                                  if (isExtendedSidebar) ...[
                                    const SizedBox(width: 10),
                                    Text(
                                      t.appName,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 19,
                                        letterSpacing: -0.4,
                                        color: p.text,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            ...HomeTab.values.map((tab) {
                              final selected = vm.currentTab == tab;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: _SidebarTabItem(
                                  tab: tab,
                                  selected: selected,
                                  extended: isExtendedSidebar,
                                  autofocus: tab == widget.initialTab,
                                  onTap: () => vm.changeTab(tab),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                page: SafeArea(
                  left: isMobile,
                  child: Stack(
                    children: [
                      PageView(
                        controller: vm.controller,
                        physics: const NeverScrollableScrollPhysics(),
                        children: const [
                          ReceiveTab(),
                          SendTab(),
                          HistoryTab(),
                          SettingsTab(),
                        ],
                      ),
                      if (_dragAndDropIndicator)
                        Container(
                          width: double.infinity,
                          color: p.bg.withValues(alpha: 0.92),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.file_download_rounded, size: 112, color: p.accentA),
                              const SizedBox(height: 24),
                              Text(
                                t.sendTab.placeItems,
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: p.text, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            bottomNavigationBar: isMobile
                ? Container(
                    decoration: BoxDecoration(
                      color: p.card,
                      border: Border(top: BorderSide(color: p.line)),
                    ),
                    child: SafeArea(
                      top: false,
                      child: SizedBox(
                        height: 60,
                        child: Row(
                          children: HomeTab.values.map((tab) {
                            final selected = vm.currentTab == tab;
                            return Expanded(
                              child: InkWell(
                                onTap: () => vm.changeTab(tab),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      tab.icon,
                                      size: 20,
                                      color: selected ? p.accentA : p.muted,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      tab.label,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: selected ? p.accentA : p.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  )
                : null,
          );
        },
      ),
    );
  }
}

class _SidebarTabItem extends StatefulWidget {
  final HomeTab tab;
  final bool selected;
  final bool extended;
  final bool autofocus;
  final VoidCallback onTap;

  const _SidebarTabItem({
    required this.tab,
    required this.selected,
    required this.extended,
    required this.autofocus,
    required this.onTap,
  });

  @override
  State<_SidebarTabItem> createState() => _SidebarTabItemState();
}

class _SidebarTabItemState extends State<_SidebarTabItem> {
  bool _didAutofocus = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.autofocus && !_didAutofocus && context.ref.read(tvProvider)) {
      _didAutofocus = true;
      FocusScope.of(context).autofocus(Focus.of(context));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).qsPalette;
    final color = widget.selected ? p.accentA : p.muted;

    final child = Material(
      color: widget.selected ? p.soft : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: widget.onTap,
        child: Container(
          height: 44,
          width: widget.extended ? double.infinity : 48,
          padding: EdgeInsets.symmetric(horizontal: widget.extended ? 14 : 0),
          child: Row(
            mainAxisAlignment: widget.extended ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              Icon(widget.tab.icon, size: 18, color: color),
              if (widget.extended) ...[
                const SizedBox(width: 12),
                Text(
                  widget.tab.label,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: color,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (!widget.extended) {
      return Tooltip(
        message: widget.tab.label,
        child: TvFocusRing(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: child,
        ),
      );
    }

    return TvFocusRing(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: child,
    );
  }
}
