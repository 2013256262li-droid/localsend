import 'package:common/model/file_type.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/model/persistence/transfer_type.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';

const _maxHistoryEntries = 100;

enum HistoryFilter {
  all,
  success,
  failed,
  send,
  receive,
}

extension HistoryFilterExtension on HistoryFilter {
  String get label {
    switch (this) {
      case HistoryFilter.all:
        return '全部';
      case HistoryFilter.success:
        return t.general.done;
      case HistoryFilter.failed:
        return t.general.error;
      case HistoryFilter.send:
        return t.sendTab.title;
      case HistoryFilter.receive:
        return t.receiveTab.title;
    }
  }

  bool matches(ReceiveHistoryEntry entry) {
    switch (this) {
      case HistoryFilter.all:
        return true;
      case HistoryFilter.success:
        return entry.isSuccess;
      case HistoryFilter.failed:
        return entry.isFailed;
      case HistoryFilter.send:
        return entry.transferType == TransferType.send;
      case HistoryFilter.receive:
        return entry.transferType == TransferType.receive;
    }
  }
}

/// This provider stores the history of received files.
/// It automatically saves the history to the device's storage.
final receiveHistoryProvider = ReduxProvider<ReceiveHistoryService, List<ReceiveHistoryEntry>>((ref) {
  return ReceiveHistoryService(ref.read(persistenceProvider));
});

class ReceiveHistoryService extends ReduxNotifier<List<ReceiveHistoryEntry>> {
  final PersistenceService _persistence;

  ReceiveHistoryService(this._persistence);

  @override
  List<ReceiveHistoryEntry> init() => _persistence.getReceiveHistory();

  List<ReceiveHistoryEntry> filter(HistoryFilter filter) {
    return state.where((entry) => filter.matches(entry)).toList();
  }
}

/// Adds a history entry (legacy version for backward compatibility).
class AddHistoryEntryAction extends AsyncReduxAction<ReceiveHistoryService, List<ReceiveHistoryEntry>> {
  final String entryId;
  final String fileName;
  final FileType fileType;
  final String? path;
  final bool savedToGallery;
  final bool isMessage;
  final int fileSize;
  final String senderAlias;
  final DateTime timestamp;

  AddHistoryEntryAction({
    required this.entryId,
    required this.fileName,
    required this.fileType,
    required this.path,
    required this.savedToGallery,
    required this.isMessage,
    required this.fileSize,
    required this.senderAlias,
    required this.timestamp,
  });

  @override
  Future<List<ReceiveHistoryEntry>> reduce() async {
    return await ref.redux(receiveHistoryProvider).dispatchAsync(
          AddTransferHistoryEntryAction(
            entryId: entryId,
            fileName: fileName,
            fileType: fileType,
            path: path,
            savedToGallery: savedToGallery,
            isMessage: isMessage,
            fileSize: fileSize,
            peerAlias: senderAlias,
            transferType: TransferType.receive,
            status: TransferStatus.success,
            timestamp: timestamp,
          ),
        );
  }
}

/// Adds a complete transfer history entry with status and error information.
class AddTransferHistoryEntryAction extends AsyncReduxAction<ReceiveHistoryService, List<ReceiveHistoryEntry>> {
  final String entryId;
  final String fileName;
  final FileType fileType;
  final String? path;
  final bool savedToGallery;
  final bool isMessage;
  final int fileSize;
  final String peerAlias;
  final String? peerIp;
  final int? peerPort;
  final String? peerFingerprint;
  final TransferType transferType;
  final TransferStatus status;
  final String? errorMessage;
  final DateTime timestamp;

  AddTransferHistoryEntryAction({
    required this.entryId,
    required this.fileName,
    required this.fileType,
    required this.path,
    required this.savedToGallery,
    required this.isMessage,
    required this.fileSize,
    required this.peerAlias,
    this.peerIp,
    this.peerPort,
    this.peerFingerprint,
    required this.transferType,
    required this.status,
    this.errorMessage,
    required this.timestamp,
  });

  @override
  Future<List<ReceiveHistoryEntry>> reduce() async {
    if (!notifier._persistence.isSaveToHistory()) {
      return state;
    }

    final updated = [
      ReceiveHistoryEntry(
        id: entryId,
        fileName: fileName,
        fileType: fileType,
        path: path,
        savedToGallery: savedToGallery,
        isMessage: isMessage,
        fileSize: fileSize,
        peerAlias: peerAlias,
        peerIp: peerIp,
        peerPort: peerPort,
        peerFingerprint: peerFingerprint,
        transferType: transferType,
        status: status,
        errorMessage: errorMessage,
        timestamp: timestamp,
      ),
      ...state,
    ].take(_maxHistoryEntries).toList();
    await notifier._persistence.setReceiveHistory(updated);
    return updated;
  }
}

/// Updates an existing history entry (useful for updating status when retry completes).
class UpdateHistoryEntryAction extends AsyncReduxAction<ReceiveHistoryService, List<ReceiveHistoryEntry>> {
  final String entryId;
  final TransferStatus? status;
  final String? errorMessage;
  final String? path;

  UpdateHistoryEntryAction({
    required this.entryId,
    this.status,
    this.errorMessage,
    this.path,
  });

  @override
  Future<List<ReceiveHistoryEntry>> reduce() async {
    final index = state.indexWhere((e) => e.id == entryId);
    if (index == -1) {
      return state;
    }

    final existing = state[index];
    final updated = ReceiveHistoryEntry(
      id: existing.id,
      fileName: existing.fileName,
      fileType: existing.fileType,
      path: path ?? existing.path,
      savedToGallery: existing.savedToGallery,
      isMessage: existing.isMessage,
      fileSize: existing.fileSize,
      peerAlias: existing.peerAlias,
      peerIp: existing.peerIp,
      peerPort: existing.peerPort,
      peerFingerprint: existing.peerFingerprint,
      transferType: existing.transferType,
      status: status ?? existing.status,
      errorMessage: errorMessage ?? existing.errorMessage,
      timestamp: existing.timestamp,
    );

    final newState = [...state];
    newState[index] = updated;

    await notifier._persistence.setReceiveHistory(newState);
    return newState;
  }
}

/// Removes a history entry.
class RemoveHistoryEntryAction extends AsyncReduxAction<ReceiveHistoryService, List<ReceiveHistoryEntry>> {
  final String entryId;

  RemoveHistoryEntryAction(this.entryId);

  @override
  Future<List<ReceiveHistoryEntry>> reduce() async {
    final index = state.indexWhere((e) => e.id == entryId);
    if (index == -1) {
      return state;
    }
    final updated = [...state]..removeAt(index);
    await notifier._persistence.setReceiveHistory(updated);
    return updated;
  }
}

/// Removes all history entries.
class RemoveAllHistoryEntriesAction extends AsyncReduxAction<ReceiveHistoryService, List<ReceiveHistoryEntry>> {
  @override
  Future<List<ReceiveHistoryEntry>> reduce() async {
    await notifier._persistence.setReceiveHistory([]);
    return [];
  }
}
