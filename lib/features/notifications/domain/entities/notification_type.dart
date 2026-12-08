enum NotificationType {
  quoteStatus('quote_status'),
  supplierOrderStatus('supplier_order_status'),
  expiringQuote('expiring_quote'),
  quoteFinalizationReminder('quote_finalization_reminder'),
  supplierOrderFinalizationReminder('supplier_order_finalization_reminder'),
  reportFinalizationReminder('report_finalization_reminder'),
  profileVerified('profile_verified'),
  profileRejected('profile_rejected'),
  other('other');

  final String value;
  const NotificationType(this.value);
  static NotificationType fromString(String val) {
    return NotificationType.values.firstWhere(
      (e) => e.value == val,
      orElse: () => NotificationType.other,
    );
  }

  bool get isReminder =>
      this == NotificationType.expiringQuote ||
      this == NotificationType.quoteFinalizationReminder ||
      this == NotificationType.supplierOrderFinalizationReminder ||
      this == NotificationType.reportFinalizationReminder;
}
