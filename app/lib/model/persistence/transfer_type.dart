import 'package:flutter/material.dart';
import 'package:dart_mappable/dart_mappable.dart';
import 'package:localsend_app/gen/strings.g.dart';

part 'transfer_type.mapper.dart';

@MappableEnum(defaultValue: TransferType.receive)
enum TransferType {
  send,
  receive,
}

@MappableEnum(defaultValue: TransferStatus.success)
enum TransferStatus {
  success,
  failed,
  canceledBySender,
  canceledByReceiver,
  declined,
  recipientBusy,
  tooManyAttempts,
}

extension TransferTypeExtension on TransferType {
  String get label {
    switch (this) {
      case TransferType.send:
        return t.sendTab.title;
      case TransferType.receive:
        return t.receiveTab.title;
    }
  }

  IconData get icon {
    switch (this) {
      case TransferType.send:
        return Icons.arrow_upward;
      case TransferType.receive:
        return Icons.arrow_downward;
    }
  }
}

extension TransferStatusExtension on TransferStatus {
  String get label {
    switch (this) {
      case TransferStatus.success:
        return t.general.done;
      case TransferStatus.failed:
        return t.general.error;
      case TransferStatus.canceledBySender:
        return t.progressPage.total.title.canceledSender;
      case TransferStatus.canceledByReceiver:
        return t.progressPage.total.title.canceledReceiver;
      case TransferStatus.declined:
        return t.general.declined;
      case TransferStatus.recipientBusy:
        return t.sendPage.busy;
      case TransferStatus.tooManyAttempts:
        return t.web.tooManyAttempts;
    }
  }

  Color getColor(BuildContext context) {
    switch (this) {
      case TransferStatus.success:
        return Colors.green;
      case TransferStatus.failed:
        return Theme.of(context).colorScheme.error;
      case TransferStatus.canceledBySender:
      case TransferStatus.canceledByReceiver:
      case TransferStatus.declined:
      case TransferStatus.recipientBusy:
      case TransferStatus.tooManyAttempts:
        return Colors.grey;
    }
  }

  IconData get icon {
    switch (this) {
      case TransferStatus.success:
        return Icons.check_circle;
      case TransferStatus.failed:
        return Icons.error;
      case TransferStatus.canceledBySender:
      case TransferStatus.canceledByReceiver:
        return Icons.cancel;
      case TransferStatus.declined:
        return Icons.do_not_disturb;
      case TransferStatus.recipientBusy:
        return Icons.business;
      case TransferStatus.tooManyAttempts:
        return Icons.lock;
    }
  }

  bool get isSuccess => this == TransferStatus.success;
  bool get isFailed => this == TransferStatus.failed;
  bool get isCanceled => this == TransferStatus.canceledBySender || this == TransferStatus.canceledByReceiver;
  bool get isTerminal => const {
        TransferStatus.success,
        TransferStatus.failed,
        TransferStatus.canceledBySender,
        TransferStatus.canceledByReceiver,
        TransferStatus.declined,
        TransferStatus.recipientBusy,
        TransferStatus.tooManyAttempts,
      }.contains(this);
}
