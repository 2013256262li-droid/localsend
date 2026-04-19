import 'package:common/model/file_type.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:localsend_app/model/persistence/receive_history_entry.dart';
import 'package:localsend_app/model/persistence/transfer_type.dart';
import 'package:localsend_app/provider/receive_history_provider.dart';
import 'package:mockito/mockito.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:test/test.dart';

import '../../mocks.mocks.dart';

void main() {
  late MockPersistenceService persistenceService;

  setUpAll(() async {
    await initializeDateFormatting();
  });

  setUp(() {
    persistenceService = MockPersistenceService();
    when(persistenceService.isSaveToHistory()).thenReturn(true);
  });

  test('Should add an entry', () async {
    final service = ReduxNotifier.test(
      redux: ReceiveHistoryService(persistenceService),
    );

    final entry = _createEntry('1');

    await service.dispatchAsync(
      AddTransferHistoryEntryAction(
        entryId: entry.id,
        fileName: entry.fileName,
        fileType: entry.fileType,
        path: entry.path,
        savedToGallery: entry.savedToGallery,
        isMessage: entry.isMessage,
        fileSize: entry.fileSize,
        peerAlias: entry.peerAlias,
        peerIp: entry.peerIp,
        peerPort: entry.peerPort,
        peerFingerprint: entry.peerFingerprint,
        transferType: entry.transferType,
        status: entry.status,
        errorMessage: entry.errorMessage,
        timestamp: entry.timestamp,
      ),
    );

    expect(service.state, [entry]);
    verify(persistenceService.setReceiveHistory([entry]));
  });

  test('Should add an entry using legacy action', () async {
    final service = ReduxNotifier.test(
      redux: ReceiveHistoryService(persistenceService),
    );

    final entry = _createEntry('1');

    await service.dispatchAsync(
      AddHistoryEntryAction(
        entryId: entry.id,
        fileName: entry.fileName,
        fileType: entry.fileType,
        path: entry.path,
        savedToGallery: entry.savedToGallery,
        isMessage: entry.isMessage,
        fileSize: entry.fileSize,
        senderAlias: entry.peerAlias,
        timestamp: entry.timestamp,
      ),
    );

    expect(service.state.length, 1);
    expect(service.state.first.id, entry.id);
    expect(service.state.first.peerAlias, entry.peerAlias);
  });

  test('Should not add an entry if disabled', () async {
    when(persistenceService.isSaveToHistory()).thenReturn(false);

    final service = ReduxNotifier.test(
      redux: ReceiveHistoryService(persistenceService),
    );

    final entry = _createEntry('1');

    await service.dispatchAsync(
      AddTransferHistoryEntryAction(
        entryId: entry.id,
        fileName: entry.fileName,
        fileType: entry.fileType,
        path: entry.path,
        savedToGallery: entry.savedToGallery,
        isMessage: entry.isMessage,
        fileSize: entry.fileSize,
        peerAlias: entry.peerAlias,
        transferType: entry.transferType,
        status: entry.status,
        timestamp: entry.timestamp,
      ),
    );

    expect(service.state, []);
    verifyNever(persistenceService.setReceiveHistory(any));
  });

  test('Should remove the 100th entry when adding another', () async {
    final service = ReduxNotifier.test(
      redux: ReceiveHistoryService(persistenceService),
      initialState: List.generate(100, (index) => _createEntry(index.toString())),
    );

    expect(service.state.length, 100);
    expect(service.state.first, _createEntry('0'));
    expect(service.state.last, _createEntry('99'));

    final entry = _createEntry('AAA');

    await service.dispatchAsync(
      AddTransferHistoryEntryAction(
        entryId: entry.id,
        fileName: entry.fileName,
        fileType: entry.fileType,
        path: entry.path,
        savedToGallery: entry.savedToGallery,
        isMessage: entry.isMessage,
        fileSize: entry.fileSize,
        peerAlias: entry.peerAlias,
        transferType: entry.transferType,
        status: entry.status,
        timestamp: entry.timestamp,
      ),
    );

    expect(service.state.length, 100);
    expect(service.state.first, entry);
    expect(service.state.first, _createEntry('AAA'));
    expect(service.state[1], _createEntry('0'));
    expect(service.state.last, _createEntry('98'));
  });

  test('Should remove an entry', () async {
    final service = ReduxNotifier.test(
      redux: ReceiveHistoryService(persistenceService),
      initialState: [
        _createEntry('1'),
        _createEntry('2'),
        _createEntry('3'),
      ],
    );

    expect(service.state.length, 3);

    await service.dispatchAsync(RemoveHistoryEntryAction('2'));

    expect(service.state.length, 2);
    expect(service.state, [
      _createEntry('1'),
      _createEntry('3'),
    ]);
    verify(
      persistenceService.setReceiveHistory([
        _createEntry('1'),
        _createEntry('3'),
      ]),
    );
  });

  test('Should not remove an entry if not found', () async {
    final service = ReduxNotifier.test(
      redux: ReceiveHistoryService(persistenceService),
      initialState: [
        _createEntry('1'),
        _createEntry('2'),
        _createEntry('3'),
      ],
    );

    expect(service.state.length, 3);

    await service.dispatchAsync(RemoveHistoryEntryAction('4'));

    expect(service.state.length, 3);
    expect(service.state, [
      _createEntry('1'),
      _createEntry('2'),
      _createEntry('3'),
    ]);
    verifyNever(persistenceService.setReceiveHistory(any));
  });

  test('Should remove all entries', () async {
    final service = ReduxNotifier.test(
      redux: ReceiveHistoryService(persistenceService),
      initialState: [
        _createEntry('1'),
        _createEntry('2'),
        _createEntry('3'),
      ],
    );

    expect(service.state.length, 3);

    await service.dispatchAsync(RemoveAllHistoryEntriesAction());

    expect(service.state.length, 0);
    verify(persistenceService.setReceiveHistory([]));
  });

  test('HistoryFilter should filter entries correctly', () {
    expect(HistoryFilter.all.matches(_createEntry('1')), isTrue);
    expect(HistoryFilter.success.matches(_createEntry('1')), isTrue);
    expect(HistoryFilter.failed.matches(_createEntry('1')), isFalse);
    expect(HistoryFilter.send.matches(_createEntry('1')), isFalse);
    expect(HistoryFilter.receive.matches(_createEntry('1')), isTrue);

    final failedEntry = ReceiveHistoryEntry(
      id: 'failed',
      fileName: 'test.txt',
      fileType: FileType.text,
      path: null,
      savedToGallery: false,
      isMessage: false,
      fileSize: 100,
      peerAlias: 'test',
      transferType: TransferType.send,
      status: TransferStatus.failed,
      timestamp: DateTime.now(),
    );

    expect(HistoryFilter.all.matches(failedEntry), isTrue);
    expect(HistoryFilter.success.matches(failedEntry), isFalse);
    expect(HistoryFilter.failed.matches(failedEntry), isTrue);
    expect(HistoryFilter.send.matches(failedEntry), isTrue);
    expect(HistoryFilter.receive.matches(failedEntry), isFalse);
  });

  test('UpdateHistoryEntryAction should update entry', () async {
    final initialEntry = ReceiveHistoryEntry(
      id: '1',
      fileName: 'test.txt',
      fileType: FileType.text,
      path: null,
      savedToGallery: false,
      isMessage: false,
      fileSize: 100,
      peerAlias: 'test',
      transferType: TransferType.send,
      status: TransferStatus.failed,
      errorMessage: 'Initial error',
      timestamp: DateTime.now(),
    );

    final service = ReduxNotifier.test(
      redux: ReceiveHistoryService(persistenceService),
      initialState: [initialEntry],
    );

    expect(service.state.first.status, TransferStatus.failed);
    expect(service.state.first.errorMessage, 'Initial error');
    expect(service.state.first.path, isNull);

    await service.dispatchAsync(
      UpdateHistoryEntryAction(
        entryId: '1',
        status: TransferStatus.success,
        errorMessage: null,
        path: '/test/path.txt',
      ),
    );

    expect(service.state.first.status, TransferStatus.success);
    expect(service.state.first.errorMessage, isNull);
    expect(service.state.first.path, '/test/path.txt');
  });
}

ReceiveHistoryEntry _createEntry(String id) {
  return ReceiveHistoryEntry(
    id: id,
    fileName: 'fileName',
    fileType: FileType.image,
    path: 'path',
    savedToGallery: true,
    isMessage: false,
    fileSize: 123,
    peerAlias: 'senderAlias',
    peerIp: '192.168.1.1',
    peerPort: 8080,
    peerFingerprint: 'test-fingerprint',
    transferType: TransferType.receive,
    status: TransferStatus.success,
    errorMessage: null,
    timestamp: DateTime(2021, 1, 1),
  );
}
