import 'notification_type.dart';

class AppNotification {
  final String id;
  final String userId;
  final NotificationType type;
  final String title;
  final String message;
  final Map<String, dynamic> data;
  final bool isRead;
  final DateTime createdAt;
  final DateTime? readAt;
  final DateTime? deletedAt;
  final bool suppressFutureReminders;
  final int occurrenceNumber;

  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.message,
    required this.data,
    required this.isRead,
    required this.createdAt,
    this.readAt,
    this.deletedAt,
    this.suppressFutureReminders = false,
    this.occurrenceNumber = 1,
  });

  /// Retorna el icono oficial correspondiente de assets/icons/status_*.png
  String get statusIconAsset {
    final status = data['status']?.toString();
    switch (type) {
      case NotificationType.profileVerified:
        return 'assets/icons/status_approved.png';
      case NotificationType.profileRejected:
        return 'assets/icons/status_rejected.png';
      case NotificationType.expiringQuote:
        return 'assets/icons/status_expired.png';
      case NotificationType.quoteFinalizationReminder:
      case NotificationType.supplierOrderFinalizationReminder:
      case NotificationType.reportFinalizationReminder:
        return 'assets/icons/status_finalized.png';
      case NotificationType.quoteStatus:
      case NotificationType.supplierOrderStatus:
        if (status == 'approved') return 'assets/icons/status_approved.png';
        if (status == 'rejected') return 'assets/icons/status_rejected.png';
        if (status == 'opened') return 'assets/icons/status_opened.png';
        if (status == 'review') return 'assets/icons/status_review.png';
        return 'assets/icons/status_sent.png';
      case NotificationType.other:
        return 'assets/icons/status_sent.png';
    }
  }

  bool get isActionableWhatsApp => type == NotificationType.expiringQuote;
}
