import 'dart:io';

import 'package:common/model/device.dart';
import 'package:common/model/file_type.dart';
import 'package:common/model/session_status.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/config/theme.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/model/persistence/transfer_type.dart';
import 'package:localsend_app/pages/receive_page.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/receive_history_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_app/util/file_size_helper.dart';
import 'package:localsend_app/util/native/directories.dart';
import 'package:localsend_app/util/native/open_file.dart';
import 'package:localsend_app/util/native/open_folder.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/widget/custom_basic_appbar.dart';
import 'package:localsend_app/widget/dialogs/error_dialog.dart';
import 'package:localsend_app/widget/dialogs/file_info_dialog.dart';
import 'package:localsend_app/widget/dialogs/history_clear_dialog.dart';
import 'package:localsend_app/widget/file_thumbnail.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:path/path.dart' as path;
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';
import 'package:uuid/uuid.dart';

enum _EntryOption {
  open,
  showInFolder,
  retry,
  info,
  delete;

  String get label {
    return switch (this) {
      _EntryOption.open => t.receiveHistoryPage.entryActions.open,
      _EntryOption.showInFolder => t.receiveHistoryPage.entryActions.showInFolder,
      _EntryOption.retry => '重试',
      _EntryOption.info => t.receiveHistoryPage.entryActions.info,
      _EntryOption.delete => t.receiveHistoryPage.entryActions.deleteFromHistory,
    };
  }
}

class ReceiveHistoryPage extends StatefulWidget {
  const ReceiveHistoryPage({super.key});

  @override
  State<ReceiveHistoryPage> createState() => _ReceiveHistoryPageState();
}

class _ReceiveHistoryPageState extends State<ReceiveHistoryPage> with Refena {
  HistoryFilter _currentFilter = HistoryFilter.all;

  Future<void> _openFile(
    BuildContext context,
    ReceiveHistoryEntry entry,
  ) async {
    if (entry.path != null) {
      await openFile(
        context,
        entry.fileType,
        entry.path!,
        onDeleteTap: () => context.redux(receiveHistoryProvider).dispatchAsync(RemoveHistoryEntryAction(entry.id)),
      );
    }
  }

  Future<void> _retrySend(BuildContext context, ReceiveHistoryEntry entry) async {
    if (entry.peerIp == null || entry.peerPort == null) {
      return;
    }

    if (entry.path == null && !entry.isMessage) {
      if (context.mounted) {
        await showDialog(
          context: context,
          builder: (_) => const ErrorDialog(error: '无法重试：文件路径不存在'),
        );
      }
      return;
    }

    final targetDevice = Device(
      signalingId: null,
      ip: entry.peerIp,
      version: '1.0.0',
      port: entry.peerPort!,
      https: false,
      fingerprint: entry.peerFingerprint ?? '',
      alias: entry.peerAlias,
      deviceModel: null,
      deviceType: DeviceType.desktop,
      download: false,
      discoveryMethods: {if (entry.peerIp != null) HttpDiscovery(ip: entry.peerIp!)},
    );

    final crossFiles = <CrossFile>[];
    if (entry.isMessage) {
      crossFiles.add(CrossFile(
        id: const Uuid().v4(),
        name: 'message.txt',
        fileType: FileType.text,
        size: entry.fileSize,
        bytes: entry.fileName.codeUnits,
        path: null,
        thumbnail: null,
        asset: null,
        lastModified: null,
        lastAccessed: null,
      ));
    } else if (entry.path != null) {
      crossFiles.add(CrossFile(
        id: const Uuid().v4(),
        name: entry.fileName,
        fileType: entry.fileType,
        size: entry.fileSize,
        path: entry.path,
        bytes: null,
        thumbnail: null,
        asset: null,
        lastModified: null,
        lastAccessed: null,
      ));
    }

    if (crossFiles.isEmpty) {
      return;
    }

    await ref.redux(selectedSendingFilesProvider).dispatchAsync(AddSelectionAction(crossFiles));

    if (context.mounted) {
      await ref.notifier(sendProvider).startSession(
            target: targetDevice,
            files: crossFiles,
            background: false,
          );
    }
  }

  List<PopupMenuEntry<_EntryOption>> _buildMenuItems(ReceiveHistoryEntry entry) {
    final items = <PopupMenuEntry<_EntryOption>>[];

    if (entry.path != null) {
      items.add(PopupMenuItem<_EntryOption>(
        value: _EntryOption.open,
        child: Text(_EntryOption.open.label),
      ));
      items.add(PopupMenuItem<_EntryOption>(
        value: _EntryOption.showInFolder,
        child: Text(_EntryOption.showInFolder.label),
      ));
    }

    if (entry.isFailed && entry.canRetry) {
      items.add(PopupMenuItem<_EntryOption>(
        value: _EntryOption.retry,
        child: Row(
          children: [
            Icon(Icons.refresh, size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text(_EntryOption.retry.label),
          ],
        ),
      ));
    }

    items.add(PopupMenuItem<_EntryOption>(
      value: _EntryOption.info,
      child: Text(_EntryOption.info.label),
    ));
    items.add(PopupMenuItem<_EntryOption>(
      value: _EntryOption.delete,
      child: Text(_EntryOption.delete.label),
    ));

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final entries = context.watch(receiveHistoryProvider);
    final filteredEntries = _currentFilter == HistoryFilter.all
        ? entries
        : entries.where((e) => _currentFilter.matches(e)).toList();

    return Scaffold(
      appBar: basicLocalSendAppbar(t.receiveHistoryPage.title),
      body: ResponsiveListView(
        padding: const EdgeInsets.symmetric(vertical: 20),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.secondaryContainerIfDark,
                          foregroundColor: Theme.of(context).colorScheme.onSecondaryContainerIfDark,
                        ),
                        onPressed: checkPlatform([TargetPlatform.iOS])
                            ? null
                            : () async {
                                final destination = context.read(settingsProvider).destination ?? await getDefaultDestinationDirectory();
                                await openFolder(folderPath: destination);
                              },
                        icon: const Icon(Icons.folder),
                        label: Text(t.receiveHistoryPage.openFolder),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.secondaryContainerIfDark,
                          foregroundColor: Theme.of(context).colorScheme.onSecondaryContainerIfDark,
                        ),
                        onPressed: entries.isEmpty
                            ? null
                            : () async {
                                final result = await showDialog(
                                  context: context,
                                  builder: (_) => const HistoryClearDialog(),
                                );

                                if (context.mounted && result == true) {
                                  await context.redux(receiveHistoryProvider).dispatchAsync(RemoveAllHistoryEntriesAction());
                                }
                              },
                        icon: const Icon(Icons.delete),
                        label: Text(t.receiveHistoryPage.deleteHistory),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 15),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: HistoryFilter.values.map((filter) {
                      final isSelected = _currentFilter == filter;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FilterChip(
                          selected: isSelected,
                          label: Text(filter.label),
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _currentFilter = filter;
                              });
                            }
                          },
                          selectedColor: Theme.of(context).colorScheme.primaryContainer,
                          checkmarkColor: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          if (filteredEntries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 100),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.history,
                      size: 64,
                      color: Colors.grey.withOpacity(0.5),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      entries.isEmpty ? t.receiveHistoryPage.empty : '没有符合筛选条件的记录',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          else
            ...filteredEntries.map((entry) {
              return _HistoryListItem(
                entry: entry,
                onOpen: () => _openFile(context, entry),
                onShowInFolder: entry.path != null
                    ? () async {
                        await openFolder(
                          folderPath: File(entry.path!).parent.path,
                          fileName: path.basename(entry.path!),
                        );
                      }
                    : null,
                onRetry: entry.isFailed && entry.canRetry
                    ? () async {
                        await _retrySend(context, entry);
                      }
                    : null,
                onInfo: () async {
                  await showDialog(
                    context: context,
                    builder: (_) => FileInfoDialog(entry: entry),
                  );
                },
                onDelete: () async {
                  await context.redux(receiveHistoryProvider).dispatchAsync(RemoveHistoryEntryAction(entry.id));
                },
              );
            }),
        ],
      ),
    );
  }
}

class _HistoryListItem extends StatelessWidget {
  final ReceiveHistoryEntry entry;
  final VoidCallback? onOpen;
  final VoidCallback? onShowInFolder;
  final VoidCallback? onRetry;
  final VoidCallback? onInfo;
  final VoidCallback? onDelete;

  const _HistoryListItem({
    required this.entry,
    this.onOpen,
    this.onShowInFolder,
    this.onRetry,
    this.onInfo,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      child: InkWell(
        splashColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        onTap: (entry.path != null || entry.isMessage) && entry.isSuccess ? onOpen : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                FilePathThumbnail(
                  path: entry.path,
                  fileType: entry.fileType,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: entry.status.getColor(context),
                      shape: BoxShape.circle,
                      border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
                    ),
                    child: Icon(
                      entry.status.icon,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(
                        entry.transferType.icon,
                        size: 16,
                        color: Colors.grey,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          entry.fileName,
                          style: const TextStyle(fontSize: 16),
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        entry.transferType.label,
                        style: TextStyle(
                          fontSize: 12,
                          color: entry.transferType == TransferType.send
                              ? Colors.blue
                              : Colors.green,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: entry.status.getColor(context).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          entry.status.label,
                          style: TextStyle(
                            fontSize: 12,
                            color: entry.status.getColor(context),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        entry.fileSize.asReadableFileSize,
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                  if (entry.errorMessage != null) ...[
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: () async {
                        await showDialog(
                          context: context,
                          builder: (_) => ErrorDialog(error: entry.errorMessage!),
                        );
                      },
                      child: Row(
                        children: [
                          Icon(
                            Icons.info,
                            size: 14,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              entry.errorMessage!,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    '${entry.timestampString} - ${entry.peerAlias}',
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (entry.isFailed && entry.canRetry)
              IconButton(
                icon: Icon(
                  Icons.refresh,
                  color: Theme.of(context).colorScheme.primary,
                ),
                onPressed: onRetry,
                tooltip: '重试',
              ),
            PopupMenuButton<_EntryOption>(
              onSelected: (_EntryOption item) async {
                switch (item) {
                  case _EntryOption.open:
                    onOpen?.call();
                    break;
                  case _EntryOption.showInFolder:
                    onShowInFolder?.call();
                    break;
                  case _EntryOption.retry:
                    onRetry?.call();
                    break;
                  case _EntryOption.info:
                    onInfo?.call();
                    break;
                  case _EntryOption.delete:
                    onDelete?.call();
                    break;
                }
              },
              itemBuilder: (BuildContext context) {
                final items = <PopupMenuEntry<_EntryOption>>[];

                if (entry.path != null && entry.isSuccess) {
                  items.add(PopupMenuItem<_EntryOption>(
                    value: _EntryOption.open,
                    child: Text(_EntryOption.open.label),
                  ));
                  items.add(PopupMenuItem<_EntryOption>(
                    value: _EntryOption.showInFolder,
                    child: Text(_EntryOption.showInFolder.label),
                  ));
                }

                if (entry.isFailed && entry.canRetry) {
                  items.add(PopupMenuItem<_EntryOption>(
                    value: _EntryOption.retry,
                    child: Row(
                      children: [
                        Icon(Icons.refresh, size: 18, color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(_EntryOption.retry.label),
                      ],
                    ),
                  ));
                }

                items.add(PopupMenuItem<_EntryOption>(
                  value: _EntryOption.info,
                  child: Text(_EntryOption.info.label),
                ));
                items.add(PopupMenuItem<_EntryOption>(
                  value: _EntryOption.delete,
                  child: Text(_EntryOption.delete.label),
                ));

                return items;
              },
            ),
          ],
        ),
      ),
    );
  }
}
