import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/entities/notification_settings.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../models/app_notification_model.dart';
import '../models/notification_settings_model.dart';

class SupabaseNotificationsRepository implements NotificationsRepository {
  final SupabaseClient _client;

  SupabaseNotificationsRepository(this._client);

  String get _currentUserId {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw Exception('Usuario no autenticado');
    return uid;
  }

  @override
  Future<List<AppNotification>> getNotifications({
    int limit = 20,
    int offset = 0,
    bool? onlyUnread,
    String? typeFilter,
  }) async {
    var query = _client
        .from('notifications')
        .select('*')
        .eq('user_id', _currentUserId)
        .isFilter('deleted_at', null);

    if (onlyUnread == true) {
      query = query.eq('is_read', false);
    }
    if (typeFilter != null && typeFilter.isNotEmpty) {
      query = query.eq('type', typeFilter);
    }

    final data = await query
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    return (data as List).map((e) => AppNotificationModel.fromJson(e)).toList();
  }

  @override
  Future<int> getUnreadCount() async {
    final count = await _client
        .from('notifications')
        .count(CountOption.exact)
        .eq('user_id', _currentUserId)
        .isFilter('deleted_at', null)
        .eq('is_read', false);
    return count;
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    await _client.from('notifications').update({
      'is_read': true,
      'read_at': DateTime.now().toIso8601String(),
    }).eq('id', notificationId);
  }

  @override
  Future<void> markAllAsRead() async {
    await _client
        .from('notifications')
        .update({
          'is_read': true,
          'read_at': DateTime.now().toIso8601String(),
        })
        .eq('user_id', _currentUserId)
        .isFilter('deleted_at', null)
        .eq('is_read', false);
  }

  @override
  Future<void> deleteNotification(
    String notificationId, {
    bool suppressFuture = false,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    final payload = <String, dynamic>{
      'deleted_at': nowIso,
      'is_read': true,
      'read_at': nowIso,
    };
    if (suppressFuture) {
      payload['suppress_future_reminders'] = true;
    }
    await _client
        .from('notifications')
        .update(payload)
        .eq('id', notificationId)
        .eq('user_id', _currentUserId);
  }

  @override
  Future<NotificationSettings> getSettings() async {
    final data = await _client
        .from('user_notification_settings')
        .select('*')
        .eq('user_id', _currentUserId)
        .maybeSingle();

    if (data == null) {
      final defaultModel = NotificationSettingsModel(userId: _currentUserId);
      await _client
          .from('user_notification_settings')
          .insert(defaultModel.toJson());
      return defaultModel;
    }
    return NotificationSettingsModel.fromJson(data);
  }

  @override
  Future<void> updateSettings(NotificationSettings settings) async {
    final model = NotificationSettingsModel(
      userId: _currentUserId,
      notifyDocumentStatusChanges: settings.notifyDocumentStatusChanges,
      notifyExpiringDocuments: settings.notifyExpiringDocuments,
      expiringDocumentsLeadDays: settings.expiringDocumentsLeadDays,
      notifyFinalizationReminders: settings.notifyFinalizationReminders,
      finalizationReminderDays: settings.finalizationReminderDays,
      notifyReportFinalization: settings.notifyReportFinalization,
    );

    await _client.from('user_notification_settings').upsert(model.toJson());
  }

  @override
  Future<int> triggerDocumentRemindersCheck() async {
    final res = await _client.rpc(
      'check_and_generate_document_reminders',
      params: {'p_user_id': _currentUserId},
    );
    return (res as int?) ?? 0;
  }
}
