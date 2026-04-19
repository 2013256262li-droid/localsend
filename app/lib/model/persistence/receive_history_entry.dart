import 'package:common/model/file_type.dart';
import 'package:dart_mappable/dart_mappable.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/model/persistence/transfer_type.dart';

part 'receive_history_entry.mapper.dart';

@MappableClass()
class ReceiveHistoryEntry with ReceiveHistoryEntryMappable {
  final String id;

  /// The name of the file.
  /// If [isMessage] is true, this is the message content.
  final String fileName;

  final FileType fileType;
  final String? path;
  final bool savedToGallery;

  @MappableField(hook: IsMessageHook())
  final bool isMessage;

  final int fileSize;

  /// The alias of the peer device.
  /// For received files: this is the sender's alias
  /// For sent files: this is the receiver's alias
  final String peerAlias;

  /// IP address of the peer device (for retry functionality)
  final String? peerIp;

  /// Port of the peer device (for retry functionality)
  final int? peerPort;

  /// Fingerprint of the peer device (for retry functionality)
  final String? peerFingerprint;

  /// Type of transfer: send or receive
  final TransferType transferType;

  /// Status of the transfer
  final TransferStatus status;

  /// Error message if the transfer failed
  final String? errorMessage;

  final DateTime timestamp;

  const ReceiveHistoryEntry({
    required this.id,
    required this.fileName,
    required this.fileType,
    required this.path,
    required this.savedToGallery,
    required this.isMessage,
    required this.fileSize,
    required String peerAlias,
    String? senderAlias,
    this.peerIp,
    this.peerPort,
    this.peerFingerprint,
    this.transferType = TransferType.receive,
    this.status = TransferStatus.success,
    this.errorMessage,
    required this.timestamp,
  }) : peerAlias = senderAlias ?? peerAlias;

  /// Backward compatibility: getter for senderAlias
  @Deprecated('Use peerAlias instead')
  String get senderAlias => peerAlias;

  /// Format string using the intl package.
  /// Because the raw timestamp is saved in UTC, we need to transform it to local time zone first.
  String get timestampString {
    final localTimestamp = timestamp.toLocal();
    final languageTag = LocaleSettings.currentLocale.languageTag;
    return '${DateFormat.yMd(languageTag).format(localTimestamp)} ${DateFormat.jm(languageTag).format(localTimestamp)}';
  }

  bool get canRetry =>
      status == TransferStatus.failed &&
      peerIp != null &&
      peerPort != null;

  bool get isSuccess => status.isSuccess;
  bool get isFailed => status.isFailed;
  bool get isCanceled => status.isCanceled;

  static const fromJson = ReceiveHistoryEntryMapper.fromJson;
}

class IsMessageHook extends MappingHook {
  const IsMessageHook();

  @override
  Object? beforeDecode(Object? value) {
    return value == true;
  }
}
