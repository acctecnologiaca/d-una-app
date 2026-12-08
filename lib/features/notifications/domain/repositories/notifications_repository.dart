import '../entities/app_notification.dart';
import '../entities/notification_settings.dart';

abstract class NotificationsRepository {
  Future<List<AppNotification>> getNotifications({
    int limit = 20,
    int offset = 0,
    bool? onlyUnread,
    String? typeFilter,
  });

  Future<int> getUnreadCount();

  Future<void> markAsRead(String notificationId);

  Future<void> markAllAsRead();

  Future<void> deleteNotification(
    String notificationId, {
    bool suppressFuture = false,
  });

  Future<NotificationSettings> getSettings();

  Future<void> updateSettings(NotificationSettings settings);

  Future<int> triggerDocumentRemindersCheck();
}
