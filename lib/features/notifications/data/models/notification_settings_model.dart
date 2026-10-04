import '../../domain/entities/notification_settings.dart';

class NotificationSettingsModel extends NotificationSettings {
  const NotificationSettingsModel({
    required super.userId,
    super.notifyDocumentStatusChanges,
    super.notifyExpiringDocuments,
    super.expiringDocumentsLeadDays,
    super.notifyFinalizationReminders,
    super.finalizationReminderDays,
    super.notifyReportFinalization,
  });

  factory NotificationSettingsModel.fromJson(Map<String, dynamic> json) {
    return NotificationSettingsModel(
      userId: json['user_id'] as String,
      notifyDocumentStatusChanges:
          json['notify_document_status_changes'] as bool? ?? true,
      notifyExpiringDocuments:
          json['notify_expiring_documents'] as bool? ?? true,
      expiringDocumentsLeadDays:
          json['expiring_documents_lead_days'] as int? ?? 2,
      notifyFinalizationReminders:
          json['notify_finalization_reminders'] as bool? ?? true,
      finalizationReminderDays:
          json['finalization_reminder_days'] as int? ?? 3,
      notifyReportFinalization:
          json['notify_report_finalization'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'notify_document_status_changes': notifyDocumentStatusChanges,
        'notify_expiring_documents': notifyExpiringDocuments,
        'expiring_documents_lead_days': expiringDocumentsLeadDays,
        'notify_finalization_reminders': notifyFinalizationReminders,
        'finalization_reminder_days': finalizationReminderDays,
        'notify_report_finalization': notifyReportFinalization,
        'updated_at': DateTime.now().toIso8601String(),
      };
}
