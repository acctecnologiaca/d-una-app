class NotificationSettings {
  final String userId;
  final bool notifyDocumentStatusChanges;
  final bool notifyExpiringDocuments;
  final int expiringDocumentsLeadDays; // 1, 2, 3
  final bool notifyFinalizationReminders;
  final int finalizationReminderDays; // 1, 3, 5, 7
  final bool notifyReportFinalization;

  const NotificationSettings({
    required this.userId,
    this.notifyDocumentStatusChanges = true,
    this.notifyExpiringDocuments = true,
    this.expiringDocumentsLeadDays = 2,
    this.notifyFinalizationReminders = true,
    this.finalizationReminderDays = 3,
    this.notifyReportFinalization = true,
  });

  NotificationSettings copyWith({
    String? userId,
    bool? notifyDocumentStatusChanges,
    bool? notifyExpiringDocuments,
    int? expiringDocumentsLeadDays,
    bool? notifyFinalizationReminders,
    int? finalizationReminderDays,
    bool? notifyReportFinalization,
  }) {
    return NotificationSettings(
      userId: userId ?? this.userId,
      notifyDocumentStatusChanges:
          notifyDocumentStatusChanges ?? this.notifyDocumentStatusChanges,
      notifyExpiringDocuments:
          notifyExpiringDocuments ?? this.notifyExpiringDocuments,
      expiringDocumentsLeadDays:
          expiringDocumentsLeadDays ?? this.expiringDocumentsLeadDays,
      notifyFinalizationReminders:
          notifyFinalizationReminders ?? this.notifyFinalizationReminders,
      finalizationReminderDays:
          finalizationReminderDays ?? this.finalizationReminderDays,
      notifyReportFinalization:
          notifyReportFinalization ?? this.notifyReportFinalization,
    );
  }
}
